extends Node
## Run headless: godot --headless res://tests/test_phone_walk_runner.tscn
## The walking stick of the phone controls: a finger that stays on it keeps the commander walking through a wave
## change and the reward drawer, walks on by itself after a pause, a dialog or a hidden HUD, and never walks once lifted.
## The whole bottom left corner takes the finger and sets the stick under it; the field there hears nothing.

const HUD := preload("res://ui/hud/hud.tscn")
const COMMANDER := preload("res://entities/commander/commander.tscn")
const PAUSE := TimeManager.REASON_BOSS_WHEEL

var _passed := 0
var _failed := 0
var _commander: Node3D
var _controls: Control
var _root: Control


func _ready() -> void:
	# The tree is paused in some cases; the runner goes on.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var was := PhoneInput.enabled
	PhoneInput.enabled = true
	_commander = COMMANDER.instantiate()
	_commander.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_commander)
	var hud := HUD.instantiate()
	add_child(hud)
	_controls = hud.find_child("PhoneControls", true, false)
	_root = _controls.get_parent()
	await _frames()
	await test_wave_change()
	await test_drawer()
	await test_pause()
	await test_dialog()
	await test_hidden()
	await test_lost_finger()
	await test_corner()
	await test_corner_tap()
	await test_potion()
	await test_speed()
	PhoneInput.enabled = was
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## The potion stands by the sword swap, clear of every button, and a second finger presses it while the first walks.
func test_potion() -> void:
	var slot: SupplySlot = _root.get_node("SuppliesBar").get_slot(TownSupplies.POTION)
	var drunk: Array[bool] = []
	slot.pressed.connect(drunk.append.bind(true))
	EventBus.supplies_changed.emit(2, 0)
	await _frames()
	var place := slot.get_global_rect()
	var swap := (_root.get_node("WeaponSwapCell") as Control).get_global_rect()
	assert_true(place.get_center().distance_to(swap.get_center()) < swap.size.x * 1.5, "the potion is next to the sword swap")
	var cells: Array[Node] = [_root.get_node("WeaponSwapCell"), _root.get_node("BattleCryCell"), _root.get_node("SkillBar/PassiveRow")]
	cells.append_array(_root.get_node("SkillBar/ActiveRow").get_children())
	assert_true(cells.all(func(cell: Control) -> bool:
		var other := cell.get_global_rect()
		return place.get_center().distance_to(other.get_center()) > (place.size.x + other.size.x) * 0.5), "and covers no other button")
	_touch(true)
	await _frames()
	for down: bool in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.index = 1
		tap.position = slot.get_global_transform_with_canvas() * (slot.size * 0.5)
		tap.pressed = down
		get_viewport().push_input(tap, true)
		await _frames()
	assert_true(drunk.size() == 1 and _goes(Vector2.RIGHT), "a second finger drinks once while the first walks on")
	_touch(false)
	await _frames()


## The speed button takes a second finger too, also one that slips on it, but not one that leaves it.
func test_speed() -> void:
	print("\n[speed]")
	var button := _root.get_node("SpeedButtons/Cycle") as Button
	var middle := button.get_global_transform_with_canvas() * (button.size * 0.5)
	var reach := button.get_global_transform_with_canvas().get_scale().x * button.size.x * 0.5
	var was := TimeManager.get_time_scale()
	_touch(true)
	await _frames()
	await _second_tap(middle, middle)
	assert_true(TimeManager.get_time_scale() == was % TimeManager.SCALE_MAX + 1 and _goes(Vector2.RIGHT),
			"A second finger changes the speed once while the first walks on")
	TimeManager.set_time_scale(was)
	await _second_tap(middle - Vector2(reach * 0.8, 0.0), middle + Vector2(reach * 0.8, 0.0))
	assert_true(TimeManager.get_time_scale() == was % TimeManager.SCALE_MAX + 1, "also when it slips across the button")
	TimeManager.set_time_scale(was)
	await _second_tap(middle, middle + Vector2(0.0, reach * 3.0))
	assert_true(TimeManager.get_time_scale() == was, "but not when it lifts beside it")
	_touch(false)
	await _frames()


