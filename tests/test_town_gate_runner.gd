extends Node
## The open gateway on the real arena: the commander walks in and out on its own feet, the barrier
## shuts it out while the gate is closed and the timber doors swing with it, the walls and the Fortress still stand, and the camera
## keeps its angle and size through the gate.

const PREP := &"PREP"
const COMBAT := &"COMBAT"
const OUTSIDE := Vector3(-14, 0.1, 0)
const INSIDE := Vector3(-24, 0.1, 0)

var passes := 0
var fails := 0
var _level: Node
var _commander: CharacterBody3D
var _gate: TownGate
var _area: TownArea
var _biggest_step := 0.0


func _ready() -> void:
	_level = (load("res://levels/arena/arena_level.tscn") as PackedScene).instantiate()
	add_child(_level)
	_commander = preload("res://entities/commander/commander.tscn").instantiate()
	_commander.position = OUTSIDE
	add_child(_commander)
	_area = TownArea.find(get_tree())
	_gate = _area.gate
	await _frames(5)
	await test_walk_in_and_out()
	await test_held_keys()
	await test_closed_gate()
	await test_doors()
	await test_walls()
	await test_approaches()
	await test_held_gate()
	test_enemies()
	await test_closing_on_commander()
	await test_held_gate_inside()
	await test_crowded_exit()
	await test_guide()
	await test_camera()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _state(state: StringName) -> void:
	EventBus.state_changed.emit(state, GameState.wave_state)


func _set_down(at: Vector3) -> void:
	_commander.global_position = at
	_commander.velocity = Vector3.ZERO
	await _frames(3)


## Holds the movement keys toward a point of the ground until it is reached or the time is up.
func _walk_to(target: Vector3, frames: int = 240) -> void:
	var input: CommanderInput = _commander.get(&"_cmd_input")
	_biggest_step = 0.0
	var last := _commander.global_position
	for i in frames:
		var camera := get_viewport().get_camera_3d()
		var way := target - _commander.global_position
		way.y = 0.0
		if way.length() < 0.3:
			break
		way = way.normalized()
		var right := camera.global_basis.x.slide(Vector3.UP).normalized()
		var forward := (-camera.global_basis.z).slide(Vector3.UP).normalized()
		input.guided_move = Vector2(way.dot(right), -way.dot(forward))
		await get_tree().physics_frame
		_biggest_step = maxf(_biggest_step, _commander.global_position.distance_to(last))
		last = _commander.global_position
	input.guided_move = Vector2.ZERO
	await _frames(5)


func test_walk_in_and_out() -> void:
	print("[CASE] walk in and out")
	_state(PREP)
	await _set_down(OUTSIDE)
	assert_true(not _gate.is_barred(), "no barrier in PREP")
	await _walk_to(INSIDE)
	assert_true(_commander.is_in_town() and _commander.global_position.x < -23.0, "walks into the quarter in PREP (%s)" % _commander.global_position)
	assert_true(_biggest_step < 0.5, "without being moved (%.2f m in a tick)" % _biggest_step)
	_state(COMBAT)
	await _frames(3)
	assert_true(not _gate.is_barred(), "no barrier for a commander inside, wave or not")
	await _walk_to(OUTSIDE)
	assert_true(not _commander.is_in_town() and _commander.global_position.x > -15.0, "walks out during a wave (%s)" % _commander.global_position)
	assert_true(_biggest_step < 0.5, "without being moved (%.2f m in a tick)" % _biggest_step)


## The movement keys pressed once and never let go, as a player holding W through the gate.
func test_held_keys() -> void:
	print("[CASE] held keys")
	_state(PREP)
	await _set_down(OUTSIDE)
	await _hold_keys(Vector3.LEFT, 150)
	assert_true(_commander.is_in_town() and _commander.global_position.x < -23.0, "a held key carries on into the quarter (%s)" % _commander.global_position)
	await _set_down(INSIDE)
	await _hold_keys(Vector3.RIGHT, 150)
	assert_true(not _commander.is_in_town() and _commander.global_position.x > -17.0, "and out of it (%s)" % _commander.global_position)


