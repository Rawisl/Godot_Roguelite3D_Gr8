extends Node3D
## The sounds of the common enemies' attacks: a swing at the hero, a thud on a building, a bow.
## Run: Godot --headless --path . res://tests/test_enemy_sfx.tscn

const GRUNT: PackedScene = preload("res://entities/enemy/grunt.tscn")
const SNIPER: PackedScene = preload("res://entities/enemy/sniper.tscn")
const BULWARK: PackedScene = preload("res://entities/enemy/bulwark.tscn")

var _sounds: Array[StringName] = []
var _passes := 0
var _fails := 0


func _ready() -> void:
	EventBus.sfx_requested.connect(func(id: StringName, _p: Vector3, _pr: int) -> void: _sounds.append(id))
	await get_tree().physics_frame
	var hero := _target(&"commander")
	var tower := _target(&"tower")

	var grunt := _enemy(GRUNT)
	_sounds.clear()
	grunt.current_target = hero
	grunt._execute_melee_strike()
	_check("a swing at the hero sounds once", _sounds == [&"enemy_swing"])
	_sounds.clear()
	grunt.current_target = tower
	grunt._execute_melee_strike()
	_check("a blow on a tower sounds as a thud", _sounds == [&"enemy_siege"])
	grunt.free()

	var sniper := _enemy(SNIPER)
	_sounds.clear()
	sniper.current_target = hero
	sniper._execute_attack_action()
	_check("a shot sounds as a bow", _sounds == [&"enemy_bow"])
	sniper.free()

	var boss := _enemy(BULWARK)
	_sounds.clear()
	boss.current_target = tower
	boss._execute_melee_strike()
	_check("a boss leaves its attacks to its own sounds", _sounds.is_empty())
	boss.free()

	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passes, _fails])
	get_tree().quit(0 if _fails == 0 else 1)


func _enemy(scene: PackedScene) -> Enemy:
	var enemy := scene.instantiate() as Enemy
	add_child(enemy)
	enemy.set_physics_process(false)
	return enemy


## Something to hit, right in front of a unit at the origin.
func _target(group: StringName) -> Node3D:
	var script := GDScript.new()
	script.source_code = "extends Node3D\nfunc take_damage(_info) -> void:\n\tpass\n"
	script.reload()
	var target := Node3D.new()
	target.set_script(script)
	target.add_to_group(group)
	add_child(target)
	target.position = Vector3(0.0, 0.0, 0.6)
	return target


func _check(label: String, ok: bool) -> void:
	if ok:
		_passes += 1
	else:
		_fails += 1
	print("  [%s] %s %s" % ["PASS" if ok else "FAIL", label, "" if ok else str(_sounds)])
