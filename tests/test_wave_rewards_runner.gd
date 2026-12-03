extends Node

## Automated test runner for:
## - Wave FSM (PREP-COMBAT-PREP), clear time, fast forward kept across a clear
## - XpTracker (hit_by_commander 100% vs 50%, level curve 5, 14, 27, 44, pending_picks)
## - Commander kill gold bonus (frontline_gold_mult = 1.25)
## - Commander kill gold in the wave total: wave_gold_base, cull, wallet at the clear (group 3B)
## - Boss gold paid at the clear is not multiplied by frontline_gold_mult (group 3C)
## - Kill gold comes from WaveRewardTable with the commander bonus applied once (enemy.gd)

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const ARCHER_SCENE: PackedScene = preload("res://entities/enemy/archer.tscn")
const BRUTE_SCENE: PackedScene = preload("res://entities/enemy/brute.tscn")
const XP_TRACKER_SCRIPT := preload("res://systems/xp/xp_tracker.gd")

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
	test_boss_gold_only_on_boss_defeated()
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
	print("\n[GROUP 1] Testing XpTracker Level Curve (5, 14, 27, 44)")
	var xp_tracker = XP_TRACKER_SCRIPT.new()
	add_child(xp_tracker)
	xp_tracker.reset()

	assert_true(xp_tracker.commander_level == 0, "Commander starts at level 0")
	assert_true(xp_tracker.pending_picks == 0, "pending_picks starts at 0")
	assert_true(xp_tracker.stats.get_xp_to_level(1) == 5, "Level 1 requires 5 XP")
	assert_true(xp_tracker.stats.get_xp_to_level(2) == 9, "Level 2 requires 9 XP")
	assert_true(xp_tracker.stats.get_xp_to_level(3) == 13, "Level 3 requires 13 XP")
	assert_true(xp_tracker.stats.get_xp_to_level(4) == 17, "Level 4 requires 17 XP")

	var levels_emitted: Array[int] = []
	var on_level_up := func(lv: int, _picks: int): levels_emitted.append(lv)
	EventBus.level_up.connect(on_level_up)

	# Add 4.0 XP -> Still Level 0
	xp_tracker.add_xp(4.0)
	assert_true(xp_tracker.commander_level == 0, "4 XP is not enough for Level 1")
	assert_true(xp_tracker.xp == 4.0, "Current level XP is 4.0")

	# Add 1.0 XP -> Reaches 5.0 XP -> Level 1 (Accumulated 5)
	xp_tracker.add_xp(1.0)
	assert_true(xp_tracker.commander_level == 1, "5 accumulated XP reaches Level 1")
	assert_true(xp_tracker.pending_picks == 1, "pending_picks is 1 after 1 level up")
	assert_true(xp_tracker.xp == 0.0, "XP progress resets to 0 upon exact level up")

	# Add 9.0 XP -> Reaches 14.0 XP -> Level 2 (Accumulated 14)
	xp_tracker.add_xp(9.0)
	assert_true(xp_tracker.commander_level == 2, "14 accumulated XP reaches Level 2")
	assert_true(xp_tracker.pending_picks == 2, "pending_picks is 2 after 2 level ups")

	# Add 13.0 XP -> Reaches 27.0 XP -> Level 3 (Accumulated 27)
	xp_tracker.add_xp(13.0)
	assert_true(xp_tracker.commander_level == 3, "27 accumulated XP reaches Level 3")
	assert_true(xp_tracker.pending_picks == 3, "pending_picks is 3 after 3 level ups")

	# Add 17.0 XP -> Reaches 44.0 XP -> Level 4 (Accumulated 44)
	xp_tracker.add_xp(17.0)
	assert_true(xp_tracker.commander_level == 4, "44 accumulated XP reaches Level 4")
	assert_true(xp_tracker.pending_picks == 4, "pending_picks is 4 after 4 level ups")

	# Test reward_picked decrements pending_picks
	EventBus.reward_picked.emit(&"whirlwind", &"active", 1)
	assert_true(xp_tracker.pending_picks == 3, "reward_picked decrements pending_picks to 3")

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
	# 1. Grunt killed by tower only (base XP 1)
	EventBus.enemy_died.emit(&"grunt", Vector3.ZERO, 4, 1, false, false)
	assert_true(is_equal_approx(xp_tracker.xp, 1.0 * tow), "Tower-only Grunt kill gives %.2f XP" % tow)
	assert_true(is_equal_approx(xp_tracker.total_xp_from_towers, 1.0 * tow), "total_xp_from_towers recorded %.2f" % tow)

	# 2. Grunt killed with hit_by_commander (base XP 1)
	EventBus.enemy_died.emit(&"grunt", Vector3.ZERO, 4, 1, false, true)
	assert_true(is_equal_approx(xp_tracker.xp, tow + cmd), "Commander Grunt kill adds %.2f XP" % cmd)
	assert_true(is_equal_approx(xp_tracker.total_xp_from_commander, cmd), "total_xp_from_commander recorded %.2f" % cmd)

	# 3. Archer killed by tower only (base XP 2)
	EventBus.enemy_died.emit(&"archer", Vector3.ZERO, 7, 2, false, false)
	assert_true(is_equal_approx(xp_tracker.xp, 3.0 * tow + cmd), "Tower-only Archer kill adds %.2f XP" % (2.0 * tow))

	# 4. Brute killed with hit_by_commander (base XP 5): crosses the 5 XP of level 1
	var before_brute: float = float(xp_tracker.xp)
	EventBus.enemy_died.emit(&"brute", Vector3.ZERO, 20, 5, false, true)
	assert_true(xp_tracker.commander_level == 1, "XP from Brute triggers Level 1")
	assert_true(is_equal_approx(xp_tracker.xp, before_brute + 5.0 * cmd - 5.0), "XP remainder carries over to Level 1")

	# 5. Culled enemy gives 0 XP
	var xp_before: float = float(xp_tracker.xp)
	EventBus.enemy_died.emit(&"brute", Vector3.ZERO, 20, 5, true, false)
	assert_true(xp_tracker.xp == xp_before, "Culled enemy gives 0 XP (is_cull == true)")

	# 6. Boss kill gives 30 XP
	EventBus.enemy_died.emit(&"bulwark", Vector3.ZERO, 100, 15, false, true)
	assert_true(xp_tracker.commander_level >= 2, "Boss kill (30 XP) advances Commander Level")

	xp_tracker.free()