func _hold_keys(way: Vector3, frames: int) -> void:
	var camera := get_viewport().get_camera_3d()
	var right := camera.global_basis.x.slide(Vector3.UP).normalized()
	var forward := (-camera.global_basis.z).slide(Vector3.UP).normalized()
	var keys := Vector2(way.dot(right), -way.dot(forward))
	var held: Array[StringName] = [&"move_right" if keys.x > 0.0 else &"move_left", &"move_down" if keys.y > 0.0 else &"move_up"]
	Input.action_press(held[0], absf(keys.x))
	Input.action_press(held[1], absf(keys.y))
	await _frames(frames)
	for action in held:
		Input.action_release(action)
	await _frames(5)


func test_closed_gate() -> void:
	print("[CASE] closed gate")
	_state(COMBAT)
	await _set_down(OUTSIDE)
	assert_true(_gate.is_barred(), "the barrier is up during a wave")
	await _walk_to(INSIDE, 120)
	assert_true(not _commander.is_in_town() and _commander.global_position.x > -20.0, "and stops the commander (%s)" % _commander.global_position)


## The doors are what shows the gate: open between waves, shut in one, opened from inside on the way out.
func test_doors() -> void:
	print("[CASE] doors")
	var town: TownState = _commander.town_state
	_state(PREP)
	await _set_down(OUTSIDE)
	await _frames(40)
	var damage := get_tree().get_first_node_in_group(&"fortress_damage_fx") as FortressDamageFx
	assert_true(_gate.opening() == 1.0 and damage.gate.open == 1.0, "the doors stand open in PREP")
	_state(COMBAT)
	await _frames(40)
	assert_true(_gate.opening() == 0.0 and damage.gate.open == 0.0, "and shut when a wave starts")
	_state(PREP)
	await _walk_to(Vector3(-32, 0.1, 0), 360)
	assert_true(town.in_town, "inside the quarter")
	_state(COMBAT)
	await _frames(40)
	assert_true(_gate.opening() == 0.0, "shut behind a commander deep inside during a wave")
	await _set_down(INSIDE)
	await _frames(40)
	assert_true(_gate.opening() == 1.0, "and open as it walks up to them")
	await _walk_to(OUTSIDE)
	await _frames(40)
	assert_true(not town.in_town and _gate.opening() == 0.0, "shut again once it is out")


func test_walls() -> void:
	print("[CASE] walls")
	_state(PREP)
	await _set_down(Vector3(-14, 0.1, 5))
	await _walk_to(Vector3(-24, 0.1, 5), 180)
	var at := _commander.global_position
	assert_true(not _commander.is_in_town() and at.x > -19.6 and at.x < -18.8, "the commander walks right up to the wall that is seen, and stops there (%s)" % at)


## Walking, never dodging, from anywhere in front of the gate.
func test_approaches() -> void:
	print("[CASE] approaches")
	_state(PREP)
	for from: Vector3 in [Vector3(-16, 0.1, -3), Vector3(-16, 0.1, 3), Vector3(-18.5, 0.1, -3),
			Vector3(-18.5, 0.1, 3), Vector3(-14, 0.1, -6), Vector3(-14, 0.1, 6), Vector3(-19, 0.1, 1.7)]:
		await _set_down(INSIDE)
		_commander.town_state.reset()
		await _set_down(from)
		await _walk_to(Vector3(-20.5, 0.1, clampf(from.z, -0.9, 0.9)), 240)
		await _walk_to(INSIDE, 240)
		assert_true(_commander.is_in_town() and _commander.global_position.x < -23.0, "walks in from %s (%s)" % [from, _commander.global_position])


func test_held_gate() -> void:
	print("[CASE] held gate")
	var town: TownState = _commander.town_state
	_state(PREP)
	await _set_down(OUTSIDE)
	town.gate_held = true
	await _frames(3)
	assert_true(_gate.is_barred(), "a held gate is barred even in PREP")
	town.gate_held = false


func test_enemies() -> void:
	print("[CASE] enemies")
	var fortress := get_tree().get_first_node_in_group(&"fortress") as CollisionObject3D
	var enemy: CharacterBody3D = preload("res://entities/enemy/enemy.tscn").instantiate()
	assert_true(enemy.collision_mask & fortress.collision_layer != 0 and enemy.collision_mask & TownGate.LAYER == 0, "enemies still meet the whole Fortress")
	enemy.free()


