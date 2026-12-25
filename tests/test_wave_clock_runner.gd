extends Node

## The wave clock: opening countdown, timed and early waves, warnings, overlapping waves, the
## conditional and post-boss PREP, and the per-wave straggler clock. The clock is advanced by hand.

const BossWaves := preload("res://tests/boss_waves.gd")

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")

class MemorySaveRepository extends SaveRepository:
	var stored: Dictionary = {}
	func has_data() -> bool: return not stored.is_empty()
	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return stored.duplicate(true)
	func save_data(envelope: Dictionary) -> Error:
		stored = envelope.duplicate(true)
		last_error = OK
		return OK

class QuietRunState extends RunState:
	func end_run(_end_type: StringName = &"DEFEAT") -> void:
		pass

class LockingTutorial extends Node:
	var locked: bool = true
	func is_wave_locked() -> bool:
		return locked

var passes: int = 0
var fails: int = 0

var _started: Array[int] = []
var _cleared: Array[int] = []
var _preps: Array = []
var _available: Array[bool] = []
var _warnings: Array = []
var _victories: Array[int] = []
var _spawned: Array[Enemy] = []

var _rs: RunState
var _gold: GoldManager
var _wm: WaveManager


func _ready() -> void:
	var real_repo := SaveManager.repository
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	_connect_log()
	# These cases cover the per-wave clock; the 5-minute cycle has its own runner.
	var cycle_enabled := GameConfig.wave_cycle_enabled
	GameConfig.wave_cycle_enabled = false

	await test_opening_countdown()
	await test_opening_early_call()
	await test_tutorial_holds_countdown()
	await test_wave_clock_overlaps()
	await test_early_call()
	await test_wave_warning()
	await test_conditional_prep()
	await test_prep_reward_not_repeated()
	await test_overlap_clears_in_order()
	await test_straggler_clock_per_wave()
	await test_boss_wave_and_post_boss_prep()
	await test_victory_drops_queue()
	await test_hazard_offered_after_countdown()
	await test_hazard_once_per_wave_number()
	await test_boss_wave_over_live_wave()
	await test_boss_dies_before_older_wave()
	await test_clock_disabled()

	GameConfig.wave_cycle_enabled = cycle_enabled
	SaveManager.set_repository(real_repo)
	SaveManager.load_save()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _connect_log() -> void:
	EventBus.wave_started.connect(func(w: int, _boss: bool): _started.append(w))
	EventBus.wave_cleared.connect(func(w: int): _cleared.append(w))
	EventBus.prep_started.connect(func(w: int, gain: int, left: float): _preps.append([w, gain, left]))
	EventBus.next_wave_available_changed.connect(func(v: bool): _available.append(v))
	EventBus.wave_warning.connect(func(w: int, s: int): _warnings.append([w, s]))
	EventBus.run_victory.connect(func(w: int, _stats: Dictionary): _victories.append(w))
	EventBus.enemy_spawned.connect(func(e: Node):
		if e is Enemy:
			_spawned.append(e))


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _setup(wave: int = 1, clock: bool = true) -> void:
	_started.clear()
	_cleared.clear()
	_preps.clear()
	_available.clear()
	_warnings.clear()
	_victories.clear()
	_spawned.clear()
	_rs = QuietRunState.new()
	_rs.wave_index = wave
	_rs.waves_cleared = wave - 1
	add_child(_rs)
	_gold = GoldManager.new()
	add_child(_gold)
	_wm = WaveManager.new()
	BossWaves.fix(_wm)
	_wm.wave_clock_enabled = clock
	add_child(_wm)
	# Only the cases move the clock.
	_wm.set_physics_process(false)
	await get_tree().process_frame


func _teardown() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for node in get_tree().get_nodes_in_group(&"enemy"):
		node.free()
	_wm.free()
	_gold.free()
	_rs.free()
	await get_tree().process_frame


