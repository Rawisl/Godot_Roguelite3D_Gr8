extends Node
## Automated test runner for the intro film: its timeline (the number, the way the soul goes, the
## clock, the steps), who gets to see it, skipping, sounds, less flashing, and the lids. The way from
## Boot through the film to the menu is in test_run_recovery_boot_runner.

const Timeline := preload("res://levels/intro_film/intro_film_timeline.gd")
const FILM := preload("res://levels/intro_film/intro_film.tscn")

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes := 0
var fails := 0
var _finished := 0


func _ready() -> void:
	# A save of its own, so the player's is never touched.
	GameState.settings_path = "user://_test_intro_film.cfg"
	SaveManager.set_repository(LocalSaveRepository.new("user://_test_intro_film.json"))
	SaveManager.data = SaveManager.DEFAULT_DATA.duplicate(true)
	_test_number()
	_test_way()
	_test_clock_and_steps()
	_test_sounds()
	_test_who_sees_it()
	_test_lines()
	await _test_film()
	await _test_skip()
	await _test_two_held()
	await _test_stall_and_focus()
	_test_narrow_screen()
	_test_less_flashing()
	_test_lids()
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
	_check(Timeline.number(1.0)[0] == 23571112.0 and Timeline.number(3.4)[0] == 23571113.0, "the number starts one short and goes up once")
	var left := Timeline.START_NUMBER
	var uneven := true
	for index in range(Timeline.RIPPLES.size()):
		var before := str(left).lpad(8, "0")
		left -= Timeline.FALLS[index]
		var after := str(left).lpad(8, "0")
		_check(Timeline.number(Timeline.RIPPLES[index] + Timeline.FALL_TIME)[0] == float(left), "ripple %d leaves %d" % [index + 1, left])
		if index < Timeline.RIPPLES.size() - 1:
			for place in range(2, 8):
				uneven = uneven and before[place] != after[place]
	_check(left == Timeline.LAST_NUMBER, "ten ripples end at 237")
	_check(uneven, "none of the last six digits stays the same over a ripple")
	_check(Timeline.number(Timeline.SPEECH_END)[0] == 12.0 and Timeline.number(Timeline.TWELVE)[0] == 0.0, "the speeches end at 12, the walk at 0")
	var falls := true
	var last := INF
	for step in range(0, 1000):
		var value: float = Timeline.number(4.0 + step * 0.1)[0]
		falls = falls and value <= last
		last = value
	_check(falls, "the number never goes back up")


func _test_way() -> void:
	var far_enough := true
	for index in range(1, Timeline.RIPPLES.size()):
		far_enough = far_enough and Timeline.distance(Timeline.RIPPLES[index]) - Timeline.distance(Timeline.RIPPLES[index - 1]) >= 8.0
	_check(far_enough, "ripples are at least 8 m apart")
	_check(is_equal_approx(Timeline.distance(Timeline.WALK_FROM), Timeline.STOP), "the soul stops in front of the figure")
	var still := true
	for index in range(6):
		still = still and is_equal_approx(Timeline.distance(Timeline.RIPPLES[index]), Timeline.distance(Timeline.RIPPLES[index] + 5.0))
	_check(still, "the soul stands still at the first six ripples")
	var moving := true
	for step in range(0, 60):
		var t := Timeline.WALK_FROM + 0.2 + step * 0.14
		moving = moving and Timeline.distance(t + 0.05) > Timeline.distance(t)
	_check(moving, "once it walks to the portal it never stops")
	_check(Timeline.soul_z(Timeline.TOUCH) - Timeline.portal_z() < 0.3, "it reaches the portal as the zero leaves its place")


func _test_clock_and_steps() -> void:
	_check(Timeline.hours_back(Timeline.CLOCK_FROM) == 0.0 and is_equal_approx(Timeline.hours_back(Timeline.TWELVE), 12.0), "the clock runs back twelve hours")
	_check(Timeline.portal_open(Timeline.PORTAL_FROM) == 0.0 and is_equal_approx(Timeline.portal_open(Timeline.PORTAL_FROM + Timeline.PORTAL_TIME), 1.0), "the portal opens in its time")
	var landed := Timeline.BEHIND + 1.0
	while fposmod(Timeline.gait(landed) / Timeline.STRIDE - Timeline.FOOT_LANDS, 0.5) > 0.01:
		landed += 0.002
	_check(Timeline.bob(landed) < -0.029, "the camera is lowest as a foot lands")


