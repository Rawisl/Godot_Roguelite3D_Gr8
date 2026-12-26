extends Node

## Automated test runner for WaveRewardTable:
## - table values, formula past the table, short-table fallbacks, wave below 1
## - kill gold and boss gold formulas, floor_gold
## - enemy_died carries the float kill gold; WaveManager and XpTracker consume it

const BossWaves := preload("res://tests/boss_waves.gd")

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const ARCHER_SCENE: PackedScene = preload("res://entities/enemy/archer.tscn")
const BULWARK_SCENE: PackedScene = preload("res://entities/enemy/bulwark.tscn")
const XP_TRACKER_SCRIPT := preload("res://systems/xp/xp_tracker.gd")
const GRUNT_DATA: EnemyData = preload("res://data/enemies/grunt.tres")
const ARCHER_DATA: EnemyData = preload("res://data/enemies/archer.tres")

var passes: int = 0
var fails: int = 0
var _orig_table: WaveRewardTable
var _orig_victory_wave: int
var _orig_gold_points: PackedInt32Array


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


func _ready() -> void:
	print("\n=======================================================")
	print("          AUTOMATED WAVE REWARD TABLE TEST             ")
	print("=======================================================")

	_orig_table = GameConfig.wave_rewards
	_orig_victory_wave = GameConfig.victory_wave
	# The per-wave rows and the growth formula are checked with the gold points switched off.
	_orig_gold_points = GameConfig.gold_wave_points
	GameConfig.gold_wave_points = PackedInt32Array()
	var real_repo := SaveManager.repository
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()

	test_table_loaded()
	test_gold_mult_inside_table()
	test_gold_mult_beyond_table()
	test_xp_mult_beyond_table()
	test_mithril_beyond_table()
	test_boundary_follows_victory_wave()
	test_victory_wave_change_moves_boundary()
	test_short_table_fallback()
	test_wave_below_one()
	test_kill_gold_formula()
	test_boss_gold_formula()
	test_floor_gold()
	await test_enemy_died_gold_is_float()
	await test_popup_rounds_kill_gold()
	await test_f5_wave1()
	await test_hz12_wave3_gold()
	test_wave_manager_adds_gold_as_is()
	await test_boss_kill_adds_no_kill_gold()
	await test_clear_boss_gold_from_table()
	test_xp_mult_applied()
	test_xp_wave_resets_on_run_started()
	await test_fake_table_injected()

	_restore()
	GameConfig.gold_wave_points = _orig_gold_points
	test_gold_points()
	SaveManager.set_repository(real_repo)
	SaveManager.load_save()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")

	get_tree().quit(0 if fails == 0 else 1)


## Gold by a few wave points: a line between two points, flat before the first and after the last.
func test_gold_points() -> void:
	var waves := PackedInt32Array([1, 10, 20, 30])
	var mults := PackedFloat32Array([1.0, 1.3, 1.6, 1.8])
	assert_true(is_equal_approx(WaveRewardTable.gold_mult_at_points(1, waves, mults), 1.0), "Gold points: wave 1 is the first point")
	assert_true(is_equal_approx(WaveRewardTable.gold_mult_at_points(10, waves, mults), 1.3), "Gold points: wave 10 is its point")
	assert_true(is_equal_approx(WaveRewardTable.gold_mult_at_points(15, waves, mults), 1.45), "Gold points: wave 15 is halfway between 10 and 20")
	assert_true(is_equal_approx(WaveRewardTable.gold_mult_at_points(25, waves, mults), 1.7), "Gold points: wave 25 is halfway between 20 and 30")
	assert_true(is_equal_approx(WaveRewardTable.gold_mult_at_points(45, waves, mults), 1.8), "Gold points: past the last point the gold stays flat")
	var table := GameConfig.wave_rewards
	var expected := snappedf(table.gold_mult[14], WaveRewardTable.SNAP_STEP)
	if not GameConfig.gold_wave_points.is_empty():
		expected = snappedf(WaveRewardTable.gold_mult_at_points(15, GameConfig.gold_wave_points, GameConfig.gold_mult_points), WaveRewardTable.SNAP_STEP)
	assert_true(is_equal_approx(table.get_gold_mult(15), expected),
		"The game reads gold from the points of GameConfig, or from the wave rows when it has none")


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _restore() -> void:
	GameConfig.wave_rewards = _orig_table
	GameConfig.victory_wave = _orig_victory_wave