func _tick(seconds: float) -> void:
	_wm._tick_clock(seconds)


## Spawns everything still queued and returns the units that came out.
func _spawn_all() -> Array[Enemy]:
	var first: int = _spawned.size()
	while not _wm.spawn_queue.is_empty():
		_wm._spawn_enemy_at(Vector3(14.0 + _spawned.size() * 1.5, 0.0, 0.0))
	return _spawned.slice(first)


## Calls the upcoming wave with `count` grunts instead of its script and spawns them.
func _start_small(count: int) -> Array[Enemy]:
	_wm.spawn_queue.clear()
	for i in range(count):
		_wm.spawn_queue.append(GRUNT_SCENE)
	EventBus.next_wave_requested.emit()
	return _spawn_all()


## Spawns queued units until the boss of the pending boss wave is out.
func _spawn_until_boss() -> void:
	while _wm.wave_state == Enums.WaveState.COMBAT and not _wm.spawn_queue.is_empty():
		_wm._spawn_enemy_at(Vector3(14.0 + _spawned.size() * 1.5, 0.0, 0.0))


func _kill(units: Array) -> void:
	for enemy in units:
		if is_instance_valid(enemy) and not enemy.is_dead:
			enemy.spawn_grace = false
			if enemy.is_boss():
				enemy._on_died()
			else:
				enemy.health.take_damage(DamageInfo.true_damage(999999))


func _wave_length(wave: int) -> float:
	return _wm.get_spawn_duration(wave) + GameConfig.wave_clock_extra


func _expected_warnings(wave: int) -> Array:
	return [[wave, 5], [wave, 4], [wave, 3], [wave, 2], [wave, 1]]


func test_opening_countdown() -> void:
	print("\n[CASE] test_opening_countdown")
	await _setup()
	assert_true(_preps == [[0, 0, GameConfig.opening_countdown]], "The opening PREP carries the countdown")
	assert_true(not _available.is_empty() and _available.back(), "The button is there from the start")
	_tick(GameConfig.opening_countdown - 0.1)
	assert_true(_started.is_empty(), "No wave before the countdown ends")
	_tick(0.1)
	assert_true(_started == [1], "Wave 1 starts once when it ends")
	await _teardown()


func test_opening_early_call() -> void:
	print("\n[CASE] test_opening_early_call")
	await _setup()
	_tick(10.0)
	EventBus.next_wave_requested.emit()
	assert_true(_started == [1], "A press during the countdown starts wave 1 at once")
	await _teardown()


func test_tutorial_holds_countdown() -> void:
	print("\n[CASE] test_tutorial_holds_countdown")
	var tutorial := LockingTutorial.new()
	tutorial.add_to_group(&"tutorial")
	add_child(tutorial)
	await _setup()
	_tick(100.0)
	assert_true(_started.is_empty() and is_equal_approx(_wm.wave_timer, GameConfig.opening_countdown), "The countdown waits for the tutorial")
	tutorial.locked = false
	_tick(GameConfig.opening_countdown - 0.1)
	assert_true(_started.is_empty(), "The whole countdown is left after the unlock")
	_tick(0.1)
	assert_true(_started == [1], "Then wave 1 starts")
	await _teardown()
	tutorial.free()


func test_wave_clock_overlaps() -> void:
	print("\n[CASE] test_wave_clock_overlaps")
	var original := GameConfig.wave_clock_extra
	for extra in [original, 10.0]:
		GameConfig.wave_clock_extra = extra
		await _setup()
		EventBus.next_wave_requested.emit()
		assert_true(is_equal_approx(_wm.wave_timer, _wm.get_spawn_duration(1) + extra), "Wave clock = spawn duration + %s" % extra)
		_wm._spawn_enemy_at(Vector3(14.0, 0.0, 0.0))
		var left: int = _wm.spawn_queue.size()
		_tick(_wave_length(1) - 0.1)
		assert_true(_started == [1], "Wave 2 waits for the clock")
		_tick(0.1)
		assert_true(_started == [1, 2] and _wm.current_wave == 2, "Wave 2 starts with wave 1 units alive")
		assert_true(_spawned[0].spawn_wave == 1, "The earlier unit keeps its wave")
		var labels: Array = _wm._spawn_waves
		assert_true(left > 0 and labels.size() > left and labels.slice(0, left).count(1) == left and labels.slice(left).count(2) == labels.size() - left,
			"Wave 2 queues behind the rest of wave 1")
		await _teardown()
	GameConfig.wave_clock_extra = original