func _test_sounds() -> void:
	var known := {}
	for entry in (load("res://audio/sfx_library.tres") as SfxLibrary).entries:
		known[entry.id] = entry.stream != null
	var heard := {}
	var t := 0.0
	while t < Timeline.DARK:
		for cue in IntroFilmSound.cues(t, t + 1.0 / 30.0):
			heard[cue] = heard.get(cue, 0) + 1
		t += 1.0 / 30.0
	var missing := heard.keys().filter(func(cue: StringName) -> bool: return not known.get(cue, false))
	_check(missing.is_empty(), "every sound is in the library %s" % [missing])
	_check(heard.get(&"film_ripple_people") == 3 and heard.get(&"film_ripple_enemy") == 3 and heard.get(&"film_ripple_fox") == 4, "each ripple sounds once")
	_check(heard.get(&"film_portal") == 1 and heard.get(&"film_zero") == 1 and heard.get(&"film_glitch") == 3, "portal, zero and the three glitches sound")
	for rate: float in [60.0, 30.0]:
		_check(_closest_ticks(rate) > AudioManager.repeat_window + 0.01, "no tick of the fastest fall is dropped at %d frames a second" % rate)


## Seconds between the closest two ticks of the seventh ripple's fall.
func _closest_ticks(rate: float) -> float:
	var closest := INF
	var last := -INF
	for frame in range(1, int(rate * (Timeline.FALL_TIME - 0.1))):
		var t := Timeline.RIPPLES[6] + frame / rate
		if IntroFilmSound.cues(t, t + 1.0 / rate).has(&"film_tick"):
			closest = minf(closest, t - last)
			last = t
	return closest


func _test_who_sees_it() -> void:
	var flags := SaveManager.get_section(SaveManager.FLAGS)
	flags.erase("guide_seen")
	flags["beginner_done"] = false
	var profile := SaveManager.get_section(SaveManager.PROFILE)
	profile.erase("best_by_start")
	var stats: Dictionary = profile.get_or_add("stats", {})
	stats["total_runs"] = 0
	_check(RunLoader.wants_intro_film(), "a new player gets the film")
	SaveManager.load_failure = SaveManager.REASON_CORRUPT
	_check(not RunLoader.wants_intro_film(), "one whose save cannot be read does not")
	SaveManager.load_failure = &""
	stats["total_runs"] = 1
	_check(not RunLoader.wants_intro_film(), "one who has played a run does not")
	stats["total_runs"] = 0
	SaveManager.get_section(&"run_flag")["run_in_progress"] = true
	_check(not RunLoader.wants_intro_film(), "nor one whose first run was cut short")
	SaveManager.get_section(&"run_flag")["run_in_progress"] = false
	flags["beginner_done"] = true
	_check(not RunLoader.wants_intro_film(), "nor one past the beginner run")
	flags["beginner_done"] = false
	SaveManager.mark_guide_page_seen(IntroFilm.SEEN_KEY)
	_check(not RunLoader.wants_intro_film(), "nor one that has seen it")
	flags.erase("guide_seen")


func _test_lines() -> void:
	var taken: Array[Vector2] = [Vector2(IntroFilmOverlay.FAREWELL_FROM, IntroFilmOverlay.FAREWELL_TO)]
	for bubble in IntroFilmOverlay.BUBBLES:
		taken.append(Vector2(bubble[1], bubble[2]))
	var written := true
	var alone := true
	var last := 0.0
	for line in IntroFilmOverlay.LINES:
		var text := tr(line[0])
		var full: float = line[1] + text.length() / LoopNumber.LINE_WRITING
		written = written and text != line[0] and full <= line[2] - LoopNumber.LINE_OUT
		alone = alone and line[1] >= last and not taken.any(func(span: Vector2) -> bool: return line[1] < span.y and line[2] > span.x)
		last = line[2]
	_check(written, "every line is translated and written out before it goes")
	_check(alone, "no line runs into another, a bubble or the farewell")


func _test_film() -> void:
	var film := _open_film()
	var drawn := true
	for step in range(0, 200):
		film.show_at(step * 0.5)
		drawn = drawn and film.time == step * 0.5
	_check(drawn, "every half second of the film can be shown")
	film.show_at(Timeline.RIPPLES[5] + 4.0)
	var shown := film._groups.filter(func(group: Dictionary) -> bool: return (group["root"] as Node3D).visible)
	_check(shown.size() == 1 and shown[0]["ripple"] == 5, "only the army stands at ripple 6")
	film.show_at(Timeline.RIPPLES[5] + 8.7)
	_check(Timeline.distance(film.time) == Timeline.distance(Timeline.RIPPLES[5]) and not (shown[0]["root"] as Node3D).visible, "the army is gone before the soul goes on")
	await film.play(Timeline.DARK - 0.1)
	await _wait_until(func() -> bool: return _finished == 1)
	_check(_finished == 1 and not film.skipped, "the film ends by itself")
	_check(SaveManager.has_seen_guide_page(IntroFilm.SEEN_KEY), "and counts as seen")
	film.queue_free()


