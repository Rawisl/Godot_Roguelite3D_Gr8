extends Node
## A lost run on the dark point, in the real scene of that mode: the hand and the eye (DarkFall) instead of the fall of a
## gate, then the number of runs and the summary. What the film takes over it gives back, and it starts from the light the
## battle was in. With --light, in a window, it prints how long the frames of the film were; --cold leaves out the
## shader warm-up of the map.

const GAME := "res://levels/dark_point/dark_point_game.tscn"
const SUMMARY := "res://ui/screens/run_end.tscn"
const SAVE_PATH := "user://_test_dark_fall.json"
const WAIT_SECONDS := 40.0

var passes := 0
var fails := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.settings_path = "user://_test_dark_fall.cfg"
	GameConfig.online_enabled = false
	SaveManager.set_repository(LocalSaveRepository.new(SAVE_PATH))
	SaveManager.data = SaveManager.DEFAULT_DATA.duplicate(true)
	SaveManager.can_write = true
	await get_tree().process_frame
	if "--light" in OS.get_cmdline_user_args():
		await _time_film()
	else:
		await _test_lost()
		await _test_abandoned_and_skipped()
		await _test_lit_map()
		await _test_reduced_motion()
	DirAccess.remove_absolute(SAVE_PATH)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(condition: bool, what: String) -> void:
	if condition:
		passes += 1
		print("  [PASS] %s" % what)
	else:
		fails += 1
		printerr("  [FAIL] %s" % what)


## The window has nobody at it: the pause menu it opens then is shut again.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		GameState.resume.call_deferred()


func _test_lost() -> void:
	var game := await _start_run()
	var rule := DarknessRule.find(get_tree())
	var dark := rule.overlay.material_override as ShaderMaterial
	var lights: int = dark.get_shader_parameter(&"light_count")
	EventBus.fortress_destroyed.emit()
	await _frames(2)
	var film := _film(game)
	_check(film != null and get_tree().paused, "a lost run plays the film of this map")
	if film == null:
		return
	_check(not _has_gate_film(game), "and not the one with the gate")
	_check(not film.ends_black, "it leaves the black to the number of runs")
	var mine := rule.overlay.material_override as ShaderMaterial
	_check(mine != dark and int(mine.get_shader_parameter(&"light_count")) >= lights, "the dark is its own, with the lights the battle had")
	await _until(func() -> bool: return film.time > DarkFall.GRAB_AT + 0.1)
	_check(film._hand.visible and film._eye.visible and film._crystal != null, "the hand holds the crystal under the eye")
	_check(film._hand.global_position.distance_to(film._home.global_position) < 8.0, "it stands by the crystal")
	_check(DarkFall.CURTAIN_COLORS.all(func(called: StringName) -> bool:
		return (film._curtain.get_shader_parameter(called) as Color).a == 0.0), "the curtain is gone with the barrier, blue and red")
	var outro: Array[Node] = []
	await _until(func() -> bool:
		outro.assign(game.find_children("*", "RunOutro", true, false))
		return not outro.is_empty())
	_check(not outro.is_empty() and film.time >= DarkFall.END_SECONDS, "the number of runs comes once it is over")
	_check(await _until(_is_summary_open), "then the summary")
	await _frames(5)
	_check(not get_tree().paused, "the pause ends with the run")


func _test_abandoned_and_skipped() -> void:
	var game := await _start_run()
	GameState.open_pause()
	GameState.abandon_run()
	await _frames(2)
	var film := _film(game)
	_check(film != null, "an abandoned run plays it too")
	if film == null:
		return
	await _until(func() -> bool: return film.time > DarkFall.SKIP_AFTER + 0.1)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(4)
	_check(not film._playing and not game.find_children("*", "RunOutro", true, false).is_empty(), "a key skips it to the number of runs")
	_check(await _until(_is_summary_open), "then the summary")


func _test_lit_map() -> void:
	var game := await _start_run()
	var rule := DarknessRule.find(get_tree())
	rule.light_map()
	await get_tree().create_timer(rule.lift_seconds + 0.3).timeout
	EventBus.fortress_destroyed.emit()
	await _frames(2)
	var film := _film(game)
	if film == null:
		_check(false, "the film plays on a lit map")
		return
	_check(float(film._dark.get_shader_parameter(&"strength")) < 0.2, "on a map lit for WAVE ??? the dark comes in from nothing")
	await _until(func() -> bool: return film.time > DarkFall.EYE_AT)
	_check(is_equal_approx(film._dark.get_shader_parameter(&"strength"), 1.0), "and is there for the eye")
	film.skip()
	await _until(_is_summary_open)


func _test_reduced_motion() -> void:
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", true)
	var game := await _start_run()
	EventBus.fortress_destroyed.emit()
	await _frames(4)
	_check(not game.find_children("*", "RunOutro", true, false).is_empty(), "with reduced motion the number of runs comes at once")
	await _until(_is_summary_open)
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", false)


func _time_film() -> void:
	var game := await _start_run()
	await get_tree().create_timer(3.0).timeout
	if not "--cold" in OS.get_cmdline_user_args():
		# As the map does behind its loading card (LateWarmup.on_map_opened).
		var warmup := ShaderWarmup.new()
		warmup.list = ShaderWarmupList.new()
		warmup.list.scenes = ["res://levels/dark_point/dark_fall/dark_fall_warmup.tscn"]
		game.add_child(warmup)
		await warmup.finished
		await _frames(30)
	var frames: Array[float] = []
	var slow := PackedStringArray()
	EventBus.fortress_destroyed.emit()
	var last := Time.get_ticks_usec()
	while _film(game) == null or _film(game)._playing:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		if frames[-1] > 25.0:
			slow.append("%.2fs:%.0fms" % [_film(game).time if _film(game) != null else -1.0, frames[-1]])
		last = now
	frames.sort()
	printerr("DARKFALL in the game: %d frames, middle %.1f ms, worst %.1f ms, slow: %s" % [frames.size(), frames[frames.size() / 2], frames[-1], ", ".join(slow)])


func _start_run() -> Node:
	var before := get_tree().current_scene
	if before != null and before != self:
		before.free()
	TimeManager.reset()
	GameState.current = GameState.AppState.RUN
	SaveManager._run_recorded = false
	var game := (load(GAME) as PackedScene).instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	await _frames(20)
	return game


func _is_summary_open() -> bool:
	var screen := get_tree().current_scene
	return screen != null and screen.scene_file_path == SUMMARY and not ScreenManager.is_fading() and GameState.current == GameState.AppState.RUN_END


func _film(game: Node) -> DarkFall:
	for child in game.get_children():
		if child is DarkFall:
			return child as DarkFall
	return null


func _has_gate_film(game: Node) -> bool:
	return game.get_children().any(func(child: Node) -> bool:
		return child.get_script() == preload("res://ui/screens/defeat_outro.gd"))


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _until(done: Callable) -> bool:
	var left := WAIT_SECONDS
	while left > 0.0:
		if done.call():
			return true
		await get_tree().process_frame
		left -= get_process_delta_time() / maxf(Engine.time_scale, 0.001)
	return false
