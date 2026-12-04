extends Control
## First run tutorial with a fake BuildService and a scratch save. Press F6: the checks run first
## and print a summary, then click the window once and use the keys:
## 1: step 1, build the Arrow (next wave button grey). 2: step 2, build the Cannon. 3: both towers
## built, no hint until wave 1 (button ready). 4: step 3, fight. 5: the reminder after waiting.
## 6: Skip from step 2. 7: a run after the tutorial is done (no hint, button ready).
## The checks also cover the encyclopedia pages that open by themselves (GuidePages).
## Nothing here touches the real save.

const TEST_SAVE := "user://test_tutorial_save.json"

## Records what the tutorial asks to build and answers like BuildService.build().
class TutorialFakeBuilds:
	extends Node
	var calls: Array[Array] = []

	func build(slot_id: StringName, type: StringName, _level: int = 1) -> bool:
		calls.append([slot_id, type])
		EventBus.tower_built.emit(slot_id, type)
		return true

## Stands in for BuildService once build_starter() exists.
class TutorialFakeStarterBuilds:
	extends TutorialFakeBuilds

	func build_starter(slot_id: StringName, type: StringName) -> bool:
		return build(slot_id, type)

## Only start_wave, read by the tutorial.
class TutorialFakeRunState:
	extends Node
	var start_wave := 2
var _passed := 0
var _failed := 0
var _steps_done: Array[StringName] = []
var _completed := 0
var _fake := TutorialFakeBuilds.new()

@onready var _hint: TutorialHint = $TutorialHint
@onready var _service: TutorialService = _hint._service
@onready var _button: StartWaveButton = $StartWaveButton