func _test_skip() -> void:
	SaveManager.get_section(SaveManager.FLAGS).erase("guide_seen")
	_finished = 0
	var film := _open_film()
	await film.play(10.0)
	film._input(_key(true))
	await get_tree().create_timer(0.3).timeout
	film._input(_key(false))
	await get_tree().create_timer(1.2).timeout
	_check(_finished == 0 and film.skip_held == 0.0 and film.skip_hint_left > 0.0, "a short press only shows how to skip")
	film._input(_key(true))
	await _wait_until(func() -> bool: return _finished == 1)
	_check(_finished == 1 and film.skipped, "holding it skips the film")
	_check(SaveManager.has_seen_guide_page(IntroFilm.SEEN_KEY), "a skipped film counts as seen")
	film.queue_free()


func _test_two_held() -> void:
	_finished = 0
	var film := _open_film()
	await film.play(10.0)
	film._input(_key(true))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	film._input(click)
	await get_tree().create_timer(0.3).timeout
	var held := film.skip_held
	click.pressed = false
	film._input(click)
	await get_tree().process_frame
	_check(held > 0.0 and film.skip_held >= held, "letting a mouse button go does not end the hold of a key")
	await _wait_until(func() -> bool: return _finished == 1)
	_check(_finished == 1 and film.skipped, "and the key still skips the film")
	film.queue_free()


func _test_stall_and_focus() -> void:
	var film := _open_film()
	await film.play(10.0)
	var before := film.time
	film._process(5.0)
	_check(film.time > before and film.time <= before + IntroFilm.MAX_STEP + 0.001, "a long frame does not jump ahead")
	film._input(_key(true))
	film.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	before = film.time
	for frame in 5:
		await get_tree().process_frame
	_check(film.time == before, "the film waits while the player is in another window")
	film.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	for frame in 5:
		await get_tree().process_frame
	_check(film.time > before and film.skip_held == 0.0, "and goes on after, with no key held")
	film.queue_free()


func _test_narrow_screen() -> void:
	var film := _open_film()
	var overlay := film._overlay
	overlay.set_anchors_preset(Control.PRESET_TOP_LEFT)
	overlay.size = Vector2(1920.0, 1080.0)
	var line := tr("intro_film.farewell")
	_check(overlay._fit_digits(58.0) == 58.0 and overlay._farewell_size(line) == IntroFilmOverlay.FAREWELL_SIZE, "nothing shrinks at 16:9")
	_check(overlay._bubble_box(13, Vector2(1270.0, 300.0)).end.x == 1268.0, "bubbles keep to the picture at 16:9")
	for shape: Vector2 in [Vector2(1920.0, 1440.0), Vector2(1920.0, 3413.0)]:
		overlay.size = shape
		var seen := overlay._seen_width()
		var left := (LoopNumber.PICTURE.x - seen) / 2.0
		var fits := overlay._fit_digits(58.0) * LoopNumber.PLACES * LoopNumber.PLACE_WIDTH <= seen
		fits = fits and overlay._farewell_width(line, overlay._farewell_size(line)) <= seen
		for at: float in [0.0, 640.0, 1280.0]:
			var box := overlay._bubble_box(13, Vector2(at, 300.0))
			fits = fits and box.position.x >= left and box.end.x <= left + seen
		_check(fits, "number, farewell and bubbles fit a screen of %d x %d" % [shape.x, shape.y])
	film.queue_free()


func _test_less_flashing() -> void:
	var before: Variant = GameState.get_setting(&"reduce_flash", false)
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	var film := _open_film()
	film.show_at(Timeline.RIPPLES[5] + 0.5)
	var strength: float = (film._screen.material as ShaderMaterial).get_shader_parameter(&"glitch")
	_check(strength > 0.0 and strength <= 0.26, "less flashing leaves a quarter of the glitch")
	film.queue_free()
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", before)


func _test_lids() -> void:
	_check(IntroFilmWaking.opening(0.0) == 0.0 and IntroFilmWaking.opening(3.0) == 0.0 and IntroFilmWaking.opening(7.0) == 0.0, "the eyes shut again twice")
	_check(IntroFilmWaking.opening(1.6) < IntroFilmWaking.opening(5.2) and IntroFilmWaking.opening(IntroFilmWaking.OPEN_AT) == 1.0, "each opening is wider, the last for good")
	_check(IntroFilmWaking.blur(1.6) > IntroFilmWaking.blur(5.2) and IntroFilmWaking.blur(IntroFilmWaking.SHARP_AT) == 0.0, "and sharper")


func _open_film() -> IntroFilm:
	var film := FILM.instantiate() as IntroFilm
	film.finished.connect(func() -> void: _finished += 1)
	add_child(film)
	return film


func _key(pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_SPACE
	event.pressed = pressed
	return event


func _wait_until(done: Callable) -> void:
	var until := Time.get_ticks_msec() + 4000
	while not done.call() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