## Builds a table with `rows` rows holding the given per-column fill values.
func _make_table(rows: int, gold: float, xp: float, mithril: int) -> WaveRewardTable:
	var t := WaveRewardTable.new()
	var g := PackedFloat32Array()
	var x := PackedFloat32Array()
	var m := PackedInt32Array()
	for i in rows:
		g.append(gold)
		x.append(xp)
		m.append(mithril)
	t.gold_mult = g
	t.xp_mult = x
	t.mithril_reward = m
	return t


func _formula(wave: int) -> float:
	return 1.0 + GameConfig.gold_reward_growth_per_wave * float(wave - 1)


## Spawns a unit scaled to `wave` and kills it; free it only after navigation setup ran.
func _kill_unit(scene: PackedScene, wave: int, commander: bool) -> Enemy:
	var e: Enemy = scene.instantiate() as Enemy
	e.apply_wave_scale(1.0, 1.0, 1.0, wave)
	add_child(e)
	e.spawn_grace = false
	e.hit_by_commander = commander
	e._on_died()
	return e


func _free_after_nav_setup(nodes: Array) -> void:
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	for n in nodes:
		if is_instance_valid(n):
			n.free()


func test_table_loaded() -> void:
	print("\n[CASE] test_table_loaded")
	var t := GameConfig.wave_rewards
	assert_true(t != null, "GameConfig.wave_rewards is loaded")
	assert_true(t.resource_path == "res://data/waves/wave_rewards.tres", "Table comes from data/waves/wave_rewards.tres")
	assert_true(t.gold_mult.size() == GameConfig.victory_wave, "gold_mult has victory_wave rows")
	assert_true(t.xp_mult.size() == GameConfig.victory_wave, "xp_mult has victory_wave rows")
	assert_true(t.mithril_reward.size() == GameConfig.victory_wave, "mithril_reward has victory_wave rows")
	var non_negative := true
	for v in t.gold_mult:
		non_negative = non_negative and v >= 0.0
	for v in t.xp_mult:
		non_negative = non_negative and v >= 0.0
	for v in t.mithril_reward:
		non_negative = non_negative and v >= 0
	assert_true(non_negative, "No negative table value")


func test_gold_mult_inside_table() -> void:
	print("\n[CASE] test_gold_mult_inside_table")
	var t := GameConfig.wave_rewards
	var gold_ok := true
	var xp_ok := true
	for w in range(1, GameConfig.victory_wave + 1):
		gold_ok = gold_ok and t.get_gold_mult(w) == snappedf(t.gold_mult[w - 1], WaveRewardTable.SNAP_STEP)
		xp_ok = xp_ok and t.get_xp_mult(w) == snappedf(t.xp_mult[w - 1], WaveRewardTable.SNAP_STEP)
	assert_true(gold_ok, "get_gold_mult matches the snapped table rows for every wave")
	assert_true(xp_ok, "get_xp_mult matches the snapped table rows for every wave")


func test_gold_mult_beyond_table() -> void:
	print("\n[CASE] test_gold_mult_beyond_table")
	var t := GameConfig.wave_rewards
	for w in [GameConfig.victory_wave + 1, GameConfig.victory_wave + 10]:
		assert_true(is_equal_approx(t.get_gold_mult(w), _formula(w)), "Gold multiplier of wave %d follows the growth formula" % w)


func test_xp_mult_beyond_table() -> void:
	print("\n[CASE] test_xp_mult_beyond_table")
	assert_true(GameConfig.wave_rewards.get_xp_mult(GameConfig.victory_wave + 1) == 1.0, "XP multiplier past the table is 1")


