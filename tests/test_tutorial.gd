extends Control
## The tutorial run with a fake BuildService, a fake RunState and a scratch save. Press F6: the
## checks run first and print a summary, then click the window once and use the keys:
## 1-4: a lesson of the board from its start (basics, speed, market, fortress). 9: a real run (no hint, no
## lock). 0: Skip. The checks also cover the encyclopedia pages that open by themselves (GuidePages).
## Nothing here touches the real save.

const TEST_SAVE := "user://test_tutorial_save.json"

## Stands in for BuildService: only its group is read.
class TutorialFakeBuilds:
	extends Node

## Stands in for RunState: the tutorial reads is_tutorial and start_wave and ends the run.
class TutorialFakeRunState:
	extends Node
	var is_tutorial := true
	var start_wave := 1
	var ended: StringName = &""
	func end_run(end_type: StringName) -> void:
		ended = end_type

var _passed := 0
var _failed := 0
var _steps_done: Array[StringName] = []
var _completed := 0
var _fake := TutorialFakeBuilds.new()
var _run_state := TutorialFakeRunState.new()

@onready var _hint: TutorialHint = $TutorialHint
@onready var _service: TutorialService = _hint._service
@onready var _button: StartWaveButton = $StartWaveButton

func _ready() -> void:
	# The checks read each next step right after the one before is done.
	_service.step_gap = 0.0
	_fake.add_to_group(&"build_service")
	add_child(_fake)
	_run_state.add_to_group(&"run_state")
	add_child(_run_state)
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
	_new_run(true)

