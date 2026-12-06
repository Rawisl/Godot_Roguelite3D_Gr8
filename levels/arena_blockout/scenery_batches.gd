extends Node3D
## Batch repeated static decoration at load time so placements stay editable in the scene.

@export var sections: Array[NodePath] = []
## Divide large sections into smaller culling bounds, in metres. Zero uses the section as-is.
@export var cell_size := 0.0


func _ready() -> void:
	for section_path in sections:
		_batch_section(get_node(section_path) as Node3D)


func _batch_section(section: Node3D) -> void:
	var section_inverse := section.global_transform.affine_inverse()
	var batches: Dictionary[Array, Array] = {}
	for node in section.find_children("*", "MeshInstance3D", true, false):
		var source := node as MeshInstance3D
		if source.mesh == null or not source.is_visible_in_tree():
			continue
		if source.skin != null or source.material_overlay != null or source.mesh.get_blend_shape_count() > 0:
			continue
		var placement := section_inverse * source.global_transform
		var cell := Vector2i.ZERO
		if cell_size > 0.0:
			cell = Vector2i(floori(placement.origin.x / cell_size), floori(placement.origin.z / cell_size))
		var materials: Array[Material] = []
		for surface in source.mesh.get_surface_count():
			materials.append(source.get_surface_override_material(surface))
		var key := [cell, source.mesh, materials, source.material_override, source.cast_shadow,
			source.layers, source.gi_mode, source.lod_bias]
		if not batches.has(key):
			batches[key] = []
		batches[key].append(source)

	for sources: Array in batches.values():
		if sources.size() < 2:
			continue
		_create_batch(section, section_inverse, sources)


func _create_batch(section: Node3D, section_inverse: Transform3D, sources: Array) -> void:
	var first := sources[0] as MeshInstance3D
	var mesh := first.mesh
	# MultiMesh has a whole-mesh override. Store any per-surface overrides on its mesh instead.
	if first.material_override == null:
		for surface in mesh.get_surface_count():
			var material := first.get_surface_override_material(surface)
			if material == null:
				continue
			if mesh == first.mesh:
				mesh = first.mesh.duplicate()
			mesh.surface_set_material(surface, material)

	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = sources.size()
	var bounds: AABB
	for index in sources.size():
		var source := sources[index] as MeshInstance3D
		var placement := section_inverse * source.global_transform
		var placed_bounds := placement * mesh.get_aabb()
		bounds = placed_bounds if index == 0 else bounds.merge(placed_bounds)
		instances.set_instance_transform(index, placement)
		source.mesh = null
	instances.custom_aabb = bounds

	var batch := MultiMeshInstance3D.new()
	batch.name = str(first.name) + "Batch"
	batch.multimesh = instances
	batch.material_override = first.material_override
	batch.cast_shadow = first.cast_shadow
	batch.layers = first.layers
	batch.gi_mode = first.gi_mode
	batch.lod_bias = first.lod_bias
	section.add_child(batch)