func test_mithril_beyond_table() -> void:
	print("\n[CASE] test_mithril_beyond_table")
	var t := GameConfig.wave_rewards
	var last := t.get_mithril_reward(GameConfig.victory_wave)
	assert_true(t.get_mithril_reward(GameConfig.victory_wave + 1) == last, "Mithril of the wave after victory_wave equals the victory_wave value")
	assert_true(t.get_mithril_reward(GameConfig.victory_wave + 5) == last, "Mithril five waves past victory_wave equals the victory_wave value")


func test_boundary_follows_victory_wave() -> void:
	print("\n[CASE] test_boundary_follows_victory_wave")
	var vw := GameConfig.victory_wave
	var t := _make_table(vw + 3, 1.0, 1.0, 0)
	t.gold_mult[vw] = 9.0
	t.xp_mult[vw] = 9.0
	t.mithril_reward[vw - 1] = 2
	t.mithril_reward[vw] = 7
	assert_true(is_equal_approx(t.get_gold_mult(vw + 1), _formula(vw + 1)) and t.get_gold_mult(vw + 1) != 9.0, "Extra gold rows are ignored")
	assert_true(t.get_xp_mult(vw + 1) == 1.0, "Extra XP rows are ignored")
	assert_true(t.get_mithril_reward(vw + 1) == 2, "Mithril past victory_wave uses the victory_wave row, not extra rows")


func test_victory_wave_change_moves_boundary() -> void:
	print("\n[CASE] test_victory_wave_change_moves_boundary")
	var t := _make_table(30, 3.0, 1.0, 1)
	GameConfig.wave_rewards = t
	GameConfig.victory_wave = 10
	assert_true(t.get_gold_mult(10) == 3.0, "Last row wave still reads the table")
	assert_true(is_equal_approx(t.get_gold_mult(11), _formula(11)), "The wave after the new victory_wave uses the formula")
	_restore()


func test_short_table_fallback() -> void:
	print("\n[CASE] test_short_table_fallback")
	print("[INFO] expect 6 'Wave reward table has no' errors below")
	var vw := GameConfig.victory_wave
	var t := _make_table(10, 3.0, 2.0, 1)
	t.mithril_reward[9] = 4
	assert_true(is_equal_approx(t.get_gold_mult(12), _formula(12)), "Missing gold row falls back to the formula")
	assert_true(t.get_xp_mult(12) == 1.0, "Missing XP row falls back to 1")
	assert_true(t.get_mithril_reward(12) == 4, "Missing Mithril row falls back to the last row")
	assert_true(t.get_mithril_reward(vw + 1) == 4, "Mithril past victory_wave on a short table uses the last row")
	var empty := WaveRewardTable.new()
	assert_true(empty.get_mithril_reward(1) == 0, "Empty table pays 0 Mithril")
	assert_true(is_equal_approx(empty.get_gold_mult(1), _formula(1)), "Empty table gold multiplier uses the formula")


func test_wave_below_one() -> void:
	print("\n[CASE] test_wave_below_one")
	print("[INFO] expect 3 'queried with wave' errors below")
	var t := GameConfig.wave_rewards
	assert_true(t.get_gold_mult(0) == t.get_gold_mult(1), "Wave 0 returns the wave 1 gold multiplier")
	assert_true(t.get_gold_mult(-3) == t.get_gold_mult(1), "Negative wave returns the wave 1 gold multiplier")
	assert_true(t.get_mithril_reward(0) == t.get_mithril_reward(1), "Wave 0 returns the wave 1 Mithril")


func test_kill_gold_formula() -> void:
	print("\n[CASE] test_kill_gold_formula")
	var t := GameConfig.wave_rewards
	var g := GRUNT_DATA.gold_reward
	var w := 3
	assert_true(is_equal_approx(t.get_kill_gold(g, w, true), float(g) * t.get_gold_mult(w)), "A hero last hit pays gold_reward * gold_mult")
	assert_true(is_equal_approx(t.get_kill_gold(g, w, false), float(g) * t.get_gold_mult(w) * GameConfig.tower_last_hit_gold_pct), "A tower last hit pays tower_last_hit_gold_pct of it")
	assert_true(t.get_kill_gold(0, w, true) == 0.0, "Zero gold_reward pays nothing")