func _second_tap(from: Vector2, to: Vector2) -> void:
	for down: bool in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.index = 1
		tap.position = from if down else to
		tap.pressed = down
		get_viewport().push_input(tap, true)
		await _frames()


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _frames() -> void:
	for i in 3:
		await get_tree().physics_frame
		await get_tree().process_frame


func _spot(push: Vector2) -> Vector2:
	return _controls.get_global_transform_with_canvas() * (_controls._stick + push * 95.0 * _controls._factor)


func _touch(down: bool, push := Vector2.RIGHT, canceled := false) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.position = _spot(push)
	touch.pressed = down
	touch.canceled = canceled
	get_viewport().push_input(touch, true)


func _drag(push: Vector2) -> void:
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = _spot(push)
	get_viewport().push_input(drag, true)


func _move() -> Vector2:
	return _commander.command_input().get_move_vector()


func _goes(way: Vector2) -> bool:
	return _move().distance_to(way) < 0.05


func test_wave_change() -> void:
	print("\n[wave change]")
	_touch(true)
	assert_true(_goes(Vector2.RIGHT), "A finger on the stick walks")
	for state: StringName in [&"COMBAT", &"BOSS_INTRO", &"BOSS_COMBAT", &"PREP"]:
		EventBus.state_changed.emit(state, GameState.wave_state)
		assert_true(_goes(Vector2.RIGHT), "%s does not stop it, not for a moment" % state)
	_drag(Vector2.UP)
	assert_true(_goes(Vector2.UP), "The same finger still steers")
	_touch(false)
	assert_true(_goes(Vector2.ZERO), "Lifting it stops")
	await _frames()
	assert_true(_goes(Vector2.ZERO), "and it stays stopped")


func test_drawer() -> void:
	print("\n[drawer]")
	_touch(true)
	_controls._panel_bodies.keys()[0].show()
	await _frames()
	assert_true(_controls._drawer.visible and _goes(Vector2.RIGHT), "A panel that slides in does not stop the walk")
	_controls._panel_bodies.keys()[0].hide()
	_touch(false)
	await _frames()
	assert_true(_goes(Vector2.ZERO), "Lifting it stops")


func test_pause() -> void:
	print("\n[pause]")
	_touch(true)
	await _frames()
	TimeManager.request_pause(PAUSE)
	assert_true(not Input.is_action_pressed(&"move_right"), "A pause lets the stick go")
	await _frames()
	assert_true(not Input.is_action_pressed(&"move_right"), "and it stays let go while paused")
	_drag(Vector2.UP)
	TimeManager.release_pause(PAUSE)
	await _frames()
	assert_true(_goes(Vector2.UP), "After it the finger walks on, where it is now")
	_drag(Vector2.LEFT)
	assert_true(_goes(Vector2.LEFT), "and steers")
	TimeManager.request_pause(PAUSE)
	await _frames()
	_touch(false)
	TimeManager.release_pause(PAUSE)
	await _frames()
	assert_true(_goes(Vector2.ZERO), "A finger lifted during the pause does not walk after it")


func test_dialog() -> void:
	print("\n[dialog]")
	_touch(true)
	var dialog := Control.new()
	ScreenManager._dialog_holder.add_child(dialog)
	await _frames()
	assert_true(not Input.is_action_pressed(&"move_right"), "A dialog lets the stick go")
	dialog.free()
	await _frames()
	assert_true(_goes(Vector2.RIGHT), "It closes and the finger walks on")
	_touch(false)
	await _frames()


func test_hidden() -> void:
	print("\n[hidden]")
	_touch(true)
	_root.hide()
	await _frames()
	assert_true(not Input.is_action_pressed(&"move_right"), "A HUD hidden for a scene lets the stick go")
	_root.show()
	await _frames()
	assert_true(_goes(Vector2.RIGHT), "It comes back and the finger walks on")
	_touch(false)
	await _frames()


