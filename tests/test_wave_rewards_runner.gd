extends Node

## Automated test runner for:
## - Wave FSM (PREP-COMBAT-PREP), clear time, fast forward kept across a clear
## - XpTracker (hit_by_commander 100% vs 50%, level curve 4, 9, 15, 22, no reward picks)
## - Last-hit kill gold: full when the commander kills, tower_last_hit_gold_pct otherwise
## - Kill gold paid the frame the unit dies, through gold_carry (group 3B)
## - Boss gold paid when the boss dies, in full whoever killed it (group 3C)

const BossWaves := preload("res://tests/boss_waves.gd")

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const ARCHER_SCENE: PackedScene = preload("res://entities/enemy/archer.tscn")
const BRUTE_SCENE: PackedScene = preload("res://entities/enemy/brute.tscn")
const XP_TRACKER_SCRIPT := preload("res://systems/xp/xp_tracker.gd")
const COMMANDER_STATS: CharacterStats = preload("res://data/config/commander_stats.tres")

var passes: int = 0
var fails: int = 0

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
	print("       AUTOMATED WAVE REWARDS & XP TRACKER TEST        ")
	print("=======================================================")

	var real_repo := SaveManager.repository
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()

	test_xp_tracker_level_curve_and_caps()
	test_xp_tracker_damage_sources_and_cull()
	test_commander_kill_gold_multiplier()
	await test_commander_kill_gold_in_wave_total()
	await test_boss_gold_ignores_commander_multiplier()
	for speed in [1, 2, 3]:
		test_wave_clear_and_wallet_crediting(speed)
	await test_boss_gold_only_on_boss_defeated()
	test_loss_cancels_wave_gold_and_bonus()
	test_time03_auto_revert_to_x1_on_boss_intro()
	test_game_time_under_fast_forward()
	test_cmb10_firebomb_dot_tick_commander_xp()
	test_bulwark_get_resist_and_death_signal()
	await test_pooled_arrow_reuse_after_five_seconds()

	SaveManager.set_repository(real_repo)
	SaveManager.load_save()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")

	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


## Empties the queue and clears the running wave, as if its last unit had just died.
func _end_wave(wm: WaveManager) -> void:
	if wm.wave_state == Enums.WaveState.PREP:
		wm.wave_state = Enums.WaveState.COMBAT
	wm.waves_cleared = wm.current_wave - 1
	wm.spawn_queue.clear()
	wm._spawn_waves.clear()
	wm._finish_wave_clear()


func test_xp_tracker_level_curve_and_caps() -> void:
	print("\n[GROUP 1] Testing XpTracker Level Curve (4, 9, 15, 22)")
	var xp_tracker = XP_TRACKER_SCRIPT.new()
	add_child(xp_tracker)
	xp_tracker.reset()

	assert_true(xp_tracker.commander_level == 0, "Commander starts at level 0")
	assert_true(xp_tracker.pending_picks == 0, "pending_picks starts at 0")
	assert_true(xp_tracker.stats.get_xp_to_level(1) == 4, "Level 1 requires 4 XP")
	assert_true(xp_tracker.stats.get_xp_to_level(2) == 5, "Level 2 requires 5 XP")
	assert_true(xp_tracker.stats.get_xp_to_level(3) == 6, "Level 3 requires 6 XP")
	assert_true(xp_tracker.stats.get_xp_to_level(4) == 7, "Level 4 requires 7 XP")

	var levels_emitted: Array[int] = []
	var on_level_up := func(lv: int, _picks: int): levels_emitted.append(lv)
	EventBus.level_up.connect(on_level_up)

	xp_tracker.add_xp(3.0)
	assert_true(xp_tracker.commander_level == 0, "3 XP is not enough for Level 1")
	assert_true(xp_tracker.xp == 3.0, "Current level XP is 3.0")

	xp_tracker.add_xp(1.0)
	assert_true(xp_tracker.commander_level == 1, "4 accumulated XP reaches Level 1")
	assert_true(xp_tracker.xp == 0.0, "XP progress resets to 0 upon exact level up")

	xp_tracker.add_xp(5.0)
	assert_true(xp_tracker.commander_level == 2, "9 accumulated XP reaches Level 2")

	xp_tracker.add_xp(6.0)
	assert_true(xp_tracker.commander_level == 3, "15 accumulated XP reaches Level 3")

	xp_tracker.add_xp(7.0)
	assert_true(xp_tracker.commander_level == 4, "22 accumulated XP reaches Level 4")
	assert_true(xp_tracker.pending_picks == 0, "a level up gives no reward pick")

	EventBus.level_up.disconnect(on_level_up)
	xp_tracker.free()


