extends Node

var passes := 0
var fails := 0
var _deaths := 0
var _run_ends := 0
var _zero_hp_reports := 0
var _run_state: RunState
var _commander: CharacterBody3D


func _ready() -> void:
	EventBus.commander_died.connect(func() -> void: _deaths += 1)
	EventBus.commander_hp_changed.connect(func(hp: int, _max_hp: int) -> void:
		if hp == 0:
			_zero_hp_reports += 1)
	EventBus.run_ended.connect(func(_type: StringName, _summary: Dictionary) -> void: _run_ends += 1)
	_run_state = RunState.new()
	add_child(_run_state)
	_commander = preload("res://entities/commander/commander.tscn").instantiate()
	add_child(_commander)
	_commander.set_physics_process(false)
	for child in _commander.get_children():
		child.set_physics_process(false)
	await get_tree().process_frame
	test_snapshot_and_locks()
	test_max_hp_pick_in_room()
	await test_room_death()
	test_outside_recovery_and_level()
	test_uncapped_room_damage()
	await test_damage_sources()
	test_weapon_effects_outside_hazard()
	test_direct_skill_damage_at_commander_level()
	await test_cooldowns_at_each_speed()
	test_cleanup()
	_commander.free()
	_run_state.free()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


func _enter() -> void:
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	EventBus.hazard_trial_entered.emit(1, [&"grunt"])


func _leave() -> void:
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)


## A StatBlock state without the empty lists that taking a weapon off leaves behind.
func _modifiers(state: Dictionary) -> Dictionary:
	var out := {}
	for table in state:
		out[table] = {}
		for stat in state[table]:
			if not (state[table][stat] as Dictionary).is_empty():
				out[table][stat] = state[table][stat]
	return out


func _enemy(boss: bool = false) -> Enemy:
	var scene := "res://entities/enemy/bulwark.tscn" if boss else "res://entities/enemy/grunt.tscn"
	var enemy := (load(scene) as PackedScene).instantiate() as Enemy
	add_child(enemy)
	enemy.position = Vector3(1.2, 0.0, 0.0)
	enemy.set_physics_process(false)
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.health.max_hp = 500
	enemy.health.hp = 500
	return enemy


func test_snapshot_and_locks() -> void:
	var health: HealthComponent = _commander.health
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	health.restore_state(70.0, 100, 0.25)
	_commander.stat_block.set_add(&"sword_damage", &"snapshot_test", 3.0)
	_commander.skill_runner.set_skill_level(&"whirlwind", 1)
	var skills: Dictionary = _commander.skill_runner.export_state()
	skills["cooldowns"][&"whirlwind"] = 4.5
	_commander.skill_runner.import_state(skills)
	_commander._dodge_cooldown_timer = 1.25
	_commander._battle_cry_cd_timer = 7.5
	_run_state.chain_cd = 3.0
	var stats: Dictionary = _commander.stat_block.export_state()
	EventBus.hazard_trial_entered.emit(1, [&"grunt"])
	assert_true(_commander.hazard_trial_state.is_in_room() and not _run_state.hazard_session.is_empty(), "entry stores the snapshot in RunState")
	EventBus.hazard_trial_entered.emit(1, [&"grunt"])
	assert_true(_run_state.hazard_session["hp"] == 70.0, "duplicate entry preserves the original snapshot")
	_commander.take_damage(DamageInfo.new(50, Enums.DamageType.TRUE))
	assert_true(health.hp == 20, "room damage is applied")
	assert_true(_commander._ground_actions_allowed(), "room allows movement and combat commands")
	var repair := _commander.get_node("EmergencyRepair") as EmergencyRepair
	assert_true(not repair.is_near_fortress(), "The room is never near the Fortress, so the repair is refused there")
	_commander.stat_block.set_add(&"sword_damage", &"snapshot_test", 99.0)
	_commander.stat_block.set_mul(&"sword_range", &"room_only", 2.0)
	_commander.skill_runner.set_skill_level(&"whirlwind", 3)
	_commander.skill_runner.set_skill_level(&"firebomb", 1)
	_commander.skill_runner.tick(2.0)
	_commander._dodge_cooldown_timer = 0.0
	_commander._battle_cry_cd_timer = 0.0
	_commander.is_stunned = true
	_run_state.equipped_weapon = &"swift"
	_commander._apply_weapon(&"swift")
	_run_state.chain_cd = 0.0
	var restored_chain: Array[Vector2] = []
	var capture := func(id: StringName, remaining: float, total: float) -> void:
		if id == &"chain_lightning":
			restored_chain.append(Vector2(remaining, total))
	EventBus.skill_cooldown_changed.connect(capture)
	_leave()
	EventBus.skill_cooldown_changed.disconnect(capture)
	assert_true(restored_chain == [Vector2(3.0, 5.0)], "room exit refreshes the shared cooldown with another weapon equipped")
	assert_true(health.hp == 55 and health.max_hp == 100 and health.dot_remainder == 0.25, "50 damage in the room costs 15 outside HP and preserves DoT remainder")
	assert_true(_run_state.equipped_weapon == &"swift" and is_equal_approx(_commander.get_stat(&"sword_range", 2.2), 2.2 * 0.7),
		"the weapon changed in the room stays in hand with its range")
	_run_state.equipped_weapon = &"sword_base"
	_commander._apply_weapon(&"sword_base")
	assert_true(_modifiers(_commander.stat_block.export_state()) == _modifiers(stats), "deep StatBlock snapshot survives room mutations")
	assert_true(_commander.skill_runner.export_state() == skills, "skill slots, levels and cooldowns restored")
	assert_true(_commander._dodge_cooldown_timer == 1.25 and _commander._battle_cry_cd_timer == 7.5, "commander cooldowns restored")
	assert_true(not _commander.is_stunned and _run_state.chain_cd == 3.0, "status and chain cooldown restored")
	assert_true(not DamageCalc.has_cap_hook() and _run_state.hazard_session.is_empty(), "room exit clears cap and session")
	health.restore_state(69.5, 100, 0.125)
	_enter_without_prep()
	health.take_damage(13)
	_leave()
	assert_true(health.get_precise_hp() == 66.5, "the penalty rounds down and preserves fractional outside HP")
	_commander.stat_block.clear_source(&"snapshot_test")
	_commander.skill_runner.reset()



