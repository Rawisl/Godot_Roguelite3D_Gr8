extends Node
## Automated test runner for the end of a run: the number that goes up by one with its changed digits
## in gold, and the way from a lost or abandoned run through the outro to the run summary.

const SUMMARY_SCENE := "res://ui/screens/run_end.tscn"
const SAVE_PATH := "user://_test_run_outro.json"

## Keeps which digits were drawn, and which of them in gold, instead of drawing them.
class Digits extends LoopNumber:
	var drawn := ""
	var golden := ""

	func read(value: float, gilded_after: float) -> void:
		drawn = ""
		golden = ""
		_draw_counter(Vector2.ZERO, 58.0, value, 0.0, 1.0, PLACES, gilded_after)

	func _draw_digit(digit: int, _corner: Vector2, _height: float, _color: Color, _width: float) -> void:
		drawn += str(digit)
		golden += "-"

	func _draw_golden_digit(digit: int, _corner: Vector2, _height: float, _alpha: float) -> void:
		drawn += str(digit)
		golden += str(digit)

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes := 0
var fails := 0
var _sounds: Array[StringName] = []


## Longer than the defeat film and what follows it.
const WAIT_MSEC := 40000


func _ready() -> void:
	GameState.settings_path = "user://_test_run_outro.cfg"
	GameConfig.online_enabled = false
	SaveManager.set_repository(LocalSaveRepository.new(SAVE_PATH))
	SaveManager.data = SaveManager.DEFAULT_DATA.duplicate(true)
	SaveManager.can_write = true
	EventBus.sfx_requested.connect(func(id: StringName, _at: Vector3, _priority: int) -> void: _sounds.append(id))
	# The root is still adding this runner.
	await get_tree().process_frame
	_test_number()
	await _test_abandon()
	await _test_defeat()
	await _test_training()
	await _test_tutorial()
	await _test_reduced_motion()
	await _test_no_run_state()
	DirAccess.remove_absolute(SAVE_PATH)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


func _check(condition: bool, what: String) -> void:
	if condition:
		passes += 1
		print("  [PASS] %s" % what)
	else:
		fails += 1
		printerr("  [FAIL] %s" % what)


func _test_number() -> void:
	var digits := Digits.new()
	digits.read(0, 0)
	_check(digits.drawn == "00000000" and digits.golden == "--------", "no digit is golden before the number goes up")
	digits.read(1, 0)
	_check(digits.drawn == "00000001" and digits.golden == "-------1", "only the last digit is golden after the first run")
	digits.read(20, 19)
	_check(digits.drawn == "00000020" and digits.golden == "------20", "a carry turns both digits golden")
	digits.read(19.5, 19)
	_check(digits.golden.count("-") == 8 and digits.golden.contains("2") and digits.golden.contains("0"), "while they roll only the new digits are golden")
	digits.free()


func _test_abandon() -> void:
	var battlefield := _start_run()
	var hud := CanvasLayer.new()
	battlefield.add_child(hud)
	GameState.open_pause()
	_sounds.clear()
	GameState.abandon_run()
	_check(_outro(battlefield) == null and get_tree().paused, "an abandoned run shows the fall of the fortress first")
	var outro := await _wait_for_outro(battlefield)
	_check(outro != null and GameState.current == GameState.AppState.RUN, "the outro follows before the summary")
	if outro == null:
		return
	_check(&"war_horn" in _sounds and &"gate_ram" in _sounds and &"defeat_drums" in _sounds, "horn, ram and drums are heard")
	_check(&"gate_burst" in _sounds and (battlefield.get_node("Fortress") as Node3D).position.y == 0.0, "the gate has burst by then, the fortress standing")
	_check(get_tree().paused and GameState._pause_menu == null and not hud.visible, "the battle stands still without pause menu and HUD")
	_check(outro.runs_before == 0, "a new player starts at 0")
	_press_pause()
	GameState.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await get_tree().process_frame
	_check(GameState._pause_menu == null, "the pause menu does not open over the outro")
	var last: RunOutro = outro
	var number := 0.0
	var black := 0.0
	while is_instance_valid(last) and GameState.current == GameState.AppState.RUN:
		number = last._number.value
		black = last._black.color.a
		await get_tree().process_frame
	_check(number == 1.0, "the number goes up to 1")
	_check(_sounds.count(&"film_tick") == 1 and _sounds.count(&"film_toll") == 1, "it is heard once")
	_check(black > 0.9 and ScreenManager._fade.color.a > 0.9, "the screen is black into the summary")
	_check(await _wait_for_summary(), "the summary opens")
	_check(not get_tree().paused, "the pause ends with the run")


