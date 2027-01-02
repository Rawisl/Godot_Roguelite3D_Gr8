extends Node
## Automated test runner for the sword entrance of the run end and victory screens: the real screens
## play it, and every cue the swords ask for is counted, on a normal opening, on a skip before the
## first impact, between the impacts and after the fall, and with reduced motion.

const RUN_END_SCENE := "res://ui/screens/run_end.tscn"
const VICTORY_SCENE := preload("res://ui/screens/victory_screen.tscn")
const SWORDS := preload("res://ui/screens/parts/result_swords.gd")
const LEFT := &"result_clash_left"
const RIGHT := &"result_clash_right"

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

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes := 0
var fails := 0
var _cues := []
var _continued := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	GameState.settings_path = "user://_test_result_screens.cfg"
	GameConfig.online_enabled = false
	GameConfig.hazard_exit_cinematic = false
	SaveManager.set_repository(MemorySave.new())
	SaveManager.load_save()
	EventBus.victory_continue_requested.connect(func() -> void: _continued += 1)
	var reduced: Variant = GameState.get_setting(&"reduced_motion", false)
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", false)
	# The root is still adding this runner. It stays while the screens change around it.
	await get_tree().process_frame
	get_tree().set_current_scene(null)
	await _test_loss_plays_through()
	await _test_loss_skipped(0.0, "before the first impact")
	await _test_loss_skipped(SWORDS.FIRST + 0.1, "between the impacts")
	await _test_loss_skipped(SWORDS.FALL + 0.1, "after the fall starts")
	await _test_endless_end()
	await _test_victory()
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", true)
	await _test_loss_reduced_motion()
	await _test_victory(" with reduced motion")
	await _test_next_map_button()
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", reduced)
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


func _test_loss_plays_through() -> void:
	var screen := await _open_run_end(false)
	var swords := await _swords_started(screen)
	await _seconds(SWORDS.END + 0.3)
	_check(_cues == [LEFT, RIGHT, SWORDS.DEFEAT_CUE], "a loss hears the left impact, the right impact, then the defeat cue once")
	await _intro_done(screen)
	_check(not screen._intro_running and swords._time == SWORDS.END, "and the opening ends with the crest at rest")


func _test_loss_skipped(at: float, when: String) -> void:
	var screen := await _open_run_end(false)
	var swords := await _swords_started(screen)
	while swords._time < at:
		await get_tree().process_frame
	var heard := _cues.duplicate()
	_press_key()
	await get_tree().process_frame
	_check(not screen._intro_running and screen._play_again.has_focus(), "a skip %s brings the buttons at once" % when)
	await _seconds(SWORDS.END + 0.3)
	_check(_cues.count(SWORDS.DEFEAT_CUE) == 1, "a loss skipped %s hears the defeat cue once" % when)
	var after := _cues.slice(heard.size())
	_check(not after.has(LEFT) and not after.has(RIGHT), "and no impact after the skip %s" % when)


func _test_endless_end() -> void:
	var screen := await _open_run_end(true)
	await _swords_started(screen)
	await _seconds(SWORDS.END + 0.3)
	_check(_cues == [LEFT, RIGHT], "the end of an endless run keeps both swords and has no defeat cue")
	await _intro_done(screen)


func _test_victory(label := "") -> void:
	GameConfig.victory_panel_time = 0.6
	var layer := CanvasLayer.new()
	add_child(layer)
	var screen: Control = VICTORY_SCENE.instantiate()
	layer.add_child(screen)
	await get_tree().process_frame
	_cues.clear()
	_continued = 0
	screen._swords.cue_played.connect(func(id: StringName) -> void: _cues.append(id))
	screen.show_stats({"run_elapsed": 1260.0, "prestige_pending": 410, "run_kills": 1320, "commander_level": 12})
	await _intro_done(screen)
	var expected := [] if label != "" else [LEFT, RIGHT]
	await _seconds(0.2 if label != "" else SWORDS.END)
	_check(_cues == expected, "the victory has no defeat cue from the swords%s" % label)
	for frame in 600:
		if _continued > 0:
			break
		await get_tree().process_frame
	_check(_continued == 1, "the victory countdown still sends the run on%s" % label)
	layer.queue_free()


func _test_loss_reduced_motion() -> void:
	var screen := await _open_run_end(false)
	var swords := await _swords_started(screen)
	_check(swords._time == SWORDS.END and _cues == [SWORDS.DEFEAT_CUE], "with reduced motion the crest rests at once and the defeat cue plays once")
	await _intro_done(screen)
	await _seconds(0.3)
	_check(_cues == [SWORDS.DEFEAT_CUE] and screen._play_again.has_focus(), "and the buttons come with no impact")