func test_boss_gold_formula() -> void:
	print("\n[CASE] test_boss_gold_formula")
	var t := GameConfig.wave_rewards
	assert_true(is_equal_approx(t.get_boss_gold(5), float(GameConfig.boss_gold_base) * t.get_gold_mult(5)), "Boss gold is boss_gold_base * gold_mult")
	var past := GameConfig.victory_wave + 5
	assert_true(is_equal_approx(t.get_boss_gold(past), float(GameConfig.boss_gold_base) * _formula(past)), "Boss gold past the table uses the formula")


func test_floor_gold() -> void:
	print("\n[CASE] test_floor_gold")
	assert_true(WaveRewardTable.floor_gold(115.99999999999999) == 116, "Float error just under an integer rounds to it")
	assert_true(WaveRewardTable.floor_gold(35.1) == 35, "35.1 floors to 35")
	assert_true(WaveRewardTable.floor_gold(115.99) == 115, "115.99 floors to 115")
	assert_true(WaveRewardTable.floor_gold(0.0) == 0, "0 floors to 0")
	var x: float = float(GameConfig.boss_gold_base) * GameConfig.wave_rewards.get_gold_mult(5)
	if is_equal_approx(x, round(x)):
		assert_true(WaveRewardTable.floor_gold(x) == int(round(x)), "Boss gold on wave 5 floors to its rounded integer")
	else:
		print("  [SKIP] wave 5 boss gold is not an integer in the current data")


func test_enemy_died_gold_is_float() -> void:
	print("\n[CASE] test_enemy_died_gold_is_float")
	var got := {"gold": null, "wave": -1, "killer": &""}
	var on_died := func(_t, w, gold, _x, _m, _p, k, _c, _h):
		got.gold = gold
		got.wave = w
		got.killer = k
	EventBus.enemy_died.connect(on_died)
	var e := _kill_unit(GRUNT_SCENE, 2, true)
	EventBus.enemy_died.disconnect(on_died)
	assert_true(typeof(got.gold) == TYPE_INT, "enemy_died carries the shown gold as an int (EVB-54)")
	assert_true(got.gold == int(round(float(GRUNT_DATA.gold_reward) * GameConfig.wave_rewards.get_gold_mult(2))), "Gold is the rounded gold_reward * gold_mult of a hero kill")
	assert_true(got.wave == 2 and got.killer == &"HERO", "wave_label and killer_source are filled in")
	await _free_after_nav_setup([e])


func test_popup_rounds_kill_gold() -> void:
	print("\n[CASE] test_popup_rounds_kill_gold")
	var deltas: Array[int] = []
	var on_delta := func(d: int): deltas.append(d)
	EventBus.gold_delta.connect(on_delta)
	var e := _kill_unit(GRUNT_SCENE, 2, true)
	EventBus.gold_delta.disconnect(on_delta)
	assert_true(deltas.size() == 1 and deltas[0] == int(round(GameConfig.wave_rewards.get_kill_gold(GRUNT_DATA.gold_reward, 2, true))), "Floating number is the rounded commander kill gold")
	await _free_after_nav_setup([e])


func _new_wave_manager(wave: int = 1) -> WaveManager:
	var wm := WaveManager.new()
	BossWaves.fix(wm)
	wm.current_wave = wave
	add_child(wm)
	return wm