func test_commander_kill_gold_multiplier() -> void:
	print("\n[GROUP 3] Testing Commander Kill Gold Multiplier (frontline_gold_mult = 1.25)")
	assert_true(GameConfig.frontline_gold_mult == 1.25, "GameConfig.frontline_gold_mult is 1.25")

	var grunt: Enemy = GRUNT_SCENE.instantiate() as Enemy
	grunt.position = Vector3(0.0, 0.0, 0.0)
	add_child(grunt)

	var deltas: Array[int] = []
	var on_gold_delta := func(d: int): deltas.append(d)
	EventBus.gold_delta.connect(on_gold_delta)

	# 1. Kill without hit_by_commander -> rounded table kill gold
	grunt.spawn_grace = false
	grunt.hit_by_commander = false
	grunt._on_died()
	var plain_gold: int = int(round(GameConfig.wave_rewards.get_kill_gold(grunt.data.gold_reward, 1, false)))
	assert_true(deltas.size() == 1 and deltas[0] == plain_gold, "Regular enemy death emits the rounded kill gold")

	grunt.free()

	# 2. Kill with hit_by_commander -> table kill gold with frontline_gold_mult
	deltas.clear()
	var grunt_comm: Enemy = GRUNT_SCENE.instantiate() as Enemy
	grunt_comm.position = Vector3(0.0, 0.0, 0.0)
	add_child(grunt_comm)

	grunt_comm.spawn_grace = false
	grunt_comm.hit_by_commander = true
	grunt_comm._on_died()
	var commander_gold: int = int(round(GameConfig.wave_rewards.get_kill_gold(grunt_comm.data.gold_reward, 1, true)))
	assert_true(deltas.size() == 1 and deltas[0] == commander_gold, "Commander hit enemy death emits the rounded kill gold with frontline_gold_mult")

	grunt_comm.free()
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
	print("\n[GROUP 3B] Commander kill gold in the wave total (WaveManager wave 1)")
	var wave_manager := WaveManager.new()
	add_child(wave_manager)
	EventBus.next_wave_requested.emit()
	assert_true(wave_manager.current_wave == 1, "WaveManager is on wave 1")
	assert_true(wave_manager._wave_gold_base == 0.0, "wave_gold_base starts at 0 in COMBAT")

	# Without the flag: the table kill gold.
	var plain := _kill_grunt(false)
	var base: float = GameConfig.wave_rewards.get_kill_gold(plain.data.gold_reward, 1, false)
	assert_true(base > 0.0, "Grunt kill gold is positive")
	assert_true(is_equal_approx(wave_manager._wave_gold_base, base), "Grunt kill gold on wave 1 comes from WaveRewardTable")

	# With the flag: the same kill gold with frontline_gold_mult applied once.
	var before: float = wave_manager._wave_gold_base
	var flagged := _kill_grunt(true)
	var flagged_gold: float = GameConfig.wave_rewards.get_kill_gold(flagged.data.gold_reward, 1, true)
	assert_true(is_equal_approx(wave_manager._wave_gold_base - before, flagged_gold), "Kill with the commander flag adds the commander kill gold to wave_gold_base")
	assert_true(wave_manager._wave_gold_base > before + base, "Flagged kill adds more than an unflagged one")

	# A culled enemy adds nothing, flag or not.
	var culled_before: float = wave_manager._wave_gold_base
	EventBus.enemy_died.emit(&"grunt", Vector3.ZERO, base, 1, true, true)
	assert_true(wave_manager._wave_gold_base == culled_before, "Culled kill with the commander flag adds no gold")
	wave_manager.free()
	await _free_after_nav_setup([plain, flagged])

	# Wave with a single flagged Grunt: the clear pays the accumulated kill gold.
	var gold_mgr := GoldManager.new()
	add_child(gold_mgr)
	gold_mgr.reset()
	var start := gold_mgr.gold
	var clear_manager := WaveManager.new()
	add_child(clear_manager)
	EventBus.next_wave_requested.emit()
	var single := _kill_grunt(true)
	assert_true(is_equal_approx(clear_manager._wave_gold_base, flagged_gold), "wave_gold_base holds the commander kill gold before the clear")
	_end_wave(clear_manager)
	assert_true(clear_manager.waves_cleared == 1, "The single-Grunt wave is cleared")
	assert_true(gold_mgr.gold - start == WaveRewardTable.floor_gold(flagged_gold), "The clear pays the commander kill gold")
	clear_manager.free()
	gold_mgr.free()
	await _free_after_nav_setup([single])