## Only a won map of the campaign with an open map after it offers the next one, on PC and on the phone.
func _test_next_map_button() -> void:
	var flags := SaveManager.get_section(SaveManager.FLAGS)
	flags["campaign_done"] = true
	for mode: StringName in [&"campaign", &"cave", &"inferno"]:
		var screen := await _open_result(mode, GameState.VICTORY)
		_check(screen._next.visible and screen._primary() == screen._next and screen._play_again.visible,
				"a won %s offers the next map first and Play again still" % mode)
		_check(screen._next.has_focus(), "and it has the focus after the opening of %s" % mode)
	for row: Array in [[&"dark_point", GameState.VICTORY], [&"endless", GameState.VICTORY], [&"nightmare", GameState.VICTORY],
			[&"campaign", &"FORTRESS_DESTROYED"], [&"campaign", &"ABANDONED"]]:
		var screen := await _open_result(row[0], row[1])
		_check(not screen._next.visible and screen._play_again.has_focus(), "%s ending in %s has no next map" % row)
	var together := await _open_result(&"campaign", GameState.VICTORY, true)
	_check(not together._next.visible and together._play_again.has_focus(), "a map won with others has no next map, which would start a run alone")
	flags["campaign_done"] = false
	var locked := await _open_result(&"campaign", GameState.VICTORY)
	_check(not locked._next.visible and locked._play_again.has_focus(), "no button while the next map is still locked")
	flags["campaign_done"] = true
	var was_phone := PhoneInput.enabled
	for phone in [false, true]:
		PhoneInput.enabled = phone
		var screen := await _open_result(&"campaign", GameState.VICTORY)
		var panel: Control = screen._panel
		var cut := ""
		for button: Button in screen._buttons():
			if not panel.get_global_rect().encloses(button.get_global_rect()) or button.size.x < button.get_minimum_size().x:
				cut += " " + button.name
		_check(screen._next.visible and cut == "" and is_equal_approx(panel.size.x, panel.custom_minimum_size.x)
				and get_viewport().get_visible_rect().encloses(panel.get_global_rect()),
				"four buttons fit the %s panel at %d px%s" % ["phone" if phone else "PC", int(panel.size.x), cut])
	PhoneInput.enabled = was_phone
	flags["campaign_done"] = false


## The run end screen of a run of this mode, its opening played out.
func _open_result(mode: StringName, end_type: StringName, is_coop := false) -> Control:
	var won := end_type == GameState.VICTORY
	GameState.current = GameState.AppState.RUN_END
	GameState.last_run_end_type = end_type
	GameState.last_run_summary = {"mode": mode, "run_result": &"SURVIVED" if won else &"DEFEAT", "victory_reached": won,
		"wave_index": 18 if won else 7, "waves_cleared": 18 if won else 6, "run_elapsed": 640.0, "run_kills": 182,
		"commander_level": 5, "prestige_pending": 30, "wave_prestige_buffer": 8, "start_mult": 1.0, "prestige_gain": 12, "coop": is_coop}
	get_tree().change_scene_to_file(RUN_END_SCENE)
	await get_tree().scene_changed
	var screen := get_tree().current_scene as Control
	# The opening starts some frames after the scene and gives the focus when it ends.
	for frame in 1200:
		if get_viewport().gui_get_focus_owner() != null:
			break
		await get_tree().process_frame
	return screen


## The run end screen after a lost run, or after an endless run that passed the victory.
func _open_run_end(survived: bool) -> Control:
	GameState.current = GameState.AppState.RUN_END
	GameState.last_run_end_type = &"FORTRESS_DESTROYED"
	GameState.last_run_summary = {"run_result": &"SURVIVED" if survived else &"DEFEAT",
		"victory_reached": survived, "wave_index": 34 if survived else 7, "waves_cleared": 33 if survived else 6,
		"run_elapsed": 640.0, "run_kills": 182, "commander_level": 5, "prestige_pending": 30,
		"wave_prestige_buffer": 8, "start_wave": 1, "start_mult": 1.0, "prestige_gain": 12}
	get_tree().change_scene_to_file(RUN_END_SCENE)
	await get_tree().scene_changed
	var screen := get_tree().current_scene as Control
	_cues.clear()
	screen._swords.cue_played.connect(func(id: StringName) -> void: _cues.append(id))
	return screen


func _swords_started(screen: Control) -> SWORDS:
	var swords: SWORDS = screen._swords
	for frame in 600:
		if swords.visible:
			break
		await get_tree().process_frame
	_check(swords.visible, "the swords start")
	return swords


func _intro_done(screen: Control) -> void:
	for frame in 1200:
		if not screen._intro_running:
			return
		await get_tree().process_frame


func _seconds(time: float) -> void:
	await get_tree().create_timer(time, true, false, true).timeout


func _press_key() -> void:
	var press := InputEventKey.new()
	press.keycode = KEY_SPACE
	press.pressed = true
	get_viewport().push_input(press)
