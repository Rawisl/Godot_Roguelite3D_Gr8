extends Node
## A campaign map on the HUD and at the end of the run: a bar in the place of the wave number, a clock that only
## comes out in PREP, and a summary without waves or records. The other modes keep theirs.

const COUNTER := preload("res://ui/hud/parts/wave_counter.tscn")
const BUTTON := preload("res://ui/hud/parts/start_wave_button.tscn")
const DECK := preload("res://ui/hud/parts/wave_deck.tscn")
const RUN_END := preload("res://ui/screens/run_end.tscn")
const MemorySave := preload("res://tests/memory_save.gd")


class QuietRunState extends RunState:
	func _ready() -> void:
		add_to_group(&"run_state")


var passes := 0
var fails := 0
var _rs: RunState
var _counter: Control
var _clock: WaveClock
var _bar: WaveProgress


func _ready() -> void:
	MemorySave.use()
	test_maps()
	for id: StringName in [GameModeData.CAMPAIGN, GameModeData.CAVE, GameModeData.INFERNO, GameModeData.DARK_POINT]:
		await test_bar(id)
	await test_clock_slides()
	await test_skip_button()
	await test_other_modes_keep_the_number()
	await test_deck_names_no_wave()
	await test_summary()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % what)
	else:
		fails += 1
		printerr("  [FAIL] %s" % what)


func _setup(mode_id: StringName) -> void:
	_rs = QuietRunState.new()
	_rs.mode = GameModeData.load_mode(mode_id)
	add_child(_rs)
	_counter = COUNTER.instantiate()
	add_child(_counter)
	_clock = _counter.get_node(^"Clock") as WaveClock
	_clock.set_process(false)
	_bar = _counter.get_node(^"%Progress") as WaveProgress
	EventBus.run_started.emit()
	await get_tree().process_frame


func _teardown() -> void:
	_counter.free()
	_rs.free()


func test_maps() -> void:
	var maps := [GameModeData.CAMPAIGN, GameModeData.CAVE, GameModeData.INFERNO, GameModeData.DARK_POINT, GameModeData.ENDLESS, GameModeData.NIGHTMARE].filter(
			func(id: StringName) -> bool: return GameModeData.load_mode(id).campaign_map)
	assert_true(maps == [GameModeData.CAMPAIGN, GameModeData.CAVE, GameModeData.INFERNO, GameModeData.DARK_POINT], "the four maps of the campaign are campaign maps: %s" % [maps])


func test_bar(mode_id: StringName) -> void:
	print("\n[CASE] the bar on %s" % mode_id)
	await _setup(mode_id)
	var waves := float(GameConfig.victory_wave)
	EventBus.wave_started.emit(1, false)
	assert_true(_bar.is_visible_in_tree() and not (_counter.get_node(^"%Wave") as Label).visible, "a bar and no wave number")
	assert_true(not (_counter.get_node(^"%Skull") as Control).visible, "and no skull in the plate")
	assert_true(is_zero_approx(_bar.target), "empty as the first wave starts")
	EventBus.enemy_count_changed.emit(4, 1, 10)
	assert_true(is_equal_approx(_bar.target, 0.5 / waves), "half the wave down fills half its share")
	EventBus.enemy_count_changed.emit(8, 1, 10)
	assert_true(is_equal_approx(_bar.target, 0.5 / waves), "it never goes back")
	EventBus.wave_cleared.emit(1)
	assert_true(is_equal_approx(_bar.target, 1.0 / waves), "a cleared wave is a whole share")
	EventBus.wave_started.emit(3, true)
	EventBus.boss_hp_changed.emit(600, 400, &"ARMORED")
	EventBus.enemy_count_changed.emit(1, 0, 10)
	assert_true(is_equal_approx(_bar.target, 2.0 / waves), "the units beside a boss do not fill it")
	EventBus.boss_hp_changed.emit(0, 250, &"EXPOSED")
	assert_true(is_equal_approx(_bar.target, 2.75 / waves), "the boss's health does")
	EventBus.wave_cleared.emit(GameConfig.victory_wave)
	assert_true(is_equal_approx(_bar.target, 1.0), "the last wave fills it")
	assert_true(_bar.marks().size() == 1 and is_equal_approx(_bar.marks()[0], 2.0 / waves), "one skull, where the boss of wave 3 was met")
	EventBus.wave_started.emit(GameConfig.victory_wave, true)
	EventBus.wave_started.emit(GameConfig.victory_wave, true)
	assert_true(_bar.marks().size() == 2, "and one for the last boss, not two")
	assert_true(not _bar.is_corrupt(), "the bar is still sound")
	EventBus.hidden_wave_started.emit(0.3)
	assert_true(_bar.visible and not (_counter.get_node(^"%Wave") as Label).visible, "the hidden boss shows no wave line")
	assert_true(_bar.is_corrupt() and _bar.is_noisy(), "the bar breaks up")
	_bar._process(0.4)
	assert_true(_bar.is_corrupt() and not _bar.is_noisy(), "then it stands red")
	EventBus.run_started.emit()
	assert_true(is_zero_approx(_bar.target) and _bar.visible and _bar.marks().is_empty() and not _bar.is_corrupt(), "a new run starts empty")
	_teardown()


