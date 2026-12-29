extends Control
## RunEnd, victory screen and pause menu with fake run data. Press F6: the checks run
## first and print a summary, then click the window once and use the keys:
## 1: RunEnd, defeat at wave 7. 2: RunEnd, survived to wave 34 with a new record.
## 3: victory screen after wave 30. 6: pause menu at wave 12.
## 7: pause menu, Abandon pressed (the dialog names the wave and the prestige; Esc closes it).
## 8: Fortress bar at 25% in PREP without Mithril (Hazard Trial hint). 9: the same with Mithril.

var _passed := 0
var _failed := 0
var _continue_count := 0

@onready var _run_end: Control = $RunEnd
@onready var _victory: VictoryScreen = $VictoryScreen
@onready var _pause: Control = $PauseMenu
@onready var _fortress_bar: Control = $FortressBar

func _ready() -> void:
	EventBus.victory_continue_requested.connect(func() -> void: _continue_count += 1)
	await get_tree().process_frame
	await _run_checks()
	print("test_run_flow_screens: %d passed, %d failed" % [_passed, _failed])
	_only(_run_end)
	_run_end.show_summary(&"FORTRESS_DESTROYED", _defeat(), 340)

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_only(_run_end)
			_run_end.show_summary(&"FORTRESS_DESTROYED", _defeat(), 340)
		KEY_2:
			_only(_run_end)
			_run_end.show_summary(&"FORTRESS_DESTROYED", _survived(), 1210, 33)
		KEY_3:
			_only(_victory)
			_victory.show_stats(_victory_stats())
		KEY_6:
			_only(_pause)
			_pause.set_run_snapshot({"wave_index": 12, "run_elapsed": 125.0})
		KEY_7:
			_only(_pause)
			_pause.set_run_snapshot({"wave_index": 12, "run_elapsed": 125.0, "prestige_gain": 48, "victory_reached": false})
			_pause._abandon.pressed.emit()
		KEY_8:
			_only(_fortress_bar)
			_show_low_fortress_prep(0)
		KEY_9:
			_only(_fortress_bar)
			_show_low_fortress_prep(3)

func _run_checks() -> void:
	_check_run_end()
	await _check_victory()
	_check_fortress_bar()
	await _check_pause()

func _check_run_end() -> void:
	_run_end.show_summary(&"FORTRESS_DESTROYED", _defeat(), 340)
	_expect(_run_end._result.text == UiFormat.tr_fmt(&"run_end.result.defeat", {"wave": 7}), "run end: defeat names the wave it ended on")
	_expect(_run_end._cause_holder.visible and _run_end._cause_text.text == tr(&"run_end.type.fortress_destroyed"), "run end: the defeat reason shows plainly under the result")
	_expect(not _run_end._rank_row.visible and _run_end.get_rank() == "", "run end: a defeat has no rank or record")
	_expect(_run_end._tip.visible and not _run_end._tip_text.text.begins_with("run_end."), "run end: a defeat shows a tactical tip")
	_expect(_run_end._waves.get_value() == "6" and _run_end._time.get_value() == UiFormat.time_mmss(640.0), "run end: waves survived and time show")
	_expect(_run_end._gain_label.text == UiFormat.tr_fmt(&"summary.value.plus", {"value": 12}), "run end: prestige gain shows")
	_expect(_run_end._balance.visible and _run_end._from_balance == 328 and _run_end._to_balance == 340, "run end: the balance rolls from the old one to the new one from the save")
	_expect(_run_end._formula.visible and _run_end._collected.get_value() == UiFormat.tr_fmt(&"run_end.value.collected",
		{"pending": 30, "buffer": 8, "ratio": UiFormat.num(GameConfig.prestige_buffer_ratio * 100.0)}), "run end: collected prestige counts the unfinished wave")

	_run_end.show_summary(&"FORTRESS_DESTROYED", _survived(), 1210, 33)
	_expect(_run_end._result.text == UiFormat.tr_fmt(&"run_end.result.survived", {"wave": 34}), "run end: survived names the wave reached")
	_expect(not _run_end._cause_holder.visible and not _run_end._tip.visible, "run end: survived has no reason and no tip")
	_expect(_run_end._rank_row.visible and _run_end.get_rank() == "S+", "run end: wave 34 ranks S+")
	_expect(_run_end._record_title.text == tr(&"run_end.record.new")
		and _run_end._record_value.text == UiFormat.tr_fmt(&"run_end.record.beaten", {"wave": 33, "old": 29}), "run end: a new record names the old one")
	var kept := _survived()
	kept.merge({"new_record": false}, true)
	_run_end.show_summary(&"FORTRESS_DESTROYED", kept, 1210, 41)
	_expect(_run_end._record_title.text == tr(&"run_end.record.current")
		and _run_end._record_value.text == UiFormat.tr_fmt(&"run_end.record.wave", {"wave": 41}), "run end: without a new record the current best shows")

	for case: Array in [[18, "A+"], [22, "A+"], [23, "S"], [28, "S+"], [38, "SS"], [48, "SSS"], [17, ""]]:
		_expect(RunRank.endless_rank(case[0]) == case[1], "rank: endless wave %d is %s" % [case[0], case[1]])
	for case: Array in [[1320.0, "A"], [1321.0, "B"], [1680.0, "B"], [1681.0, "C"]]:
		_expect(RunRank.victory_rank(case[0]) == case[1], "rank: victory at %d s is %s" % [case[0], case[1]])