func test_xp_tracker_damage_sources_and_cull() -> void:
	print("\n[GROUP 2] Testing XP Multipliers: Commander (100%), Tower-only (50%), Cull (0%)")
	var xp_tracker = XP_TRACKER_SCRIPT.new()
	add_child(xp_tracker)
	xp_tracker.reset()

	# Shares from GameConfig: xp_commander_pct when the commander hit the unit, xp_tower_only_pct otherwise.
	var cmd := GameConfig.xp_commander_pct
	var tow := GameConfig.xp_tower_only_pct
	# Every kill here is in wave 1, so it also pays the wave 1 XP multiplier.
	var w := GameConfig.wave_rewards.get_xp_mult(1)
	cmd *= w
	tow *= w
	# 1. Grunt killed by tower only (base XP 1)
	EventBus.enemy_died.emit(&"grunt", 1, 4, xp_tracker.get_kill_xp(&"grunt", false), 0, Vector3.ZERO, &"TOWER", false, false)
	assert_true(is_equal_approx(xp_tracker.xp, 1.0 * tow), "Tower-only Grunt kill gives %.2f XP" % tow)
	assert_true(is_equal_approx(xp_tracker.total_xp_from_towers, 1.0 * tow), "total_xp_from_towers recorded %.2f" % tow)

	# 2. Grunt killed with hit_by_commander (base XP 1)
	EventBus.enemy_died.emit(&"grunt", 1, 4, xp_tracker.get_kill_xp(&"grunt", true), 0, Vector3.ZERO, &"HERO", true, false)
	# The second kill can reach level 1, which takes its XP out of the bar.
	var spent: float = xp_tracker.stats.get_xp_to_level(1) if xp_tracker.commander_level > 0 else 0.0
	assert_true(is_equal_approx(xp_tracker.xp + spent, tow + cmd), "Commander Grunt kill adds %.2f XP" % cmd)
	assert_true(is_equal_approx(xp_tracker.total_xp_from_commander, cmd), "total_xp_from_commander recorded %.2f" % cmd)

	# 3. Archer killed by tower only (base XP 2)
	EventBus.enemy_died.emit(&"archer", 1, 7, xp_tracker.get_kill_xp(&"archer", false), 0, Vector3.ZERO, &"TOWER", false, false)
	assert_true(is_equal_approx(xp_tracker.total_xp_from_towers, 3.0 * tow), "Tower-only Archer kill adds %.2f XP" % (2.0 * tow))

	# 4. Brute killed with hit_by_commander (base XP 5): crosses at least the 4 XP of level 1
	var left: float = float(xp_tracker.xp) + 5.0 * cmd
	var start_level: int = xp_tracker.commander_level
	var expected_level := start_level
	while left >= COMMANDER_STATS.get_xp_to_level(expected_level + 1):
		expected_level += 1
		left -= COMMANDER_STATS.get_xp_to_level(expected_level)
	EventBus.enemy_died.emit(&"brute", 1, 20, xp_tracker.get_kill_xp(&"brute", true), 0, Vector3.ZERO, &"HERO", true, false)
	assert_true(expected_level > start_level and xp_tracker.commander_level == expected_level, "XP from Brute triggers Level %d" % expected_level)
	assert_true(is_equal_approx(xp_tracker.xp, left), "XP remainder carries over to the next level")

	# 5. Culled enemy gives 0 XP
	var xp_before: float = float(xp_tracker.xp)
	EventBus.enemy_died.emit(&"brute", 1, 20, xp_tracker.get_kill_xp(&"brute", false), 0, Vector3.ZERO, &"OTHER", false, false)
	assert_true(xp_tracker.xp == xp_before, "Culled enemy gives 0 XP (is_cull == true)")

	# 6. Boss kill gives 30 XP
	EventBus.enemy_died.emit(&"bulwark", 1, 100, xp_tracker.get_kill_xp(&"bulwark", true), 0, Vector3.ZERO, &"HERO", true, false)
	assert_true(xp_tracker.commander_level >= 2, "Boss kill (30 XP) advances Commander Level")

	xp_tracker.free()


