extends Node
## Runner for the last-hit economy:
## - the killing hit names the killer: commander sword, commander burn -> HERO; tower -> TOWER;
##   a cull -> OTHER with no gold, no Mithril, no kill
## - kill gold goes to the wallet the frame the unit dies, with gold_carry and the gold bonus
## - enemy_died carries every kill field
## - Mithril drops: per-wave generator from run_seed, about 1% for Grunt and Archer, 2% for the rest,
##   boss 5 on the main map and none in the Hazard Trial room
## - kill and boss prestige are added at once, the wave clear only adds the PREP prestige
## - the PREP heal skips the Heal Station

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const BRUTE_SCENE: PackedScene = preload("res://entities/enemy/brute.tscn")
const BULWARK_SCENE: PackedScene = preload("res://entities/enemy/bulwark.tscn")
const HEAL_STATION_SCENE: PackedScene = preload("res://entities/tower/heal_station.tscn")
const HEAL_STATION_DATA: TowerData = preload("res://data/towers/heal_station.tres")

var passes: int = 0
var fails: int = 0
var _died: Array = []
var _rs: RunState
var _gold: GoldManager
var _sword: Node3D


func _ready() -> void:
	print("\n=======================================================")
	print("              LAST-HIT ECONOMY RUNNER TEST             ")
	print("=======================================================")
	EventBus.enemy_died.connect(_on_died)
	_rs = RunState.new()
	add_child(_rs)
	_gold = GoldManager.new()
	add_child(_gold)
	_sword = Node3D.new()
	_sword.add_to_group(&"commander")
	add_child(_sword)
	# GoldManager resets itself deferred from _ready.
	await get_tree().process_frame

	await test_killer_source()
	await test_gold_paid_at_once()
	await test_mithril_rng()
	await test_mithril_rates()
	await test_boss_reward_at_death()
	test_heal_station_not_healed()

	EventBus.enemy_died.disconnect(_on_died)
	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================")
	get_tree().quit(1 if fails > 0 else 0)


func assert_true(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] " + msg)
	else:
		fails += 1
		print("  [FAIL] " + msg)


func _on_died(enemy_type: StringName, wave: int, gold: int, xp: float, mithril: int, pos: Vector3, killer: StringName, cmd: bool, hazard: bool) -> void:
	_died.append({"type": enemy_type, "wave": wave, "gold": gold, "xp": xp, "mithril": mithril, "pos": pos,
			"killer": killer, "cmd": cmd, "hazard": hazard})


func _unit(scene: PackedScene = GRUNT_SCENE, wave: int = 1) -> Enemy:
	var e := scene.instantiate() as Enemy
	e.apply_wave_scale(1.0, 1.0, 1.0, wave)
	add_child(e)
	e.spawn_grace = false
	e.is_in_spawn_zone = false
	return e


func _free_later(nodes: Array) -> void:
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	for n in nodes:
		if is_instance_valid(n):
			n.free()