func test_clock_slides() -> void:
	print("\n[CASE] the clock slides out in PREP only")
	await _setup(GameModeData.CAMPAIGN)
	var up := _clock.position.y
	assert_true(not _clock.visible and up + _clock.size.y < _counter.size.y, "tucked away behind the plate")
	_clock.show_time(40, false)
	assert_true(not _clock.visible, "no time while a wave runs")
	var pulses: int = _counter.get(&"pulse_count")
	EventBus.wave_warning.emit(2, 3)
	assert_true(_counter.get(&"pulse_count") == pulses, "and no warning flash round a clock that is not there")
	_clock.show_time(30, true)
	await _wait(_clock.slide_time + 0.1)
	assert_true(_clock.is_out() and _clock.position.y >= _counter.size.y and _text() == "00:30", "PREP slides it down under the plate with its time (%s)" % _text())
	EventBus.wave_warning.emit(2, 3)
	assert_true(_counter.get(&"pulse_count") == pulses + 1, "the end of a PREP flashes")
	_clock.show_time(29, true)
	assert_true(_text() == "00:29", "it counts")
	_clock.show_time(65, false)
	assert_true(not _clock.is_out(), "the wave starts: it goes back up")
	await _wait(_clock.slide_time + 0.1)
	assert_true(not _clock.visible and is_equal_approx(_clock.position.y, up), "and is gone behind the plate")
	_teardown()


func test_skip_button() -> void:
	print("\n[CASE] the skip button in the plate")
	for id: StringName in [GameModeData.CAMPAIGN, GameModeData.ENDLESS]:
		var button := BUTTON.instantiate() as StartWaveButton
		add_child(button)
		await _setup(id)
		await get_tree().process_frame
		var seated := id == GameModeData.CAMPAIGN
		assert_true(_counter.is_ancestor_of(button) == seated, "%s: the button is %s the plate" % [id, "in" if seated else "beside"])
		EventBus.next_wave_available_changed.emit(false)
		assert_true(button.visible == seated and button.disabled, "nothing to skip: %s" % ("grey in its place" if seated else "hidden"))
		EventBus.next_wave_available_changed.emit(true)
		assert_true(button.is_visible_in_tree() and not button.disabled, "in PREP it can be pressed")
		var asked := [0]
		var on_ask := func() -> void: asked[0] += 1
		EventBus.next_wave_requested.connect(on_ask)
		for down: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = button.get_global_rect().get_center()
			click.global_position = click.position
			get_viewport().push_input(click, true)
		EventBus.next_wave_requested.disconnect(on_ask)
		assert_true(asked[0] == 1 and button.disabled, "a click on it calls the next wave, once")
		if seated:
			var box := button.get_global_rect()
			assert_true(_counter.get_global_rect().encloses(box) and box.size.x > 40.0 and box.end.x <= _bar.global_position.x, "it lies inside the plate, left of the bar (%s)" % box)
		else:
			button.free()
		_teardown()


