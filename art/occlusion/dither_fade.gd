class_name DitherFade
extends RefCounted
## Fades a mesh whose material can fade (can_fade). dither_alpha is a plain uniform (an instance
## uniform reads wrong on the Web build), so a fading mesh gets its own copy of the material and
## sets the uniform there. At full opacity the original materials are put back, so a mesh that is
## not fading shares the material again and keeps its batching.
## A material that can fade is best drawn with a solid shader and named the fading one in its meta
## FADING_SHADER_META, which only the copies take: a shader that can discard keeps the graphics card
## from skipping what lies hidden behind the mesh, even at full opacity. An Intel UHD took half as long again
## for a frame beside the fortress while its walls carried one all the time.

const DITHER_SHADER := preload("res://art/shaders/toon_dither.gdshader")
const ALPHA_PARAM := &"dither_alpha"
## Meta on a material drawn solid while it does not fade: the shader it fades with.
const FADING_SHADER_META := &"fading_shader"
## The toon family's other shaders, which are not fade materials; toon_stealth has the dither_alpha uniform all the same.
const TOON_FAMILY := [preload("res://art/shaders/toon.gdshader"),
		preload("res://art/shaders/toon_stealth.gdshader"), preload("res://art/shaders/toon_cloth_tint.gdshader")]
## Meta on the mesh while it holds private copies: the materials to put back.
const ORIGINALS_META := &"dither_fade_originals"


## Sets the opacity of the dither materials of geo. Does nothing for a mesh without them.
static func set_alpha(geo: GeometryInstance3D, alpha: float) -> void:
	if geo == null:
		return
	if alpha >= 1.0:
		_restore(geo)
		return
	if not geo.has_meta(ORIGINALS_META):
		if not _make_copies(geo):
			return
	for material in _copies(geo):
		material.set_shader_parameter(ALPHA_PARAM, alpha)


## Opacity of the mesh, 1.0 when it has no private copy.
static func get_alpha(geo: GeometryInstance3D) -> float:
	if geo == null or not geo.has_meta(ORIGINALS_META):
		return 1.0
	var copies := _copies(geo)
	if copies.is_empty():
		return 1.0
	return float(copies[0].get_shader_parameter(ALPHA_PARAM))


## Shader -> true when it has the dither_alpha uniform (toon_dither and shaders that carry the same
## dither, like the fortress masonry), so each shader is looked at once.
static var _alpha_shaders: Dictionary = {}


## True when a mesh with this material can fade.
static func can_fade(material: Material) -> bool:
	var shader_material := material as ShaderMaterial
	if shader_material == null or shader_material.shader == null:
		return false
	if shader_material.has_meta(FADING_SHADER_META):
		return true
	var shader := shader_material.shader
	if shader == DITHER_SHADER:
		return true
	# toon_stealth carries dither_alpha too, only to compile to the same program as toon_dither
	# (toon_family.gdshaderinc): a mesh with one of them does not fade.
	if shader in TOON_FAMILY:
		return false
	if not _alpha_shaders.has(shader):
		var found := false
		for uniform: Dictionary in shader.get_shader_uniform_list():
			if uniform["name"] == ALPHA_PARAM:
				found = true
				break
		_alpha_shaders[shader] = found
	return _alpha_shaders[shader]


static func _fading_copy(material: Material) -> Material:
	var copy := material.duplicate() as ShaderMaterial
	if material.has_meta(FADING_SHADER_META):
		copy.shader = material.get_meta(FADING_SHADER_META)
	return copy


## Gives geo a private copy of each material it shows that can fade. False when it has none.
static func _make_copies(geo: GeometryInstance3D) -> bool:
	var originals := {"override": null, "override_copied": false, "surfaces": {}}
	if can_fade(geo.material_override):
		originals["override"] = geo.material_override
		originals["override_copied"] = true
		geo.material_override = _fading_copy(geo.material_override)
	elif geo.material_override == null:
		var mesh_instance := geo as MeshInstance3D
		if mesh_instance != null and mesh_instance.mesh != null:
			for i in mesh_instance.mesh.get_surface_count():
				var active := mesh_instance.get_active_material(i)
				if not can_fade(active):
					continue
				originals["surfaces"][i] = mesh_instance.get_surface_override_material(i)
				mesh_instance.set_surface_override_material(i, _fading_copy(active))
	if not originals["override_copied"] and originals["surfaces"].is_empty():
		return false
	geo.set_meta(ORIGINALS_META, originals)
	return true


## The private copies geo currently holds.
static func _copies(geo: GeometryInstance3D) -> Array[ShaderMaterial]:
	var result: Array[ShaderMaterial] = []
	var originals: Dictionary = geo.get_meta(ORIGINALS_META, {})
	if originals.get("override_copied", false):
		var override := geo.material_override as ShaderMaterial
		if override != null:
			result.append(override)
	var mesh_instance := geo as MeshInstance3D
	if mesh_instance == null:
		return result
	for i in originals.get("surfaces", {}):
		if i >= mesh_instance.get_surface_override_material_count():
			continue
		var surface := mesh_instance.get_surface_override_material(i) as ShaderMaterial
		if surface != null:
			result.append(surface)
	return result


static func _restore(geo: GeometryInstance3D) -> void:
	if not geo.has_meta(ORIGINALS_META):
		return
	var originals: Dictionary = geo.get_meta(ORIGINALS_META)
	geo.remove_meta(ORIGINALS_META)
	if originals.get("override_copied", false):
		geo.material_override = originals["override"]
	var mesh_instance := geo as MeshInstance3D
	if mesh_instance == null:
		return
	var surfaces: Dictionary = originals.get("surfaces", {})
	for i in surfaces:
		if i < mesh_instance.get_surface_override_material_count():
			mesh_instance.set_surface_override_material(i, surfaces[i])