## A real click during a run, where GameState takes the focus away from HUD buttons.
func _check_skip_click() -> void:
	var state := GameState.current
	_only(_victory)
	# The run end opening takes every press, and here it still runs from the check before.
	_run_end._finish_intro()
	GameState.current = GameState.AppState.RUN
	_victory.show_stats(_victory_stats())
	_victory._finish_intro()
	await get_tree().process_frame
	await get_tree().process_frame
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = _victory._skip.get_global_rect().get_center()
		click.global_position = click.position
		get_viewport().push_input(click, true)
		await get_tree().process_frame
	_expect(_victory._closing, "victory: a click on |>> during a run closes the screen")
	_victory.close()
	await get_tree().create_timer(0.6, true, false, true).timeout
	GameState.current = state
	_continue_count = 1


func _check_victory() -> void:
	_continue_count = 0
	_victory.show_stats(_victory_stats())
	_expect(_victory.visible and not TimeManager.is_paused, "victory: shows without pausing the game")
	_expect(_victory._time.get_value() == UiFormat.time_mmss(2710.0) and _victory._kills.get_value() == "1320", "victory: time and kills show")
	_expect(_victory.get_rank() == "C", "victory: 45 minutes ranks C")
	_victory._skip.pressed.emit()
	_victory._skip.pressed.emit()
	await _frames(60)
	_expect(_continue_count == 1 and not _victory.visible, "victory: |>> fades out and continues once")
	await _check_skip_click()
	EventBus.run_victory.emit(30, _victory_stats())
	await get_tree().process_frame
	_expect(_victory.visible, "victory: run_victory opens the screen")
	_victory._finish_intro()
	_victory._left = 0.05
	await _frames(90)
	_expect(_continue_count == 2 and not _victory.visible, "victory: closes by itself when the countdown ends")
	EventBus.hidden_victory_shown.emit(_victory_stats())
	await get_tree().process_frame
	_expect(_victory.visible, "victory: the fake one before the hidden boss opens it")
	_victory.close()
	await _frames(60)
	EventBus.run_victory.emit(30, _victory_stats())
	await get_tree().process_frame
	_expect(not _victory.visible and _continue_count == 2, "victory: the fall of the hidden boss brings no second panel")
	_victory._on_run_started()
	_victory.show_stats(_victory_stats())
	TimeManager.request_pause(TimeManager.REASON_USER)
	_victory._left = 0.05
	await _frames(60)
	_expect(_victory.visible, "victory: the countdown holds while the game is paused")
	TimeManager.release_pause(TimeManager.REASON_USER)
	_victory.close()
	await _frames(60)
	# Opened while the HUD is hidden (the Hazard exit cutscene hides it), the screen waits to be seen:
	# laid out hidden, its opening dropped every box off the panel.
	_continue_count = 0
	hide()
	EventBus.run_victory.emit(30, _victory_stats())
	_victory._left = 0.05
	await _frames(40)
	_expect(_victory._open_pending and _continue_count == 0, "victory: under a hidden HUD it waits and does not count down")
	show()
	await get_tree().process_frame
	_expect(not _victory._open_pending, "victory: the opening starts once the HUD shows again")
	await _frames(150)
	var panel := _victory._panel.get_global_rect()
	var inside := true
	for node: Control in [_victory._title, _victory._subtitle, _victory._time, _victory._level, _victory._rank, _victory._skip]:
		inside = inside and panel.grow(1.0).encloses(node.get_global_rect())
	_expect(inside and panel.position.y >= 0.0, "victory: opened after a hidden HUD, every box sits on the panel")
	_victory.close()
	await _frames(60)