func test_boss_gold_ignores_commander_multiplier() -> void:
	print("\n[GROUP 3C] Boss gold is not multiplied by frontline_gold_mult")
	var wave := 5
	var gold_mgr := GoldManager.new()
	add_child(gold_mgr)
	gold_mgr.reset()
	var start := gold_mgr.gold
	var wave_manager := WaveManager.new()
	wave_manager.current_wave = wave
	add_child(wave_manager)

	var bulwark: Bulwark = preload("res://entities/enemy/bulwark.tscn").instantiate() as Bulwark
	bulwark.data = preload("res://data/bosses/bulwark_boss.tres")
	bulwark.spawn_grace = false
	bulwark.is_in_spawn_zone = false
	add_child(bulwark)
	bulwark.hit_by_commander = true
	# Emits boss_defeated and enemy_died with the commander flag.
	bulwark._on_died()
	assert_true(wave_manager._boss_defeated_this_wave, "Boss death marks the boss as defeated this wave")
	assert_true(wave_manager._wave_gold_base == 0.0, "Boss death adds no kill gold")

	_end_wave(wave_manager)
	var expected_boss := WaveRewardTable.floor_gold(GameConfig.wave_rewards.get_boss_gold(wave))
	var gain: int = gold_mgr.gold - start
	assert_true(gain == expected_boss, "Boss gold paid is boss_gold_base scaled by wave only, no frontline_gold_mult")
	assert_true(gain != int(floor(float(expected_boss) * GameConfig.frontline_gold_mult)), "Boss gold differs from the boss gold with frontline_gold_mult applied")

	wave_manager.free()
	gold_mgr.free()
	await _free_after_nav_setup([bulwark])


