extends Node

## Wave flow without a summary step: a cleared wave goes straight to PREP, waves are cleared in
## order, and the next wave starts from next_wave_requested.

const BossWaves := preload("res://tests/boss_waves.gd")

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const KILL_GOLD := 10.0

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

var passes: int = 0
var fails: int = 0

# Event log of the current case, in emission order.
var _events: Array = []
var _spawned: Array[Enemy] = []

var _rs: RunState
var _gold: GoldManager
var _wm: WaveManager


func _ready() -> void:
	var real_repo := SaveManager.repository
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	_connect_log()

	await test_clear_goes_to_prep()
	await test_wave_cleared_and_prep_reward()
	await test_wave_gold_paid_at_clear()
	await test_spawn_wave_labels()
	await test_next_wave_button()
	await test_sequential_clear()
	await test_foreign_units_do_not_block()
	await test_same_frame_loss()
	await test_boss_wave()
	await test_victory_wave()
	await test_opening_prep()

	SaveManager.set_repository(real_repo)
	SaveManager.load_save()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _connect_log() -> void:
	EventBus.state_changed.connect(func(s: StringName, _old: StringName): _events.append(["state", s]))
	EventBus.wave_started.connect(func(w: int, boss: bool): _events.append(["started", w, boss]))
	EventBus.wave_cleared.connect(func(w: int): _events.append(["cleared", w]))
	EventBus.prep_started.connect(func(w: int, gain: int, _left: float): _events.append(["prep", w, gain]))
	EventBus.next_wave_available_changed.connect(func(v: bool): _events.append(["available", v]))
	EventBus.run_victory.connect(func(w: int, _stats: Dictionary): _events.append(["victory", w]))
	EventBus.enemy_died.connect(func(_t: StringName, _w: int, _g: int, _x: float, _m: int, _p: Vector3, killer: StringName, _c: bool, _h: bool): _events.append(["died", killer == &"OTHER"]))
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


func _of(kind: String) -> Array:
	return _events.filter(func(e): return e[0] == kind)


func _states() -> Array:
	return _of("state").map(func(e): return e[1])


func _setup(wave: int = 1) -> void:
	_events.clear()
	_spawned.clear()
	_rs = QuietRunState.new()
	_rs.wave_index = wave
	_rs.waves_cleared = wave - 1
	add_child(_rs)
	_gold = GoldManager.new()
	add_child(_gold)
	_wm = WaveManager.new()
	BossWaves.fix(_wm)
	# These cases drive every wave by request; the clock has its own runner.
	_wm.wave_clock_enabled = false
	add_child(_wm)
	# GoldManager resets and the opening PREP is announced deferred.
	await get_tree().process_frame


func _teardown() -> void:
	# Let the units finish their navigation setup before they are freed.
	await get_tree().physics_frame
	await get_tree().physics_frame
	for node in get_tree().get_nodes_in_group(&"enemy"):
		node.free()
	_wm.free()
	_gold.free()
	_rs.free()
	await get_tree().process_frame


## Spawns everything still queued right away.
func _spawn_all() -> void:
	while not _wm.spawn_queue.is_empty():
		_wm._spawn_enemy_at(Vector3(14.0 + _spawned.size() * 1.5, 0.0, 0.0))


## Starts the current wave from PREP with `count` grunts instead of its script.
func _start_small(count: int) -> void:
	_wm.spawn_queue.clear()
	_wm._spawn_waves.clear()
	for i in range(count):
		_wm.spawn_queue.append(GRUNT_SCENE)
	EventBus.next_wave_requested.emit()
	_spawn_all()


func _kill(units: Array) -> void:
	for enemy in units:
		if is_instance_valid(enemy) and not enemy.is_dead:
			enemy.spawn_grace = false
			enemy.health.take_damage(DamageInfo.true_damage(999999))


func test_clear_goes_to_prep() -> void:
	print("\n[CASE] test_clear_goes_to_prep")
	await _setup()
	_wm.get_xp_tracker().pending_picks = 2
	_start_small(2)
	_events.clear()
	_kill(_spawned)
	await get_tree().process_frame
	assert_true(_wm.wave_state == Enums.WaveState.PREP, "Cleared wave goes to PREP")
	assert_true(_states() == [&"PREP"], "PREP is the only state announced, no summary or reward pick")
	await _teardown()


func test_wave_cleared_and_prep_reward() -> void:
	print("\n[CASE] test_wave_cleared_and_prep_reward")
	await _setup()
	_start_small(2)
	_events.clear()
	var before: int = _rs.prestige_pending
	_kill(_spawned)
	var kill_prestige: int = _rs.prestige_pending - before
	await get_tree().process_frame
	var gain := PrestigeCalc.wave_clear_prestige(1)
	assert_true(_of("cleared") == [["cleared", 1]], "wave_cleared(1) once")
	assert_true(_rs.waves_cleared == 1, "waves_cleared is 1")
	assert_true(_of("prep") == [["prep", 1, gain]], "prep_started carries the completion prestige")
	assert_true(_events.find(["state", &"PREP"]) < _events.find(["prep", 1, gain]), "prep_started follows the PREP state")
	assert_true(_rs.prestige_pending - before == kill_prestige + gain, "prestige_pending grows by the kills' prestige and the PREP reward")
	await _teardown()