func test_max_hp_pick_in_room() -> void:
	var health: HealthComponent = _commander.health
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	var base_max: int = _commander.stat_block.get_max_hp()
	health.restore_state(60.0, base_max, 0.0)
	_enter()
	health.take_damage(20)
	EventBus.reward_picked.emit(&"vitality", &"PASSIVE", 1)
	assert_true(health.max_hp == base_max and _commander.stat_block.get_max_hp() == base_max,
		"a max HP card picked in the room waits until leaving")
	_leave()
	var raised: int = _commander.stat_block.get_max_hp()
	assert_true(raised == base_max + 15 and health.max_hp == raised,
		"on leaving, the card raises the restored maximum HP: %d / %d" % [health.max_hp, raised])
	# Outside HP minus the room penalty, then the card's max HP gain.
	var expected := 60 - floori(GameConfig.hazard_hp_penalty_pct * 20) + 15
	assert_true(health.hp == expected, "the restored HP gains what the maximum gained, as outside the room: %d, not %d" % [health.hp, expected])
	_commander.stat_block.clear_source(&"vitality")
	health.set_max_hp(_commander.stat_block.get_max_hp())

func _enter_without_prep() -> void:
	EventBus.hazard_trial_entered.emit(1, [&"grunt"])


func test_room_death() -> void:
	_commander.health.restore_state(70.0, 100, 0.0)
	_enter_without_prep()
	_commander.take_damage(DamageInfo.new(1000, Enums.DamageType.TRUE))
	await get_tree().process_frame
	assert_true(_commander.health.hp == 0 and not _commander.is_dead, "room death keeps is_dead false")
	assert_true(_deaths == 0 and _run_ends == 0, "room death emits no commander_died and does not end the run")
	assert_true(_zero_hp_reports == 1, "room death reports zero HP through the existing commander_hp_changed signal")
	var animator: AnimationPlayer = _commander._anim_player
	assert_true(animator.current_animation != String(_commander.ANIM_DEATH), "room death does not play the death animation")
	_leave()
	assert_true(_commander.health.hp == 49, "room death costs 30% of the 70 HP actually lost")
	_commander.health.restore_state(5.0, 100, 0.0)
	_enter_without_prep()
	_commander.health.heal(95)
	_commander.health.take_damage(100)
	_leave()
	assert_true(_commander.health.hp == 1, "the penalty cannot kill the commander outside")


