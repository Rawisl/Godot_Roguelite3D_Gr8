extends Node
## Checks how a run opens (ScreenManager.change_scene): it waits, paused, while the loading screen covers
## it; the map's comic is shown once the run is ready behind it, and the fight starts when it is closed,
## with its opening countdown whole.

const COMIC := preload("res://levels/arena/comic/arena_intro.tscn")
## Every comic, those of the maps still to come included.
const COMICS: Array[String] = [
	"res://levels/arena/comic/arena_intro.tscn",
	"res://levels/cave/comic/cave_intro.tscn",
	"res://levels/inferno/comic/inferno_intro.tscn",
	"res://levels/inferno/comic/inferno_end.tscn",
	"res://levels/dark_point/comic/dark_point_intro.tscn",
]

class MemorySave extends SaveRepository:
	var stored: Dictionary = {}

	func has_data() -> bool:
		return not stored.is_empty()

	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return stored.duplicate(true)

	func save_data(envelope: Dictionary) -> Error:
		stored = envelope.duplicate(true)
		last_error = OK
		return OK


var passes := 0
var fails := 0


func _ready() -> void:
	print("\n=== RUN OPENING ===")
	# It outlives the scene it was opened in.
	get_parent().remove_child.call_deferred(self)
	await tree_exited
	(Engine.get_main_loop() as SceneTree).root.add_child(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_test_pages()
	await _test_with_comic()
	await _test_without()
	await _test_next_map()
	TimeManager.reset()
	print("\nSUMMARY: %d PASSED / %d FAILED" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _check(ok: bool, text: String) -> void:
	passes += int(ok)
	fails += int(not ok)
	print("  [%s] %s" % ["PASS" if ok else "FAIL", text])


func _hand_over() -> void:
	var config := RunLoader.build_config({})
	config.mode = GameModeData.load_mode(GameModeData.CAMPAIGN)
	RunLoader.hand_over(config)


func _until(check: Callable, frames := 1200) -> bool:
	for i in frames:
		if check.call():
			return true
		await get_tree().process_frame
	return false


func _countdown() -> float:
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	return waves._clock_seconds_left()


func _test_pages() -> void:
	for path in COMICS:
		var comic := (load(path) as PackedScene).instantiate()
		var faults: Array[String] = []
		for page: Array in comic.pages:
			var speaker := "comic.speaker.%s" % page[comic.SPEAKER]
			if not comic.VOICE_TONES.has(page[comic.SPEAKER]) or tr(speaker) == speaker:
				faults.append(speaker)
			if tr(page[comic.LINE]) == String(page[comic.LINE]):
				faults.append(page[comic.LINE])
			if page[comic.CROP_Y] + comic.ART_RECT.size.y > page[comic.ART].get_height():
				faults.append("crop of %s" % page[comic.LINE])
		_check(not comic.pages.is_empty() and faults.is_empty(), "%s has its pictures, lines and voices %s" % [path.get_file(), faults])
		comic.voice.free()
		comic._film_timer.free()
		comic.free()


func _test_with_comic() -> void:
	_hand_over()
	ScreenManager.change_scene(RunLoader.RUN_SCENE, load(RunLoader.RUN_SCENE), false, COMIC)
	_check(await _until(func() -> bool: return ScreenManager._opening != null), "the comic comes")
	var scene := get_tree().current_scene
	_check(scene != null and scene.scene_file_path == RunLoader.RUN_SCENE, "the run is ready behind it")
	await get_tree().process_frame
	var comic := ScreenManager._opening
	_check(not comic.can_process() and comic.modulate.a < 0.2, "it comes out of black, standing still")
	_press_right()
	_check(await _until(func() -> bool: return comic.can_process()) and is_equal_approx(comic.modulate.a, 1.0) and comic.page == 0,
			"then it is in full view and starts")
	_check(not ScreenManager._arena_loading_card.visible and ScreenManager._fade.color == Color.BLACK, "with nothing but black behind it")
	_check(get_tree().paused and TimeManager.has_pause_reason(TimeManager.REASON_OPENING), "the run waits meanwhile")
	var whole := _countdown()
	for i in 120:
		await get_tree().process_frame
	_check(is_equal_approx(_countdown(), whole) and whole > GameConfig.opening_countdown - 0.5,
			"its countdown is whole (%.1f of %.1f s)" % [_countdown(), GameConfig.opening_countdown])
	_check(comic.can_process() and comic.is_visible_in_tree(), "the comic itself plays")
	var page: int = comic.page
	for i in 2:
		_press_right()
		await get_tree().process_frame
	_check(comic.page == page + 1, "it takes the player's keys while the change still locks the rest")
	var huds := scene.find_children("*", "CanvasLayer", true, false).filter(func(node: Node) -> bool:
		return node.get_script() == preload("res://ui/hud/hud.gd"))
	var panels := scene.find_children("*", "", true, false).filter(func(node: Node) -> bool:
		return node.has_method(&"_toggle_character"))
	for action: StringName in [&"character_status", &"toggle_hud"]:
		var press := InputEventAction.new()
		press.action = action
		press.pressed = true
		get_viewport().push_input(press)
		await get_tree().process_frame
	_check(huds.size() == 1 and huds[0].visible and panels.size() == 1 and not panels[0]._character.visible,
			"no key reaches the run behind the comic")
	var shift: float = comic._film_shift
	_check(await _until(func() -> bool: return comic._film_shift != shift), "the film holes move")
	GameState.current = GameState.AppState.RUN
	GameState.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(GameState._pause_menu == null, "a click outside the window during the comic opens no pause menu")
	GameState.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	comic._finish()
	_check(comic.visible and not comic.can_process(), "the comic stays to fade away")
	_check(comic._film_timer.is_stopped(), "the film stops with the comic")
	_check(await _until(func() -> bool: return not ScreenManager.is_fading()), "closing it ends the change")
	_check(GameState._pause_menu == null, "and the player who came back finds no pause menu")
	_check(ScreenManager._opening == null and not TimeManager.has_pause_reason(TimeManager.REASON_OPENING)
			and get_tree().current_scene == scene, "and the same run goes on")
	var before := _countdown()
	for i in 60:
		await get_tree().process_frame
	_check(TimeManager.is_paused or _countdown() < before, "its clock runs")


## The next map button of the results goes through the loading screen into the next map, behind its comic; Play again
## then starts that map without it.
func _test_next_map() -> void:
	var real_repository := SaveManager.repository
	var online := GameConfig.online_enabled
	var mode_id := RunLoader.mode_id
	var end_type := GameState.last_run_end_type
	var summary := GameState.last_run_summary
	GameConfig.online_enabled = false
	SaveManager.set_repository(MemorySave.new())
	SaveManager.load_save()
	SaveManager.get_section(SaveManager.FLAGS)["campaign_done"] = true
	var loads: Array[int] = []
	var on_state := func(state: GameState.AppState, _old: GameState.AppState) -> void:
		if state == GameState.AppState.RUN_LOADING:
			loads.append(state)
	GameState.app_state_changed.connect(on_state)

	var screen := await _open_won(GameModeData.CAMPAIGN)
	screen._next.pressed.emit()
	screen._next.pressed.emit()
	_check(loads.size() == 1 and RunLoader.mode_id == GameModeData.CAVE, "two presses leave the results once, for the second map")
	_check(await _within(60.0, func() -> bool: return ScreenManager._opening != null), "the next map comes with its comic")
	var scene := get_tree().current_scene
	_check(scene != null and scene.scene_file_path == RunLoader.CAVE_SCENE
			and (get_tree().get_first_node_in_group(&"run_state") as RunState).mode.id == GameModeData.CAVE,
			"the run behind it is the second map")
	var comic := ScreenManager._opening
	_check(comic.scene_file_path == RunLoader.opening_path(RunLoader.CAVE_SCENE) and TimeManager.has_pause_reason(TimeManager.REASON_OPENING),
			"the fight waits for the comic of that map")
	_check(await _within(20.0, func() -> bool: return comic.can_process()), "the comic starts")
	comic._finish()
	_check(await _within(20.0, func() -> bool: return not ScreenManager.is_fading()), "closing it starts the run")

	screen = await _open_won(GameModeData.CAVE)
	screen._play_again.pressed.emit()
	var cave_is_open := func() -> bool:
		var now := get_tree().current_scene
		return now != null and now.scene_file_path == RunLoader.CAVE_SCENE and not ScreenManager.is_fading()
	_check(await _within(60.0, cave_is_open), "Play again opens the map just played")
	_check(RunLoader.mode_id == GameModeData.CAVE and not RunLoader.wants_opening and ScreenManager._opening == null
			and not TimeManager.has_pause_reason(TimeManager.REASON_OPENING), "with no comic")

	# The other two maps are only read off the button: a state that cannot go to loading again keeps the map from opening.
	for row: Array in [[GameModeData.CAVE, GameModeData.INFERNO, RunLoader.INFERNO_SCENE],
			[GameModeData.INFERNO, GameModeData.DARK_POINT, RunLoader.DARK_POINT_SCENE]]:
		screen = await _open_won(row[0])
		GameState.current = GameState.AppState.RUN_LOADING
		screen._next.pressed.emit()
		_check(RunLoader.mode_id == row[1] and RunLoader.wants_opening and RunLoader.scene_path() == row[2]
				and RunLoader.opening_path(row[2]).contains("%s_intro" % row[1]), "from %s the button leads to %s and its comic" % [row[0], row[1]])
		RunLoader.wants_opening = false

	GameState.app_state_changed.disconnect(on_state)
	get_tree().unload_current_scene()
	await _frames_passed(3)
	RunLoader.mode_id = mode_id
	GameState.last_run_end_type = end_type
	GameState.last_run_summary = summary
	GameConfig.online_enabled = online
	SaveManager.set_repository(real_repository)
	SaveManager.load_save()


## The results of a won run of this map.
func _open_won(map: StringName) -> Control:
	TimeManager.reset()
	RunLoader.mode_id = map
	GameState.current = GameState.AppState.RUN_END
	GameState.last_run_end_type = GameState.VICTORY
	GameState.last_run_summary = {"mode": map, "run_result": &"SURVIVED", "victory_reached": true, "wave_index": 18,
		"waves_cleared": 18, "run_elapsed": 640.0, "prestige_gain": 12}
	get_tree().change_scene_to_file("res://ui/screens/run_end.tscn")
	await get_tree().scene_changed
	await _frames_passed(3)
	return get_tree().current_scene as Control


## Like _until, by the clock: a map takes longer to load than a number of frames says.
func _within(seconds: float, check: Callable) -> bool:
	for i in int(seconds * 10.0):
		if check.call():
			return true
		await get_tree().create_timer(0.1, true, false, true).timeout
	return false


func _frames_passed(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _press_right() -> void:
	var press := InputEventKey.new()
	press.keycode = KEY_RIGHT
	press.physical_keycode = KEY_RIGHT
	press.pressed = true
	get_viewport().push_input(press)


func _test_without() -> void:
	_hand_over()
	TimeManager.reset()
	ScreenManager.change_scene(RunLoader.RUN_SCENE, load(RunLoader.RUN_SCENE))
	GameState.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(await _until(func() -> bool: return not ScreenManager.is_fading()), "a run without a comic opens")
	for i in 5:
		await get_tree().process_frame
	_check(not TimeManager.has_pause_reason(TimeManager.REASON_OPENING), "and is not left waiting")
	_check(GameState._pause_menu != null, "a player still away as it opens finds it paused")
	GameState.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	GameState.resume()