func test_wave_gold_paid_at_clear() -> void:
	print("\n[CASE] test_wave_gold_paid_at_clear")
	await _setup()
	_rs.gold_pct_meta = 0.15
	_start_small(2)
	var start := _gold.gold
	EventBus.enemy_died.emit(&"grunt", 1, int(round(KILL_GOLD)), 0.0, 0, Vector3.ZERO, &"TOWER", false, false)
	await get_tree().process_frame
	assert_true(_gold.gold == start, "A listener of enemy_died pays nothing: the unit pays itself")
	var expected: float = 0.0
	for e in _spawned:
		expected += GameConfig.wave_rewards.get_kill_gold(e.data.gold_reward, e.spawn_wave, e.hit_by_commander) * e.reward_scale.x
	_kill(_spawned)
	var paid: int = _gold.gold - start
	assert_true(paid == WaveRewardTable.floor_gold(expected * 1.15), "Kill gold with the gold bonus is paid the frame the units die")
	await get_tree().process_frame
	assert_true(_gold.gold - start == paid, "The clear pays no wave gold")
	await _teardown()


func test_spawn_wave_labels() -> void:
	print("\n[CASE] test_spawn_wave_labels")
	await _setup(3)
	EventBus.next_wave_requested.emit()
	_spawn_all()
	assert_true(not _spawned.is_empty() and _spawned.all(func(e): return e.spawn_wave == 3), "Every unit carries the wave of its queue entry")
	_spawned.clear()
	_wm.spawn_queue.append(GRUNT_SCENE)
	_spawn_all()
	assert_true(_spawned.size() == 1 and _spawned[0].spawn_wave == 3, "An unlabelled queue entry takes the running wave")
	await _teardown()


func test_next_wave_button() -> void:
	print("\n[CASE] test_next_wave_button")
	await _setup()
	assert_true(_of("available").back() == ["available", true], "Button available in the opening PREP")
	_events.clear()
	_start_small(1)
	assert_true(_of("available") == [["available", false]], "Button hidden when the wave starts")
	assert_true(_events.find(["started", 1, false]) < _events.find(["available", false]), "Hidden after wave_started")
	EventBus.next_wave_requested.emit()
	assert_true(_of("started").size() == 1, "A request during COMBAT is refused")
	_events.clear()
	_kill(_spawned)
	await get_tree().process_frame
	assert_true(_of("available") == [["available", true]], "Button back in PREP")
	_events.clear()
	EventBus.next_wave_requested.emit()
	EventBus.next_wave_requested.emit()
	assert_true(_of("started") == [["started", 2, false]], "Two presses start one wave")
	await _teardown()


func test_sequential_clear() -> void:
	print("\n[CASE] test_sequential_clear")
	await _setup()
	_start_small(1)
	var first: Array[Enemy] = _spawned.duplicate()
	_spawned.clear()
	_wm.current_wave = 2
	_wm._build_spawn_queue_for_wave(2)
	_wm.start_combat()
	_spawn_all()
	var second: Array[Enemy] = _spawned.duplicate()
	assert_true(_wm.enemies_alive == first.size() + second.size(), "The count keeps the earlier wave's unit")
	_events.clear()
	_kill(second)
	await get_tree().process_frame
	assert_true(_of("cleared").is_empty() and _of("prep").is_empty() and _wm.wave_state == Enums.WaveState.COMBAT,
		"A later wave is not cleared while an earlier unit lives")
	_events.clear()
	_kill(first)
	await get_tree().process_frame
	assert_true(_of("cleared") == [["cleared", 1], ["cleared", 2]], "Waves 1 then 2 clear in the same frame")
	assert_true(_of("prep").size() == 1 and _of("prep")[0][1] == 2, "One PREP, after wave 2")
	await _teardown()


func test_foreign_units_do_not_block() -> void:
	print("\n[CASE] test_foreign_units_do_not_block")
	await _setup()
	var foreign := GRUNT_SCENE.instantiate() as Enemy
	foreign.in_hazard_room = true
	add_child(foreign)
	_start_small(1)
	var own: Array = _spawned.filter(func(e): return e != foreign)
	_kill(own)
	await get_tree().process_frame
	assert_true(_wm.wave_state == Enums.WaveState.PREP and _rs.waves_cleared == 1, "A unit the manager did not spawn does not block")
	await _teardown()


func test_same_frame_loss() -> void:
	for enemy_first in [true, false]:
		print("\n[CASE] test_same_frame_loss, enemy first: %s" % enemy_first)
		await _setup()
		_start_small(1)
		var start := _gold.gold
		_events.clear()
		if not enemy_first:
			EventBus.fortress_destroyed.emit()
		_kill(_spawned)
		if enemy_first:
			EventBus.fortress_destroyed.emit()
		await get_tree().process_frame
		assert_true(_of("cleared").is_empty() and _of("prep").is_empty() and not _states().has(&"PREP"), "No clear and no PREP")
		assert_true(_rs.waves_cleared == 0, "No cleared wave")
		await _teardown()