func test_killer_source() -> void:
	print("\n[CASE] test_killer_source")
	_died.clear()
	var units: Array = []

	var by_sword := _unit()
	units.append(by_sword)
	by_sword.health.take_damage(DamageInfo.new(99999, Enums.DamageType.SLASH, _sword))
	assert_true(by_sword.killer_source == &"HERO" and _died.back().killer == &"HERO", "A sword kill is a HERO kill")
	assert_true(_died.back().cmd and _died.back().wave == 1 and not _died.back().hazard, "enemy_died carries the commander flag, the wave and in_hazard")
	assert_true(_died.back().gold == int(round(GameConfig.wave_rewards.get_kill_gold(by_sword.data.gold_reward, 1, true))), "A HERO kill shows the full kill gold")
	assert_true(_died.back().xp > 0.0, "enemy_died carries the XP of the kill")

	var by_tower := _unit()
	units.append(by_tower)
	by_tower.health.take_damage(DamageInfo.new(99999, Enums.DamageType.PIERCE, null))
	assert_true(_died.back().killer == &"TOWER", "A tower kill is a TOWER kill")
	assert_true(_died.back().gold == int(round(GameConfig.wave_rewards.get_kill_gold(by_tower.data.gold_reward, 1, false))), "A TOWER kill shows tower_last_hit_gold_pct of the gold")

	# The commander hit first, a tower finished it: the last hit decides.
	var finished := _unit()
	units.append(finished)
	finished.health.take_damage(DamageInfo.new(1, Enums.DamageType.SLASH, _sword))
	finished.health.take_damage(DamageInfo.new(99999, Enums.DamageType.PIERCE, null))
	assert_true(_died.back().killer == &"TOWER" and _died.back().cmd, "Only the last hit decides the gold; the commander flag stays for XP")

	# A commander burn tick is a HERO kill, even with the commander far away.
	var burnt := _unit()
	units.append(burnt)
	burnt.health.hp = 1
	burnt.apply_burn(10.0, 2.0, Enums.DamageType.MAGIC, _sword)
	burnt._tick_status(1.05)
	assert_true(burnt.is_dead and _died.back().killer == &"HERO", "A commander burn tick is a HERO kill")

	# A cull is no kill.
	var gold_before := _gold.gold
	var mithril_before := _rs.mithril
	var culled := _unit()
	units.append(culled)
	culled.cull(&"STUCK")
	assert_true(_died.back().killer == &"OTHER" and _died.back().gold == 0 and _died.back().mithril == 0, "A cull is OTHER with no gold and no Mithril")
	assert_true(_gold.gold == gold_before and _rs.mithril == mithril_before, "A cull pays nothing")
	await _free_later(units)


func test_gold_paid_at_once() -> void:
	print("\n[CASE] test_gold_paid_at_once")
	var saved_pct := _rs.gold_pct_meta
	_rs.gold_pct_meta = 0.0
	_gold.gold_carry = 0.0
	var start := _gold.gold
	var units: Array = []
	var each: float = GameConfig.wave_rewards.get_kill_gold(GRUNT_SCENE.instantiate().data.gold_reward, 1, false)
	for i in 10:
		var e := _unit()
		units.append(e)
		e.health.take_damage(DamageInfo.new(99999, Enums.DamageType.PIERCE, null))
	assert_true(_gold.gold - start == WaveRewardTable.floor_gold(10.0 * each), "Ten tower kills pay the summed fractions at once (MT2)")

	_rs.gold_pct_meta = 0.5
	_gold.gold_carry = 0.0
	start = _gold.gold
	var hero := _unit()
	units.append(hero)
	hero.health.take_damage(DamageInfo.new(99999, Enums.DamageType.SLASH, _sword))
	var full: float = GameConfig.wave_rewards.get_kill_gold(hero.data.gold_reward, 1, true)
	assert_true(_gold.gold - start == WaveRewardTable.floor_gold(full * 1.5), "The gold bonus is applied after the last-hit share")
	assert_true(_died.back().gold == int(round(full)), "The floating number shows the kill gold before the bonus")

	var prestige_before := _rs.prestige_pending
	var p := _unit()
	units.append(p)
	p.health.take_damage(DamageInfo.new(99999, Enums.DamageType.PIERCE, null))
	assert_true(_rs.prestige_pending - prestige_before == p.data.prestige_reward and _rs.wave_prestige_buffer == 0, "Kill prestige goes to prestige_pending at once, no wave buffer")
	_rs.gold_pct_meta = saved_pct
	await _free_later(units)


func test_mithril_rng() -> void:
	print("\n[CASE] test_mithril_rng")
	var a := RunState.new()
	var b := RunState.new()
	a.run_seed = 1234
	b.run_seed = 1234
	var seq_a: Array = []
	var seq_b: Array = []
	for i in 200:
		seq_a.append(a.roll_mithril(3, 0.3))
		seq_b.append(b.roll_mithril(3, 0.3))
	assert_true(seq_a == seq_b, "Same run_seed and wave give the same drops in the same kill order")
	var c := RunState.new()
	c.run_seed = 1234
	var seq_c: Array = []
	for i in 200:
		seq_c.append(c.roll_mithril(4, 0.3))
	assert_true(seq_c != seq_a, "Each wave has its own generator")
	assert_true(a.roll_mithril(3, 0.0) == 0 and a.roll_mithril(3, 5.0) == 1, "Chance 0 never drops, chance above 1 always drops")
	a.free()
	b.free()
	c.free()

	# A real unit draws from the run's generator of its wave.
	_rs.run_seed = 99
	_rs._mithril_rngs.clear()
	var saved := GameConfig.mithril_drop_pct_basic
	GameConfig.mithril_drop_pct_basic = 1.0
	var before := _rs.mithril
	var e := _unit(GRUNT_SCENE, 2)
	e.health.take_damage(DamageInfo.new(99999, Enums.DamageType.PIERCE, null))
	GameConfig.mithril_drop_pct_basic = saved
	assert_true(_rs.mithril - before == 1 and _died.back().mithril == 1, "A sure drop adds 1 Mithril and enemy_died says so")
	await _free_later([e])