## PREP ends while the commander is in the gateway, past where the barrier stops it.
func test_closing_on_commander() -> void:
	print("[CASE] closing on the commander")
	for x: float in [-19.8, -20.02, -20.29]:
		_state(PREP)
		await _set_down(OUTSIDE)
		_commander.global_position = Vector3(x, 0.1, 0)
		_state(COMBAT)
		await _frames(5)
		assert_true(not _commander.is_in_town() and _commander.global_position.x > -19.7, "caught at %.2f, it stays on the arena side (%s)" % [x, _commander.global_position])
		await _hold_keys(Vector3.RIGHT, 90)
		assert_true(_commander.global_position.x > -17.0, "and walks away (%s)" % _commander.global_position)


func test_held_gate_inside() -> void:
	print("[CASE] held gate from inside")
	var town: TownState = _commander.town_state
	_state(PREP)
	await _set_down(OUTSIDE)
	await _walk_to(INSIDE)
	_state(COMBAT)
	town.gate_held = true
	await _walk_to(OUTSIDE, 150)
	assert_true(_gate.is_barred() and _commander.is_in_town() and _commander.global_position.x < -20.3, "a held gate keeps the commander in (%s)" % _commander.global_position)
	town.gate_held = false
	await _frames(10)
	assert_true(_commander.is_in_town(), "unlocking does not move a standing commander out")
	await _walk_to(OUTSIDE)
	assert_true(not _commander.is_in_town(), "normal exit is open during a wave")


## Enemies stand on the Fortress's melee line, right in front of the gate.
func test_crowded_exit() -> void:
	print("[CASE] crowded exit")
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Fortress
	var line := fortress.get_melee_slot_position(_gate)
	_state(PREP)
	await _set_down(OUTSIDE)
	await _walk_to(INSIDE)
	_state(COMBAT)
	var crowd: Array[Node3D] = []
	for i in 12:
		var enemy: CharacterBody3D = preload("res://entities/enemy/enemy.tscn").instantiate()
		add_child(enemy)
		enemy.set_physics_process(false)
		enemy.global_position = Vector3(line.x, 0.1, lerpf(-2.0, 2.0, i / 11.0))
		crowd.append(enemy)
	await _frames(3)
	await _hold_keys(Vector3.RIGHT, 180)
	assert_true(_commander.global_position.x > -15.0, "walks out through the crowd (%s)" % _commander.global_position)
	assert_true(_commander.collision_mask & TownGate.ENEMY_LAYER != 0, "and meets enemies again")
	for enemy in crowd:
		enemy.queue_free()
	await _frames(3)


func test_guide() -> void:
	print("[CASE] guide")
	var prompt: TownGatePrompt = preload("res://ui/hud/parts/town_gate_prompt.tscn").instantiate()
	add_child(prompt)
	_state(PREP)
	await _set_down(Vector3(-19, 0.1, 0))
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(not prompt._beacon.visible, "no pointer a step from the gate")
	await _set_down(OUTSIDE)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(prompt._beacon.visible and absf(prompt._beacon.global_position.x - _gate.global_position.x) < 0.1, "farther off, the beacon stands over the gate")
	prompt.queue_free()


func test_camera() -> void:
	print("[CASE] camera")
	var rig := _level.get_node(^"CameraRig") as CameraRig
	var camera := rig.find_child("*", true, false) as Camera3D
	_state(PREP)
	await _set_down(OUTSIDE)
	await _frames(60)
	var angle := camera.global_basis
	var size := camera.size
	await _walk_to(Vector3(-30, 0.1, 0), 360)
	await _frames(60)
	assert_true(_commander.is_in_town(), "walked in under the game camera")
	assert_true(camera.global_basis.is_equal_approx(angle) and is_equal_approx(camera.size, size), "same angle and size inside")
	assert_true(absf(rig.position.x - _commander.global_position.x) < 0.5, "the focus follows into the quarter (%.1f / %.1f)" % [rig.position.x, _commander.global_position.x])
	rig.toggle_view()
	assert_true(rig.is_third_person(), "the chase view can be turned on inside")
	await _walk_to(OUTSIDE, 360)
	assert_true(rig.is_third_person() and not _commander.is_in_town(), "and stays on through the gate")