func test_outside_recovery_and_level() -> void:
	var health: HealthComponent = _commander.health
	health.restore_state(70.0, 100, 0.0)
	_enter()
	var room_damage_scale: float = _commander.get_level_damage_scale()
	health.take_damage(20)
	_commander.hazard_trial_state.heal_outside(0.1)
	EventBus.level_up.emit(1, 1)
	var outside_hp := float(_run_state.hazard_session["hp"])
	assert_true(outside_hp == 80.0 + _commander.stats.get_level_hp_bonus(1)
		and health.hp == 50 and health.max_hp == 100
		and _commander.get_level_damage_scale() == room_damage_scale,
		"PREP healing and level growth update the outside snapshot only")
	_leave()
	assert_true(health.get_precise_hp() == outside_hp - 6.0
		and _commander.get_level_damage_scale() > room_damage_scale,
		"leaving applies the penalty after outside recovery and keeps the level growth")
	EventBus.run_started.emit()


func test_uncapped_room_damage() -> void:
	_enter()
	var enemy := _enemy()
	var hit := DamageInfo.outgoing(80.0, 1.0, Enums.DamageType.SLASH, _commander)
	assert_true(enemy.take_damage(hit) == 80, "Room entry leaves basic sword damage uncapped")
	assert_true(enemy.take_damage(DamageInfo.new(80)) == 80, "non-commander damage is not capped")
	assert_true(enemy.take_damage(DamageInfo.new(80, Enums.DamageType.TRUE, _commander)) == 80, "True damage remains uncapped in the room")
	_leave()
	enemy.free()
	_enter()
	var boss := _enemy(true) as Bulwark
	boss.max_core_hp = 900
	boss.current_core_hp = 900
	boss.max_armor_hp = 1200
	boss.current_armor_hp = 1200
	boss.health.max_hp = 2100
	boss.health.hp = 2100
	_commander._apply_weapon(&"frost")
	assert_true(boss.take_damage(DamageInfo.new(500, Enums.DamageType.TRUE, _commander)) == 500, "Boss damage remains uncapped in the room")
	assert_true(is_equal_approx(boss.get_slow_factor(), 0.8), "Frost slows the armored boss")
	_leave()
	boss.free()


func test_damage_sources() -> void:
	var enemy := _enemy()
	enemy.health.restore_state(10000.0, 10000, 0.0)
	_commander.stat_block.set_add(&"sword_damage", &"room_damage_test", 1000.0)
	_commander.stat_block.set_mul(&"skill_damage", &"room_damage_test", 100.0)
	_enter()
	_commander.aim_dir = Vector3.RIGHT
	await get_tree().physics_frame
	await get_tree().physics_frame
	var before := enemy.health.hp
	_commander._start_attack(1)
	_commander._execute_sword_strike(1)
	_commander._end_attack()
	assert_true(before - enemy.health.hp > 50, "Sword strike applies full damage in the room")
	var runner: SkillRunner = _commander.skill_runner
	for id in [&"whirlwind", &"sword_wave"]:
		var slot := runner.set_skill_level(id, 1)
		before = enemy.health.hp
		runner.activate(slot)
		_fly_waves(_commander)
		assert_true(before - enemy.health.hp > 50, "%s applies full damage in the room" % id)
	var firebomb := runner.set_skill_level(&"firebomb", 1)
	_commander.aim_point = enemy.global_position
	runner.activate(firebomb)
	var zone := get_node_or_null("FirebombZone") as FirebombZone
	assert_true(zone != null, "Firebomb creates a zone")
	if zone != null:
		zone.set_physics_process(false)
		_commander._apply_weapon(&"frost")
		before = enemy.health.hp
		zone.tick(1.0)
		assert_true(before - enemy.health.hp > 50, "Firebomb tick applies full damage in the room")
		assert_true(is_equal_approx(enemy.get_slow_factor(), 0.8), "Firebomb ticks proc Frost")
		zone.free()
	before = enemy.health.hp
	_commander._apply_weapon(&"burn")
	enemy.take_damage(DamageInfo.new(1, Enums.DamageType.BLAST, _commander))
	enemy._tick_status(1.0)
	assert_true(before - enemy.health.hp > 51 and enemy.burn_damage_type == Enums.DamageType.BLAST,
		"Burn inherits the triggering type and applies full damage")
	_commander._apply_weapon(&"chain_lightning")
	_run_state.chain_cd = 0.0
	var second := _enemy()
	second.position = Vector3(2.2, 0.0, 0.5)
	var third := _enemy()
	third.position = Vector3(2.2, 0.0, -0.5)
	var fourth := _enemy()
	fourth.position = Vector3(3.2, 0.0, 0.0)
	enemy.in_hazard_room = true
	second.in_hazard_room = true
	third.in_hazard_room = true
	fourth.in_hazard_room = true
	var outsider := _enemy()
	outsider.position = Vector3(1.3, 0.0, 0.0)
	before = enemy.health.hp
	enemy.take_damage(DamageInfo.new(1, Enums.DamageType.SLASH, _commander))
	assert_true(before - enemy.health.hp > 51 and _run_state.chain_cd > 0.0, "The first Chain Lightning bolt and its triggering hit deal damage")
	assert_true(second.health.hp < 450 and third.health.hp < 450 and fourth.health.hp == 500, "Chain visits three distinct targets with deterministic ties")
	assert_true(outsider.health.hp == 500, "chain cannot jump across the room boundary")
	outsider.free()
	before = second.health.hp
	second.take_damage(DamageInfo.new(1, Enums.DamageType.SLASH, _commander))
	assert_true(before - second.health.hp == 1, "chain shares its cooldown across targets and does not recurse")
	_commander._update_cooldowns_and_timers(1.0)
	assert_true(is_equal_approx(_run_state.chain_cd, 4.0), "chain cooldown advances in game time")
	second.free()
	third.free()
	fourth.free()
	var projectile := Projectile.new()
	add_child(projectile)
	projectile.damage = 80
	projectile.source = _commander
	before = enemy.health.hp
	projectile._apply_hit(enemy)
	assert_true(before - enemy.health.hp == 80, "Commander projectile applies full damage in the room")
	_leave()
	assert_true(enemy.take_damage(DamageInfo.new(80, Enums.DamageType.TRUE, _commander)) == 80, "damage is uncapped after leaving")
	_commander.stat_block.clear_source(&"room_damage_test")
	enemy.free()


