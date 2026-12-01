extends Node
## Checks the dot spinner ScreenManager shows while the run is handed over: hidden at start, a
## short delay before it shows, dots that chase each other, and show/hide calls that do not stack.

var passes := 0
var fails := 0


func _ready() -> void:
	await test_spinner_hidden_at_start()
	await test_spinner_waits_before_showing()
	await test_dots_chase()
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


func test_dots_chase() -> void:
	ScreenManager.show_loading()
	await _wait(0.5)
	var spinner := _spinner()
	var in_range := true
	for i in spinner.dot_count:
		var a := spinner.get_dot_alpha(i)
		in_range = in_range and a >= spinner.min_alpha - 0.001 and a <= 1.001
	_check(in_range and not is_equal_approx(spinner.get_dot_alpha(0), spinner.get_dot_alpha(4)),
			"dots_chase: every dot between min_alpha and 1, opposite dots differ")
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
	_check(is_equal_approx(spinner.size.x, 32.0) and is_equal_approx(spinner.dot_diameter, 5.5)
			and is_equal_approx(spinner.ring_radius, 13.0)
			and is_equal_approx(spinner.get_viewport_rect().size.x - spinner.get_global_rect().end.x, 16.0),
			"spinner_size: 32 px box, 5.5 px dots, 13 px ring, 16 px from the edge (%s)" % spinner.get_global_rect())
