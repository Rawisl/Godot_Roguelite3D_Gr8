extends Node

## Automated test runner verifying the interrupted run recovery through the real Boot screen:
## - the notice is still on screen once the main menu has faded in, not closed by the fade
## - no notice appears when no run was left in progress
## - The menu fades in from black on rendered builds without a loading spinner.
## - the boot bar shows at start_percent, then fills over fill_seconds, and the menu waits for it
## - a new player sees the intro film between the bar and the menu, once, and wakes up in the menu
## Writes only under user://test_save_recovery/, the real save is put back afterwards.

const TEST_DIR := "user://test_save_recovery"
## Real time, not frames: a fast display draws thousands of frames before the preload is done.
const BOOT_WAIT_MSEC := 120000
const TEST_PATH := "user://test_save_recovery/endlesswar_save.json"
const TITLE_KEY := &"dialog.run_recovered.title"

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0

var _recovered: int = 0
## Set by _wait_main_menu when the screen fade or the loading spinner showed on the way to the menu.
var _fade_seen := false
var _spinner_seen := false


func _ready() -> void:
	print("\n=======================================================")
	print("        AUTOMATED RUN RECOVERY BOOT RUNNER TEST        ")
	print("=======================================================")

	# The root is still setting up its children in the first frame, so Boot cannot be added yet.
	await get_tree().process_frame
	var real_repository := SaveManager.repository
	var real_data := SaveManager.data.duplicate(true)
	var real_can_write := SaveManager.can_write
	var real_loaded_from := SaveManager.loaded_from
	var real_load_failure := SaveManager.load_failure
	var real_checked := SaveManager._recovery_checked
	EventBus.run_recovered.connect(_on_run_recovered)

	await test_boot_shows_notice_after_fade()
	await test_boot_without_flag_no_notice()
	await test_boot_bar_fills_before_menu()
	await test_new_player_wakes_in_the_menu()

	EventBus.run_recovered.disconnect(_on_run_recovered)
	ScreenManager.close_all_dialogs()
	_clear_test_dir()
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	SaveManager.repository = real_repository
	SaveManager.data = real_data
	SaveManager.can_write = real_can_write
	SaveManager.loaded_from = real_loaded_from
	SaveManager.load_failure = real_load_failure
	SaveManager._recovery_checked = real_checked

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


func test_boot_shows_notice_after_fade() -> void:
	print("\n[CASE] test_boot_shows_notice_after_fade")
	_clear_test_dir()
	SaveManager.set_repository(LocalSaveRepository.new(TEST_PATH))
	SaveManager.load_save()
	SaveManager.can_write = true
	SaveManager._recovery_checked = false
	SaveManager.record_run_start(1, 1.0)
	SaveManager.record_run_progress(6, 40, 1, 1.0)
	# Reopening the game: the held data is dropped and read again from disk.
	SaveManager.load_save()
	_recovered = 0
	_start_boot()
	var reached := await _wait_main_menu()
	var notices := _notices_in_holder()
	assert_true(reached, "main menu reached")
	assert_true(notices.size() == 1, "one notice on screen after the fade")
	assert_true(notices.size() == 1 and notices[0].get("_params")["value"] == PrestigeCalc.prestige_gain(40, 0, 1.0), "notice shows the gain")
	assert_true(_pending_notices().is_empty(), "no notice left waiting")
	var run_flag := _disk(&"run_flag")
	assert_true(run_flag["run_in_progress"] == false, "run flag cleared on disk")
	assert_true(int(_disk(&"profile")["max_wave_cleared"]) == 6, "max_wave_cleared from wave 6")
	await _check_recovery_key(KEY_ENTER)


func _check_recovery_key(key: Key) -> void:
	var notices := _notices_in_holder()
	if notices.size() != 1:
		assert_true(false, "recovery key test needs the notice")
		return
	var notice: Control = notices[0]
	var button := notice.get_node("%Confirm") as Button
	assert_true(button.has_focus(), "recovery notice focuses its confirm button")
	var confirmations: Array[bool] = []
	notice.confirmed.connect(func() -> void: confirmations.append(true))
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	event.echo = true
	get_viewport().push_input(event)
	assert_true(confirmations.is_empty(), "held key does not dismiss the notice")
	event.echo = false
	get_viewport().push_input(event)
	event.pressed = false
	get_viewport().push_input(event)
	await get_tree().process_frame
	assert_true(confirmations.size() == 1 and not ScreenManager.has_dialog(), "Enter dismisses exactly once")
	assert_true(not get_tree().current_scene.get("_leaving_menu"), "the key does not also start a run")