func _exit_tree() -> void:
	RunLoader.lesson = &""
	SaveManager.set_repository(LocalSaveRepository.new())
	SaveManager.load_save()
	for path in [TEST_SAVE, TEST_SAVE.get_basename() + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_9:
		_new_run(false)
		return
	if key.keycode == KEY_0:
		_new_run(true)
		_hint._skip.pressed.emit()
	elif key.keycode >= KEY_1 and key.keycode <= KEY_4:
		_new_run(true, TutorialService.LESSONS[key.keycode - KEY_1].id)

## Plays the first lesson up to the given index of its steps.
func _walk_to(index: int) -> void:
	var events: Array[Callable] = [
		func() -> void:
			_build(&"W1", &"arrow")
			EventBus.state_changed.emit(&"COMBAT", GameState.wave_state),
		func() -> void: _hero_kill(),
		func() -> void: EventBus.reward_picked.emit(&"slash", &"ACTIVE", 1),
		func() -> void: EventBus.skill_cast.emit(&"slash", 0, 1, Vector3.ZERO, 1.0),
	]
	for i in mini(index, events.size()):
		events[i].call()

func _hero_kill() -> void:
	EventBus.enemy_died.emit(&"grunt", 1, 5, 0.0, 0, Vector3.ZERO, &"HERO", true, false)

func _run_checks() -> void:
	# The first lesson: build, fight, buy a skill, use it.
	_new_run(true)
	_expect(_service.step == TutorialService.BUILD and _hint.visible, "tutorial: the tutorial run starts at the build step")
	_expect(_hint._step.text == UiFormat.tr_fmt(&"tutorial.step", {"n": 1, "total": 4})
		and _hint._action.text == tr(&"tutorial.build.action"), "tutorial: the hint says step 1, what to do and how")
	_expect(_visible_chips() == 2, "tutorial: the build step shows the click and the slot ring key")
	_expect(_button._lock_reason() == &"hud.start_wave.tutorial", "tutorial: Start wave is grey until a tower stands")
	_expect(not _service.allows(&"move_up") and _service.allows(&"slot_highlight_toggle") and _service.allows(&"pause")
		and _service.holds_clicks(), "tutorial: the build step holds back other keys and clicks outside its place")

	_build(&"W3", &"cannon")
	_expect(_service.step == TutorialService.BUILD and _service.has_tower() and _button._lock_reason() == &"",
		"tutorial: a tower unlocks Start wave and the step waits for the wave")
	_expect(not _flag_saved(), "tutorial: nothing is saved before the end")
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	_expect(_service.step == TutorialService.FIGHT and _steps_done == [TutorialService.BUILD], "tutorial: wave 1 moves on to the fight")
	_expect(_service.allows(&"move_up") and not _service.allows(&"use_scroll") and not _service.holds_clicks(),
		"tutorial: the fight lets the commander move and click to attack")
	EventBus.enemy_died.emit(&"grunt", 1, 5, 0.0, 0, Vector3.ZERO, &"TOWER", false, false)
	EventBus.enemy_died.emit(&"grunt", 1, 0, 0.0, 0, Vector3.ZERO, &"OTHER", true, false)
	_expect(_service.step == TutorialService.FIGHT, "tutorial: a tower kill or a cull does not count")
	_hero_kill()
	_expect(_service.step == TutorialService.SKILL, "tutorial: a commander kill moves on to buying a skill")
	_expect(_dot_color(2) == TutorialHint.DOT_NOW and _dot_color(0) == TutorialHint.DOT_DONE, "tutorial: the bar marks done and current steps")
	EventBus.reward_picked.emit(&"slash", &"ACTIVE", 1)
	_expect(_service.step == TutorialService.USE_SKILL and not _service.holds_clicks(), "tutorial: an active card is used next, aimed anywhere")
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	_expect(_service.is_wave_locked() and _button._lock_reason() != &"", "tutorial: after wave 1 no other wave comes")
	EventBus.skill_cast.emit(&"slash", 0, 1, Vector3.ZERO, 1.0)
	_expect(_service.step == TutorialService.DONE and not _hint.visible, "tutorial: a cast ends the steps on the finish card")
	_expect(not _flag_saved() and _run_state.ended == &"", "tutorial: the finish card waits for its button")
	_service.finish()
	_expect(_flag_saved() and _completed == 1 and _run_state.ended == GameState.TUTORIAL_DONE and _service.step == TutorialService.OFF,
		"tutorial: finishing the first lesson saves tutorial_done and ends the tutorial run")

	# The speed lesson: there and back, then the view key.
	_new_run(true, &"speed")
	_expect(_service.step == TutorialService.SPEED, "speed: the lesson starts at the speed button")
	EventBus.time_scale_changed.emit(1)
	_expect(_service.step == TutorialService.SPEED, "speed: x1 does not count")
	EventBus.time_scale_changed.emit(2)
	_expect(_service.step == TutorialService.SPEED_BACK, "speed: x2 moves on to going back to x1")
	EventBus.time_scale_changed.emit(1)
	_expect(_service.step == TutorialService.CAMERA and not _service.holds_clicks() and _visible_chips() == 1,
		"speed: back at x1 moves on to the view key")
	EventBus.camera_view_changed.emit(CameraRig.VIEW_TOP_DOWN)
	_expect(_service.step == TutorialService.CAMERA, "speed: the top-down view alone does not count")
	EventBus.camera_view_changed.emit(CameraRig.VIEW_THIRD_PERSON)
	_expect(_service.step == TutorialService.CAMERA, "speed: the view behind the commander waits for T again")
	EventBus.camera_view_changed.emit(CameraRig.VIEW_TOP_DOWN)
	_expect(_service.step == TutorialService.DONE, "speed: back to the top-down view ends the lesson")
	_service.finish()
	_expect(not _flag_saved() and SaveManager.is_lesson_done(&"speed"), "speed: a later lesson is saved as done, not as the tutorial")

	# The market lesson: into the quarter, then both stalls.
	_new_run(true, &"market")
	_expect(_service.step == TutorialService.TOWN, "market: the lesson starts on the way to the town")
	EventBus.town_state_changed.emit(true)
	_expect(_service.step == TutorialService.STALLS and _visible_chips() == 1, "market: inside, visit the stalls")
	EventBus.town_stall_requested.emit(TownArea.STALL_SHOP)
	_expect(_service.step == TutorialService.BUY_POTION and _service.holds_stall(TownArea.STALL_SHOP)
		and TutorialService.index_of(_service.step) == TutorialService.index_of(TutorialService.STALLS),
		"market: the open shop runs its parts within the same step and stays open")
	EventBus.supplies_changed.emit(1, 0)
	_expect(_service.step == TutorialService.BUY_SCROLL, "market: then buy the scroll")
	EventBus.supplies_changed.emit(1, 1)
	_expect(_service.step == TutorialService.STALLS and _service.stall_finished(TownArea.STALL_SHOP),
		"market: a stall done goes back to the stalls left")
	EventBus.town_stall_requested.emit(TownArea.STALL_SHOP)
	_expect(_service.step == TutorialService.STALLS, "market: a stall done does not run again")
	EventBus.town_stall_requested.emit(TownArea.STALL_SMITHY)
	_expect(_service.step == TutorialService.REPAIR_SMALL and _visible_chips() == 1, "market: the smithy mends a little worn weapon")
	_service._mark(TutorialService.REPAIR_SMALL)
	_expect(_service.step == TutorialService.REPAIR_BIG, "market: then one worn by more than one Mithril mends")
	_service._mark(TutorialService.REPAIR_BIG)
	_expect(_service.step == TutorialService.REPAIR_BROKEN, "market: then a broken one")
	_service._mark(TutorialService.REPAIR_BROKEN)
	_expect(_service.step == TutorialService.DONE, "market: both stalls done end the lesson")

	# The Fortress lesson: mend it, drink, go back by scroll.
	_new_run(true, &"fortress")
	_expect(_service.step == TutorialService.REPAIR_FORTRESS and _visible_chips() == 1, "fortress: mend the Fortress with Mithril first")
	_service._mark(&"fortress_repaired")
	_expect(_service.step == TutorialService.USE_POTION and _visible_chips() == 1, "fortress: then drink the potion")
	EventBus.town_state_changed.emit(true)
	EventBus.potion_used.emit()
	EventBus.supplies_changed.emit(0, 1)
	_expect(_service.step == TutorialService.USE_SCROLL and _hint._where.text == tr(&"tutorial.use_scroll.where_inside"),
		"fortress: then the scroll, first sent out of the quarter")
	EventBus.town_state_changed.emit(false)
	_expect(_hint._where.text == tr(&"tutorial.use_scroll.where"), "fortress: outside, the hint says to read it")
	EventBus.scroll_travel_arrived.emit()
	_expect(_service.step == TutorialService.DONE and not _hint.visible, "fortress: the recall ends the lesson")

	# Doing a later step early skips it when its turn comes.
	_new_run(true)
	EventBus.reward_picked.emit(&"slash", &"ACTIVE", 1)
	_walk_to(2)
	_expect(_service.step == TutorialService.USE_SKILL, "tutorial: a card bought during the build skips the buying step")

	# A passive card sends the player to the character panel instead of a cast.
	_new_run(true)
	_walk_to(2)
	EventBus.reward_picked.emit(&"kill_streak", &"PASSIVE", 1)
	_expect(_service.step == TutorialService.VIEW_STATS and _hint._step.text == UiFormat.tr_fmt(&"tutorial.step", {"n": 4, "total": 4}),
		"tutorial: a passive card shows the stats step in the place of the cast")
	_service.notice_character_panel_read()
	_expect(_service.step == TutorialService.DONE, "tutorial: closing the character panel ends the steps")

	# Wave 1 cleared by towers alone still moves past the fight.
	_new_run(true)
	_walk_to(1)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	_expect(_service.step == TutorialService.SKILL, "tutorial: wave 1 over without a commander kill moves on")

	# A real run gets nothing.
	_new_run(false)
	_expect(not _hint.visible and _service.step == TutorialService.OFF and _button._lock_reason() == &"",
		"tutorial: a real run shows no hint and no lock")

	# Skip leaves the lesson without saving it.
	_new_run(true)
	_hint._skip.pressed.emit()
	_expect(not _flag_saved() and _run_state.ended == &"ABANDONED" and not _hint.visible,
		"tutorial: Skip ends the run and saves nothing as done")

	# A step that waits too long reminds.
	_new_run(true)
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
	_new_run(true)
	EventBus.weapon_gained.emit(&"burn")
	_expect(guide.queue.size() == 1, "guide: the Burn weapon page is queued the first time")
	EventBus.weapon_gained.emit(&"burn")
	_expect(guide.queue.size() == 1, "guide: the same page is queued once")
	await _frames(3)
	_expect(not guide.is_open(), "guide: it waits while the tutorial asks for its tower")
	_build(&"W1", &"arrow")
	await _frames(3)
	_expect(guide.is_open() and TimeManager.is_paused and SaveManager.has_seen_guide_page("panel.weapon.title/weapon.burn.name"),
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
	_expect(not guide.request("panel.weapon.title", "weapon.burn.name"), "guide: a page seen once never opens by itself again")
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

## A run start: the tutorial run playing a lesson of the board, or a real one.
func _new_run(tutorial: bool, lesson: StringName = &"basics") -> void:
	RunLoader.lesson = lesson if tutorial else &""
	SaveManager.get_section(SaveManager.FLAGS)["tutorial_done"] = false
	SaveManager.save_now()
	_run_state.is_tutorial = tutorial
	_run_state.ended = &""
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
