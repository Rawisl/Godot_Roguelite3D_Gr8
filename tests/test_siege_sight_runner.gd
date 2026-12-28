extends Node
## Runner for the first-person aim of the inferno's stone throwers (levels/inferno/sight/), in the real
## inferno run with a stand-in for what is aimed at: the flight of a stone, taking the seat and giving
## everything back, the winch, a hit and a miss, and every way off the arm. The dragon's side of it is
## in test_inferno_dragon_runner.
## Runs on physics ticks; add --fixed-fps 60 to run it faster than real time.

const MemorySave := preload("res://tests/memory_save.gd")
const RUN := preload("res://levels/inferno/inferno_run.tscn")
const Catapult := preload("res://levels/inferno/siege_catapult.gd")
const Ballistics := preload("res://levels/inferno/sight/siege_ballistics.gd")
const Sight := preload("res://levels/inferno/sight/siege_sight.gd")
const Bolt := preload("res://levels/inferno/sight/siege_bolt.gd")


## Something in the sky: one ball, wherever it is put.
class Mark extends Node3D:
	var up := true
	var taken := 0

	func _ready() -> void:
		add_to_group(Sight.TARGET_GROUP)

	func is_sight_target() -> bool:
		return up

	func hit_spheres() -> Array[Dictionary]:
		return [{"at": global_position, "radius": 1.0, "head": false}]

	func take_stone(_engine: Node3D, _head: bool) -> void:
		taken += 1


var passes := 0
var fails := 0
var run: Node
var hero: Node3D
var input: CommanderInput
var rig: CameraRig
var engine: Catapult
var mark: Mark


func _ready() -> void:
	MemorySave.use()
	test_flight()
	run = RUN.instantiate()
	add_child(run)
	await _frames(20)
	hero = get_tree().get_first_node_in_group(&"commander")
	input = hero.find_children("*", "CommanderInput", false, false)[0]
	rig = get_tree().get_first_node_in_group(&"camera_rig")
	rig.reduced_motion = true
	engine = get_tree().get_first_node_in_group(&"siege_catapult")
	ScreenManager.close_all_dialogs()
	mark = Mark.new()
	mark.up = false
	add_child(mark)
	mark.global_position = engine.global_position + Vector3(10.0, 9.0, 0.0)
	await test_seat()
	await test_winch()
	await test_ways_off()
	await test_last_stone()
	await test_phone()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % what)
	else:
		fails += 1
		print("  [FAIL] %s" % what)


func _frames(count: int) -> void:
	for i in count:
		get_tree().paused = false
		await get_tree().physics_frame


func _until(done: Callable, seconds: float) -> bool:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		if done.call():
			return true
		await _frames(1)
	return done.call()


