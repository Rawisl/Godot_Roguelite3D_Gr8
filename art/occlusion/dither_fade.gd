extends RefCounted
## Opaque models share their toon material. During a fade just the affected mesh gets a copy.
const SHADER := preload("res://art/shaders/toon_dither.gdshader")
const ORIGINALS := &"_dither_original_materials"
const WHOLE_MESH := -1


static func uses_dither(material: Material) -> bool:
	return material is ShaderMaterial and material.shader == SHADER


static func apply(geo: GeometryInstance3D, alpha: float) -> void:
	var originals: Dictionary = geo.get_meta(ORIGINALS, {})
	if alpha >= 1.0:
		for slot: int in originals:
			if slot == WHOLE_MESH:
				geo.material_override = originals[slot]
			else:
				(geo as MeshInstance3D).set_surface_override_material(slot, originals[slot])
		if not originals.is_empty():
			geo.remove_meta(ORIGINALS)
		return

	var mesh := geo as MeshInstance3D
	if originals.is_empty():
		if uses_dither(geo.material_override):
			originals[WHOLE_MESH] = geo.material_override
			geo.material_override = geo.material_override.duplicate()
		elif geo.material_override == null and mesh and mesh.mesh:
			for surface in mesh.mesh.get_surface_count():
				var material := mesh.get_active_material(surface)
				if uses_dither(material):
					originals[surface] = mesh.get_surface_override_material(surface)
					mesh.set_surface_override_material(surface, material.duplicate())
		if originals.is_empty():
			return
		geo.set_meta(ORIGINALS, originals)
	for slot: int in originals:
		var material := geo.material_override if slot == WHOLE_MESH else mesh.get_surface_override_material(slot)
		(material as ShaderMaterial).set_shader_parameter(&"dither_alpha", alpha)
