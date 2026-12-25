extends Node
## The pool of a demon's blow, when the script of the pool loads before the demons do: the two know each other, and the
## pool lost its script that way. It names no class of theirs, or they would load with this file.

const FOLDER := "res://entities/enemy/demon/"

var passes := 0
var fails := 0


func _ready() -> void:
	load(FOLDER + "demon_pool.gd")
	for id: String in ["corpse_pile", "living_furnace", "boss/black_dragon/black_dragon"]:
		var unit: Node = (load(FOLDER + id + ".tscn") as PackedScene).instantiate()
		assert_true(unit.get_script() != null, "%s has its script" % id.get_file())
		unit.free()
	var pool: Node = load(FOLDER + "demon_pool.gd").create()
	assert_true(pool != null and pool.has_method(&"lay"), "a pool has its script")
	if pool != null:
		pool.free()
	for file: String in ["demon_enemy.gd", "boss/demon_boss.gd"]:
		var held: Dictionary = (load(FOLDER + file) as Script).get_script_constant_map()
		var bare: Array[String] = []
		for key: StringName in held:
			if held[key] is PackedScene and _lost_its_script(held[key]):
				bare.append(String(key))
		assert_true(bare.is_empty(), "%s: every scene it holds has its script %s" % [file.get_file(), bare])
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


## True when the file of a scene names a script for its root that the loaded scene lacks.
func _lost_its_script(scene: PackedScene) -> bool:
	if not FileAccess.get_file_as_string(scene.resource_path).contains("\nscript = "):
		return false
	var root := scene.instantiate()
	var lost := root.get_script() == null
	root.free()
	return lost


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
		return
	fails += 1
	printerr("[FAIL] %s" % label)