func _test_defeat() -> void:
	var battlefield := _start_run()
	_sounds.clear()
	EventBus.fortress_destroyed.emit()
	for frame in 3:
		await get_tree().process_frame
	_check(_outro(battlefield) == null and get_tree().paused, "a lost run shows the fall of the fortress first")
	_press_key(KEY_SPACE)
	await get_tree().process_frame
	_check(_outro(battlefield) == null, "a key held over from the fight does not skip at once")
	var fall: Node = battlefield.get_child(battlefield.get_child_count() - 1)
	for child in battlefield.get_children():
		if child.has_method(&"skip"):
			fall = child
	await get_tree().create_timer(fall.SKIP_AFTER + 0.2).timeout
	var skipped_at := Time.get_ticks_msec()
	_press_key(KEY_SPACE)
	var outro := await _wait_for_outro(battlefield)
	_check(outro != null and Time.get_ticks_msec() - skipped_at < 2000, "a key skips the film to its end")
	_check(not (&"gate_ram" in _sounds or &"defeat_drums" in _sounds), "without sounding all it jumped over")
	_check(outro != null and outro.runs_before == 1, "the second run goes on from 1")
	_check(await _wait_for_summary(), "the summary opens after it")


func _test_training() -> void:
	var battlefield := _start_run()
	(battlefield.get_node("RunState") as RunState).is_training = true
	GameState.abandon_run()
	_check(_outro(battlefield) == null and GameState.current == GameState.AppState.MAIN_MENU, "leaving the training room has no outro")
	while ScreenManager.is_fading():
		await get_tree().process_frame


func _test_tutorial() -> void:
	var battlefield := _start_run()
	(battlefield.get_node("RunState") as RunState).is_tutorial = true
	EventBus.fortress_destroyed.emit()
	var counted := false
	var deadline := Time.get_ticks_msec() + WAIT_MSEC
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		if GameState.current != GameState.AppState.RUN:
			break
		counted = counted or _outro(battlefield) != null
	_check(not counted and GameState.current == GameState.AppState.MAIN_MENU, "a tutorial lost to the fall of the fortress has no number")
	while ScreenManager.is_fading():
		await get_tree().process_frame


func _test_reduced_motion() -> void:
	var before: Variant = GameState.get_setting(&"reduced_motion", false)
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", true)
	var battlefield := _start_run()
	EventBus.fortress_destroyed.emit()
	var outro := await _wait_for_outro(battlefield)
	_check(outro != null and (battlefield.get_node("Fortress") as Node3D).position.y == 0.0, "with reduced motion the number comes without the fall")
	_check(await _wait_for_summary(), "and the summary opens after it")
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", before)


func _test_no_run_state() -> void:
	var battlefield := _start_run()
	battlefield.get_node("RunState").free()
	var runs: int = SaveManager.get_section(SaveManager.PROFILE)["stats"]["total_runs"]
	GameState.abandon_run()
	_check(GameState.current == GameState.AppState.RUN_END and _outro(battlefield) == null, "a run that could not be counted shows no number")
	_check(await _wait_for_summary(), "and still reaches the summary")
	_check(SaveManager.get_section(SaveManager.PROFILE)["stats"]["total_runs"] == runs, "the number of runs stays")


func _press_key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)


## A battlefield with nothing but a fortress and the state of the run, as the current screen.
func _start_run() -> Node3D:
	var battlefield := Node3D.new()
	var run_state := RunState.new()
	run_state.name = "RunState"
	battlefield.add_child(run_state)
	var fortress := Node3D.new()
	fortress.name = "Fortress"
	battlefield.add_child(fortress)
	var left := get_tree().current_scene
	get_tree().root.add_child(battlefield)
	get_tree().current_scene = battlefield
	if left != null and left != self:
		left.queue_free()
	GameState.current = GameState.AppState.RUN
	SaveManager._run_recorded = false
	return battlefield


func _outro(battlefield: Node) -> RunOutro:
	for node in battlefield.get_children():
		if node is RunOutro:
			return node
	return null


## The outro, two frames after it came, once it has read how many runs were played.
func _wait_for_outro(battlefield: Node) -> RunOutro:
	var deadline := Time.get_ticks_msec() + WAIT_MSEC
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		if _outro(battlefield) != null:
			await get_tree().process_frame
			await get_tree().process_frame
			return _outro(battlefield)
	return null


func _press_pause() -> void:
	var press := InputEventAction.new()
	press.action = &"pause"
	press.pressed = true
	Input.parse_input_event(press)


func _wait_for_summary() -> bool:
	var deadline := Time.get_ticks_msec() + WAIT_MSEC
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		var screen := get_tree().current_scene
		if screen != null and screen.scene_file_path == SUMMARY_SCENE and not ScreenManager.is_fading():
			return GameState.current == GameState.AppState.RUN_END
	return false