func test_commander_kill_gold_multiplier() -> void:
	print("\n[GROUP 3] Last-hit kill gold: full for the commander, tower_last_hit_gold_pct for the rest")
	assert_true(is_equal_approx(GameConfig.tower_last_hit_gold_pct, 0.35), "GameConfig.tower_last_hit_gold_pct is 0.35")

	var deltas: Array[int] = []
	var on_gold_delta := func(d: int): deltas.append(d)
	EventBus.gold_delta.connect(on_gold_delta)

	# 1. A tower kill: the tower share of the table gold.
	var grunt: Enemy = GRUNT_SCENE.instantiate() as Enemy
	add_child(grunt)
	grunt.spawn_grace = false
	grunt.health.take_damage(DamageInfo.new(9999, Enums.DamageType.PHYSICAL, null))
	var tower_gold: float = GameConfig.wave_rewards.get_kill_gold(grunt.data.gold_reward, 1, false)
	assert_true(grunt.killer_source == &"TOWER", "A hit from no commander is a tower kill")
	assert_true(is_equal_approx(tower_gold, float(grunt.data.gold_reward) * GameConfig.wave_rewards.get_gold_mult(1) * GameConfig.tower_last_hit_gold_pct), "Tower kill gold is gold_reward x gold_mult x tower_last_hit_gold_pct")
	assert_true(deltas.size() == 1 and deltas[0] == int(round(tower_gold)), "A tower kill shows the rounded tower share")
	grunt.free()

	# 2. A commander kill: the full table gold.
	deltas.clear()
	var grunt_comm: Enemy = GRUNT_SCENE.instantiate() as Enemy
	add_child(grunt_comm)
	grunt_comm.spawn_grace = false
	var sword := Node3D.new()
	sword.add_to_group(&"commander")
	add_child(sword)
	grunt_comm.health.take_damage(DamageInfo.new(9999, Enums.DamageType.PHYSICAL, sword))
	var hero_gold: float = GameConfig.wave_rewards.get_kill_gold(grunt_comm.data.gold_reward, 1, true)
	assert_true(grunt_comm.killer_source == &"HERO", "A commander hit is a hero kill")
	assert_true(is_equal_approx(hero_gold, float(grunt_comm.data.gold_reward) * GameConfig.wave_rewards.get_gold_mult(1)), "Hero kill gold is the full table gold")
	assert_true(deltas.size() == 1 and deltas[0] == int(round(hero_gold)), "A hero kill shows the full rounded gold")
	grunt_comm.free()
	sword.free()

	# 3. The commander hit it earlier, a tower landed the last hit: tower share.
	deltas.clear()
	var mixed: Enemy = GRUNT_SCENE.instantiate() as Enemy
	add_child(mixed)
	mixed.spawn_grace = false
	mixed.hit_by_commander = true
	mixed.health.take_damage(DamageInfo.new(9999, Enums.DamageType.PHYSICAL, null))
	assert_true(mixed.killer_source == &"TOWER" and deltas.size() == 1 and deltas[0] == int(round(tower_gold)),
		"Only the last hit counts: a tower finishing a commander-hit unit pays the tower share")
	mixed.free()
	EventBus.gold_delta.disconnect(on_gold_delta)