func test_f5_wave1() -> void:
	print("\n[CASE] test_f5_wave1")
	var t := GameConfig.wave_rewards
	var gold_mgr := GoldManager.new()
	add_child(gold_mgr)
	gold_mgr.reset()
	var wm := _new_wave_manager()
	EventBus.next_wave_requested.emit()
	var start := gold_mgr.gold
	var first := _kill_unit(GRUNT_SCENE, 1, true)
	var base_gold := GRUNT_DATA.gold_reward * t.get_gold_mult(1)
	assert_true(gold_mgr.gold - start == WaveRewardTable.floor_gold(base_gold), "A hero kill pays the full kill gold at once")
	var second := _kill_unit(GRUNT_SCENE, 1, false)
	var paid: float = float(gold_mgr.gold - start) + gold_mgr.gold_carry
	assert_true(is_equal_approx(paid, base_gold * (1.0 + GameConfig.tower_last_hit_gold_pct)), "A tower kill adds its share, fractions kept in gold_carry")
	wm.free()
	gold_mgr.free()
	await _free_after_nav_setup([first, second])


func test_hz12_wave3_gold() -> void:
	print("\n[CASE] test_hz12_wave3_gold")
	var t := GameConfig.wave_rewards
	var gold_mgr := GoldManager.new()
	add_child(gold_mgr)
	gold_mgr.reset()
	var wm := _new_wave_manager()
	EventBus.next_wave_requested.emit()
	var start := gold_mgr.gold
	var units: Array = []
	for i in 3:
		units.append(_kill_unit(GRUNT_SCENE, 3, true))
	for i in 2:
		units.append(_kill_unit(ARCHER_SCENE, 3, true))
	var expected: float = 3.0 * t.get_kill_gold(GRUNT_DATA.gold_reward, 3, true) + 2.0 * t.get_kill_gold(ARCHER_DATA.gold_reward, 3, true)
	assert_true(gold_mgr.gold - start == WaveRewardTable.floor_gold(expected), "The wallet holds the floored sum of the hero kill gold")
	assert_true(is_equal_approx(float(gold_mgr.gold - start) + gold_mgr.gold_carry, expected), "Nothing is lost: the fraction waits in gold_carry")
	wm.free()
	gold_mgr.free()
	await _free_after_nav_setup(units)


func test_wave_manager_adds_gold_as_is() -> void:
	print("\n[CASE] test_wave_manager_adds_gold_as_is")
	var gold_mgr := GoldManager.new()
	add_child(gold_mgr)
	gold_mgr.reset()
	var wm := _new_wave_manager()
	EventBus.next_wave_requested.emit()
	var before := gold_mgr.gold
	EventBus.enemy_died.emit(&"grunt", 1, 5, 0.0, 0, Vector3.ZERO, &"HERO", true, false)
	EventBus.enemy_died.emit(&"grunt", 1, 5, 0.0, 0, Vector3.ZERO, &"OTHER", true, false)
	assert_true(gold_mgr.gold == before, "WaveManager does not pay enemy_died gold again: the unit paid it")
	wm.free()
	gold_mgr.free()


func test_boss_kill_adds_no_kill_gold() -> void:
	print("\n[CASE] test_boss_kill_adds_no_kill_gold")
	var wm := _new_wave_manager(5)
	var boss_gold := {"gold": -1}
	var on_died := func(_t, _w, gold, _x, _m, _p, _k, _c, _h): boss_gold.gold = gold
	var deltas: Array[int] = []
	var on_delta := func(d: int): deltas.append(d)
	EventBus.enemy_died.connect(on_died)
	EventBus.gold_delta.connect(on_delta)
	var bulwark: Bulwark = BULWARK_SCENE.instantiate() as Bulwark
	bulwark.data = preload("res://data/bosses/bulwark_boss.tres")
	bulwark.spawn_grace = false
	bulwark.is_in_spawn_zone = false
	add_child(bulwark)
	bulwark.hit_by_commander = true
	bulwark._on_died()
	# The boss reward settles at the end of the frame.
	await get_tree().process_frame
	EventBus.enemy_died.disconnect(on_died)
	EventBus.gold_delta.disconnect(on_delta)
	assert_true(boss_gold.gold == 0, "Boss enemy_died carries 0 gold")
	assert_true(deltas.size() == 1 and deltas[0] == wm._boss_gold_amount(), "Boss death shows the boss gold as a floating number")
	assert_true(wm._boss_defeated_this_wave, "Boss death still marks the boss as defeated")
	wm.free()
	await _free_after_nav_setup([bulwark])