func test_boot_without_flag_no_notice() -> void:
	print("\n[CASE] test_boot_without_flag_no_notice")
	ScreenManager.close_all_dialogs()
	await get_tree().process_frame
	GameState.current = GameState.AppState.BOOT
	SaveManager._recovery_checked = false
	_clear_test_dir()
	SaveManager.set_repository(LocalSaveRepository.new(TEST_PATH))
	SaveManager.load_save()
	# An empty save is a new player's: without this the intro film would come first.
	SaveManager.mark_guide_page_seen(IntroFilm.SEEN_KEY)
	_recovered = 0
	_start_boot()
	var reached := await _wait_main_menu()
	assert_true(reached, "main menu reached")
	assert_true(_notices_in_holder().is_empty() and _pending_notices().is_empty(), "no notice")
	assert_true(_recovered == 0, "run_recovered not sent")
	assert_true(_fade_seen == (DisplayServer.get_name() != "headless"), "rendered menu fades in")
	assert_true(not _spinner_seen, "no loading spinner before the main menu")
	assert_true(not ScreenManager._cut_next_change, "the cut is used up, the next change fades")


func _start_boot(fill_seconds: float = 0.0) -> Node:
	var boot := (load("res://ui/screens/boot.tscn") as PackedScene).instantiate()
	var quarter := fill_seconds * 0.25
	var steps: Array[float] = [quarter, quarter, quarter, quarter]
	boot.step_seconds = steps
	boot.step_pause_seconds = 0.0
	get_tree().root.add_child(boot)
	get_tree().current_scene = boot
	return boot


## Waits for the main menu to be the current screen and the fade to be over. False when it never gets there.
func _wait_main_menu() -> bool:
	var menu_path: String = GameState.SCENES[GameState.AppState.MAIN_MENU]
	_fade_seen = false
	_spinner_seen = false
	var deadline := Time.get_ticks_msec() + BOOT_WAIT_MSEC
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		_fade_seen = _fade_seen or ScreenManager._fade.visible
		_spinner_seen = _spinner_seen or ScreenManager.is_loading_shown()
		if _menu_ready(menu_path):
			for j in 2:
				await get_tree().process_frame
			return true
	return false


func _menu_ready(menu_path: String) -> bool:
	if GameState.current != GameState.AppState.MAIN_MENU:
		return false
	if ScreenManager.is_fading():
		return false
	var screen := get_tree().current_scene
	return screen != null and screen.scene_file_path == menu_path


func _notices_in_holder() -> Array:
	var found: Array = []
	for node in ScreenManager._dialog_holder.get_children():
		if node.get("_title_key") == TITLE_KEY:
			found.append(node)
	return found


func _pending_notices() -> Array:
	var found: Array = []
	for node in ScreenManager._pending_notices:
		if node.get("_title_key") == TITLE_KEY:
			found.append(node)
	return found


func test_boot_bar_fills_before_menu() -> void:
	print("\n[CASE] test_boot_bar_fills_before_menu")
	ScreenManager.close_all_dialogs()
	await get_tree().process_frame
	GameState.current = GameState.AppState.BOOT
	SaveManager._recovery_checked = false
	_clear_test_dir()
	SaveManager.set_repository(LocalSaveRepository.new(TEST_PATH))
	SaveManager.load_save()
	SaveManager.mark_guide_page_seen(IntroFilm.SEEN_KEY)
	var fill := 1.0
	var boot := _start_boot(fill)
	var bar := boot.get_node("%ProgressBar") as ProgressBar
	var determinate := not bar.indeterminate
	var max_value := bar.max_value
	var visible_at_start := bar.is_visible_in_tree()
	var start_value := bar.value
	var start_percent: float = boot.start_percent
	# Every value the bar takes, so the last one before the scene change is not missed.
	var values: Array[float] = []
	bar.value_changed.connect(func(value: float) -> void: values.append(value))
	var fade_during_boot := false
	# Frame time the tween counted while Boot was up: the first frame after loading Boot can be
	# long, so wall clock time would be off by it.
	var boot_time := 0.0
	while is_instance_valid(bar) and GameState.current == GameState.AppState.BOOT:
		fade_during_boot = fade_during_boot or ScreenManager._fade.visible
		await get_tree().process_frame
		boot_time += get_process_delta_time()
	var last_value: float = values.back() if not values.is_empty() else 0.0
	var never_back := true
	for i in range(1, values.size()):
		never_back = never_back and values[i] >= values[i - 1]
	var reached := await _wait_main_menu()
	assert_true(reached, "main menu reached after the bar")
	assert_true(determinate, "boot bar shows real progress")
	assert_true(never_back, "boot bar never moves back")
	assert_true(is_equal_approx(last_value, max_value), "boot bar full before the menu")
	assert_true(visible_at_start, "boot bar shown from the start")
	assert_true(is_equal_approx(start_value, start_percent) and is_equal_approx(start_percent, 0.0), "boot bar starts at 0 outside the web build")
	assert_true(boot_time >= fill - 0.05, "menu waits for fill_seconds")
	assert_true(not fade_during_boot, "menu fade waits for boot to finish")