func test_weapon_effects_outside_hazard() -> void:
	_commander.global_position = Vector3.ZERO
	_commander.aim_dir = Vector3.RIGHT
	EventBus.level_up.emit(30, 1)
	var slash := DamageInfo.new(20, Enums.DamageType.SLASH, _commander)
	var boss := _enemy(true) as Bulwark
	_commander._apply_weapon(&"frost")
	boss.take_damage(slash)
	boss._tick_status(2.0)
	boss.take_damage(slash)
	assert_true(is_equal_approx(boss.get_slow_factor(), 0.8) and is_equal_approx(boss.slow_timer, 3.0),
		"an armored boss receives and refreshes Frost from SLASH hits")
	boss._tick_status(3.0)
	boss.take_damage(DamageInfo.new(20, Enums.DamageType.PIERCE, _commander))
	assert_true(boss.slow_timer == 0.0, "an immune hit does not start Frost")
	boss.free()

	_commander._apply_weapon(&"burn")
	var burning := _enemy()
	var burn_hits: Array[DamageInfo] = []
	burning.health.damaged.connect(func(_amount: int, info: DamageInfo) -> void:
		if info.is_weapon_effect:
			burn_hits.append(info))
	burning.take_damage(DamageInfo.new(1, Enums.DamageType.BLAST, _commander))
	var starting_hp := burning.health.hp
	# Level 30 sword damage: the base 20 grown by damage_growth_per_level each level.
	var base: float = 20.0 * _level_30_scale()
	assert_true(is_equal_approx(burning.burn_per_tick * 5.0, base * 0.5)
		and is_equal_approx(burning.burn_dealt_mult, _commander.get_sword_dealt_mult()),
		"Burn spreads half the level-scaled sword damage over five ticks")
	# Each tick adds raw x dealt to the carried fraction and removes the whole part, so the
	# expected HP loss is the same floor-and-carry sum, compared exactly.
	var expected_loss := 0
	var remainder := burning.health.dot_remainder
	for i in 5:
		var tick := DamageCalc.dot_tick(remainder, burning.burn_per_tick, burning.burn_dealt_mult, 1.0, 1.0)
		expected_loss += int(tick[0])
		remainder = float(tick[1])
	burning._tick_status(5.0)
	assert_true(starting_hp - burning.health.hp == expected_loss,
		"Burn deals half the level-scaled sword damage over five seconds (%d, expected %d)" % [starting_hp - burning.health.hp, expected_loss])
	assert_true(not burn_hits.is_empty() and burn_hits.all(func(info: DamageInfo) -> bool:
		return info.damage_type == Enums.DamageType.BLAST and info.hit_by_commander) and burning.burn_timer == 0.0,
		"Burn preserves the triggering type and credit without refreshing itself")
	burning.take_damage(slash)
	burning._tick_status(3.0)
	var per_tick := burning.burn_per_tick
	burning.take_damage(slash)
	assert_true(burning.burn_timer == 5.0 and burning.burn_per_tick == per_tick, "Burn refreshes without stacking")
	burning.free()

	_commander._apply_weapon(&"chain_lightning")
	var farther := _enemy()
	farther.position = Vector3(2.0, 0.0, 0.0)
	var nearer := _enemy()
	nearer.position = Vector3(1.0, 0.0, 0.0)
	var targets: Array[Enemy] = [farther, nearer]
	var chain_hits: Array[Enemy] = []
	for target in targets:
		target.health.damaged.connect(func(_amount: int, info: DamageInfo) -> void:
			if info.is_weapon_effect:
				chain_hits.append(target))
	_run_state.chain_cd = 0.0
	WhirlwindSkill.cast(_commander, preload("res://data/skills/whirlwind.tres"), 1)
	assert_true(chain_hits == [nearer, farther], "Whirlwind starts the chain at the nearer enemy regardless of tree order")
	chain_hits.clear()
	_run_state.chain_cd = 0.0
	SwordWaveSkill.cast(_commander, preload("res://data/skills/sword_wave.tres"), 1, 1.0, Vector3.RIGHT)
	_fly_waves(_commander)
	assert_true(chain_hits == [nearer, farther], "Sword Wave starts the chain at the nearer enemy")
	chain_hits.clear()
	_run_state.chain_cd = 0.0
	var zone := FirebombZone.new()
	zone.setup(_commander, preload("res://data/skills/firebomb.tres"), 1, 1.0)
	add_child(zone)
	zone.position = farther.position
	zone.tick(1.0)
	assert_true(chain_hits == [nearer, farther], "Firebomb ranks chain targets from the caster")
	chain_hits.clear()
	zone.tick(1.0)
	assert_true(chain_hits.is_empty(), "another Firebomb tick cannot start a chain during cooldown")
	zone.free()
	for target in targets:
		target.free()

	var line: Array[Enemy] = []
	for index in 4:
		var target := _enemy()
		target.position = Vector3(index * 1.5, 0.0, 0.0)
		line.append(target)
	_run_state.chain_cd = 0.0
	line[0].take_damage(DamageInfo.new(1, Enums.DamageType.BLAST, _commander))
	var bolt := maxi(1, roundi(base * 0.2 * _commander.get_sword_dealt_mult()))
	assert_true(line[0].health.hp == 499 - bolt and line[1].health.hp == 500 - bolt
		and line[2].health.hp == 500 - bolt and line[3].health.hp == 500,
		"Chain hits exactly three distinct enemies for one fifth of level-scaled sword damage")
	assert_true(line[1].health.hit_by_commander and line[2].health.hit_by_commander,
		"Chain jumps grant commander credit")
	for target in line:
		target.free()
	EventBus.run_started.emit()