## A Grunt that stays put; the Enemy sets up navigation deferred, so free it only after it ran.
func _kill_grunt(commander: bool) -> Enemy:
	var g: Enemy = GRUNT_SCENE.instantiate() as Enemy
	add_child(g)
	g.spawn_grace = false
	g.hit_by_commander = commander
	g._on_died()
	return g


func _free_after_nav_setup(nodes: Array) -> void:
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	for n in nodes:
		if is_instance_valid(n):
			n.free()


func test_commander_kill_gold_in_wave_total() -> void:
	print("\n[GROUP 3B] Kill gold goes to the wallet the frame the unit dies (GLD-12)")
	var gold_mgr := GoldManager.new()
	add_child(gold_mgr)
	gold_mgr.reset()
	var wave_manager := WaveManager.new()
	BossWaves.fix(wave_manager)
	add_child(wave_manager)
	EventBus.next_wave_requested.emit()
	assert_true(wave_manager.current_wave == 1, "WaveManager is on wave 1")

	var start := gold_mgr.gold
	var hero := _kill_grunt(true)
	var hero_gold: float = GameConfig.wave_rewards.get_kill_gold(hero.data.gold_reward, 1, true)
	assert_true(gold_mgr.gold - start == WaveRewardTable.floor_gold(hero_gold), "A hero kill pays the wallet at once")

	# gold_carry: ten tower kills of 4-gold Grunts pay 10 x 1.4 = 14, not 10 x floor(1.4) (MT2).
	var t := WaveRewardTable.new()
	t.gold_mult = PackedFloat32Array([1.0])
	t.xp_mult = PackedFloat32Array([1.0])
	t.mithril_reward = PackedInt32Array([0])
	var saved_table := GameConfig.wave_rewards
	GameConfig.wave_rewards = t
	gold_mgr.gold_carry = 0.0
	var before := gold_mgr.gold
	var towers: Array = []
	for n in 10:
		towers.append(_kill_grunt(false))
	GameConfig.wave_rewards = saved_table
	var each: float = float(hero.data.gold_reward) * GameConfig.tower_last_hit_gold_pct
	assert_true(gold_mgr.gold - before == WaveRewardTable.floor_gold(10.0 * each), "Ten tower kills pay the summed fractions, not each one rounded down")

	# A cull pays nothing.
	var culled_before := gold_mgr.gold
	EventBus.enemy_died.emit(&"grunt", 1, 0, 0.0, 0, Vector3.ZERO, &"OTHER", true, false)
	assert_true(gold_mgr.gold == culled_before, "A cull pays no gold")

	# The clear itself pays no gold any more.
	var at_clear := gold_mgr.gold
	_end_wave(wave_manager)
	assert_true(wave_manager.waves_cleared == 1 and gold_mgr.gold == at_clear, "The wave clear pays no gold")
	wave_manager.free()
	gold_mgr.free()
	towers.append(hero)
	await _free_after_nav_setup(towers)


func test_boss_gold_ignores_commander_multiplier() -> void:
	print("\n[GROUP 3C] Boss gold is paid in full when the boss dies, whoever killed it")
	var wave := 5
	var gold_mgr := GoldManager.new()
	add_child(gold_mgr)
	gold_mgr.reset()
	var start := gold_mgr.gold
	var wave_manager := WaveManager.new()
	BossWaves.fix(wave_manager)
	wave_manager.current_wave = wave
	add_child(wave_manager)

	var bulwark: Bulwark = preload("res://entities/enemy/bulwark.tscn").instantiate() as Bulwark
	bulwark.data = preload("res://data/bosses/bulwark_boss.tres")
	bulwark.spawn_grace = false
	bulwark.is_in_spawn_zone = false
	add_child(bulwark)
	bulwark.hit_by_commander = false
	bulwark._on_died()
	# The boss reward settles at the end of the frame.
	await get_tree().process_frame
	assert_true(wave_manager._boss_defeated_this_wave, "Boss death marks the boss as defeated this wave")
	var expected_boss := WaveRewardTable.floor_gold(BossWaves.boss_gold(wave))
	assert_true(gold_mgr.gold - start == expected_boss, "A tower-killed boss pays the full boss gold at once")

	_end_wave(wave_manager)
	assert_true(gold_mgr.gold - start == expected_boss, "The clear does not pay the boss again")

	wave_manager.free()
	gold_mgr.free()
	await _free_after_nav_setup([bulwark])