func test_lost_finger() -> void:
	print("\n[lost finger]")
	_touch(true)
	_touch(false, Vector2.RIGHT, true)
	await _frames()
	assert_true(_goes(Vector2.ZERO), "A touch the system takes away stops")
	_touch(true)
	_controls.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames()
	assert_true(_goes(Vector2.ZERO), "Leaving the page stops, and nothing walks by itself after it")
	_touch(true)
	assert_true(_goes(Vector2.RIGHT), "A new touch walks again")
	_touch(false)


func _event(event: InputEvent, share: Vector2) -> void:
	event.set(&"position", _controls.get_global_transform_with_canvas() * (_controls.size * share))
	get_viewport().push_input(event, true)


func _touch_at(down: bool, share: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.pressed = down
	_event(touch, share)


func _drag_at(share: Vector2) -> void:
	_event(InputEventScreenDrag.new(), share)


func test_corner() -> void:
	print("\n[corner]")
	var home: Vector2 = _controls._stick
	for share: Vector2 in [Vector2(0.03, 0.97), Vector2(0.33, 0.5), Vector2(0.34, 0.95), Vector2(0.04, 0.6)]:
		_touch_at(true, share)
		assert_true(_controls._stick_at.distance_to(_controls.size * share) < 0.5 and _goes(Vector2.ZERO),
				"A finger at %s is the middle of the stick, standing still" % share)
		_drag_at(share + Vector2(0.1, 0.0))
		assert_true(_goes(Vector2.RIGHT), "Dragging right of it walks right")
		EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
		TimeManager.request_pause(PAUSE)
		await _frames()
		TimeManager.release_pause(PAUSE)
		await _frames()
		assert_true(_goes(Vector2.RIGHT) and _controls._stick_at != home, "A pause leaves the stick where it is, and it walks on")
		_touch_at(false, share + Vector2(0.1, 0.0))
		assert_true(_goes(Vector2.ZERO) and _controls._stick_at == home, "Lifting stops, and the stick is back in its place")
	for share: Vector2 in [Vector2(0.45, 0.8), Vector2(0.1, 0.3)]:
		_touch_at(true, share)
		_drag_at(share + Vector2(0.1, 0.0))
		assert_true(_goes(Vector2.ZERO) and _controls._stick_at == home, "%s is outside the corner" % share)
		_touch_at(false, share)
	await _frames()


func test_corner_tap() -> void:
	print("\n[corner tap]")
	var heard: Array[bool] = []
	var field := FieldEar.new()
	field.heard = heard
	add_child(field)
	for share: Vector2 in [Vector2(0.33, 0.5), Vector2(0.03, 0.97)]:
		_touch_at(true, share)
		_touch_at(false, share)
		await _frames()
	assert_true(heard.is_empty(), "A tap in the corner is the stick's alone")
	assert_true(_goes(Vector2.ZERO) and _controls._walk_finger == -1 and _controls._stick_at == _controls._stick, "and leaves it in its place")
	_touch_at(true, Vector2(0.1, 0.8))
	var second := InputEventScreenTouch.new()
	second.index = 1
	second.pressed = true
	_event(second, Vector2(0.33, 0.5))
	assert_true(heard.is_empty() and _controls._walk_finger == 0, "nor does the field hear a second finger there")
	second.pressed = false
	_event(second, Vector2(0.33, 0.5))
	_touch_at(false, Vector2(0.1, 0.8))
	heard.clear()
	_touch_at(true, Vector2(0.5, 0.6))
	assert_true(heard == [true] and _controls._field_finger == 0, "Beside the corner the field hears it")
	_touch_at(false, Vector2(0.5, 0.6))
	assert_true(_controls._field_finger == -1, "until it lifts")
	field.free()


class FieldEar extends Node:
	var heard: Array[bool]

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			heard.append(event.pressed)