func _check_fortress_bar() -> void:
	_show_low_fortress_prep(0)
	_expect(not _fortress_bar._hint_box.visible, "fortress bar: without Mithril there is nothing to say")
	EventBus.mithril_changed.emit(3, 3)
	_expect(_fortress_bar._hint_box.visible and _fortress_bar._hint.text == tr(&"hud.fortress_hint"), "fortress bar: with Mithril the hint says repair")
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	_expect(not _fortress_bar._hint_box.visible and _fortress_bar._bar.is_low, "fortress bar: in combat only the warning stays")
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	EventBus.fortress_hp_changed.emit(900, 1000, 650)
	_expect(not _fortress_bar._hint_box.visible, "fortress bar: no hint once the Fortress is safe")

func _show_low_fortress_prep(mithril: int) -> void:
	EventBus.fortress_hp_changed.emit(240, 1000, -50)
	EventBus.mithril_changed.emit(mithril, 0)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)

func _check_pause() -> void:
	_expect(_pause.find_child("RunInfo") == null, "pause: no wave or time counter above buttons")
	_pause.set_run_snapshot({"wave_index": 12, "run_elapsed": 125.0, "prestige_gain": 48, "victory_reached": false})
	_pause._abandon.pressed.emit()
	_expect(_dialog_has(UiFormat.tr_fmt(&"dialog.abandon.body_run", {"wave": 12})) and _dialog_has("+48"), "pause: Abandon names the wave and the prestige")
	ScreenManager.close_top_dialog()
	await get_tree().process_frame
	_pause.set_run_snapshot({"wave_index": 33, "run_elapsed": 125.0, "prestige_gain": 90, "victory_reached": true})
	_pause._abandon.pressed.emit()
	_expect(_dialog_has(UiFormat.tr_fmt(&"dialog.abandon.body_survived", {"wave": 33})) and _dialog_has("+90"), "pause: Abandon after the victory says survived")
	ScreenManager.close_top_dialog()
	await get_tree().process_frame

func _defeat() -> Dictionary:
	return {"run_result": &"DEFEAT", "wave_index": 7, "waves_cleared": 6, "run_elapsed": 640.0, "run_kills": 182,
		"run_commander_kills": 61, "run_gold_earned": 1450, "run_bosses_defeated": 1, "commander_level": 5,
		"prestige_pending": 30, "wave_prestige_buffer": 8, "start_mult": 1.0, "prestige_gain": 12}

func _survived() -> Dictionary:
	var summary := _defeat()
	summary.merge({"run_result": &"SURVIVED", "wave_index": 34, "waves_cleared": 33, "prestige_gain": 160,
		"new_record": true, "previous_best": 29}, true)
	return summary

func _victory_stats() -> Dictionary:
	return {"waves_cleared": 30, "run_elapsed": 2710.0, "run_kills": 1320, "run_gold_earned": 9800,
		"prestige_pending": 410, "run_bosses_defeated": 6, "commander_level": 12,
		"owned_weapons": [&"sword_base", &"frost"]}

## Frames rather than a timer: a headless run can take one long frame that a timer counts in full.
func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func _only(screen: Control) -> void:
	for s: Control in [_run_end, _victory, _pause, _fortress_bar]:
		s.visible = s == screen

func _value(row: Control) -> String:
	return row._value.text

func _dialog_has(text: String) -> bool:
	for node in ScreenManager.find_children("*", "Label", true, false):
		if (node as Label).text == text:
			return true
	return false

func _expect(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		push_error("test_run_flow_screens FAILED: " + what)