func test_wave_clear_and_wallet_crediting(speed: int) -> void:
	print("\n[GROUP 5] Testing Wave Clear & Wallet at x%d" % speed)
	var gold_mgr := GoldManager.new()
	add_child(gold_mgr)
	gold_mgr.reset()
	var starting_gold := gold_mgr.gold

	var wave_manager := WaveManager.new()
	BossWaves.fix(wave_manager)
	add_child(wave_manager)

	var cleared: Array[int] = []
	var on_cleared := func(w: int): cleared.append(w)
	EventBus.wave_cleared.connect(on_cleared)

	EventBus.next_wave_requested.emit()
	assert_true(gold_mgr.gold == starting_gold, "Wallet does NOT change when combat starts")

	# enemy_died is sent after the dying unit paid; listeners never pay it again.
	EventBus.enemy_died.emit(&"grunt", 1, 5, 0.0, 0, Vector3.ZERO, &"HERO", true, false)
	EventBus.enemy_died.emit(&"grunt", 1, 2, 0.0, 0, Vector3.ZERO, &"TOWER", false, false)
	assert_true(gold_mgr.gold == starting_gold, "Listeners of enemy_died do not pay the gold a second time")

	TimeManager.set_time_scale(speed)
	_end_wave(wave_manager)

	assert_true(gold_mgr.gold == starting_gold, "The clear pays no wave gold")
	assert_true(cleared == [1], "EventBus.wave_cleared emitted exactly once for wave 1")
	assert_true(TimeManager.get_time_scale() == speed, "Clearing a wave keeps the fast forward level")
	TimeManager.reset_time_scale()

	EventBus.wave_cleared.disconnect(on_cleared)
	wave_manager.free()
	gold_mgr.free()


func test_boss_gold_only_on_boss_defeated() -> void:
	print("\n[GROUP 8] Testing Boss Gold Only on Boss Defeated")
	var gold_mgr := GoldManager.new()
	add_child(gold_mgr)
	gold_mgr.reset()
	var starting_gold := gold_mgr.gold

	var wave_manager := WaveManager.new()
	BossWaves.fix(wave_manager)
	wave_manager.current_wave = 5 # wave 5 is boss wave interval
	add_child(wave_manager)

	# 1. End combat on wave 5 WITHOUT boss_defeated firing -> No boss gold
	_end_wave(wave_manager)
	assert_true(gold_mgr.gold == starting_gold, "Wave 5 without boss_defeated gives 0 boss gold")
	wave_manager.free()

	# 2. boss_defeated pays the boss gold at once; the clear adds nothing.
	var wave_manager_boss := WaveManager.new()
	BossWaves.fix(wave_manager_boss)
	wave_manager_boss.current_wave = 5
	add_child(wave_manager_boss)

	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	var expected_boss_gold := WaveRewardTable.floor_gold(BossWaves.boss_gold(5))
	assert_true(gold_mgr.gold == starting_gold + expected_boss_gold, "boss_defeated pays the scaled boss gold at once")
	_end_wave(wave_manager_boss)
	assert_true(gold_mgr.gold == starting_gold + expected_boss_gold, "The clear pays the boss only once")

	wave_manager_boss.free()
	gold_mgr.free()