func test_clear_boss_gold_from_table() -> void:
	print("\n[CASE] test_clear_boss_gold_from_table")
	var gold_mgr := GoldManager.new()
	add_child(gold_mgr)
	gold_mgr.reset()
	var start := gold_mgr.gold
	var t := _make_table(30, 1.0, 1.0, 1)
	t.gold_mult[4] = 2.5
	GameConfig.wave_rewards = t
	var wm := _new_wave_manager(5)
	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	assert_true(gold_mgr.gold - start == WaveRewardTable.floor_gold(BossWaves.boss_gold(5)), "Paid boss gold comes from the table row")
	wm.wave_state = Enums.WaveState.BOSS_COMBAT
	wm.spawn_queue.clear()
	wm._spawn_waves.clear()
	wm._finish_wave_clear()
	assert_true(gold_mgr.gold - start == WaveRewardTable.floor_gold(BossWaves.boss_gold(5)), "The clear does not pay it again")
	_restore()
	wm.free()
	gold_mgr.free()


func _new_xp_tracker() -> Node:
	var x = XP_TRACKER_SCRIPT.new()
	add_child(x)
	x.reset()
	return x


## Commander XP gained by one flagged Grunt kill.
func _xp_of_commander_kill(x: Node) -> float:
	var before: float = x.total_xp_from_commander
	EventBus.enemy_died.emit(&"grunt", 1, 0, x.get_kill_xp(&"grunt", true), 0, Vector3.ZERO, &"HERO", true, false)
	return x.total_xp_from_commander - before


func test_xp_mult_applied() -> void:
	print("\n[CASE] test_xp_mult_applied")
	var t := _make_table(30, 1.0, 1.0, 1)
	t.xp_mult[2] = 2.0
	GameConfig.wave_rewards = t
	var x := _new_xp_tracker()
	var base := float(GRUNT_DATA.xp_value) * GameConfig.xp_commander_pct
	EventBus.wave_started.emit(3, false)
	assert_true(is_equal_approx(_xp_of_commander_kill(x), base * 2.0), "Wave 3 kill gains XP times xp_mult")
	EventBus.wave_started.emit(4, false)
	assert_true(is_equal_approx(_xp_of_commander_kill(x), base), "Wave 4 kill gains the plain XP")
	x.free()
	_restore()


func test_xp_wave_resets_on_run_started() -> void:
	print("\n[CASE] test_xp_wave_resets_on_run_started")
	var t := _make_table(30, 1.0, 1.0, 1)
	t.xp_mult[2] = 2.0
	GameConfig.wave_rewards = t
	var x := _new_xp_tracker()
	var base := float(GRUNT_DATA.xp_value) * GameConfig.xp_commander_pct
	EventBus.wave_started.emit(3, false)
	EventBus.run_started.emit()
	assert_true(is_equal_approx(_xp_of_commander_kill(x), base * t.get_xp_mult(1)), "A new run starts from the wave 1 XP multiplier")
	x.free()
	_restore()


func test_fake_table_injected() -> void:
	print("\n[CASE] test_fake_table_injected")
	var t := _make_table(30, 1.0, 1.0, 1)
	t.gold_mult[0] = 3.0
	GameConfig.wave_rewards = t
	var got := {"gold": -1}
	var on_died := func(_t, _w, gold, _x, _m, _p, _k, _c, _h): got.gold = gold
	EventBus.enemy_died.connect(on_died)
	var e := _kill_unit(GRUNT_SCENE, 1, true)
	assert_true(got.gold == int(round(float(GRUNT_DATA.gold_reward) * 3.0)), "Enemy kill gold follows the injected table")
	_restore()
	var e2 := _kill_unit(GRUNT_SCENE, 1, true)
	EventBus.enemy_died.disconnect(on_died)
	assert_true(got.gold == int(round(GameConfig.wave_rewards.get_kill_gold(GRUNT_DATA.gold_reward, 1, true))), "After restoring, kill gold follows the real table")
	await _free_after_nav_setup([e, e2])