func _level_30_scale() -> float:
	return 1.0 + _commander.stats.damage_growth_per_level * 30


## What one skill percent point deals at level 30: the level scale times the base sword damage over 100.
func _skill_point_30() -> float:
	return _level_30_scale() * _commander.stats.sword_damage / 100.0


func test_direct_skill_damage_at_commander_level() -> void:
	var whirlwind := preload("res://data/skills/whirlwind.tres")
	var sword_wave := preload("res://data/skills/sword_wave.tres")
	var firebomb := preload("res://data/skills/firebomb.tres")
	var blade_tempest := preload("res://data/skills/blade_tempest.tres")
	_commander._apply_weapon(&"sword_base")
	EventBus.level_up.emit(30, 1)
	var target := _enemy()
	var raw_hits: Array[float] = []
	target.health.damaged.connect(func(_amount: int, info: DamageInfo) -> void:
		raw_hits.append(info.raw))

	WhirlwindSkill.cast(_commander, whirlwind, 1)
	assert_true(raw_hits.size() == 1 and is_equal_approx(raw_hits[0], whirlwind.get_value(&"damage", 1) * _skill_point_30()),
		"Whirlwind hit uses level-scaled raw damage")
	raw_hits.clear()
	SwordWaveSkill.cast(_commander, sword_wave, 1, 1.0, Vector3.RIGHT)
	_fly_waves(_commander)
	assert_true(raw_hits.size() == 1 and is_equal_approx(raw_hits[0], sword_wave.get_value(&"damage", 1) * _skill_point_30()),
		"Sword Wave hit uses level-scaled raw damage")
	raw_hits.clear()
	var zone := FirebombZone.new()
	zone.setup(_commander, firebomb, 1, 1.0)
	add_child(zone)
	zone.global_position = target.global_position
	zone.tick(1.0)
	assert_true(raw_hits.size() == 1 and is_equal_approx(raw_hits[0], firebomb.get_value(&"dps", 1) * _skill_point_30()),
		"Firebomb tick uses level-scaled raw damage")
	zone.free()
	raw_hits.clear()
	var burst := TimedSkill.spawn(BladeTempestSkill.new(), _commander, blade_tempest, 1, 1.0,
		_commander.global_position) as BladeTempestSkill
	burst.set_physics_process(false)
	for i in 60:
		if not is_instance_valid(burst) or burst.is_queued_for_deletion():
			break
		burst.tick(1.0 / 60.0)
	var whirl_raw := blade_tempest.get_value(&"whirl_damage", 1) * _skill_point_30()
	assert_true(raw_hits.any(func(raw: float) -> bool: return is_equal_approx(raw, whirl_raw)),
		"Blade Tempest hit uses level-scaled raw damage")
	if is_instance_valid(burst):
		burst.free()
	target.free()
	EventBus.run_started.emit()