func test_early_call() -> void:
	print("\n[CASE] test_early_call")
	await _setup()
	_start_small(1)
	_available.clear()
	_tick(GameConfig.next_wave_min_age - 0.1)
	EventBus.next_wave_requested.emit()
	assert_true(_available.is_empty() and _started == [1], "No button before the minimum age")
	_tick(0.1)
	_tick(0.1)
	assert_true(_available == [true], "The button appears once at the minimum age")
	EventBus.next_wave_requested.emit()
	EventBus.next_wave_requested.emit()
	assert_true(_started == [1, 2], "Two presses in one frame start one wave")
	assert_true(is_equal_approx(_wm.wave_timer, _wave_length(2)) and _wm.wave_elapsed == 0.0, "The clock starts over")
	assert_true(_available.back() == false, "The button hides")
	_tick(_wave_length(2))
	EventBus.next_wave_requested.emit()
	assert_true(_started == [1, 2, 3], "A press in the frame the clock ran out adds no wave")
	await _teardown()


func test_wave_warning() -> void:
	print("\n[CASE] test_wave_warning")
	await _setup()
	for i in range(int(GameConfig.opening_countdown)):
		_tick(1.0)
	assert_true(_warnings == _expected_warnings(1), "Five warnings in the opening countdown")
	await _teardown()

	await _setup()
	_kill(_start_small(1))
	await get_tree().process_frame
	_warnings.clear()
	assert_true(_wm.wave_state == Enums.WaveState.PREP, "In PREP with the wave clock running")
	for i in range(int(ceil(_wave_length(1))) * 2):
		if _started.size() > 1:
			break
		_tick(0.5)
	assert_true(_warnings == _expected_warnings(2), "Five warnings for the wave clock")
	_warnings.clear()
	_tick(GameConfig.next_wave_min_age)
	EventBus.next_wave_requested.emit()
	assert_true(_started.size() == 3 and _warnings.is_empty(), "A wave called early has no warning")
	await _teardown()

	await _setup(5)
	EventBus.next_wave_requested.emit()
	_spawn_all()
	TimeManager.tick_boss_intro(GameConfig.boss_intro_duration + 0.1)
	_kill(_spawned)
	await get_tree().process_frame
	_warnings.clear()
	for i in range(int(GameConfig.post_boss_prep)):
		_tick(1.0)
	assert_true(_warnings == _expected_warnings(6), "Five warnings in the post-boss PREP")
	await _teardown()


func test_conditional_prep() -> void:
	print("\n[CASE] test_conditional_prep")
	await _setup()
	var units := _start_small(1)
	_tick(_wave_length(1) - 9.0)
	_preps.clear()
	_kill(units)
	await get_tree().process_frame
	assert_true(_wm.wave_state == Enums.WaveState.PREP and _preps.size() == 1, "A clean map starts one PREP")
	assert_true(_preps.size() == 1 and is_equal_approx(_preps[0][2], 9.0), "With the seconds left on the wave clock")
	_tick(9.0)
	assert_true(_started == [1, 2] and _wm.wave_state == Enums.WaveState.COMBAT, "The next wave starts out of PREP")
	await _teardown()

	await _setup()
	units = _start_small(1)
	_tick(_wave_length(1))
	_spawn_all()
	_preps.clear()
	var before: int = _rs.prestige_pending
	_kill(units)
	var after_kills: int = _rs.prestige_pending
	await get_tree().process_frame
	assert_true(_cleared == [1] and _preps.is_empty() and _wm.wave_state == Enums.WaveState.COMBAT, "No PREP while the next wave has units")
	assert_true(after_kills > before and _rs.prestige_pending == after_kills, "No PREP prestige then, only the kills' own")
	await _teardown()