func test_mithril_rates() -> void:
	print("\n[CASE] test_mithril_rates")
	var hits_basic := 0
	var hits_other := 0
	var n := 10000
	for s in 5:
		var rs := RunState.new()
		rs.run_seed = 1000 + s
		for i in n / 5:
			hits_basic += rs.roll_mithril(1, GameConfig.mithril_drop_pct_basic)
			hits_other += rs.roll_mithril(2, GameConfig.mithril_drop_pct_other)
		rs.free()
	var rate_basic := float(hits_basic) / float(n)
	var rate_other := float(hits_other) / float(n)
	print("  [INFO] basic %.4f, other %.4f" % [rate_basic, rate_other])
	assert_true(absf(rate_basic - GameConfig.mithril_drop_pct_basic) < 0.004, "Grunt and Archer drop about mithril_drop_pct_basic")
	assert_true(absf(rate_other - GameConfig.mithril_drop_pct_other) < 0.006, "Other types drop about mithril_drop_pct_other")
	var grunt := GRUNT_SCENE.instantiate() as Enemy
	var brute := BRUTE_SCENE.instantiate() as Enemy
	assert_true(is_equal_approx(grunt._mithril_drop_chance(), GameConfig.mithril_drop_pct_basic) and is_equal_approx(brute._mithril_drop_chance(), GameConfig.mithril_drop_pct_other), "Grunt uses the basic chance, Brute the other one")
	grunt.free()
	brute.free()


func test_boss_reward_at_death() -> void:
	print("\n[CASE] test_boss_reward_at_death")
	var wm := WaveManager.new()
	wm.current_wave = 5
	add_child(wm)
	var gold_before := _gold.gold
	var mithril_before := _rs.mithril
	var prestige_before := _rs.prestige_pending
	var boss := BULWARK_SCENE.instantiate() as Bulwark
	boss.data = preload("res://data/bosses/bulwark_boss.tres")
	add_child(boss)
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	boss.health.take_damage(DamageInfo.new(9999999, Enums.DamageType.PIERCE, null))
	assert_true(boss.is_dead, "The boss died")
	# The payout settles at the end of the frame, after a same-frame loss could cancel it.
	await get_tree().process_frame
	assert_true(_gold.gold - gold_before == wm._boss_gold_amount() and wm._boss_gold_amount() > 0, "A tower-killed boss pays the full boss gold in the frame it dies")
	assert_true(_rs.mithril - mithril_before == GameConfig.boss_mithril_drop, "A boss on the map drops boss_mithril_drop")
	assert_true(_rs.prestige_pending - prestige_before == GameConfig.boss_prestige, "Boss prestige is added in the frame the boss dies")
	assert_true(_died.back().gold == 0 and _died.back().mithril == 0, "The boss enemy_died carries no second reward")

	# The room boss pays nothing here: the Hazard Trial pays its own reward.
	var wm_room := WaveManager.new()
	wm_room.current_wave = 5
	add_child(wm_room)
	wm.free()
	wm_room.wave_state = Enums.WaveState.HAZARD_TRIAL
	mithril_before = _rs.mithril
	EventBus.boss_defeated.emit()
	assert_true(_rs.mithril == mithril_before, "No boss Mithril while the Hazard Trial runs")
	wm_room.free()
	await _free_later([boss])


func test_heal_station_not_healed() -> void:
	print("\n[CASE] test_heal_station_not_healed")
	var station := HEAL_STATION_SCENE.instantiate()
	station.data = HEAL_STATION_DATA
	add_child(station)
	assert_true(not station.heals_on_prep(), "The Heal Station opts out of the PREP heal")
	station.free()
