extends Node3D
## Batch repeated static decoration at load time so placements stay editable in the scene.

@export var sections: Array[NodePath] = []
## Divide large sections into smaller culling bounds, in metres. Zero uses the section as-is.
@export var cell_size := 0.0

## Meshes made for the batches, by the mesh, overrides and material they stand for.
var _meshes: Dictionary[Array, Mesh] = {}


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
		_create_batch(section, section_inverse, sources)


func _create_batch(section: Node3D, section_inverse: Transform3D, sources: Array) -> void:
	var first := sources[0] as MeshInstance3D
	var mesh := _batched_mesh(first)
	if sources.size() < 2:
		# On its own it stays a node, with the joined surfaces.
		if mesh.get_surface_count() < first.mesh.get_surface_count():
			for surface in first.mesh.get_surface_count():
				first.set_surface_override_material(surface, null)
			first.mesh = mesh
		return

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


## The mesh of source to draw without its per-surface overrides (a MultiMesh only has one for the whole mesh), its
## surfaces of one look joined. Shared by every batch and node that shows the same.
func _batched_mesh(source: MeshInstance3D) -> Mesh:
	var overrides: Array[Material] = []
	for surface in source.mesh.get_surface_count():
		overrides.append(null if source.material_override != null else source.get_surface_override_material(surface))
	var key := [source.mesh, overrides, source.material_override]
	if not _meshes.has(key):
		var mesh := source.mesh
		for surface in overrides.size():
			if overrides[surface] == null:
				continue
			if mesh == source.mesh:
				mesh = source.mesh.duplicate()
			mesh.surface_set_material(surface, overrides[surface])
		_meshes[key] = StaticMeshMerger.join_surfaces(mesh, source.material_override)
	return _meshes[key]