func test_prep_reward_not_repeated() -> void:
	print("\n[CASE] test_prep_reward_not_repeated")
	await _setup()
	var units := _start_small(1)
	_tick(GameConfig.next_wave_min_age)
	_kill(units)
	await get_tree().process_frame
	var pending: int = _rs.prestige_pending
	units = _start_small(1)
	assert_true(_wm.wave_state == Enums.WaveState.COMBAT and _rs.prestige_pending == pending, "Calling the wave ends PREP and keeps its reward")
	_preps.clear()
	_kill(units)
	var buffer: int = _rs.prestige_pending - pending
	await get_tree().process_frame
	var gain := PrestigeCalc.wave_clear_prestige(2)
	assert_true(_preps.size() == 1 and _preps[0][0] == 2 and _preps[0][1] == gain, "A new PREP rewards the new wave")
	assert_true(_rs.prestige_pending - pending == buffer + gain, "Once")
	await _teardown()


func test_overlap_clears_in_order() -> void:
	print("\n[CASE] test_overlap_clears_in_order")
	await _setup()
	var first := _start_small(1)
	_tick(_wave_length(1))
	var second := _spawn_all()
	_preps.clear()
	_kill(second)
	await get_tree().process_frame
	assert_true(_cleared.is_empty() and _preps.is_empty(), "Wave 2 is not cleared while wave 1 lives")
	_kill(first)
	await get_tree().process_frame
	assert_true(_cleared == [1, 2] and _preps.size() == 1, "Then 1 and 2 clear, with one PREP")
	await _teardown()


func test_straggler_clock_per_wave() -> void:
	print("\n[CASE] test_straggler_clock_per_wave")
	await _setup()
	var foreign := GRUNT_SCENE.instantiate() as Enemy
	foreign.in_hazard_room = true
	add_child(foreign)
	var first := _start_small(2)
	var marker := GameConfig.straggler_marker_time
	_wm._update_straggler_clock(marker * 0.5)
	_tick(_wave_length(1))
	assert_true(_wm.straggler_age(2) < 0.0, "No age for a wave still queued")
	var second := _spawn_all()
	_wm._update_straggler_clock(marker * 0.5)
	assert_true(first.all(func(e): return e.straggler_marked) and not second.any(func(e): return e.straggler_marked), "Marker counted from each wave's last spawn")
	_wm._update_straggler_clock(marker * 0.5)
	assert_true(second.all(func(e): return e.straggler_marked), "Then the later wave")
	_wm._update_straggler_clock(GameConfig.frenzy_time - marker * 1.5)
	assert_true(first.all(func(e): return e.is_frenzied) and not second.any(func(e): return e.is_frenzied), "FRENZY per wave")
	_wm._update_straggler_clock(GameConfig.wave_hard_cap - GameConfig.frenzy_time)
	assert_true(first.all(func(e): return e.is_dead) and second.all(func(e): return not e.is_dead), "The hard cap takes only its wave")
	assert_true(not foreign.is_dead and not foreign.is_frenzied and not foreign.straggler_marked, "A Hazard unit is left alone")
	await get_tree().process_frame
	assert_true(_cleared == [1], "Culled units count as dead for the clear")
	await _teardown()