func _ready() -> void:
	_fake.add_to_group(&"build_service")
	add_child(_fake)
	EventBus.tutorial_step_completed.connect(func(step: StringName) -> void: _steps_done.append(step))
	EventBus.tutorial_completed.connect(func() -> void: _completed += 1)
	# The backup too: a missing save is read back from it.
	for path in [TEST_SAVE, TEST_SAVE.get_basename() + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	SaveManager.set_repository(LocalSaveRepository.new(TEST_SAVE))
	SaveManager.load_save()
	await get_tree().process_frame
	await _run_checks()
	print("test_tutorial: %d passed, %d failed" % [_passed, _failed])
	_new_run(false)

func _exit_tree() -> void:
	SaveManager.set_repository(LocalSaveRepository.new())
	SaveManager.load_save()
	for path in [TEST_SAVE, TEST_SAVE.get_basename() + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_new_run(false)
		KEY_2:
			_new_run(false)
			_build(GameConfig.starter_arrow_slot, &"arrow")
		KEY_3:
			_new_run(false)
			_build(GameConfig.starter_arrow_slot, &"arrow")
			_build(GameConfig.starter_cannon_slot, &"cannon")
		KEY_4:
			_new_run(false)
			_build(GameConfig.starter_arrow_slot, &"arrow")
			_build(GameConfig.starter_cannon_slot, &"cannon")
			EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
		KEY_5:
			_new_run(false)
			_service.reminded.emit(_service.step)
		KEY_6:
			_new_run(false)
			_build(GameConfig.starter_arrow_slot, &"arrow")
			_hint._skip.pressed.emit()
		KEY_7:
			_new_run(true)

func _run_checks() -> void:
	# A new profile runs the tutorial.
	_new_run(false)
	_expect(_service.step == TutorialService.BUILD_ARROW and _hint.visible, "tutorial: a new profile starts at the Arrow")
	_expect(_hint._step.text == UiFormat.tr_fmt(&"tutorial.step", {"n": 1, "total": 3}) and _hint._action.text == tr(&"tutorial.build_arrow.action")
		and _hint._where.text == tr(&"tutorial.build_arrow.where"), "tutorial: the hint says step 1 of 3, what to do and where")
	_expect(not _hint._action.text.ends_with(".") and not _hint._where.text.ends_with("."), "tutorial: the hint lines end without a full stop")
	_expect(_visible_chips() == 2, "tutorial: the Arrow step shows the slot wheel key and Tab")
	_expect(_button._lock_reason() == &"hud.start_wave.tutorial", "tutorial: Start wave is grey until both towers stand")

	_build(&"W1", &"barricade")
	_expect(_service.step == TutorialService.BUILD_ARROW, "tutorial: another tower type does not count")
	# An Arrow off its starter slot does not count; the starter slot does.
	_build(&"G_2_2", &"arrow")
	_expect(_service.step == TutorialService.BUILD_ARROW and _steps_done.is_empty(), "tutorial: an Arrow off its starter slot does not count")
	_build(GameConfig.starter_arrow_slot, &"arrow")
	_expect(_service.step == TutorialService.BUILD_CANNON and _steps_done == [TutorialService.BUILD_ARROW], "tutorial: the Arrow on its starter slot moves on to the Cannon")
	_expect(not _flag_saved(), "tutorial: one tower is not enough to finish")
	_build(GameConfig.starter_cannon_slot, &"cannon")
	_expect(_service.step == TutorialService.OFF and not _hint.visible and _flag_saved() and _completed == 1,
		"tutorial: both towers save tutorial_done right away and the hint waits for wave 1")
	_expect(_button._lock_reason() == &"", "tutorial: Start wave is ready once both towers stand")

	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	_expect(_service.step == TutorialService.FIGHT and _hint._action.text == tr(&"tutorial.fight.action"), "tutorial: the wave start shows the fight hint")
	_expect(_visible_chips() == 3 and _dot_color(2) == TutorialHint.DOT_NOW and _dot_color(0) == TutorialHint.DOT_DONE,
		"tutorial: the fight step shows three keys and the last dot is the current one")
	EventBus.enemy_died.emit(&"grunt", 1, 5, 0.0, 0, Vector3.ZERO, &"TOWER", false, false)
	_expect(_service.step == TutorialService.FIGHT, "tutorial: a tower kill does not count")
	EventBus.enemy_died.emit(&"grunt", 1, 0, 0.0, 0, Vector3.ZERO, &"OTHER", true, false)
	_expect(_service.step == TutorialService.FIGHT, "tutorial: a culled enemy does not count")
	EventBus.enemy_died.emit(&"grunt", 1, 5, 0.0, 0, Vector3.ZERO, &"HERO", true, false)
	_expect(_service.step == TutorialService.OFF and not _hint.visible and _steps_done.has(TutorialService.FIGHT),
		"tutorial: one commander kill ends the hints")

	# The next run gets nothing.
	_new_run(true)
	_expect(not _hint.visible and _button._lock_reason() == &"", "tutorial: a run after it is done shows no hint and no lock")

	# Leaving before both towers: the next run starts over.
	_new_run(false)
	_build(GameConfig.starter_arrow_slot, &"arrow")
	_new_run(false)
	_expect(_service.step == TutorialService.BUILD_ARROW and not _flag_saved(), "tutorial: leaving before both towers runs it again")

	# Skip without a free starter build: the hints close for this run, but the flag stays unsaved.
	_build(GameConfig.starter_arrow_slot, &"arrow")
	_fake.calls.clear()
	_hint._skip.pressed.emit()
	_expect(_fake.calls.is_empty() and not _flag_saved() and _service.step == TutorialService.OFF and _button._lock_reason() == &"",
		"tutorial: without build_starter Skip hides the hints and unlocks the wave but does not save tutorial_done")
	_new_run(false)
	_expect(_service.step == TutorialService.BUILD_ARROW, "tutorial: so the next run asks again")

	# Skip with a free starter build: it builds only the missing tower on its slot and saves the flag.
	var starter := TutorialFakeStarterBuilds.new()
	_fake.remove_from_group(&"build_service")
	starter.add_to_group(&"build_service")
	add_child(starter)
	_build(GameConfig.starter_arrow_slot, &"arrow")
	_hint._skip.pressed.emit()
	_expect(starter.calls == [[GameConfig.starter_cannon_slot, &"cannon"]], "tutorial: Skip builds only the missing tower on its slot")
	_expect(_flag_saved() and _service.step == TutorialService.OFF and not _hint.visible, "tutorial: Skip saves tutorial_done and hides the hint")
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	_expect(_service.step == TutorialService.OFF and not _hint.visible, "tutorial: after Skip wave 1 shows no fight hint")
	starter.free()
	_fake.add_to_group(&"build_service")

	# The step sent on tutorial_step_completed is the one of the tower just built.
	_new_run(false)
	_steps_done.clear()
	_build(GameConfig.starter_cannon_slot, &"cannon")
	_expect(_steps_done == [TutorialService.BUILD_CANNON] and _service.step == TutorialService.BUILD_ARROW, "tutorial: a Cannon first is reported as the Cannon step")

	# A run that starts past the first wave has no tutorial.
	var run_state := TutorialFakeRunState.new()
	run_state.add_to_group(&"run_state")
	add_child(run_state)
	_new_run(false)
	_expect(_service.step == TutorialService.OFF, "tutorial: a run from a later start wave skips it")
	run_state.free()

	# The first wave ending without a hit drops the fight hint.
	_new_run(false)
	_build(GameConfig.starter_arrow_slot, &"arrow")
	_build(GameConfig.starter_cannon_slot, &"cannon")
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	_expect(_service.step == TutorialService.OFF, "tutorial: the fight hint ends with the first wave")
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	_expect(_service.step == TutorialService.OFF, "tutorial: and does not come back on wave 2")

	# A build step that waits too long reminds.
	_new_run(false)
	var seconds := GameConfig.tutorial_remind_seconds
	GameConfig.tutorial_remind_seconds = 0.2
	# Headless frames advance the pausable clock slower than the wall clock, so wait on that clock.
	var start := TimeManager.pausable_real_time
	while TimeManager.pausable_real_time - start < 0.4:
		await get_tree().process_frame
	_expect(_hint._remind.visible and _hint.visible, "tutorial: a long wait shows the hint again with a reminder tag")
	GameConfig.tutorial_remind_seconds = seconds
	await _check_guide_pages()

func _check_guide_pages() -> void:
	var guide := GuidePages.new()
	add_child(guide)
	var app_state := GameState.current
	GameState.current = GameState.AppState.RUN
	_new_run(false)
	EventBus.hazard_trial_entered.emit(2, [&"grunt"])
	_expect(guide.queue.size() == 1, "guide: the Hazard Trial page is queued the first time")
	EventBus.hazard_trial_entered.emit(3, [&"grunt"])
	_expect(guide.queue.size() == 1, "guide: the same page is queued once")
	await _frames(3)
	_expect(not guide.is_open(), "guide: it waits while the tutorial asks for its towers")
	_build(GameConfig.starter_arrow_slot, &"arrow")
	_build(GameConfig.starter_cannon_slot, &"cannon")
	await _frames(3)
	_expect(guide.is_open() and TimeManager.is_paused and SaveManager.has_seen_guide_page("encyclopedia.huong_dan_choi/hud.hazard.title"),
		"guide: the page opens, pauses the game and is marked as seen")
	EventBus.weapon_gained.emit(&"frost")
	await _frames(3)
	_expect(guide.queue.size() == 1 and ScreenManager.has_dialog(), "guide: a second page waits for the first to close")
	var first: Control = ScreenManager._dialog_holder.get_child(-1)
	var first_id := first.get_instance_id()
	ScreenManager.close_top_dialog()
	await _until(func() -> bool: return not is_instance_id_valid(first_id) and guide.is_open())
	_expect(guide.is_open() and guide.queue.is_empty(), "guide: the waiting page opens once the first has closed")
	# The pause menu opening on top (focus lost) holds its own pause, which closing the page keeps.
	TimeManager.request_pause(TimeManager.REASON_USER)
	ScreenManager.close_top_dialog()
	await _until(func() -> bool: return not ScreenManager.has_dialog())
	_expect(not guide.is_open() and TimeManager.is_paused, "guide: closing the page keeps the pause menu's pause")
	TimeManager.release_pause(TimeManager.REASON_USER)
	_expect(not TimeManager.is_paused, "guide: closing the last page lets the game run again")
	_expect(not guide.request("encyclopedia.huong_dan_choi", "hud.hazard.title"), "guide: a page seen once never opens by itself again")
	_expect(not guide.request("panel.weapon.title", "weapon.missing.name"), "guide: a page the encyclopedia does not have is ignored")
	EventBus.weapon_gained.emit(&"sword_base")
	_expect(guide.queue.is_empty(), "guide: the starting sword has no page of its own")
	GameState.current = app_state
	guide.free()

## The encyclopedia unpins its sheet before it closes, so wait for the state rather than a count.
func _until(done: Callable, limit := 600) -> void:
	for i in limit:
		if done.call():
			return
		await get_tree().process_frame

func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

## A run start with the flag as it would be in the save.
func _new_run(done: bool) -> void:
	SaveManager.get_section(SaveManager.FLAGS)["tutorial_done"] = done
	SaveManager.save_now()
	_button.tutorial_lock = false
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	EventBus.run_started.emit()

func _visible_chips() -> int:
	return _hint._keys.get_children().filter(func(c: Node) -> bool: return (c as Control).visible).size()

func _dot_color(index: int) -> Color:
	return (_hint._dots.get_child(index).get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color

func _build(slot_id: StringName, type: StringName) -> void:
	EventBus.tower_built.emit(slot_id, type)

## Reads the flag back from disk, so it checks what was written and not only memory.
func _flag_saved() -> bool:
	var repository := LocalSaveRepository.new(TEST_SAVE)
	var envelope := repository.load_data()
	return bool(envelope.get("data", {}).get("flags", {}).get("tutorial_done", false))

func _expect(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		push_error("test_tutorial FAILED: " + what)