## Starts the boss wave, spawns units until the boss is out and waits out the intro; the rest of
## the escorts stay queued.
func _start_boss_wave() -> void:
	EventBus.next_wave_requested.emit()
	assert_true(_wm.wave_state == Enums.WaveState.COMBAT, "Boss wave opens in combat")
	while _wm.wave_state == Enums.WaveState.COMBAT and not _wm.spawn_queue.is_empty():
		_wm._spawn_enemy_at(Vector3(14.0 + _spawned.size() * 1.5, 0.0, 0.0))
	assert_true(_wm.wave_state == Enums.WaveState.BOSS_INTRO, "The boss comes with the intro")
	TimeManager.tick_boss_intro(GameConfig.boss_intro_duration + 0.1)
	assert_true(_wm.wave_state == Enums.WaveState.BOSS_COMBAT, "Then the boss fight")


func _boss() -> Enemy:
	for enemy in _spawned:
		if is_instance_valid(enemy) and enemy.is_boss():
			return enemy
	return null


func test_boss_wave() -> void:
	print("\n[CASE] test_boss_wave")
	await _setup(5)
	_rs.mode = _rs.mode.duplicate()
	_rs.mode.sword_drop_chance = 1.0
	_start_boss_wave()
	_spawn_all()
	var boss := _boss()
	assert_true(boss != null, "The boss spawned")
	var start := _gold.gold
	var before: int = _rs.prestige_pending
	_events.clear()
	_kill(_spawned.filter(func(e): return e != boss))
	var before_boss_gold := _gold.gold
	var before_boss_prestige := _rs.prestige_pending
	boss._on_died()
	# The boss reward settles at the end of the frame, right before the clear it ends.
	await get_tree().process_frame
	var boss_gold: int = WaveRewardTable.floor_gold(BossWaves.boss_gold(5))
	assert_true(_gold.gold - before_boss_gold == boss_gold, "Boss gold paid the frame the boss dies; the clear pays no more gold")
	assert_true(_rs.prestige_pending - before_boss_prestige == GameConfig.boss_prestige + PrestigeCalc.wave_clear_prestige(5) and before_boss_prestige >= before, "Boss prestige and the PREP prestige only")
	assert_true(_of("cleared") == [["cleared", 5]], "wave_cleared(5)")
	assert_true(_rs.boss_weapon_by_wave.has(5), "The boss leaves its sword")
	assert_true(_wm.wave_state == Enums.WaveState.PREP and _of("available").back() == ["available", true], "PREP with the button")
	await _teardown()


func test_victory_wave() -> void:
	print("\n[CASE] test_victory_wave")
	var original := GameConfig.victory_wave
	GameConfig.victory_wave = 5
	await _setup(5)
	# The victory flow without the hidden boss after it (that one has test_hidden_wave_runner).
	_wm.hidden_boss_id = &""
	_start_boss_wave()
	# The first group is out with the boss, the rest of the wave waits in the queue.
	var boss := _boss()
	assert_true(not _wm.spawn_queue.is_empty(), "The other groups are still to come")
	_wm.spawn_queue.append(GRUNT_SCENE)
	_wm._spawn_waves.append(6)
	_wm._spawn_delays.append(0.0)
	var escorts: int = _spawned.filter(func(e): return e != boss and not e.is_dead).size()
	_events.clear()
	boss._on_died()
	assert_true(_wm.spawn_queue.is_empty(), "The queue is emptied")
	assert_true(_of("died").count(["died", true]) == escorts, "Living escorts are culled without reward")
	assert_true(_of("died").count(["died", false]) == 1, "Only the boss counts as a kill")
	await get_tree().process_frame
	assert_true(_rs.victory_reached, "victory_reached is set")
	assert_true(_of("victory") == [["victory", 5]], "run_victory once")
	assert_true(_of("cleared") == [["cleared", 5]] and _wm.wave_state == Enums.WaveState.PREP, "wave_cleared(5) then PREP")
	assert_true(not TimeManager.is_paused, "The victory screen does not pause the game")
	EventBus.next_wave_requested.emit()
	assert_true(_wm.wave_state == Enums.WaveState.PREP, "No wave starts under the victory screen")
	EventBus.victory_continue_requested.emit()
	_events.clear()
	EventBus.next_wave_requested.emit()
	assert_true(_of("started") == [["started", 6, false]], "The button opens wave 6")
	await _teardown()
	GameConfig.victory_wave = original


func test_opening_prep() -> void:
	print("\n[CASE] test_opening_prep")
	await _setup(1)
	assert_true(_of("prep") == [["prep", 0, 0]], "The opening PREP is announced once with no reward")
	assert_true(_rs.prestige_pending == 0, "No prestige added")
	await _teardown()