func test_boss_wave_and_post_boss_prep() -> void:
	print("\n[CASE] test_boss_wave_and_post_boss_prep")
	await _setup(5)
	EventBus.next_wave_requested.emit()
	assert_true(_wm.wave_state == Enums.WaveState.COMBAT and _available.back() == false, "Boss wave without the button")
	_spawn_until_boss()
	assert_true(_wm.wave_state == Enums.WaveState.BOSS_INTRO and _available.back() == false, "Boss intro without the button")
	TimeManager.tick_boss_intro(GameConfig.boss_intro_duration + 0.1)
	_available.clear()
	_tick(400.0)
	assert_true(_started == [5] and _available.is_empty(), "A boss wave has no clock and no button")
	_spawn_all()
	var bosses: Array = _spawned.filter(func(e): return e.is_boss())
	_preps.clear()
	_kill(bosses)
	await get_tree().process_frame
	assert_true(_wm.wave_state == Enums.WaveState.BOSS_COMBAT and _preps.is_empty() and _available.is_empty(), "No PREP while escorts live")
	_kill(_spawned)
	await get_tree().process_frame
	assert_true(_preps == [[5, PrestigeCalc.wave_clear_prestige(5), GameConfig.post_boss_prep]], "Post-boss PREP with its timer")
	assert_true(_available == [true], "The button at once")
	_tick(GameConfig.post_boss_prep)
	assert_true(_started == [5, 6], "Wave 6 when it ends")
	await _teardown()


func test_victory_drops_queue() -> void:
	print("\n[CASE] test_victory_drops_queue")
	var original := GameConfig.victory_wave
	GameConfig.victory_wave = 5
	await _setup(5)
	# The victory flow without the hidden boss after it (that one has test_hidden_wave_runner).
	_wm.hidden_boss_id = &""
	EventBus.next_wave_requested.emit()
	_spawn_until_boss()
	TimeManager.tick_boss_intro(GameConfig.boss_intro_duration + 0.1)
	# The escorts all come at once now; a unit still queued stands in for any that has not come yet.
	_wm.spawn_queue.append(_wm.get_enemy_scene(&"grunt"))
	_preps.clear()
	_kill(_spawned.filter(func(e): return e.is_boss()))
	assert_true(_wm.spawn_queue.is_empty() and _spawned.all(func(e): return e.is_dead), "Queue dropped and the rest culled")
	await get_tree().process_frame
	assert_true(_victories == [5], "run_victory once")
	assert_true(_preps.size() == 1 and is_equal_approx(_preps[0][2], GameConfig.post_boss_prep), "Post-boss PREP")
	_tick(GameConfig.post_boss_prep * 2.0)
	assert_true(_started == [5] and is_equal_approx(_wm.wave_timer, GameConfig.post_boss_prep), "The clock stands under the victory screen")
	EventBus.victory_continue_requested.emit()
	_tick(GameConfig.post_boss_prep)
	assert_true(_started == [5, 6], "Then wave 6")
	await _teardown()
	GameConfig.victory_wave = original


func test_hazard_offered_after_countdown() -> void:
	print("\n[CASE] test_hazard_offered_after_countdown")
	await _setup()
	_tick(10.0)
	assert_true(_wm.hazard_trial.event_wave == 0, "No Hazard event during the opening countdown")
	_tick(GameConfig.opening_countdown - 10.0)
	assert_true(_started == [1] and _wm.hazard_trial.event_wave == 0, "Wave 1 is not a boss wave: no Hazard event")
	await _teardown()


func test_hazard_once_per_wave_number() -> void:
	print("\n[CASE] test_hazard_once_per_wave_number")
	await _setup()
	var units := _start_small(1)
	# A finished visit marks the current wave used.
	_rs.hazard_used = true
	_kill(units)
	await get_tree().process_frame
	assert_true(_wm.wave_state == Enums.WaveState.PREP and _wm.current_wave == 1 and _rs.hazard_used,
		"The PREP after wave 1 does not open the room again")
	assert_true(_wm.hazard_trial.entry_refusal() != &"" and not _wm.hazard_trial.enter(), "Entry is refused")
	_tick(GameConfig.next_wave_min_age)
	EventBus.next_wave_requested.emit()
	assert_true(_started == [1, 2] and not _rs.hazard_used, "Wave 2 opens it again")
	await _teardown()


