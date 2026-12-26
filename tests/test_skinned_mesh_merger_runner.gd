extends Node

## Automated test runner for entities/enemy/skinned_mesh_merger.gd: joining a character's skinned
## parts must cut the meshes drawn without changing a vertex, a bone weight or a triangle of it, must
## keep every node, and must leave the eyes a mesh of their own. Joining the gear too (join_gear) must leave each piece
## where its bone carries it, and what a script moves alone must stay apart.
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
	await _test_gear()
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


## Meshes a unit of the game may be left drawing with its gear joined.
const MAX_DRAWN := {
	"grunt": 1, "archer": 1, "brute": 1, "assassin": 2, "knight": 3, "sniper": 3, "undead": 3, "captain": 3,
	"suicide_squad": 3, "rider": 5,
}


func _test_gear() -> void:
	for unit: String in MAX_DRAWN:
		var packed := load("res://entities/enemy/%s.tscn" % unit) as PackedScene
		Merger.enabled = false
		var plain := packed.instantiate() as Enemy
		add_child(plain)
		Merger.enabled = true
		var joined := packed.instantiate() as Enemy
		add_child(joined)
		for enemy: Enemy in [plain, joined]:
			enemy.set_physics_process(false)
			enemy.anim_player.pause()
		await get_tree().process_frame
		var drawn := _shown(joined)
		_check(drawn.size() <= MAX_DRAWN[unit], "%s and its gear are drawn in %d (was %d)" % [unit, drawn.size(), _shown(plain).size()])
		# In a pose far from rest, every corner is where it was when each part was drawn alone.
		for enemy: Enemy in [plain, joined]:
			for skeleton: Skeleton3D in enemy.find_children("*", "Skeleton3D", true, false):
				for i in skeleton.get_bone_count():
					skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(Vector3.ONE.normalized(), 0.1 + 0.05 * (i % 5)))
		# What hangs on a bone follows it a frame later.
		for i in 2:
			await get_tree().process_frame
		var before := _corners(plain)
		var after := _corners(joined)
		var strays := _strays(before, after) + _strays(after, before)
		_check(before.size() == after.size() and strays == 0, "%s: every piece stays on its bone (%d corners, %d astray)" % [unit, after.size(), strays])
		plain.free()
		joined.free()
	var undead := (load("res://entities/enemy/undead.tscn") as PackedScene).instantiate()
	add_child(undead)
	var scythe := undead.find_child("Scythe", true, false)
	_check(_shown(scythe).size() == 1, "the scythe the Undead throws stays apart")
	undead.free()
	var grunt := (load("res://entities/enemy/grunt.tscn") as PackedScene).instantiate()
	add_child(grunt)
	var weapon: MeshInstance3D = preload("res://art/vfx/enemy_move_fx.gd").weapon_of(grunt)
	_check(weapon != null and weapon.mesh == null and Merger.mesh_of(weapon) != null, "a joined weapon still says what it looks like")
	grunt.free()


func _shown(root: Node) -> Array:
	return root.find_children("*", "MeshInstance3D", true, false).filter(func(part: MeshInstance3D) -> bool:
		return part.mesh is ArrayMesh and part.is_visible_in_tree())


## Points of one list with no point of the other within a few millimetres; the parts come in another order.
func _strays(points: PackedVector3Array, others: PackedVector3Array) -> int:
	const CELL := 0.005
	var cells := {}
	for at in others:
		cells[Vector3i((at / CELL).round())] = true
	var count := 0
	for at in points:
		var cell := Vector3i((at / CELL).round())
		var found := false
		for i in 27:
			if cells.has(cell + Vector3i(i % 3 - 1, i / 3 % 3 - 1, i / 9 - 1)):
				found = true
				break
		count += int(not found)
	return count


## Where every vertex of a unit stands now.
func _corners(unit: Node) -> PackedVector3Array:
	var corners := []
	for part: MeshInstance3D in _shown(unit):
		var arrays := part.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if part.skin == null:
			corners.append_array(Array(part.global_transform * points))
			continue
		var skeleton := part.get_node(part.skeleton) as Skeleton3D
		var turns: Array[Transform3D] = []
		for i in part.skin.get_bind_count():
			var bone := part.skin.get_bind_bone(i)
			if part.skin.get_bind_name(i) != &"":
				bone = skeleton.find_bone(part.skin.get_bind_name(i))
			turns.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone) * part.skin.get_bind_pose(i))
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var each := bones.size() / points.size()
		for i in points.size():
			var at := Vector3.ZERO
			for k in each:
				if weights[i * each + k] > 0.0:
					at += (turns[bones[i * each + k]] * points[i]) * weights[i * each + k]
			corners.append(at)
	return PackedVector3Array(corners)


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
