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