## Wave 4 with one unit alive, then wave 5 (a boss wave) called on top of it.
func _call_boss_over_wave_4() -> Array[Enemy]:
	await _setup(4)
	var older := _start_small(1)
	_tick(GameConfig.next_wave_min_age)
	_preps.clear()
	EventBus.next_wave_requested.emit()
	return older


func test_boss_wave_over_live_wave() -> void:
	print("\n[CASE] test_boss_wave_over_live_wave")
	var older := await _call_boss_over_wave_4()
	_spawn_until_boss()
	assert_true(_wm.wave_state == Enums.WaveState.BOSS_INTRO and _wm.current_wave == 5, "The boss intro starts over wave 4")
	var gold: int = _gold.gold
	_kill(older)
	var paid_at_kill: int = _gold.gold - gold
	await get_tree().process_frame
	assert_true(_cleared == [4] and _preps.is_empty() and _wm.wave_state == Enums.WaveState.BOSS_INTRO,
		"Wave 4 clears in the intro, without a PREP")
	assert_true(_gold.gold - gold == paid_at_kill, "Wave 4 pays no boss gold")
	TimeManager.tick_boss_intro(GameConfig.boss_intro_duration + 0.1)
	_spawn_all()
	gold = _gold.gold
	var boss_gold: int = _wm._boss_gold_amount(5)
	_kill(_spawned.filter(func(e): return e.is_boss()))
	# The boss reward settles at the end of the frame.
	await get_tree().process_frame
	assert_true(_wm._boss_defeated_this_wave, "The boss flag is set for wave 5")
	assert_true(boss_gold > 0 and _gold.gold - gold == boss_gold, "Boss gold is paid the frame the boss dies")
	_kill(_spawned)
	gold = _gold.gold
	await get_tree().process_frame
	assert_true(_cleared == [4, 5] and _preps.size() == 1 and _preps[0][0] == 5, "Then wave 5 clears, with one PREP")
	assert_true(_gold.gold == gold, "Boss gold paid once: the clear pays nothing more")
	await _teardown()


func test_boss_dies_before_older_wave() -> void:
	print("\n[CASE] test_boss_dies_before_older_wave")
	var older := await _call_boss_over_wave_4()
	_spawn_until_boss()
	TimeManager.tick_boss_intro(GameConfig.boss_intro_duration + 0.1)
	_spawn_all()
	var gold: int = _gold.gold
	_kill(_spawned.filter(func(e): return not older.has(e)))
	await get_tree().process_frame
	assert_true(_cleared.is_empty() and _preps.is_empty(), "Nothing clears while wave 4 lives")
	assert_true(_gold.gold - gold >= _wm._boss_gold_amount(5), "The boss and its escort paid the frame they died")
	assert_true(_wm._boss_defeated_this_wave, "The boss flag waits for the clear")
	_kill(older)
	gold = _gold.gold
	await get_tree().process_frame
	assert_true(_cleared == [4, 5] and _preps.size() == 1 and _preps[0][0] == 5, "4 and 5 clear in order, with one PREP")
	assert_true(_gold.gold == gold, "Boss gold paid once, when it died: the clear pays nothing")
	await _teardown()


func test_clock_disabled() -> void:
	print("\n[CASE] test_clock_disabled")
	await _setup(1, false)
	_tick(1000.0)
	assert_true(_started.is_empty() and _preps == [[0, 0, 0.0]], "Nothing starts on its own")
	assert_true(_available.back(), "The button in PREP")
	EventBus.next_wave_requested.emit()
	_tick(1000.0)
	assert_true(_started == [1] and _available.back() == false, "No button in COMBAT")
	await _teardown()
