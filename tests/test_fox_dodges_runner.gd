extends Node
## Run headless: godot --headless res://tests/test_fox_dodges_runner.tscn
## The fox dodges its own way to each side of where it looks: ahead it rolls, behind it goes over its hands, to a side
## it leaps with its shoulder to the way and lands facing it, then turns back to the front slowly. All of them go as far.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const KEYS: Dictionary[StringName, Vector3] = {
	&"move_up": Vector3.FORWARD, &"move_down": Vector3.BACK, &"move_left": Vector3.LEFT, &"move_right": Vector3.RIGHT}
const CLIPS: Dictionary[StringName, StringName] = {
	&"move_up": &"advance/Dodge_Roll", &"move_down": &"advance/Dodge_Flip",
	&"move_left": &"advance/Dodge_Left", &"move_right": &"advance/Dodge_Right"}
const LONGEST_DODGE := 2000

var _passed := 0
var _failed := 0
var _camera: Camera3D


func _ready() -> void:
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.look_at_from_position(Vector3(0, 12, 10), Vector3.ZERO)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child(ground)
	await test_each_way()
	await test_landing()
	await test_looking_elsewhere()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _commander() -> CharacterBody3D:
	var commander: CharacterBody3D = COMMANDER.instantiate()
	add_child(commander)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return commander


func test_each_way() -> void:
	print("\n[four ways]")
	var far: Array[float] = []
	for key in KEYS:
		var commander := await _commander()
		commander.aim_dir = Vector3.FORWARD
		var from := commander.global_position
		Input.action_press(key)
		commander._start_dodge(_camera)
		Input.action_release(key)
		var player := commander.get("_anim_player") as AnimationPlayer
		assert_true(player.current_animation == CLIPS[key], "%s: %s" % [key, player.current_animation])
		commander._turn_model(0.016, Vector3.ZERO)
		var turned: float = commander._aim_pivot.rotation.y
		var faces := Vector3(sin(turned), 0.0, cos(turned))
		assert_true(faces.distance_to(Vector3.FORWARD) < 0.02, "%s: it keeps looking where it looked" % key)
		var until := Time.get_ticks_msec() + LONGEST_DODGE
		while commander.is_dodging and Time.get_ticks_msec() < until:
			await get_tree().physics_frame
		var went := commander.global_position - from
		went.y = 0.0
		far.append(went.length())
		assert_true(went.normalized().dot(KEYS[key]) > 0.99, "%s: it goes that way" % key)
		commander.free()
	assert_true(far.min() > 2.0 and far.max() - far.min() < 0.15, "All four go as far (%.2f to %.2f m)" % [far.min(), far.max()])


func _degrees_off(commander: CharacterBody3D, way: Vector3) -> float:
	return rad_to_deg(absf(angle_difference(commander._aim_pivot.rotation.y, atan2(way.x, way.z))))


## A leap to a side ends facing the way it went; standing, the fox then comes round to the front without a jump.
func test_landing() -> void:
	print("\n[landing]")
	for key: StringName in [&"move_left", &"move_right"]:
		var commander := await _commander()
		commander.set_physics_process(false)
		commander.aim_dir = Vector3.FORWARD
		Input.action_press(key)
		commander._start_dodge(_camera)
		Input.action_release(key)
		commander._dodge_timer = 0.0
		commander._turn_model(0.016, Vector3.ZERO)
		assert_true(_degrees_off(commander, KEYS[key]) < 1.0, "%s: it lands facing the way it went" % key)
		commander._end_dodge()
		var last: float = commander._aim_pivot.rotation.y
		var fastest := 0.0
		var after_tenth := 0.0
		for tick in 60:
			commander._turn_model(1.0 / 60.0, Vector3.ZERO)
			var now: float = commander._aim_pivot.rotation.y
			fastest = maxf(fastest, rad_to_deg(absf(angle_difference(last, now))))
			last = now
			if tick == 6:
				after_tenth = _degrees_off(commander, KEYS[key])
		assert_true(after_tenth < 20.0 and fastest < 8.0, "%s: it turns slowly (%.0f after a tenth of a second, %.1f a tick at most)" % [key, after_tenth, fastest])
		assert_true(_degrees_off(commander, Vector3.FORWARD) < 2.0, "%s: and comes to look ahead" % key)
		commander._dodge_turn_left = 0.3
		commander._turn_model(0.016, KEYS[key])
		assert_true(commander._dodge_turn_left == 0.0, "%s: running on ends the slow turn" % key)
		commander.free()


## The way is told by where the fox looks, not by the key.
func test_looking_elsewhere() -> void:
	print("\n[looking the other way]")
	var commander := await _commander()
	commander.aim_dir = Vector3.BACK
	Input.action_press(&"move_down")
	commander._start_dodge(_camera)
	Input.action_release(&"move_down")
	assert_true(commander._dodge_clip() == CLIPS[&"move_up"], "Towards what it looks at it rolls, whatever the key")
	commander._end_dodge()
	commander.aim_dir = Vector3.RIGHT
	Input.action_press(&"move_up")
	commander._start_dodge(_camera)
	Input.action_release(&"move_up")
	assert_true(commander._dodge_clip() == CLIPS[&"move_left"], "Up while it looks right is a leap to its left")
	commander._end_dodge()
	commander.free()
