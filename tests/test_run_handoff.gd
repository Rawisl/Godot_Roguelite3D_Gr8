extends Node
## Checks the wait on the white screen after the menu door cutscene: the spinner shows only while
## the run scene is still loading, a failed load hides it, the scene change hides it, and the fox
## no longer waits at the door.

const LOADED := ResourceLoader.THREAD_LOAD_LOADED
const IN_PROGRESS := ResourceLoader.THREAD_LOAD_IN_PROGRESS
const FAILED := ResourceLoader.THREAD_LOAD_FAILED

var passes := 0
var fails := 0
var _seen_shown := false


func _ready() -> void:
	await test_ready_scene_no_spinner()
	await test_slow_scene_shows_spinner()
	await test_failed_scene_hides_spinner()
	test_leave_has_no_door_wait()
	test_room_signals_the_glance()
	await test_glance_shows_spinner_while_loading()
	await test_glance_skips_spinner_when_loaded()
	await test_change_scene_hides_spinner()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


func _process(_delta: float) -> void:
	_seen_shown = _seen_shown or ScreenManager.is_loading_shown()


## A load status that reports IN_PROGRESS for the first `frames` calls, then `last`.
func _status_after(frames: int, last: ResourceLoader.ThreadLoadStatus) -> Callable:
	var calls := [0]
	return func() -> ResourceLoader.ThreadLoadStatus:
		calls[0] += 1
		return IN_PROGRESS if calls[0] <= frames else last


func test_ready_scene_no_spinner() -> void:
	_seen_shown = false
	var result: int = await ScreenManager.wait_for_load(_status_after(0, LOADED))
	await get_tree().process_frame
	_check(result == LOADED and not _seen_shown and not ScreenManager.is_loading_shown(),
			"ready_scene_no_spinner: a loaded run never shows the spinner")


func test_slow_scene_shows_spinner() -> void:
	_seen_shown = false
	var result: int = await ScreenManager.wait_for_load(_status_after(30, LOADED))
	_check(result == LOADED and _seen_shown and ScreenManager.is_loading_shown(),
			"slow_scene_shows_spinner: shown while loading, left on for the scene change")
	ScreenManager.hide_loading()


func test_failed_scene_hides_spinner() -> void:
	var result: int = await ScreenManager.wait_for_load(_status_after(10, FAILED))
	_check(result == FAILED and not ScreenManager.is_loading_shown(),
			"failed_scene_hides_spinner: a failed load hides the spinner")


func test_leave_has_no_door_wait() -> void:
	var args := -1
	for method in (load("res://levels/menu_room/menu_room.gd") as Script).get_script_method_list():
		if method["name"] == "leave":
			args = (method["args"] as Array).size()
	_check(args == 0, "leave_has_no_door_wait: MenuRoom.leave takes no door check (%d args)" % args)


func test_change_scene_hides_spinner() -> void:
	# Hand a stand-in over as the current scene, so the change frees it instead of this runner.
	await get_tree().process_frame
	var stand_in := Node.new()
	get_tree().root.add_child(stand_in)
	get_tree().current_scene = stand_in
	var packed := PackedScene.new()
	packed.pack(Node.new())
	ScreenManager.show_loading()
	await ScreenManager.change_scene("res://test_stand_in.tscn", packed)
	_check(not ScreenManager.is_loading_shown(), "change_scene_hides_spinner: the new scene hides it")


func test_room_signals_the_glance() -> void:
	var found := false
	for sig in (load("res://levels/menu_room/menu_room.gd") as Script).get_script_signal_list():
		found = found or sig["name"] == "glanced_back"
	_check(found, "room_signals_the_glance: MenuRoom has glanced_back")


func test_glance_shows_spinner_while_loading() -> void:
	ScreenManager.show_loading_if(func() -> ResourceLoader.ThreadLoadStatus: return IN_PROGRESS)
	await get_tree().process_frame
	_check(ScreenManager.is_loading_shown(), "glance_shows_spinner_while_loading: on at the glance")
	# The wait on the white screen keeps it on.
	var result: int = await ScreenManager.wait_for_load(_status_after(5, LOADED))
	_check(result == LOADED and ScreenManager.is_loading_shown(),
			"glance_shows_spinner_while_loading: still on through the white screen")
	ScreenManager.hide_loading()


func test_glance_skips_spinner_when_loaded() -> void:
	ScreenManager.show_loading_if(func() -> ResourceLoader.ThreadLoadStatus: return LOADED)
	await get_tree().process_frame
	_check(not ScreenManager.is_loading_shown(), "glance_skips_spinner_when_loaded: nothing to wait for")
