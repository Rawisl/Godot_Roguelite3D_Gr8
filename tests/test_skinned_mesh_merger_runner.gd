extends Node

## Automated test runner for entities/enemy/skinned_mesh_merger.gd: joining a character's skinned
## parts must cut the meshes drawn without changing a vertex, a bone weight or a triangle of it, must
## keep every node, and must leave the eyes a mesh of their own.
## Headless it runs the checks and quits.

const Merger := preload("res://entities/enemy/skinned_mesh_merger.gd")
const SCENES: Array[String] = [
	"archer", "assassin", "brute", "bulwark", "captain", "grunt", "knight", "rider", "sniper",
	"suicide_squad", "undead",
]
## The most skinned meshes a character may be left drawing (the rider is two skeletons).
const MAX_SKINNED := 4

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	for scene_name in SCENES:
		_test_scene(scene_name)
	await _test_live_enemy()
	print("=== Skinned mesh merger: %d PASSED, %d FAILED ===" % [passes, fails])
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1 if fails > 0 else 0)


func _test_scene(scene_name: String) -> void:
	var packed: PackedScene = load("res://entities/enemy/%s.tscn" % scene_name)
	var character := packed.instantiate()
	var before := _drawn(character)
	var nodes_before := character.find_children("*", "Node", true, false).size()
	var sources := _meshes_of(character)
	var usec := Time.get_ticks_usec()
	Merger.merge_under(character)
	var cost := (Time.get_ticks_usec() - usec) / 1000.0
	var after := _drawn(character)
	print("  %s: skinned meshes %d -> %d, built in %.1f ms" % [scene_name, before.meshes, after.meshes, cost])

	_check(after.meshes < before.meshes and after.meshes <= MAX_SKINNED,
			"%s draws fewer skinned meshes (%d -> %d)" % [scene_name, before.meshes, after.meshes])
	_check(_same(before.vertices, after.vertices), "%s keeps every vertex with its normal, uv and weights" % scene_name)
	_check(_same(before.triangles, after.triangles), "%s keeps every triangle" % scene_name)
	_check(after.eyes == before.eyes, "%s keeps its eyes apart" % scene_name)
	_check(character.find_children("*", "Node", true, false).size() == nodes_before,
			"%s keeps every node" % scene_name)

	_check(_levels(character, sources) > 0, "%s keeps levels of detail" % scene_name)

	var second := packed.instantiate()
	Merger.merge_under(second)
	_check(_meshes_of(second) == _meshes_of(character), "%s builds its meshes once" % scene_name)
	character.free()
	second.free()


func _test_live_enemy() -> void:
	var enemy: Node = (load("res://entities/enemy/grunt.tscn") as PackedScene).instantiate()
	add_child(enemy)
	await get_tree().process_frame
	var drawn := _drawn(enemy)
	_check(drawn.meshes <= 2, "a spawned grunt draws its joined meshes (%d)" % drawn.meshes)
	enemy.queue_free()


func _skinned_parts(character: Node) -> Array:
	return character.find_children("*", "MeshInstance3D", true, false).filter(
			func(part: MeshInstance3D) -> bool: return part.skin != null and part.mesh != null and part.visible)


## Levels of detail on the biggest mesh the join made (one not among the sources).
func _levels(character: Node, sources: Array) -> int:
	var most := 0
	var levels := 0
	for mesh: Mesh in _meshes_of(character):
		var size: int = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
		if size > most and not sources.has(mesh):
			most = size
			levels = RenderingServer.mesh_get_surface(mesh.get_rid(), 0).get("lods", []).size()
	return levels


func _meshes_of(character: Node) -> Array:
	return _skinned_parts(character).map(func(part: MeshInstance3D) -> Mesh: return part.mesh)


## What the skinned parts put on screen: the mesh count, each vertex and each triangle corner as the
## data the shader reads for it, and the eye triangles. Position, uv, bones and weights make the key;
## normals are kept beside it, as packing them again moves them by a hair.
func _drawn(character: Node) -> Dictionary:
	var corners := {}
	var vertices := {}
	var eyes := 0
	var parts := _skinned_parts(character)
	for part: MeshInstance3D in parts:
		var arrays := part.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per_vertex := bones.size() / points.size()
		var keys := PackedStringArray()
		for i in points.size():
			keys.append(var_to_str([points[i], uvs[i], bones.slice(i * per_vertex, (i + 1) * per_vertex),
					weights.slice(i * per_vertex, (i + 1) * per_vertex)]))
			vertices.get_or_add(keys[i], []).append(normals[i])
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in indices:
			corners.get_or_add(keys[i], []).append(normals[i])
		if String(part.name).ends_with("Eyes"):
			eyes += indices.size() / 3
	return {"meshes": parts.size(), "vertices": vertices, "triangles": corners, "eyes": eyes}


## Both hold the same keys, each with the same normals in any order.
func _same(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for key: String in a:
		if not b.has(key) or (a[key] as Array).size() != (b[key] as Array).size():
			return false
		var left: Array = (b[key] as Array).duplicate()
		for normal: Vector3 in a[key]:
			var found := left.find_custom(func(other: Vector3) -> bool: return normal.distance_to(other) < 0.01)
			if found < 0:
				return false
			left.remove_at(found)
	return true


func _check(condition: bool, test_name: String) -> void:
	if condition:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)
