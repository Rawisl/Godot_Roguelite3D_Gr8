extends Node

## Automated test runner for skipping the exit cinematic of the main menu:
## - a press right after Play is ignored, a later key press skips
## - skip() whitens the screen at once and sends left_room exactly once
## - skip() does nothing before the exit has started, and a mouse press skips too
## - the hint label starts hidden

const MainMenuScript := preload("res://ui/screens/main_menu.gd")

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0

var _left := 0


func _ready() -> void:
	print("\n=======================================================")
	print("          AUTOMATED MENU SKIP RUNNER TEST              ")
	print("=======================================================")
	await get_tree().process_frame

	await test_skip_before_leave_is_ignored()
	await test_skip_whitens_and_emits_once()
	await test_menu_input_grace_and_keys()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func test_skip_before_leave_is_ignored() -> void:
	print("\n[CASE] test_skip_before_leave_is_ignored")
	var room := await _spawn_room()
	room.skip()
	assert_true(_left == 0, "skip before leave sends nothing")
	assert_true(room._white.color.a == 0.0, "screen stays clear")
	room.queue_free()


func test_skip_whitens_and_emits_once() -> void:
	print("\n[CASE] test_skip_whitens_and_emits_once")
	var room := await _spawn_room()
	room.leave()
	await get_tree().process_frame
	assert_true(_left == 0, "left_room not sent while the exit plays")
	room.skip()
	assert_true(_left == 1, "skip sends left_room")
	assert_true(room._white.color.a == 1.0, "screen is white at once")
	room.skip()
	assert_true(_left == 1, "a second skip sends nothing")
	room.queue_free()


func test_menu_input_grace_and_keys() -> void:
	print("\n[CASE] test_menu_input_grace_and_keys")
	var menu := (load("res://ui/screens/main_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	await get_tree().process_frame
	var hint: Label = menu.get_node("%SkipHint")
	assert_true(not hint.visible, "hint hidden in the menu")

	# Start the exit by hand so no run scene is taken afterwards.
	menu._starting_run = true
	menu._run_started_ms = Time.get_ticks_msec()
	menu._room.leave()
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	menu._unhandled_input(key)
	assert_true(not menu._room._skipped, "a press inside the grace time is ignored")

	menu._run_started_ms = Time.get_ticks_msec() - MainMenuScript.SKIP_GRACE_MS - 50
	var echo := InputEventKey.new()
	echo.keycode = KEY_SPACE
	echo.pressed = true
	echo.echo = true
	menu._unhandled_input(echo)
	assert_true(not menu._room._skipped, "key repeat does not skip")

	var release := InputEventKey.new()
	release.keycode = KEY_SPACE
	release.pressed = false
	menu._unhandled_input(release)
	assert_true(not menu._room._skipped, "a release does not skip")

	var motion := InputEventMouseMotion.new()
	menu._unhandled_input(motion)
	assert_true(not menu._room._skipped, "mouse motion does not skip")

	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	menu._unhandled_input(click)
	assert_true(menu._room._skipped, "a mouse press after the grace time skips")
	menu.queue_free()
	await get_tree().process_frame


func _spawn_room() -> Node3D:
	var room := (load("res://levels/menu_room/menu_room.tscn") as PackedScene).instantiate()
	_left = 0
	room.left_room.connect(func() -> void: _left += 1)
	add_child(room)
	await get_tree().process_frame
	return room