func test_wave_clear_and_wallet_crediting(speed: int) -> void:
	print("\n[GROUP 5] Testing Wave Clear & Wallet Crediting at x%d" % speed)
	var gold_mgr := GoldManager.new()
	add_child(gold_mgr)
	gold_mgr.reset()
	var starting_gold := gold_mgr.gold

	var wave_manager := WaveManager.new()
	add_child(wave_manager)

	var cleared: Array[int] = []
	var on_cleared := func(w: int): cleared.append(w)
	EventBus.wave_cleared.connect(on_cleared)

	# 1. Start prep and begin combat via next_wave_requested
	EventBus.next_wave_requested.emit()
	assert_true(gold_mgr.gold == starting_gold, "Wallet does NOT change when combat starts")

	# 2. Simulate 4 Grunts dying: 2 with hit_by_commander, 2 tower-only; the kill gold already carries the commander bonus
	var grunt_gold: int = preload("res://data/enemies/grunt.tres").gold_reward
	var kg_cmd: float = GameConfig.wave_rewards.get_kill_gold(grunt_gold, 1, true)
	var kg_plain: float = GameConfig.wave_rewards.get_kill_gold(grunt_gold, 1, false)
	EventBus.enemy_died.emit(&"grunt", Vector3.ZERO, kg_cmd, 1, false, true)
	EventBus.enemy_died.emit(&"grunt", Vector3.ZERO, kg_cmd, 1, false, true)
	EventBus.enemy_died.emit(&"grunt", Vector3.ZERO, kg_plain, 1, false, false)
	EventBus.enemy_died.emit(&"grunt", Vector3.ZERO, kg_plain, 1, false, false)

	assert_true(gold_mgr.gold == starting_gold, "Wallet does NOT change when enemies die in COMBAT")

	# Different clear times must credit the same accumulated gold.
	TimeManager.set_time_scale(speed)
	wave_manager.set("_clear_time", 15.0 * speed)
	var kills: int = wave_manager._kills_by_type.get("grunt", 0)
	assert_true(kills == 4, "Wave records 4 Grunt kills")

	_end_wave(wave_manager)

	# Verify wallet crediting:
	var expected_gain := WaveRewardTable.floor_gold(2.0 * kg_cmd + 2.0 * kg_plain)
	assert_true(gold_mgr.gold == starting_gold + expected_gain, "Wallet credits the accumulated gold at the clear")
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
	wave_manager.current_wave = 5 # wave 5 is boss wave interval
	add_child(wave_manager)

	# 1. End combat on wave 5 WITHOUT boss_defeated firing -> No boss gold
	_end_wave(wave_manager)
	assert_true(gold_mgr.gold == starting_gold, "Wave 5 without boss_defeated gives 0 boss gold")
	wave_manager.free()

	# 2. End combat on wave 5 WITH boss_defeated firing -> Grants boss gold
	var wave_manager_boss := WaveManager.new()
	wave_manager_boss.current_wave = 5
	add_child(wave_manager_boss)

	EventBus.boss_defeated.emit()
	_end_wave(wave_manager_boss)

	var expected_boss_gold := WaveRewardTable.floor_gold(GameConfig.wave_rewards.get_boss_gold(5))
	assert_true(gold_mgr.gold == starting_gold + expected_boss_gold, "Wave 5 with boss_defeated gives scaled boss gold")

	wave_manager_boss.free()
	gold_mgr.free()


func test_loss_cancels_wave_gold_and_bonus() -> void:
	print("\n[GROUP 8] Testing Loss: Abandons pending gold")
	var gold_mgr := GoldManager.new()
	add_child(gold_mgr)
	gold_mgr.reset()
	var starting_gold := gold_mgr.gold

	var wave_manager := WaveManager.new()
	add_child(wave_manager)

	EventBus.next_wave_requested.emit()

	# Kill enemy
	EventBus.enemy_died.emit(&"grunt", Vector3.ZERO, 4, 1, false, true)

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
	wm_x1.wave_state = Enums.WaveState.COMBAT
	wm_x1.set("_first_enemy_spawned", true)
	for i in 150:
		wm_x1._physics_process(0.1 * Engine.time_scale)
	var clear_time_x1: float = wm_x1.get("_combat_timer")
	assert_true(is_equal_approx(clear_time_x1, 15.0), "Combat timer reaches 15.0s game time at x1")

	# 2. Simulate same encounter cleared at x3 speed (fast-forward finishes in 1/3 the wall clock time)
	TimeManager.set_time_scale(3)
	var wm_x3 := WaveManager.new()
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
	var dot_tick := DamageInfo.new(4, Enums.DamageType.BLAST, "commander")
	grunt.take_damage(dot_tick)

	assert_true(grunt.hit_by_commander, "Grunt hit_by_commander is true after commander DoT tick")

	grunt._on_died()

	assert_true(is_equal_approx(xp_tracker.wave_xp_commander, GameConfig.xp_commander_pct), "Commander DoT kill awarded the commander share of XP")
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
	assert_true(bulwark.get_resist(Enums.DamageType.PIERCE) <= 0.0, "Bulwark Phase 1 is immune to PIERCE (resist <= 0.0)")
	assert_true(bulwark.get_resist(Enums.DamageType.MAGIC) <= 0.0, "Bulwark Phase 1 is immune to MAGIC (resist <= 0.0)")
	assert_true(bulwark.get_resist(Enums.DamageType.SLASH) > 0.0, "Bulwark Phase 1 takes SLASH damage")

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