func test_cooldowns_at_each_speed() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	_enter()
	_commander._apply_weapon(&"chain_lightning")
	var runner := _commander.get_node("SkillRunner") as SkillRunner
	var slot := runner.set_skill_level(&"whirlwind", 1)
	assert_true(runner.activate(slot) != null, "Whirlwind starts a cooldown in Hazard")
	runner.set_physics_process(true)
	_commander.set_physics_process(true)
	await get_tree().physics_frame
	const PHYSICS_STEPS := 8
	for speed in [1, 2, 3]:
		TimeManager.set_time_scale(speed)
		await get_tree().process_frame
		await get_tree().physics_frame
		_run_state.chain_cd = 2.0
		var skill_cooldown := runner.get_cooldown_left(slot)
		for step in range(PHYSICS_STEPS):
			await get_tree().physics_frame
		var expected := float(PHYSICS_STEPS * speed) / Engine.physics_ticks_per_second
		var elapsed := 2.0 - _run_state.chain_cd
		assert_true(is_equal_approx(elapsed, expected),
			"Chain cooldown in Hazard at x%d advances %.3f game seconds (expected %.3f)" % [speed, elapsed, expected])
		assert_true(is_equal_approx(skill_cooldown - runner.get_cooldown_left(slot), expected),
			"Whirlwind cooldown uses scaled gameplay time in Hazard at x%d" % speed)
	_commander.set_physics_process(false)
	runner.set_physics_process(false)
	TimeManager.reset_time_scale()
	_leave()
	camera.free()


func test_cleanup() -> void:
	_enter()
	EventBus.run_ended.emit(&"ABANDONED", {})
	assert_true(not DamageCalc.has_cap_hook() and not _commander.hazard_trial_state.is_in_room() and _run_state.hazard_session.is_empty(), "abandon clears the hook and session")
	_enter()
	_commander.remove_child(_commander.hazard_trial_state)
	assert_true(not DamageCalc.has_cap_hook() and _run_state.hazard_session.is_empty(), "scene exit clears the hook and session")
	_commander.hazard_trial_state.free()


## Flies every Sword Wave sweep beside caster on by seconds of game time. The enemies here are moved
## by position without a physics frame, so their hurt boxes are pushed to the physics server first.
func _fly_waves(caster: Node, seconds := 1.0) -> void:
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		var hurt := enemy.get_node_or_null(^"HurtBox") as Area3D
		if hurt != null:
			PhysicsServer3D.area_set_transform(hurt.get_rid(), hurt.global_transform)
	for node in caster.get_parent().get_children():
		if node is SwordWaveSkill.Sweep and not node.is_queued_for_deletion():
			node.tick(seconds)
