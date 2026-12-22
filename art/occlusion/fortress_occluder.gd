class_name FortressOccluder
extends Node3D
## The fortress wall hides the ground behind it from the camera, which is where enemies hit it.
## This puts the model in the "occluder" group so OcclusionManager fades it when it covers the
## commander or the enemies around them. Fading needs a dither material, so every plain material of
## the model (StandardMaterial3D, the toon shader) is swapped for a toon_dither copy first (an unshaded one stays unshaded); materials
## that already carry dither_alpha (the masonry) stay as they are. Meshes, the battlement multimeshes
## and the CSG trim all fade.

const TOON_SHADER := preload("res://art/shaders/toon.gdshader")
const DITHER_SHADER := preload("res://art/shaders/toon_dither.gdshader")
## Glowing parts (the embers) are unshaded: they get this instead, so they keep their flat bright look.
const UNSHADED_DITHER_SHADER := preload("res://art/shaders/unshaded_dither.gdshader")

## Opacity the wall fades down to, lower than a tower because the wall is much bigger.
@export_range(0.0, 1.0) var occluded_alpha: float = 0.2

## Joins the still meshes of each section into one per material, to draw the fortress in a few calls.
@export var merge_meshes := true
## Parts that stay their own nodes: the level finds the wall slots' pads by path (ArenaLevel.WALL_PADS).
## The merge frees every other block, so code that finds a block by path (an effect or outline per
## block) must add that node's name here. The gate doors swing (GateDoors), which joins each leaf on
## its own: joined into the gatehouse, their iron would stay shut across the open way.
const KEEP_APART: Array[StringName] = [&"TowerPad", &"RecessedTimberDoors"]

var _converted: Dictionary = {}


func _ready() -> void:
	add_to_group(&"occluder")
	# The wall blocks, trims and arches of each section draw as one mesh per material
	# (StaticMeshMerger) before their materials are turned into fading ones.
	if merge_meshes:
		StaticMeshMerger.merge_sections(self, KEEP_APART)
	for node in find_children("*", "GeometryInstance3D", true, false):
		_prepare(node as GeometryInstance3D)


## Every mesh carries the same shadow-zone group: one of them in the shadow fades the whole fortress,
## so the wall, its battlements and the towers never fade in patches.
func _prepare(geo: GeometryInstance3D) -> void:
	geo.set_meta(OcclusionManager.ALPHA_META, occluded_alpha)
	geo.set_meta(OcclusionManager.SHADOW_ZONE_META, &"fortress")
	if geo is MeshInstance3D:
		_prepare_mesh(geo as MeshInstance3D)
	elif geo is MultiMeshInstance3D:
		# The battlements: one material for every copy, set on the instance so it can be faded.
		var multi := (geo as MultiMeshInstance3D).multimesh
		var source: Material = geo.material_override
		if source == null and multi != null and multi.mesh != null and multi.mesh.get_surface_count() > 0:
			source = multi.mesh.surface_get_material(0)
		if source != null:
			geo.material_override = _dither_version(source)
	elif geo is CSGShape3D:
		# CSG keeps its material on the shape; the override on top of it is what fades.
		var material: Material = geo.material_override if geo.material_override != null else (geo as CSGShape3D).get("material")
		if material != null:
			geo.material_override = _dither_version(material)


func _prepare_mesh(mesh_instance: MeshInstance3D) -> void:
	if mesh_instance.material_override != null:
		mesh_instance.material_override = _dither_version(mesh_instance.material_override)
	if mesh_instance.mesh == null:
		return
	for surface in mesh_instance.mesh.get_surface_count():
		var active := mesh_instance.get_active_material(surface)
		var replaced := _dither_version(active)
		if replaced != active:
			mesh_instance.set_surface_override_material(surface, replaced)


## The same material with dither, shared between the meshes that shared the original; the material
## itself when it cannot be converted.
func _dither_version(material: Material) -> Material:
	if material == null:
		return null
	if _converted.has(material):
		return _converted[material]
	var result: Material = material
	if material is StandardMaterial3D:
		var standard := material as StandardMaterial3D
		var unshaded := standard.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
		var made := ShaderMaterial.new()
		made.shader = UNSHADED_DITHER_SHADER if unshaded else DITHER_SHADER
		made.set_shader_parameter(&"albedo_color", standard.albedo_color)
		if standard.albedo_texture != null:
			made.set_shader_parameter(&"albedo_texture", standard.albedo_texture)
		result = made
	elif material is ShaderMaterial and (material as ShaderMaterial).shader == TOON_SHADER:
		var source := material as ShaderMaterial
		var made := ShaderMaterial.new()
		made.shader = DITHER_SHADER
		for uniform: Dictionary in TOON_SHADER.get_shader_uniform_list():
			var value: Variant = source.get_shader_parameter(uniform["name"])
			if value != null:
				_set_if_present(made, uniform["name"], value)
		result = made
	_converted[material] = result
	return result


func _set_if_present(target: ShaderMaterial, parameter: StringName, value: Variant) -> void:
	for uniform: Dictionary in DITHER_SHADER.get_shader_uniform_list():
		if uniform["name"] == parameter:
			target.set_shader_parameter(parameter, value)
			return