func test_new_player_wakes_in_the_menu() -> void:
	print("\n[CASE] test_new_player_wakes_in_the_menu")
	ScreenManager.close_all_dialogs()
	await get_tree().process_frame
	GameState.current = GameState.AppState.BOOT
	SaveManager._recovery_checked = false
	_clear_test_dir()
	SaveManager.set_repository(LocalSaveRepository.new(TEST_PATH))
	SaveManager.load_save()
	var boot := _start_boot()
	var film: IntroFilm = null
	var deadline := Time.get_ticks_msec() + BOOT_WAIT_MSEC
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		var found := boot.find_children("*", "IntroFilm", true, false)
		if not found.is_empty() and (found[0] as IntroFilm).playing:
			film = found[0]
			break
	assert_true(film != null and GameState.current == GameState.AppState.BOOT, "the film plays before the menu")
	if film == null:
		return
	ScreenManager.show_notice(&"dialog.run_recovered.title", &"dialog.run_recovered.body", {"value": 1})
	for i in 3:
		await get_tree().process_frame
	assert_true(not ScreenManager.has_dialog(), "no notice opens over the film")
	assert_true(not (boot as Control).visible, "the boot screen is out of its way")
	film.show_at(IntroFilm.Timeline.DARK - 0.05)
	assert_true(await _wait_main_menu(), "the menu comes after the film")
	var waking := _waking()
	assert_true(waking != null and IntroFilmWaking.opening(waking.time) < 0.05, "the eyes are still shut when the menu is there")
	if waking != null:
		var press := InputEventKey.new()
		press.keycode = KEY_ENTER
		press.pressed = true
		Input.parse_input_event(press)
		for i in 3:
			await get_tree().process_frame
		assert_true(not get_tree().current_scene.get("_leaving_menu"), "the menu takes no input behind the lids")
		assert_true(not ScreenManager.has_dialog() and not ScreenManager.open_dialog(Control.new()), "nor any dialog before the eyes are open")
		waking.time = IntroFilmWaking.SHARP_AT - 0.05
		for i in 60:
			await get_tree().process_frame
			if _waking() == null:
				break
		assert_true(_waking() == null, "the lids go once the eyes are open")
		for i in 3:
			await get_tree().process_frame
		assert_true(ScreenManager.has_dialog(), "the notice that waited opens then")
		await _check_recovery_key(KEY_KP_ENTER)
		ScreenManager.close_all_dialogs()
	assert_true(not RunLoader.wants_intro_film(), "the film does not come again")


func _waking() -> IntroFilmWaking:
	for node in get_tree().root.get_children():
		if node is IntroFilmWaking and not node.is_queued_for_deletion():
			return node
	return null


func _disk(section: StringName) -> Dictionary:
	var envelope := LocalSaveRepository.new(TEST_PATH).load_data()
	var stored: Dictionary = envelope.get("data", {})
	return stored.get(String(section), {})


func _clear_test_dir() -> void:
	var local := LocalSaveRepository.new(TEST_PATH)
	for file_path in [TEST_PATH, local.path_of(SaveRepository.Source.TEMP),
			local.path_of(SaveRepository.Source.BACKUP), local.corrupt_path(),
			local.corrupt_path(SaveRepository.Source.TEMP), local.corrupt_path(SaveRepository.Source.BACKUP)]:
		if FileAccess.file_exists(file_path):
			DirAccess.remove_absolute(file_path)
	if DirAccess.dir_exists_absolute(TEST_DIR):
		DirAccess.remove_absolute(TEST_DIR)


func _on_run_recovered(_prestige_gain: int) -> void:
	_recovered += 1
