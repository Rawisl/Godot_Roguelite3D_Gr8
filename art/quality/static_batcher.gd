class_name StaticBatcher
extends Node3D
## Lightens the level's scenery once it is built, for the web build where every draw costs CPU:
## - small props (no side longer than small_size) stop casting shadows: their shadows are tiny,
##   and each caster is drawn again for every split of the sun's shadow map;
## - plain meshes repeated at least min_copies times in one cell of cell_size metres are drawn
##   together through one MultiMeshInstance3D per cell, and the copies are freed. Cells keep the
##   culling: a cell off screen is not drawn.
## Only plain scenery is touched: a mesh with a script, children, an overlay, its own
## transparency, a skin, or in the occluder group (or under a node in it) stays as it is, and so
## does any mesh near a TownArea marker, since the town markers outline the building there.
## The scene files keep every node, so the level is edited as before.

@export var roots: Array[NodePath] = []
@export var small_size := 2.0
@export var min_copies := 3
@export var cell_size := 48.0
## Meshes whose middle is this close (on the ground) to a TownArea marker stay as they are.
@export var marker_clearance := 4.5

var _shadows_off := 0
var _batched := 0
var _batches := 0


func _ready() -> void:
	# The level's own scenes are in the tree and ready by the next frame.
	_optimize.call_deferred()


func _optimize() -> void:
	var markers := _town_markers()
	var groups := {}
	for path in roots:
		var root := get_node_or_null(path)
		if root != null:
			_collect(root, markers, groups)
	for key in groups:
		var list: Array = groups[key]
		if list.size() >= min_copies:
			_batch(list)
	print_verbose("StaticBatcher: %d shadows off, %d meshes in %d batches" % [_shadows_off, _batched, _batches])


func get_stats() -> Dictionary:
	return {"shadows_off": _shadows_off, "batched": _batched, "batches": _batches}


func _town_markers() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for area in get_tree().current_scene.find_children("*", "TownArea", true, false) if get_tree().current_scene != null else []:
		for marker in (area as Node).find_children("*", "Marker3D", true, false):
			spots.append((marker as Marker3D).global_position)
	return spots


func _collect(node: Node, markers: Array[Vector3], groups: Dictionary) -> void:
	if node.is_in_group(&"occluder"):
		return
	if node is MultiMeshInstance3D:
		_shade_batch(node as MultiMeshInstance3D)
	if node is MeshInstance3D and _is_plain(node as MeshInstance3D):
		var mesh := node as MeshInstance3D
		var box := mesh.global_transform * mesh.get_aabb()
		var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
		if longest <= small_size and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_shadows_off += 1
		if not _near_marker(box.get_center(), markers):
			var centre := box.get_center()
			var cell := Vector2i(floori(centre.x / cell_size), floori(centre.z / cell_size))
			var key := [mesh.mesh, _materials(mesh), mesh.cast_shadow, mesh.layers, cell]
			if not groups.has(key):
				groups[key] = []
			(groups[key] as Array).append(mesh)
	for child in node.get_children():
		_collect(child, markers, groups)


## A batch made by the scene itself (scenery_batches.gd): no shadow when its mesh is small.
func _shade_batch(batch: MultiMeshInstance3D) -> void:
	var multimesh := batch.multimesh
	if multimesh == null or multimesh.mesh == null or multimesh.instance_count == 0:
		return
	if batch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return
	var one := batch.global_transform * multimesh.get_instance_transform(0) * multimesh.mesh.get_aabb()
	if maxf(one.size.x, maxf(one.size.y, one.size.z)) <= small_size:
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shadows_off += multimesh.instance_count


func _is_plain(mesh: MeshInstance3D) -> bool:
	return mesh.mesh != null and not mesh.is_queued_for_deletion() and mesh.is_visible_in_tree() \
			and mesh.get_script() == null \
			and mesh.get_child_count() == 0 and mesh.material_overlay == null \
			and is_zero_approx(mesh.transparency) and mesh.skin == null \
			and not mesh.get_parent() is Skeleton3D


func _near_marker(at: Vector3, markers: Array[Vector3]) -> bool:
	for spot in markers:
		if Vector2(at.x - spot.x, at.z - spot.z).length() <= marker_clearance:
			return true
	return false


## The material each surface draws with: the override, then the surface's own, then the mesh's.
func _materials(mesh: MeshInstance3D) -> Array:
	var materials := []
	for i in mesh.mesh.get_surface_count():
		var material: Material = mesh.material_override
		if material == null:
			material = mesh.get_surface_override_material(i)
		if material == null:
			material = mesh.mesh.surface_get_material(i)
		materials.append(material)
	return materials


func _batch(list: Array) -> void:
	var first := list[0] as MeshInstance3D
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _mesh_with_materials(first)
	multimesh.instance_count = list.size()
	for i in list.size():
		multimesh.set_instance_transform(i, (list[i] as MeshInstance3D).global_transform)
	var batch := MultiMeshInstance3D.new()
	batch.name = "Batch_%s" % first.name
	batch.multimesh = multimesh
	batch.cast_shadow = first.cast_shadow
	batch.layers = first.layers
	batch.top_level = true
	add_child(batch)
	batch.global_transform = Transform3D.IDENTITY
	for mesh: MeshInstance3D in list:
		mesh.queue_free()
	_batched += list.size()
	_batches += 1


## The mesh itself when its surfaces draw with their own materials, else a copy carrying the
## overrides, since a multimesh draws each surface with the mesh's material.
func _mesh_with_materials(mesh: MeshInstance3D) -> Mesh:
	var materials := _materials(mesh)
	var same := true
	for i in materials.size():
		if materials[i] != mesh.mesh.surface_get_material(i):
			same = false
	if same:
		return mesh.mesh
	var copy := mesh.mesh.duplicate() as Mesh
	for i in materials.size():
		copy.surface_set_material(i, materials[i])
	return copy
