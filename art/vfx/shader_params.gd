class_name ShaderParams
extends RefCounted
## Per-mesh shader values without instance uniforms, which read wrong on the Web build. The first
## write to a mesh gives it its own copy of every material that declares the value (the override,
## or each surface material, with its next_pass chain), and later writes go to every pass of those
## copies that declares the value. A material copied once stays with that mesh, so pooled VFX meshes
## pay the copy only when they are first used.

## Meta on the mesh: the materials it already owns.
const OWNED_META := &"shader_params_owned"

## Shader instance id -> {uniform name: true}.
static var _names_by_shader := {}


## Sets name on every material of geo that declares it. Does nothing when none does.
static func set_param(geo: GeometryInstance3D, name: StringName, value: Variant) -> void:
	if geo == null:
		return
	for material in _owned(geo, name):
		for pass_material in _passes(material):
			if declares(pass_material, name):
				pass_material.set_shader_parameter(name, value)


## Value of name on geo: from its own copy, else from the material it shares, else null.
static func get_param(geo: GeometryInstance3D, name: StringName) -> Variant:
	if geo == null:
		return null
	for material in _materials(geo):
		if declares(material, name):
			var value: Variant = material.get_shader_parameter(name)
			if value != null:
				return value
			return RenderingServer.shader_get_parameter_default(material.shader.get_rid(), name)
	return null


## The materials of geo that declare name, copied for geo first if it does not own them yet.
static func _owned(geo: GeometryInstance3D, name: StringName) -> Array[ShaderMaterial]:
	var owned: Dictionary = geo.get_meta(OWNED_META, {})
	var result: Array[ShaderMaterial] = []
	if _declares_any_pass(geo.material_override, name):
		var override := geo.material_override as ShaderMaterial
		if not owned.has(override):
			override = _copy_with_passes(override)
			geo.material_override = override
			owned[override] = true
		result.append(override)
	elif geo.has_meta(HitReactionManager.OWN_OVERRIDE_META) and geo.get_meta(HitReactionManager.OWN_OVERRIDE_META) != null:
		# Something is painted over it for a while (the dark, a flash): what lies under that keeps up with the unit.
		var under := geo.get_meta(HitReactionManager.OWN_OVERRIDE_META) as ShaderMaterial
		if _declares_any_pass(under, name):
			if not owned.has(under):
				under = _copy_with_passes(under)
				geo.set_meta(HitReactionManager.OWN_OVERRIDE_META, under)
				owned[under] = true
			result.append(under)
	else:
		# The surfaces of the mesh itself, also while an override that knows nothing of the value lies over them.
		var mesh_instance := geo as MeshInstance3D
		if mesh_instance != null and mesh_instance.mesh != null:
			for i in mesh_instance.mesh.get_surface_count():
				# Not get_active_material(): that gives the override that lies over the surface.
				var active := mesh_instance.get_surface_override_material(i) as ShaderMaterial
				if mesh_instance.get_surface_override_material(i) == null:
					active = mesh_instance.mesh.surface_get_material(i) as ShaderMaterial
				if not _declares_any_pass(active, name):
					continue
				if not owned.has(active):
					active = _copy_with_passes(active)
					mesh_instance.set_surface_override_material(i, active)
					owned[active] = true
				result.append(active)
	if not owned.is_empty():
		geo.set_meta(OWNED_META, owned)
	return result


## A copy of material and of every ShaderMaterial in its next_pass chain, linked the same way.
static func _copy_with_passes(material: ShaderMaterial) -> ShaderMaterial:
	var copy := material.duplicate() as ShaderMaterial
	if material.next_pass is ShaderMaterial:
		copy.next_pass = _copy_with_passes(material.next_pass as ShaderMaterial)
	return copy


## material and the ShaderMaterials of its next_pass chain, first to last.
static func _passes(material: ShaderMaterial) -> Array[ShaderMaterial]:
	var result: Array[ShaderMaterial] = []
	var current := material
	while current != null:
		result.append(current)
		current = current.next_pass as ShaderMaterial
	return result


static func _declares_any_pass(material: Material, name: StringName) -> bool:
	var shader_material := material as ShaderMaterial
	if shader_material == null:
		return false
	for pass_material in _passes(shader_material):
		if declares(pass_material, name):
			return true
	return false


static func _materials(geo: GeometryInstance3D) -> Array[ShaderMaterial]:
	var result: Array[ShaderMaterial] = []
	if geo.material_override is ShaderMaterial:
		result.append(geo.material_override as ShaderMaterial)
		return result
	var mesh_instance := geo as MeshInstance3D
	if mesh_instance != null and mesh_instance.mesh != null:
		for i in mesh_instance.mesh.get_surface_count():
			var active := mesh_instance.get_active_material(i) as ShaderMaterial
			if active != null:
				result.append(active)
	return result


## True when material is drawn by a shader that has a uniform of that name.
static func declares(material: Material, name: StringName) -> bool:
	var shader_material := material as ShaderMaterial
	if shader_material == null or shader_material.shader == null:
		return false
	return _uniform_names(shader_material.shader).has(name)


## Uniform names of shader, read once per shader: VFX managers write several values every frame.
static func _uniform_names(shader: Shader) -> Dictionary:
	var id := shader.get_instance_id()
	if _names_by_shader.has(id):
		return _names_by_shader[id]
	var names := {}
	for uniform in shader.get_shader_uniform_list():
		names[StringName(uniform["name"])] = true
	_names_by_shader[id] = names
	return names