func test_loss_cancels_wave_gold_and_bonus() -> void:
	print("\n[GROUP 8] Testing Loss: Abandons pending gold")
	var gold_mgr := GoldManager.new()
	add_child(gold_mgr)
	gold_mgr.reset()
	var starting_gold := gold_mgr.gold

	var wave_manager := WaveManager.new()
	BossWaves.fix(wave_manager)
	add_child(wave_manager)

	EventBus.next_wave_requested.emit()

	# Kill enemy
	EventBus.enemy_died.emit(&"grunt", 1, 4, 0.0, 0, Vector3.ZERO, &"HERO", true, false)

	# Fortress destroyed before the clear
	EventBus.fortress_destroyed.emit()

	_end_wave(wave_manager)

	assert_true(gold_mgr.gold == starting_gold, "No gold gained after Fortress destroyed")

	wave_manager.free()
	gold_mgr.free()


func test_time03_auto_revert_to_x1_on_boss_intro() -> void:
	print("\n[GROUP 12] Testing Auto Revert to x1 on BOSS_INTRO and SUMMARY")
	TimeManager.set_time_scale(2)
	assert_true(TimeManager.get_time_scale() == 2, "TimeManager speed set to x2")

	# Entering BOSS_INTRO
	EventBus.state_changed.emit(&"BOSS_INTRO", GameState.wave_state)
	assert_true(TimeManager.get_time_scale() == 1, "TimeManager auto-drops to x1 on BOSS_INTRO")

	TimeManager.set_time_scale(3)
	assert_true(TimeManager.get_time_scale() == 3, "TimeManager speed set to x3")

	# Entering SUMMARY
	EventBus.state_changed.emit(&"SUMMARY", GameState.wave_state)
	assert_true(TimeManager.get_time_scale() == 1, "TimeManager auto-drops to x1 on SUMMARY")


func test_game_time_under_fast_forward() -> void:
	print("\n[GROUP 13] Testing Game Time Under Fast-Forward")
	var prev_scale := Engine.time_scale

	# 1. Simulate encounter cleared at x1 speed
	TimeManager.set_time_scale(1)
	var wm_x1 := WaveManager.new()
	BossWaves.fix(wm_x1)
	wm_x1.wave_state = Enums.WaveState.COMBAT
	wm_x1.set("_first_enemy_spawned", true)
	for i in 150:
		wm_x1._physics_process(0.1 * Engine.time_scale)
	var clear_time_x1: float = wm_x1.get("_combat_timer")
	assert_true(is_equal_approx(clear_time_x1, 15.0), "Combat timer reaches 15.0s game time at x1")

	# 2. Simulate same encounter cleared at x3 speed (fast-forward finishes in 1/3 the wall clock time)
	TimeManager.set_time_scale(3)
	var wm_x3 := WaveManager.new()
	BossWaves.fix(wm_x3)
	wm_x3.wave_state = Enums.WaveState.COMBAT
	wm_x3.set("_first_enemy_spawned", true)
	for i in 50:
		wm_x3._physics_process(0.1 * Engine.time_scale)
	var clear_time_x3: float = wm_x3.get("_combat_timer")
	assert_true(is_equal_approx(clear_time_x3, 15.0), "Combat timer reaches 15.0s game time at x3 in 1/3 the frames")

	TimeManager.reset_time_scale()
	Engine.time_scale = prev_scale
	wm_x1.free()
	wm_x3.free()


func test_cmb10_firebomb_dot_tick_commander_xp() -> void:
	print("\n[GROUP 14] Testing Firebomb DoT Tick Hit Flag & Commander XP")
	var grunt_scene := preload("res://entities/enemy/grunt.tscn")
	var grunt: Enemy = grunt_scene.instantiate()
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false
	add_child(grunt)

	var xp_tracker := XpTracker.new()
	add_child(xp_tracker)
	xp_tracker.reset()

	# Firebomb DoT tick: source = "commander", damage_type = BLAST
	var dot_tick := DamageInfo.new(4, Enums.DamageType.PHYSICAL, "commander")
	grunt.take_damage(dot_tick)

	assert_true(grunt.hit_by_commander, "Grunt hit_by_commander is true after commander DoT tick")

	grunt._on_died()

	var dot_xp := GameConfig.xp_commander_pct * GameConfig.wave_rewards.get_xp_mult(xp_tracker._reward_wave)
	assert_true(is_equal_approx(xp_tracker.wave_xp_commander, dot_xp), "Commander DoT kill awarded the commander share of XP")
	assert_true(xp_tracker.wave_xp_towers == 0.0, "Tower XP is 0.0 for commander DoT kill")

	xp_tracker.free()
	grunt.free()


