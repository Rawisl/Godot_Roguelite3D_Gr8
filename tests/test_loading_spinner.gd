extends Node
## Checks the rocking skull ScreenManager shows while the run is handed over: hidden at start, a
## short delay before it shows, two frames that swap, and show/hide calls that do not stack.

var passes := 0
var fails := 0


func _ready() -> void:
	await test_spinner_hidden_at_start()
	await test_spinner_waits_before_showing()
	await test_head_rocks()
	await test_show_twice_hide_once()
	await test_hide_without_show()
	await test_web_uses_only_html_spinner()
	test_spinner_size()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


func _spinner() -> LoadingSpinner:
	return ScreenManager.get_node(^"%LoadingSpinner") as LoadingSpinner


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func test_spinner_hidden_at_start() -> void:
	_check(not ScreenManager.is_loading_shown() and not _spinner().visible,
			"spinner_hidden_at_start: nothing shows before a load is waited on")


func test_spinner_waits_before_showing() -> void:
	ScreenManager.show_loading()
	await _wait(0.2)
	var early := _spinner().modulate.a
	await _wait(0.6)
	var later := _spinner().modulate.a
	_check(ScreenManager.is_loading_shown() and is_zero_approx(early) and later > 0.9,
			"spinner_waits_before_showing: transparent at 0.2 s, shown by 0.8 s (%.2f, %.2f)" % [early, later])
	ScreenManager.hide_loading()


func test_head_rocks() -> void:
	ScreenManager.show_loading(true)
	var spinner := _spinner()
	var first := spinner.get_tilt()
	await _wait(spinner.frame_time * 1.5)
	var second := spinner.get_tilt()
	_check(is_equal_approx(absf(first), spinner.tilt_degrees) and is_equal_approx(first, -second),
			"head_rocks: the skull leans one way then the other (%.1f, %.1f)" % [first, second])
	ScreenManager.hide_loading()


func test_show_twice_hide_once() -> void:
	ScreenManager.show_loading()
	ScreenManager.show_loading()
	ScreenManager.hide_loading()
	await get_tree().process_frame
	_check(not ScreenManager.is_loading_shown() and not _spinner().visible,
			"show_twice_hide_once: one hide clears it")


func test_hide_without_show() -> void:
	ScreenManager.hide_loading()
	await get_tree().process_frame
	_check(not ScreenManager.is_loading_shown(), "hide_without_show: stays hidden, no error")


func test_web_uses_only_html_spinner() -> void:
	ScreenManager.use_html_spinner = true
	ScreenManager.show_loading()
	await _wait(0.6)
	var shown_html_only := ScreenManager.is_loading_shown() and not _spinner().visible
	ScreenManager.hide_loading()
	ScreenManager.use_html_spinner = OS.has_feature("web")
	_check(shown_html_only and not ScreenManager.is_loading_shown(),
			"web_uses_only_html_spinner: the page's spinner alone, so two rings never overlap")


func test_spinner_size() -> void:
	var spinner := _spinner()
	_check(is_equal_approx(spinner.size.x, 72.0)
			and is_equal_approx(spinner.get_viewport_rect().size.x - spinner.get_global_rect().end.x, 16.0),
			"spinner_size: 72 px skull, 16 px from the edge (%s)" % spinner.get_global_rect())
