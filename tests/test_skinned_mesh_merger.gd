extends Node3D
## SkinnedMeshMerger on the enemy units: the skinned parts and the hoods, helmets and capes in
## bone slots (and the weapon in the hand slot) become one mesh with every triangle kept and every
## bone index inside the merged skin; a bomb that code finds by name stays apart; units of a type share the merged mesh; the Assassin and the bosses
## keep their parts; a model script that collects its meshes (the Knight's glow) still works.
## Headless: checks and quits.

const UNITS := ["grunt", "archer", "brute", "captain", "knight", "rider", "sniper", "suicide_squad", "undead"]

var _pass := 0
var _fail := 0


func _ready() -> void:
	for unit in UNITS:
		await _check_unit(unit)
	await _check_shared()
	await _check_kept_apart()
	await _check_knight_glow()
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _check_unit(unit: String) -> void:
	var plain := _spawn(unit, false)
	var merged := _spawn(unit, true)
	var plain_meshes := plain.find_children("*", "MeshInstance3D", true, false)
	var merged_meshes := merged.find_children("*", "MeshInstance3D", true, false)
	_check("%s: fewer meshes (%d -> %d)" % [unit, plain_meshes.size(), merged_meshes.size()],
			merged_meshes.size() < plain_meshes.size())
	_check("%s: same triangles" % unit, _triangles(plain_meshes) == _triangles(merged_meshes))
	var joined := merged.find_children(String(SkinnedMeshMerger.MERGED_NAME) + "*", "MeshInstance3D", true, false)
	var bones_ok := not joined.is_empty()
	for node in joined:
		var mi := node as MeshInstance3D
		bones_ok = bones_ok and mi.skin != null and mi.get_node_or_null(mi.skeleton) is Skeleton3D
		for s in mi.mesh.get_surface_count():
			for index in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_BONES]:
				bones_ok = bones_ok and int(index) < mi.skin.get_bind_count()
	_check("%s: the merged mesh is skinned to its skeleton with valid bone indices" % unit, bones_ok)
	var bombs_kept := true
	for name in SkinnedMeshMerger.KEEP_APART:
		var bomb := plain.find_child(String(name), true, false)
		if bomb != null:
			var kept := merged.find_child(String(name), true, false)
			bombs_kept = bombs_kept and kept != null and kept.find_children("*", "MeshInstance3D", true, false).size() \
					== bomb.find_children("*", "MeshInstance3D", true, false).size()
	_check("%s: props code finds by name keep their meshes" % unit, bombs_kept)
	plain.queue_free()
	merged.queue_free()
	await get_tree().process_frame


func _check_shared() -> void:
	var a := _spawn("grunt", true)
	var b := _spawn("grunt", true)
	var ma := a.find_child(String(SkinnedMeshMerger.MERGED_NAME), true, false) as MeshInstance3D
	var mb := b.find_child(String(SkinnedMeshMerger.MERGED_NAME), true, false) as MeshInstance3D
	_check("two grunts share one merged mesh and skin", ma != null and mb != null and ma.mesh == mb.mesh and ma.skin == mb.skin)
	a.queue_free()
	b.queue_free()
	await get_tree().process_frame


func _check_kept_apart() -> void:
	var assassin := (load("res://entities/enemy/assassin.tscn") as PackedScene).instantiate() as Node3D
	add_child(assassin)
	assassin.process_mode = Node.PROCESS_MODE_DISABLED
	_check("the Assassin keeps its parts (its eyes take their own material)",
			assassin.find_child(String(SkinnedMeshMerger.MERGED_NAME), true, false) == null)
	var boss := (load("res://entities/enemy/bulwark.tscn") as PackedScene).instantiate() as Node3D
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(boss)
	_check("a boss does not merge", boss.find_child(String(SkinnedMeshMerger.MERGED_NAME), true, false) == null)
	boss.queue_free()
	assassin.queue_free()
	await get_tree().process_frame


func _check_knight_glow() -> void:
	var knight := _spawn("knight", true)
	await get_tree().process_frame
	var model := knight.find_child("KnightModel", true, false)
	var glowing := false
	if model != null and model.has_method(&"set_invulnerable"):
		model.set_invulnerable(true)
		var joined := knight.find_child(String(SkinnedMeshMerger.MERGED_NAME), true, false) as MeshInstance3D
		glowing = joined != null and joined.material_overlay != null
		model.set_invulnerable(false)
	_check("the Knight's glow reaches the merged mesh", glowing)
	knight.queue_free()
	await get_tree().process_frame


func _spawn(unit: String, merge: bool) -> Node3D:
	var node := (load("res://entities/enemy/%s.tscn" % unit) as PackedScene).instantiate() as Node3D
	node.merge_model_meshes = merge
	node.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(node)
	return node


func _triangles(meshes: Array) -> int:
	var total := 0
	for node in meshes:
		var mesh := (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var indices = arrays[Mesh.ARRAY_INDEX]
			total += (indices.size() if indices != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return total


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("[PASS] ", label)
	else:
		_fail += 1
		print("[FAIL] ", label)