func test_bulwark_get_resist_and_death_signal() -> void:
	print("\n[GROUP 16] Testing Bulwark get_resist & Boss Defeated Emission")
	var bulwark_scene := preload("res://entities/enemy/bulwark.tscn")
	var bulwark: Bulwark = bulwark_scene.instantiate()
	bulwark.data = preload("res://data/bosses/bulwark_boss.tres")
	bulwark.spawn_grace = false
	bulwark.is_in_spawn_zone = false
	add_child(bulwark)

	# Check get_resist (1 argument)
	assert_true(bulwark.has_method(&"get_resist"), "Bulwark implements get_resist(dmg_type)")
	assert_true(bulwark.get_resist(Enums.DamageType.MAGIC) > 0.0 and bulwark.get_resist(Enums.DamageType.MAGIC) < 1.0,
		"Bulwark Phase 1 resists Magic but is not immune")
	assert_true(bulwark.get_resist(Enums.DamageType.PHYSICAL) == 1.0, "Bulwark Phase 1 takes full Physical damage")

	# Check boss_defeated signal emitted upon death exactly once
	var record := {"count": 0}
	var on_boss_defeated := func(): record["count"] += 1
	EventBus.boss_defeated.connect(on_boss_defeated)

	bulwark._on_died()
	assert_true(record["count"] == 1, "Bulwark death in-game emits EventBus.boss_defeated")

	# Second call when already dead must not re-emit
	bulwark._on_died()
	assert_true(record["count"] == 1, "Bulwark second _on_died call does not re-emit boss_defeated")

	EventBus.boss_defeated.disconnect(on_boss_defeated)
	bulwark.free()


func test_pooled_arrow_reuse_after_five_seconds() -> void:
	print("\n[GROUP 17] Testing Pooled Arrow Reuse After 5 Seconds")
	var pool_scene := preload("res://entities/projectile/projectile_pool.tscn")
	var pool: ProjectilePool = pool_scene.instantiate()
	add_child(pool)

	var arrow_scene := preload("res://entities/projectile/arrow_projectile.tscn")
	var arrow: ArrowProjectile = pool.acquire(arrow_scene) as ArrowProjectile
	assert_true(arrow != null and is_instance_valid(arrow), "Arrow acquired from pool")

	var lt := arrow.get_node_or_null("LifeTimer") as Timer
	assert_true(lt == null or lt.is_stopped(), "LifeTimer is not running on pooled arrow")

	arrow.release()
	assert_true(not arrow.in_use, "Arrow released back to pool")

	# Wait 5.6s of game time (fast-forwarded by temporary high time_scale so test is fast)
	var prev_scale := Engine.time_scale
	Engine.time_scale = 50.0
	await TimeManager.wait_game(5.6)
	Engine.time_scale = prev_scale

	# Arrow in pool must still be valid and not freed by any inherited LifeTimer
	assert_true(is_instance_valid(arrow) and not arrow.is_queued_for_deletion(), "Arrow in pool is still valid after 5.6s of game time")

	# Acquire again from pool: must succeed without 'invalid previously freed instance' error
	var reacquired: ArrowProjectile = pool.acquire(arrow_scene) as ArrowProjectile
	assert_true(reacquired != null and is_instance_valid(reacquired), "Reacquired pooled arrow is valid")
	assert_true(reacquired == arrow, "Reacquired arrow is the same pooled instance")

	reacquired.release()
	pool.free()