func _press(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _tap(action: StringName) -> void:
	_press(action, true)
	await _frames(2)
	_press(action, false)
	await _frames(2)


## The sight on the thrower, null when there is none.
func _sight() -> Sight:
	return get_tree().get_first_node_in_group(Sight.GROUP) as Sight


## The commander beside a whole thrower with all its stones, with the arm taken.
func _man() -> void:
	if engine.manned:
		engine._let_go()
	engine._mend()
	engine._reload = 0.0
	hero.global_position = engine.global_position + Vector3(0.0, 0.1, 3.0)
	await _frames(3)
	await _tap(&"interact")


func test_flight() -> void:
	check(Ballistics.speed(0.0, 14.0, 34.0) == 14.0 and Ballistics.speed(2.0, 14.0, 34.0) == 34.0,
			"A draw sets the speed, within its ends")
	var at := Ballistics.point(Vector3.ZERO, Vector3(10.0, 10.0, 0.0), 10.0, 1.0)
	check(at.is_equal_approx(Vector3(10.0, 5.0, 0.0)), "A stone drops as it flies")
	check(Ballistics.meets(Vector3.ZERO, Vector3(10, 0, 0), Vector3(5, 0.9, 0), 1.0), "A step that passes close meets it")
	check(not Ballistics.meets(Vector3.ZERO, Vector3(10, 0, 0), Vector3(5, 1.1, 0), 1.0), "One that passes wide does not")


func test_seat() -> void:
	await _man()
	check(engine.manned and not engine.sighted(), "With nothing in the sky the aim is laid from above")
	mark.up = true
	await _frames(3)
	var sight := _sight()
	check(engine.sighted() and sight != null, "With something up there the arm takes a sight")
	check(rig.is_third_person() and rig.get_view() == CameraRig.VIEW_THIRD_PERSON
			and get_viewport().get_camera_3d().name == &"SeatCamera", "The view is the seat's own")
	check(not (hero.get_node(^"AimPivot/Model") as Node3D).visible, "The commander is not in the way")
	Input.action_press(&"move_up")
	check(input.pinned and input.get_move_vector() == Vector2.ZERO, "And stays in the seat")
	Input.action_release(&"move_up")
	check(not engine._dots.visible and not engine._label.visible, "Nothing of the view from above is left")


func test_winch() -> void:
	var sight := _sight()
	check(sight._hud.says() == &"inferno.sight.hold" and not sight._arc.visible,
			"The sight first says to hold the button")
	await _tap(&"attack")
	check(engine.stones == Catapult.OUR_STONES, "A click too short spends no stone")
	_press(&"attack", true)
	await _frames(int(sight.settings.draw_seconds * 60.0) + 10)
	check(is_equal_approx(sight.drawn, 1.0), "Held, the winch draws full")
	check(sight._arc.visible and sight._hud.says() == &"inferno.sight.release",
			"The way it would go is drawn, and the sight says to let go")
	# Put the mark in the stone's way.
	mark.global_position = Ballistics.point(sight.muzzle(), sight.velocity(1.0), sight.settings.gravity, 0.4)
	_press(&"attack", false)
	await _frames(2)
	check(engine.stones == Catapult.OUR_STONES - 1 and get_tree().get_nodes_in_group(Bolt.GROUP).size() == 1,
			"Let go, a stone leaves")
	await _until(func() -> bool: return get_tree().get_nodes_in_group(Bolt.GROUP).is_empty(), 4.0)
	check(mark.taken == 1, "It meets what is in its way, once")
	mark.global_position = engine.global_position + Vector3(10.0, 9.0, 0.0)
	_press(&"attack", true)
	await _frames(150)
	sight.turn(Vector2(90.0, 0.0))
	_press(&"attack", false)
	await _frames(2)
	await _until(func() -> bool: return get_tree().get_nodes_in_group(Bolt.GROUP).is_empty(), 5.0)
	check(mark.taken == 1 and engine.stones == Catapult.OUR_STONES - 2, "Loosed wide, it comes down on the ground")


func _check_given_back(what: String) -> void:
	check(not engine.manned and not engine.sighted() and _sight() == null and not input.pinned
			and not input.attack_override.is_valid() and not input.attack_release.is_valid()
			and (hero.get_node(^"AimPivot/Model") as Node3D).visible and not rig.is_third_person()
			and get_viewport().get_camera_3d().name != &"SeatCamera", what)


func test_ways_off() -> void:
	await _man()
	await _tap(&"interact")
	_check_given_back("The interact key gives everything back")
	await _man()
	await _tap(&"dodge")
	await _frames(30)
	_check_given_back("So does a dodge")
	await _man()
	engine.work(0.1, 1)
	await _frames(3)
	_check_given_back("So do demons at the arm")
	engine.progress = 0.0
	engine._contested = 0.0
	await _man()
	get_tree().call_group(Sight.GROUP, &"eject")
	await _frames(3)
	_check_given_back("So does being put off it")
	await _man()
	mark.up = false
	await _frames(30)
	check(engine.sighted(), "A target gone, the view stays on a moment")
	await _until(func() -> bool: return not engine.manned, 4.0)
	_check_given_back("Then lets go")
	mark.up = true


func test_last_stone() -> void:
	await _man()
	var sight := _sight()
	engine.stones = 2
	# Both lobbed high and wide, so the first is still up when the last one leaves.
	sight.turn(Vector2(90.0, -60.0))
	var drawing := int(sight.settings.draw_seconds * 60.0) + 10
	for i in 2:
		_press(&"attack", true)
		# The second waits out the reload as well as the draw.
		await _frames(drawing + 100)
		_press(&"attack", false)
		await _frames(2)
	check(engine.sighted() and engine.stage == Catapult.Stage.OURS and engine.stones == 0,
			"The sight watches the last stone go")
	await _until(func() -> bool: return get_tree().get_nodes_in_group(Bolt.GROUP).size() == 1, 6.0)
	await _frames(75)
	check(engine.sighted() and get_tree().get_nodes_in_group(Bolt.GROUP).size() == 1,
			"The stone before it coming down does not break the thrower under the last")
	await _until(func() -> bool: return get_tree().get_nodes_in_group(Bolt.GROUP).is_empty(), 4.0)
	await _frames(10)
	check(engine.sighted(), "And stays to see it come down")
	check(await _until(func() -> bool: return engine.stage == Catapult.Stage.BROKEN, 8.0), "Then the thrower breaks")
	await _frames(3)
	_check_given_back("And gives everything back")


func test_phone() -> void:
	PhoneInput.enabled = true
	await _man()
	check(engine.manned and not engine.sighted(), "A phone keeps the laid aim")
	engine._let_go()
	PhoneInput.enabled = false