func test_other_modes_keep_the_number() -> void:
	for id: StringName in [GameModeData.ENDLESS, GameModeData.NIGHTMARE]:
		print("\n[CASE] %s keeps its wave number and its clock" % id)
		await _setup(id)
		EventBus.wave_started.emit(4, false)
		assert_true(not _bar.visible and (_counter.get_node(^"%Wave") as Label).text.contains("4"), "the number is shown")
		assert_true((_counter.get_node(^"%Skull") as Control).visible, "with its skull")
		_clock.show_time(40, false)
		assert_true(_clock.is_out() and _text() == "00:40", "the clock runs in combat too")
		EventBus.hidden_wave_started.emit(0.01)
		assert_true((_counter.get_node(^"%Wave") as Label).text == tr(&"hud.wave_hidden"), "the hidden boss keeps its line")
		_teardown()


func test_deck_names_no_wave() -> void:
	print("\n[CASE] the wave deck")
	for id: StringName in [GameModeData.CAMPAIGN, GameModeData.ENDLESS]:
		await _setup(id)
		var deck := DECK.instantiate() as WaveDeck
		add_child(deck)
		EventBus.wave_preview_ready.emit(4, {&"grunt": 6, &"archer": 2}, false, &"swift")
		EventBus.wave_started.emit(4, false)
		await _wait(0.2)
		var campaign := id == GameModeData.CAMPAIGN
		var titles := deck._show.get_children().filter(func(node: Node) -> bool: return node is Label)
		assert_true(titles.is_empty() == campaign, "%s: the draw is %s" % [id, "not titled" if campaign else "titled with its wave"])
		var curse: Array = deck.list_rows().back()
		assert_true((curse[1] == "") == campaign, "%s: the curse card names %s wave (%s)" % [id, "no" if campaign else "its", curse])
		deck.skip_draw()
		await _wait(0.8)
		assert_true(not deck.is_drawing() and deck.is_shown() and deck.held_count() == 3, "%s: the cards land in the deck" % id)
		deck.free()
		_teardown()


func test_summary() -> void:
	for case: Array in [[GameModeData.CAMPAIGN, GameState.VICTORY], [GameModeData.CAVE, &"FORTRESS_DESTROYED"], [GameModeData.ENDLESS, &"ABANDONED"],
			[GameModeData.NIGHTMARE, GameState.VICTORY]]:
		var mode: StringName = case[0]
		var won: bool = case[1] == GameState.VICTORY
		var lost: bool = case[1] == &"FORTRESS_DESTROYED"
		var screen := RUN_END.instantiate() as Control
		add_child(screen)
		screen.call(&"show_summary", case[1], {"run_result": &"DEFEAT" if lost else &"SURVIVED", "mode": mode, "wave_index": 18, "waves_cleared": 18,
				"run_elapsed": 700.0, "new_record": true}, 100, 18)
		await get_tree().process_frame
		var shown := func(path: String) -> bool: return (screen.get_node("%" + path) as Control).is_visible_in_tree()
		var campaign := GameModeData.load_mode(mode).campaign_map
		var waves := ["HeroLabel", "HeroWave", "WavesTile", "Divider1"].map(shown)
		assert_true(waves == [not campaign, not campaign, not campaign, not campaign], "%s, %s: the waves are %s %s" % [mode, case[1], "left out" if campaign else "shown", waves])
		assert_true(shown.call("Record") == (not campaign and not lost), "the record is %s" % ("left out" if campaign else "shown"))
		assert_true(shown.call("Rank") == (won or not campaign), "the rank of a win stays")
		assert_true(shown.call("TimeTile") and shown.call("KillsTile") and shown.call("LevelTile"), "time, kills and level stay")
		screen.free()


func _text() -> String:
	return (_clock.get_node(^"%Minutes") as Label).text + (_clock.get_node(^"%Seconds") as Label).text


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout
