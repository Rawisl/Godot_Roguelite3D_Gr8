extends Node
## Runner for the active skills: Whirlwind, Sword Wave, Firebomb, Sky Blade's timing, the BOSS_INTRO
## lock and the slot signal of the reward service. Prints PASS/FAIL then quits.

const FORTRESS_SCENE: PackedScene = preload("res://entities/fortress/fortress.tscn")
const SkillTestNumbers = preload("res://tests/skill_test_numbers.gd")
const GRUNT := "res://entities/enemy/grunt.tscn"
const BULWARK := "res://entities/enemy/bulwark.tscn"

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	print("\n=======================================================")
	print("          ACTIVE SKILLS VERIFICATION                    ")
	print("=======================================================")

	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0, 10, 10)
	camera.rotation_degrees = Vector3(-45, 0, 0)
	camera.make_current()

	test_data_tables()
	# The cases below check how the skills hit, on fixed numbers rather than the balance sheet's.
	SkillTestNumbers.pin()
	await test_whirlwind()
	await test_whirlwind_cuts_third_hit()
	await test_sword_wave()
	await test_sword_wave_blocked()
	await test_sword_wave_spawn_zone()
	await test_sword_wave_levels_and_bulwark()
	await test_firebomb()
	await test_firebomb_levels()
	await test_firebomb_high_tier_burn()
	await test_firebomb_landing()
	await test_sky_blade_timing()
	await test_sky_blade_follows_model()
	await test_tier_sizes_and_marks()
	await test_pushes()
	await test_triple_dash_iframe()
	await test_cast_halves_damage()
	await test_dodge_recovery()
	await test_swing_step()
	await test_lunge()
	await test_sky_blade_column()
	await test_blade_rain_marks()
	await test_quick_cast()
	await test_pull_stops_own_steps()
	await test_triple_dash_shockwave()
	await test_blade_rain_seeks()
	await test_blade_rain_aims_itself()
	test_skill_armor_resist()
	await test_sword_damage_type()
	await test_dodge_keeps_effects()
	await test_vortex_pull()
	await test_gravity_well_pull()
	await test_boss_intro_lock()
	await test_reward_slots()
	SkillTestNumbers.unpin()

	print("=======================================================")
	print("ACTIVE SKILLS TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================")
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _new_commander() -> CharacterBody3D:
	var commander: CharacterBody3D = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(commander)
	commander.global_position = Vector3.ZERO
	commander.set_physics_process(false)
	return commander


func _new_enemy(scene: String, pos: Vector3) -> Enemy:
	var enemy: Enemy = (load(scene) as PackedScene).instantiate()
	add_child(enemy)
	enemy.global_position = pos
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.set_physics_process(false)
	# Enough HP that no skill hit here kills a regular unit, so every check reads the full damage.
	if not (enemy is BossEnemy):
		enemy.health.max_hp = 1000
		enemy.health.hp = 1000
	return enemy


func _press_and_step(commander: CharacterBody3D, action: StringName) -> void:
	commander._cmd_input.register_press(action)
	commander.set_physics_process(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	commander.set_physics_process(false)


func _wall(pos: Vector3, groups: Array[StringName]) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1, 2, 8)
	shape.shape = box
	body.add_child(shape)
	for group in groups:
		body.add_to_group(group)
	add_child(body)
	body.global_position = pos
	return body


func _zones() -> Array[FirebombZone]:
	var zones: Array[FirebombZone] = []
	for child in get_children():
		if child is FirebombZone and not child.is_queued_for_deletion():
			zones.append(child)
	return zones


func test_data_tables() -> void:
	print("\n[GROUP 1] Skill numbers")
	var wave: SkillData = load("res://data/skills/sword_wave.tres")
	var bomb: SkillData = load("res://data/skills/firebomb.tres")
	assert_true(wave.validate().is_empty() and bomb.validate().is_empty(), "sword_wave and firebomb pass validate()")
	assert_true(wave.damage_type == Enums.DamageType.PHYSICAL, "Sword Wave is Physical")
	assert_true(bomb.damage_type == Enums.DamageType.MAGIC, "Firebomb is Magic")
	for id in ["sword_wave", "whirlwind", "sky_blade", "blade_tempest", "triple_dash", "blade_rain"]:
		var physical: SkillData = load("res://data/skills/%s.tres" % id)
		assert_true(physical.damage_type == Enums.DamageType.PHYSICAL, "%s deals Physical damage" % id)
	for id in ["firebomb", "vortex_pull", "gravity_well", "ground_pound"]:
		var magic: SkillData = load("res://data/skills/%s.tres" % id)
		assert_true(magic.damage_type == Enums.DamageType.MAGIC, "%s deals Magic damage" % id)
	# Rank C (low tier) and B (high tier): the area is the rank's (Sword Wave 0.6 m wider, Firebomb 0.6 m smaller) at
	# every level, damage grows by level.
	var levels := [1, 2, 3]
	assert_true(levels.all(func(l: int) -> bool: return is_equal_approx(wave.get_tier_value(&"width", l, false), 3.6) and is_equal_approx(wave.get_tier_value(&"width", l, true), 5.1)),
			"Sword Wave is 3.6 m wide at C and 5.1 m at B on every level")
	assert_true(levels.all(func(l: int) -> bool: return is_equal_approx(wave.get_tier_value(&"range", l, false), 4.0) and is_equal_approx(wave.get_tier_value(&"range", l, true), 5.0)),
			"Sword Wave ranges 4 m at C and 5 m at B on every level")
	assert_true(levels.all(func(l: int) -> bool: return is_equal_approx(bomb.get_tier_value(&"radius", l, false), 3.4) and is_equal_approx(bomb.get_tier_value(&"radius", l, true), 4.4)),
			"Firebomb burns 3.4 m at C and 4.4 m at B on every level")
	assert_true(wave.get_value(&"damage", 1) < wave.get_value(&"damage", 2) and wave.get_value(&"damage", 2) < wave.get_value(&"damage", 3)
			and bomb.get_value(&"dps", 1) < bomb.get_value(&"dps", 3), "damage grows with the level")
	assert_true(not wave.values.has(&"cooldown") and not bomb.values.has(&"cooldown"), "no cooldown rows: the rank sets the cooldown")
	assert_true(SkillRunner.REWARD_CONFIG.tier_cooldowns == PackedFloat32Array([6.0, 7.0, 8.0, 10.0]), "rank cooldowns are 6, 7, 8 and 10 s")
	assert_true(SkillRunner.SKILLS.has(wave) and SkillRunner.SKILLS.has(bomb), "SkillRunner knows both skills")
	var pool: RewardPool = load("res://data/config/reward_pool.tres")
	assert_true(pool.skills.has(wave) and pool.skills.has(bomb), "reward pool offers both skills")


func test_whirlwind() -> void:
	print("\n[GROUP 2] Whirlwind: 15 inside 3 m, nothing outside")
	var commander := _new_commander()
	var inside := _new_enemy(GRUNT, Vector3(2.5, 0, 0))
	var outside := _new_enemy(GRUNT, Vector3(3.5, 0, 0))
	var boss := _new_enemy(BULWARK, Vector3(0, 0, 2.5)) as Bulwark
	await get_tree().physics_frame
	await get_tree().physics_frame
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 1)
	var before := inside.health.hp
	var armor_before := boss.current_armor_hp
	assert_true(not boss.hit_by_commander, "Bulwark has no commander hit before Whirlwind")
	commander.skill_runner.activate(0)
	assert_true(before - inside.health.hp == 30, "enemy at 2.5 m takes 30")
	assert_true(outside.health.hp == outside.health.max_hp, "enemy at 3.5 m is untouched")
	assert_true(armor_before - boss.current_armor_hp == 30, "armored Bulwark takes a skill in full (the sword's 60% does not apply)")
	assert_true(boss.hit_by_commander, "Whirlwind counts as a commander hit on Bulwark")
	await get_tree().physics_frame
	inside.free()
	outside.free()
	boss.free()
	commander.free()
	await get_tree().process_frame


func test_whirlwind_cuts_third_hit() -> void:
	print("\n[GROUP 2b] Whirlwind cutting the third combo hit restarts the spinning clip")
	var commander := _new_commander()
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 1)
	var ap: AnimationPlayer = commander._anim_player
	var clip: StringName = commander.ANIM_SKILL_SPIN
	assert_true(ap != null and ap.has_animation(clip), "commander has the spinning clip")
	if ap == null or not ap.has_animation(clip):
		commander.free()
		return
	var length := ap.get_animation(clip).length
	# Third hit has landed and its clip is past the middle, which is when a skill may cut it.
	commander._start_attack(3)
	ap.seek(length * 0.6, true)
	commander._has_struck = true
	commander._try_skill(0)
	assert_true(commander.is_using_skill, "Whirlwind starts while the third hit recovers")
	assert_true(ap.current_animation == clip, "Whirlwind plays the spinning clip")
	assert_true(ap.current_animation_position < 0.1, "spinning clip starts again from the top (at %.2f of %.2f s)" % [ap.current_animation_position, length])
	var anim_time: float = commander.quick_cast_time()
	assert_true(is_equal_approx(ap.get_playing_speed(), length / anim_time), "spinning clip is fitted to the cast time, not the combo speed")
	# Most of the cast later the commander is still spinning, not back to idle.
	ap.advance(anim_time * 0.8)
	assert_true(ap.is_playing() and ap.current_animation == clip, "spinning clip still plays most of the way through the cast")
	commander.free()
	await get_tree().process_frame


func test_sword_wave() -> void:
	print("\n[GROUP 3] Sword Wave: rectangle along the aim")
	var commander := _new_commander()
	commander.aim_dir = Vector3.RIGHT
	var hit_near := _new_enemy(GRUNT, Vector3(1.0, 0, 0))
	var hit_far := _new_enemy(GRUNT, Vector3(3.8, 0, 1.4))
	var too_wide := _new_enemy(GRUNT, Vector3(2.0, 0, 2.0))
	var hit_end := _new_enemy(GRUNT, Vector3(6.0, 0, 0))
	var too_far := _new_enemy(GRUNT, Vector3(7.0, 0, 0))
	var behind := _new_enemy(GRUNT, Vector3(-1.0, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	EventBus.reward_picked.emit(&"sword_wave", &"ACTIVE", 1)
	var casts: Array = []
	var on_cast := func(skill_id: StringName, slot: int, _level: int, _origin: Vector3, size: float) -> void:
		casts.append([skill_id, slot, size])
	EventBus.skill_cast.connect(on_cast)
	var near_before := hit_near.health.hp
	var far_before := hit_far.health.hp
	var data: SkillData = commander.skill_runner.activate(0)
	EventBus.skill_cast.disconnect(on_cast)
	assert_true(data != null and data.id == &"sword_wave", "slot 1 casts Sword Wave")
	assert_true(near_before == hit_near.health.hp and hit_end.health.hp == hit_end.health.max_hp,
			"nothing is hit at the cast: the strike flies with the slash")
	var speed := GameConfig.skill_sword_wave_speed
	_fly_waves(commander, 1.5 / speed)
	assert_true(near_before - hit_near.health.hp == 35 and hit_end.health.hp == hit_end.health.max_hp,
			"the blade 2 m out has hit the enemy at 1 m but not the one at 6 m")
	_fly_waves(commander, 1.0)
	assert_true(far_before - hit_far.health.hp == 35, "enemy 3.8 m ahead, 1.4 m aside takes 35")
	assert_true(too_wide.health.hp == too_wide.health.max_hp, "enemy 1.6 m (to its edge) aside is outside the 3 m width")
	assert_true(hit_end.health.hp < hit_end.health.max_hp, "enemy 6 m ahead is inside the slash's 6.5 m reach (range 4 + 2, from 0.5 m)")
	assert_true(too_far.health.hp == too_far.health.max_hp, "enemy 6.6 m (to its edge) ahead is outside the 6.5 m reach")
	assert_true(behind.health.hp == behind.health.max_hp, "enemy behind the caster is untouched")
	assert_true(hit_near.hit_by_commander, "the hit counts as a commander hit")
	assert_true(casts == [[&"sword_wave", 0, 3.0]], "skill_cast carries the width")
	await get_tree().physics_frame
	for node in [hit_near, hit_far, too_wide, hit_end, too_far, behind, commander]:
		node.free()
	await get_tree().process_frame
	await test_sword_wave_high_tier()


func test_sword_wave_high_tier() -> void:
	print("
[GROUP 3b] Sword Wave high tier: longer reach, a second strike CROSS_DELAY later")
	var commander := _new_commander()
	commander.aim_dir = Vector3.RIGHT
	var near := _new_enemy(GRUNT, Vector3(2.0, 0, 0))
	var far := _new_enemy(GRUNT, Vector3(7.5, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	EventBus.reward_picked.emit(&"sword_wave", &"ACTIVE", 1)
	commander.skill_runner.high_tier[&"sword_wave"] = true
	var before := near.health.hp
	commander.skill_runner.activate(0)
	_fly_waves(commander, SwordWaveSkill.CROSS_DELAY - 0.05)
	assert_true(before - near.health.hp == 35, "the first slash hits as it flies past; no second strike before CROSS_DELAY")
	_fly_waves(commander, 0.5)
	assert_true(far.health.hp < far.health.max_hp, "enemy 7.5 m ahead is inside the high tier's 8.3 m reach")
	assert_true(before - near.health.hp == 70, "the upright slash strikes again after CROSS_DELAY")
	for node in [near, far, commander]:
		node.free()
	await get_tree().process_frame


func test_sword_wave_blocked() -> void:
	print("\n[GROUP 4] Sword Wave stops at a wall, not at a tower")
	var commander := _new_commander()
	commander.aim_dir = Vector3.RIGHT
	var before_wall := _new_enemy(GRUNT, Vector3(1.0, 0, 0))
	var behind_wall := _new_enemy(GRUNT, Vector3(3.0, 0, 0))
	var wall := _wall(Vector3(2.0, 0, 0), [])
	await get_tree().physics_frame
	await get_tree().physics_frame
	EventBus.reward_picked.emit(&"sword_wave", &"ACTIVE", 1)
	commander.skill_runner.activate(0)
	_fly_waves(commander)
	assert_true(before_wall.health.hp < before_wall.health.max_hp, "enemy in front of the wall is hit")
	assert_true(behind_wall.health.hp == behind_wall.health.max_hp, "enemy behind the wall is not")
	wall.add_to_group(&"tower")
	commander.skill_runner.tick(10.0)
	commander.skill_runner.activate(0)
	_fly_waves(commander)
	assert_true(behind_wall.health.hp < behind_wall.health.max_hp, "a tower lets the wave through")
	await get_tree().physics_frame
	for node in [before_wall, behind_wall, wall, commander]:
		node.free()
	await get_tree().process_frame


func _spawn_zone(center: Vector3, shape_name: String) -> Area3D:
	var spawn := Area3D.new()
	spawn.add_to_group(&"spawn_zone")
	var shape := CollisionShape3D.new()
	shape.name = shape_name
	var box := BoxShape3D.new()
	box.size = Vector3(6, 2, 20)
	shape.shape = box
	spawn.add_child(shape)
	add_child(spawn)
	spawn.global_position = center
	return spawn


func test_sword_wave_spawn_zone() -> void:
	print("
[GROUP 4b] Sword Wave stops at the spawn zone edge")
	var commander := _new_commander()
	commander.aim_dir = Vector3.RIGHT
	var spawn := _spawn_zone(Vector3(5, 0, 0), "SpawnShape")
	var before_edge := _new_enemy(GRUNT, Vector3(1.5, 0, 0))
	var inside_zone := _new_enemy(GRUNT, Vector3(3.0, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	EventBus.reward_picked.emit(&"sword_wave", &"ACTIVE", 1)
	commander.skill_runner.activate(0)
	_fly_waves(commander)
	assert_true(before_edge.health.hp < before_edge.health.max_hp, "enemy before the zone edge (x = 2) is hit")
	assert_true(inside_zone.health.hp == inside_zone.health.max_hp, "enemy inside the zone is not")
	var clear := SwordWaveSkill.spawn_zone_distance(commander, Vector3.LEFT, 4.0)
	assert_true(is_equal_approx(clear, 4.0), "aiming away from the zone leaves the range alone")
	await get_tree().physics_frame
	for node in [before_edge, inside_zone, spawn, commander]:
		node.free()
	await get_tree().process_frame


func test_sword_wave_levels_and_bulwark() -> void:
	print("
[GROUP 4c] Sword Wave width by level, armored Bulwark takes 60%")
	var commander := _new_commander()
	commander.aim_dir = Vector3.RIGHT
	var runner: SkillRunner = commander.skill_runner
	var edge_15 := _new_enemy(GRUNT, Vector3(2.0, 0, 2.1))
	var edge_19 := _new_enemy(GRUNT, Vector3(2.0, 0, -2.3))
	await get_tree().physics_frame
	await get_tree().physics_frame
	for level in [1, 2, 3]:
		edge_15.health.hp = edge_15.health.max_hp
		edge_19.health.hp = edge_19.health.max_hp
		EventBus.reward_picked.emit(&"sword_wave", &"ACTIVE", level)
		runner.tick(10.0)
		runner.activate(0)
		_fly_waves(commander)
		var hit_15 := edge_15.health.hp < edge_15.health.max_hp
		var hit_19 := edge_19.health.hp < edge_19.health.max_hp
		assert_true(hit_15 == (level >= 2), "level %d: enemy 1.7 m (to its edge) aside is %s" % [level, "hit" if level >= 2 else "outside"])
		assert_true(hit_19 == (level == 3), "level %d: enemy 1.9 m (to its edge) aside is %s" % [level, "hit" if level == 3 else "outside"])
	await get_tree().physics_frame
	edge_15.free()
	edge_19.free()
	var boss := _new_enemy(BULWARK, Vector3(2.0, 0, 0)) as Bulwark
	boss.current_phase = Enums.BossPhase.ARMORED
	await get_tree().physics_frame
	await get_tree().physics_frame
	EventBus.reward_picked.emit(&"sword_wave", &"ACTIVE", 1)
	runner.tick(10.0)
	var armor_before := boss.current_armor_hp
	var core_before := boss.current_core_hp
	runner.activate(0)
	_fly_waves(commander)
	assert_true(armor_before - boss.current_armor_hp == 35, "35 armor damage on Bulwark: skills hit the armour in full")
	assert_true(boss.current_core_hp == core_before, "Sword Wave leaves the core intact while armor remains")
	boss.free()
	commander.free()
	await get_tree().process_frame


func test_firebomb_levels() -> void:
	print("
[GROUP 5d] Firebomb radius by level")
	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	commander.aim_point = Vector3(5, 0, 0)
	var near := _new_enemy(GRUNT, Vector3(8.2, 0, 0))
	var far := _new_enemy(GRUNT, Vector3(8.7, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	for level in [1, 2, 3]:
		near.health.hp = near.health.max_hp
		far.health.hp = far.health.max_hp
		EventBus.reward_picked.emit(&"firebomb", &"ACTIVE", level)
		runner.tick(10.0)
		runner.activate(0)
		var zone := _zones()[-1]
		zone.tick(1.0)
		assert_true((near.health.hp < near.health.max_hp) == (level >= 2), "level %d: enemy 2.8 m (to its edge) from the centre is %s" % [level, "burnt" if level >= 2 else "outside"])
		assert_true((far.health.hp < far.health.max_hp) == (level == 3), "level %d: enemy 3.3 m (to its edge) from the centre is %s" % [level, "burnt" if level == 3 else "outside"])
		zone.free()
	await get_tree().physics_frame
	near.free()
	far.free()
	commander.free()
	await get_tree().process_frame


func test_firebomb_high_tier_burn() -> void:
	print("
[GROUP 5e] Firebomb high tier: each tick also sets the enemy on fire, on top of the zone's damage")
	var commander := _new_commander()
	var enemy := _new_enemy(GRUNT, Vector3(5, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var bomb := load("res://data/skills/firebomb.tres") as SkillData
	var low := FirebombSkill.cast(commander, bomb, 1, 1.0, Vector3(5, 0, 0))
	low.set_physics_process(false)
	enemy.health.hp = enemy.health.max_hp
	low.tick(1.0)
	var zone_hit := enemy.health.max_hp - enemy.health.hp
	assert_true(zone_hit > 0 and enemy.burn_timer == 0.0, "the low tier only burns the ground: no fire on the enemy")
	low.free()
	enemy.health.hp = enemy.health.max_hp
	var high := FirebombSkill.cast(commander, bomb, 1, 1.0, Vector3(5, 0, 0), true)
	high.set_physics_process(false)
	high.tick(1.0)
	var fire := DamageInfo.skill_hit(bomb.get_tier_value(&"burn_damage", 1, true), 1.0, bomb.damage_type, commander, Vector3.ZERO, true)
	assert_true(is_equal_approx(enemy.burn_timer, 3.0) and is_equal_approx(enemy.burn_per_tick, fire.raw / 3.0),
			"the high tier sets it on fire: burn_damage over 3 s (%.1f a second)" % enemy.burn_per_tick)
	var after_tick := enemy.health.hp
	high.free()
	enemy._tick_status(3.0)
	assert_true(enemy.health.hp < after_tick, "the fire keeps hurting once the zone is gone")
	enemy.free()
	commander.free()
	await get_tree().process_frame


func test_firebomb() -> void:
	print("\n[GROUP 5] Firebomb: 4 ticks of 12, XP flag, skill damage bonus, Bulwark")
	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	var grunt := _new_enemy(GRUNT, Vector3(5, 0, 0))
	var outside := _new_enemy(GRUNT, Vector3(9, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	commander.aim_point = Vector3(5, 0, 0)
	EventBus.reward_picked.emit(&"firebomb", &"ACTIVE", 1)
	var casts: Array = []
	var on_cast := func(skill_id: StringName, _slot: int, _level: int, origin: Vector3, radius: float) -> void:
		casts.append([skill_id, origin, radius])
	EventBus.skill_cast.connect(on_cast)
	runner.activate(0)
	EventBus.skill_cast.disconnect(on_cast)
	var zones := _zones()
	assert_true(zones.size() == 1, "one zone is added beside the commander")
	assert_true(casts.size() == 1 and casts[0][0] == &"firebomb" and (casts[0][1] as Vector3).is_equal_approx(Vector3(5, 0, 0)) and is_equal_approx(casts[0][2], 2.5), "skill_cast carries the landing point and the radius")
	assert_true(is_equal_approx(runner.get_cooldown_left(0), 6.0), "cooldown 6 s, Firebomb's rank C")
	var zone: FirebombZone = zones[0]
	var start := grunt.health.hp
	zone.tick(0.5)
	assert_true(grunt.health.hp == start, "no damage before the first second")
	zone.tick(0.5)
	assert_true(start - grunt.health.hp == 12, "tick 1 deals 12")
	assert_true(grunt.hit_by_commander, "the burn counts as a commander hit")
	zone.tick(1.0)
	zone.tick(1.0)
	assert_true(not zone.is_queued_for_deletion(), "zone lives until the 4th tick")
	zone.tick(1.0)
	assert_true(start - grunt.health.hp == 48, "4 ticks deal 48")
	assert_true(zone.is_queued_for_deletion(), "zone frees itself after the 4th tick")
	assert_true(outside.health.hp == outside.health.max_hp, "enemy outside 2.5 m takes nothing")

	print("[GROUP 5b] +5% skill damage")
	await get_tree().process_frame
	commander.stat_block.set_mul(&"skill_damage", &"test", 0.05)
	runner.tick(10.0)
	grunt.health.hp = grunt.health.max_hp
	grunt.health.dot_remainder = 0.0
	start = grunt.health.hp
	runner.activate(0)
	zone = _zones()[0]
	for i in 4:
		zone.tick(1.0)
	assert_true(start - grunt.health.hp == 50, "4 ticks of 12.6 total 50 with the remainder carried")
	commander.stat_block.clear_source(&"test")

	print("[GROUP 5c] Armored Bulwark: Firebomb in full unless the boss resists Magic")
	await get_tree().process_frame
	var boss := _new_enemy(BULWARK, Vector3(5, 0, 1)) as Bulwark
	var plain_data := boss.data.duplicate(true) as BossData
	plain_data.resisted_types = []
	boss.data = plain_data
	var immune_boss := _new_enemy(BULWARK, Vector3(5, 0, -1)) as Bulwark
	assert_true((immune_boss.data as BossData).resists(Enums.DamageType.MAGIC), "the Bulwark resists Magic")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var immune_events: Array[Node3D] = []
	var on_immune := func(target: Node3D, _info: DamageInfo) -> void: immune_events.append(target)
	EventBus.damage_immune.connect(on_immune)
	runner.tick(10.0)
	var armor_before := boss.current_armor_hp
	var core_before := boss.current_core_hp
	var immune_hp_before := immune_boss.health.hp
	runner.activate(0)
	zone = _zones()[0]
	zone.tick(1.0)
	EventBus.damage_immune.disconnect(on_immune)
	assert_true(armor_before - boss.current_armor_hp == 12, "armored Bulwark takes the full 12 per tick")
	assert_true(boss.current_core_hp == core_before, "Firebomb leaves the core intact while armor remains")
	assert_true(immune_hp_before - immune_boss.health.hp == floori(12.0 * 0.3),
		"the armored Bulwark takes 30% of a Firebomb tick (%d), never nothing" % (immune_hp_before - immune_boss.health.hp))
	assert_true(immune_events.is_empty(), "no damage_immune for a resisted type")
	await get_tree().physics_frame
	zone.free()
	for node in [grunt, outside, boss, immune_boss, commander]:
		node.free()
	await get_tree().process_frame


func test_firebomb_landing() -> void:
	print("\n[GROUP 6] Firebomb landing point")
	var commander := _new_commander()
	var range_limit: float = GameConfig.skill_firebomb_cast_range
	var near := FirebombSkill.landing_point(commander, Vector3(3, 0, 0))
	assert_true(near.is_equal_approx(Vector3(3, 0, 0)), "a point in range is kept")
	var far := FirebombSkill.landing_point(commander, Vector3(0, 0, 30))
	assert_true(far.is_equal_approx(Vector3(0, 0, range_limit)), "a far point is held to the cast range")
	var unseen := FirebombSkill.landing_point(commander, Vector3.INF, Vector3.RIGHT)
	assert_true(unseen.is_equal_approx(Vector3(range_limit, 0, 0)), "no mouse point lands at full range along the aim")

	var spawn := _spawn_zone(Vector3(8, 0, 0), "SpawnShape")
	var pulled := FirebombSkill.landing_point(commander, Vector3(7, 0, 1))
	assert_true(is_equal_approx(pulled.x, 5.0) and is_equal_approx(pulled.z, 1.0), "a point inside the spawn zone moves to its edge")
	var outside := FirebombSkill.landing_point(commander, Vector3(4, 0, 1))
	assert_true(outside.is_equal_approx(Vector3(4, 0, 1)), "a point outside the spawn zone stays")
	spawn.free()
	commander.free()
	await get_tree().process_frame


func test_sky_blade_timing() -> void:
	print("
[GROUP] Sky Blade: blades leave the sword at the clip's cut and hit as they land")
	var commander := _new_commander()
	var sky: Dictionary = commander.CAST_SKILLS[&"sky_blade"]
	var clip_length: float = commander._anim_player.get_animation(sky.clip).length
	var clip_time := float(sky.clip_time)
	var cut: float = commander.get_sky_blade_cut_time()
	assert_true(is_equal_approx(cut, SkyLeap.CUT * clip_time / clip_length), "the cut time follows the clip's cut, played over the cast's clip time")
	assert_true(cut > SkyLeap.TOP * clip_time / clip_length, "the blades leave after the model reaches the top of its leap")
	var leap_to := Vector3(8.0, 0.0, 0.0)
	var top := SkyLeap.top(Vector3.ZERO, leap_to)
	var highest := 0.0
	var steady := true
	var last_x := top.x
	for i in range(1, 41):
		var t := lerpf(SkyLeap.FLIP, SkyLeap.LAND, i / 40.0)
		var at := SkyLeap.model_offset(Vector3.ZERO, leap_to, t)
		highest = maxf(highest, at.y)
		steady = steady and at.x <= last_x + 0.0001
		last_x = at.x
	assert_true(SkyLeap.model_offset(Vector3.ZERO, leap_to, SkyLeap.FLIP).is_equal_approx(top)
			and is_equal_approx(SkyLeap.flip_arc(top.y, 1.0), 0.0),
			"the backflip starts at the top and lands on the spot")
	assert_true(absf(highest - (top.y + SkyLeap.FLIP_RISE)) < 0.05 and steady,
			"the backflip rises %.1f m over the top on its way back, then comes down (got %.2f over %.2f)" % [SkyLeap.FLIP_RISE, highest, top.y])

	var area := SkillAreaFx.new()
	assert_true(is_equal_approx(area.sky_fall_time, SkyBladeSkill.FALL_TIME)
			and is_equal_approx(area.sky_blade_stagger, SkyBladeSkill.STAGGER), "the falling blades use the skill's fall time and stagger")
	area.free()

	var target := Vector3(4.0, 0.0, 0.0)
	var enemy := _new_enemy(GRUNT, target)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var data := load("res://data/skills/sky_blade.tres") as SkillData
	var skill := TimedSkill.spawn(SkyBladeSkill.new(), commander, data, 1, 1.0, target)
	skill.set_physics_process(false)
	var before := enemy.health.hp
	skill.tick(cut)
	assert_true(enemy.health.hp == before, "nothing is hit when the blades leave the sword")
	skill.tick(SkyBladeSkill.FALL_TIME - 0.02)
	assert_true(enemy.health.hp == before, "nothing is hit while the first blade is still falling")
	skill.tick(0.04)
	var first := before - enemy.health.hp
	assert_true(first > 0, "the first blade hits as it lands, cut + fall time after the cast")
	skill.tick(SkyBladeSkill.STAGGER)
	assert_true(before - enemy.health.hp == first * 2, "the second blade hits the stagger later")
	if is_instance_valid(skill):
		skill.free()
	enemy.free()
	commander.free()
	await get_tree().process_frame


func test_sky_blade_follows_model() -> void:
	print("\n[GROUP] Sky Blade: the cut lands where the leaping model cuts down")
	var commander := _new_commander()
	assert_true(commander.get_sky_blade_strike_point() == Vector3.INF, "no strike point without a leap")
	commander._aim_leap(Vector3(8.0, 0.0, 0.0))
	var model := commander._aim_pivot.get_node(^"Model") as Node3D
	model.global_position = commander._aim_pivot.global_position + SkyLeap.model_offset(commander._leap_from,
			commander._leap_to, SkyLeap.CUT)
	var at: Vector3 = commander.get_sky_blade_strike_point()
	assert_true(at.is_equal_approx(Vector3(8.0, 0.0, 0.0)), "with the model at the top the cut lands on the leap target (%s)" % at)
	# The body is moved during the leap: the model goes with it, and so does the cut.
	commander.global_position += Vector3(0.0, 0.0, 2.0)
	model.global_position = commander._aim_pivot.global_position + SkyLeap.model_offset(commander._leap_from,
			commander._leap_to, SkyLeap.CUT)
	at = commander.get_sky_blade_strike_point()
	assert_true(at.is_equal_approx(Vector3(8.0, 0.0, 2.0)), "a moved body moves the cut with its model (%s)" % at)

	var enemy := _new_enemy(GRUNT, Vector3(8.0, 0.0, 2.0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var data := load("res://data/skills/sky_blade.tres") as SkillData
	var skill := TimedSkill.spawn(SkyBladeSkill.new(), commander, data, 1, 1.0, Vector3(8.0, 0.0, 0.0))
	skill.set_physics_process(false)
	var before := enemy.health.hp
	skill.tick(commander.get_sky_blade_cut_time())
	assert_true(skill.global_position.is_equal_approx(Vector3(8.0, 0.0, 2.0)), "at the cut the hit circle moves under the model's cut")
	skill.tick(SkyBladeSkill.FALL_TIME + 0.02)
	assert_true(enemy.health.hp < before, "the enemy where the model cut down is hit")
	if is_instance_valid(skill):
		skill.free()
	commander._land_leap()
	enemy.free()
	commander.free()
	await get_tree().process_frame


func test_tier_sizes_and_marks() -> void:
	print("\n[GROUP] Tier sizes, pull speeds and the marks after which a cut keeps the effect")
	assert_true(is_equal_approx(SwordWaveSkill.reach(4.0), 6.5) and is_equal_approx(SwordWaveSkill.reach(5.0), 7.5),
			"Sword Wave reaches 0.5 + (range + 2), with the range of its tier")
	assert_true(is_equal_approx(GravityWellSkill.pull_speed_at(GravityWellSkill.PULL_START, 6.0), 0.5)
			and is_equal_approx(GravityWellSkill.pull_speed_at(GravityWellSkill.PULL_START + 0.5, 6.0), 3.25)
			and is_equal_approx(GravityWellSkill.pull_speed_at(GravityWellSkill.PULL_START + 1.0, 6.0), 6.0),
			"Gravity Well pulls at 0.5 m/s and reaches 6 m/s 1 s later")
	assert_true(is_equal_approx(SkillRunner.keep_after(&"vortex_pull", false), 1.0)
			and is_equal_approx(SkillRunner.keep_after(&"gravity_well", true), 0.5)
			and is_equal_approx(SkillRunner.keep_after(&"blade_rain", true), BladeRainSkill.great_sword_call())
			and SkillRunner.keep_after(&"blade_rain", false) == INF and SkillRunner.keep_after(&"whirlwind", true) == INF,
			"cuts keep the effect after the full circle, the full sphere and the great sword's call only")
	assert_true(is_equal_approx(BladeRainSkill.held_time(true), BladeRainSkill.great_sword_call() + BladeRainSkill.FINISH_TIME),
			"the high tier Blade Rain holds the caster through its finish")
	var area := SkillAreaFx.new()
	assert_true(is_equal_approx(area.blade_rain_length(true) - BladeRainSkill.great_sword_call(), BladeRainSkill.FINISH_TIME),
			"the high tier finish lasts as long as its effect with five small swords")
	assert_true(area.rain_count == 12 and area.rain_high_count == 5 and is_equal_approx(area.rain_high_size, 3.0),
			"the high tier Blade Rain shows 5 small swords three times as big instead of 12")
	area.free()
	var fast := BladeRainSkill.new()
	fast.data = SkillData.new()
	fast.data.values = {&"speed_ref": PackedFloat32Array([22.0]), &"speed_mult_min": PackedFloat32Array([0.6]),
		&"speed_mult_max": PackedFloat32Array([1.5])}
	fast.level = 1
	assert_true(is_equal_approx(fast.speed_mult(22.0), 1.0) and is_equal_approx(fast.speed_mult(33.0), 1.5)
			and is_equal_approx(fast.speed_mult(11.0), 0.6) and is_equal_approx(fast.speed_mult(60.0), 1.5),
			"a Blade Rain sword hits by its speed over speed_ref, held between 0.6 and 1.5")
	fast.data = SkillData.new()
	assert_true(is_equal_approx(fast.speed_mult(60.0), 1.0), "without speed_ref the speed changes nothing")
	fast.free()
	var rain := BladeRainSkill.new()
	rain.data = load("res://data/skills/blade_rain.tres")
	rain.level = 1
	var plain := [rain.sword_damage(&"damage"), rain.sword_damage(&"launch_damage"), rain.sword_damage(&"crack_damage")]
	rain.high_tier = true
	var big := [rain.sword_damage(&"damage"), rain.sword_damage(&"launch_damage"), rain.sword_damage(&"crack_damage")]
	assert_true(range(3).all(func(i: int) -> bool: return is_equal_approx(big[i] * 5.0, plain[i] * 12.0)),
			"each of the 5 high tier swords hits for 12 / 5 of a low tier sword (%s -> %s)" % [plain, big])
	rain.free()
	var commander := _new_commander()
	var data := load("res://data/skills/triple_dash.tres") as SkillData
	var low := TimedSkill.spawn(TripleDashSkill.new(), commander, data, 1, 1.0, Vector3.ZERO) as TripleDashSkill
	var high := TimedSkill.spawn(TripleDashSkill.new(), commander, data, 1, 1.0, Vector3.ZERO, true) as TripleDashSkill
	low.set_physics_process(false)
	high.set_physics_process(false)
	assert_true(is_equal_approx(low._reach(), data.get_value(&"reach", 1)) and is_equal_approx(high._reach(), data.get_value(&"reach_high", 1)),
			"Triple Dash reaches the reach of its tier (%.1f / %.1f m)" % [low._reach(), high._reach()])
	var bomb := load("res://data/skills/firebomb.tres") as SkillData
	var zone_low := FirebombSkill.cast(commander, bomb, 1, 1.0, Vector3(3, 0, 0))
	var zone_high := FirebombSkill.cast(commander, bomb, 1, 1.0, Vector3(-3, 0, 0), true)
	assert_true(is_equal_approx(zone_low.radius, bomb.get_value(&"radius", 1)) and is_equal_approx(zone_high.radius, bomb.get_value(&"radius_high", 1))
			and zone_high.radius > zone_low.radius, "each Firebomb tier burns its own radius (%.1f / %.1f m)" % [zone_low.radius, zone_high.radius])
	for node in [low, high, zone_low, zone_high, commander]:
		node.free()
	await get_tree().process_frame


func test_pushes() -> void:
	print("\n[GROUP] Ground Pound and Whirlwind push enemies out")
	var commander := _new_commander()
	var near := _new_enemy(GRUNT, Vector3(2.0, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var pound := load("res://data/skills/ground_pound.tres") as SkillData
	GroundPoundSkill.cast(commander, pound, 1, 1.0)
	assert_true(is_equal_approx(near._nudge_offset.length(), 2.0), "the low tier Ground Pound pushes 2 m")
	near._nudge_offset = Vector3.ZERO
	var hits: Array[int] = []
	var on_hit := func(amount: int, _info: DamageInfo) -> void: hits.append(amount)
	near.health.damaged.connect(on_hit)
	near.health.hp = near.health.max_hp
	GroundPoundSkill.cast(commander, pound, 1, 1.0, true)
	near.health.damaged.disconnect(on_hit)
	var share := pound.get_value(&"wave_damage", 1) / pound.get_value(&"damage", 1)
	assert_true(hits.size() == 2 and absi(hits[1] - roundi(hits[0] * share)) <= 1,
			"the high tier hits twice: the low tier's slam, then the shockwave at its own share (%s)" % [hits])
	assert_true(is_equal_approx(near._nudge_offset.length(), pound.get_tier_value(&"radius", 1, true)),
			"the high tier Ground Pound is pushed as far as its radius")
	near._nudge_offset = Vector3.ZERO
	var whirl := load("res://data/skills/whirlwind.tres") as SkillData
	near.health.hp = near.health.max_hp
	var hp := near.health.hp
	WhirlwindSkill.cast(commander, whirl, 1, 1.0, true)
	var after_spin := near.health.hp
	assert_true(after_spin < hp and near._nudge_offset == Vector3.ZERO, "the spin hits at the cast and pushes nothing")
	var delay := WhirlwindSkill.rush_delay(commander)
	assert_true(is_equal_approx(delay, commander.quick_cast_time() + WhirlwindSkill.SPIN_FADE),
			"the air rush waits for the spin and the fade of its sweeps (%.2f s)" % delay)
	await TimeManager.wait_game(delay - 0.1)
	assert_true(near._nudge_offset == Vector3.ZERO and near.health.hp == after_spin, "no shockwave while the spin still shows")
	await TimeManager.wait_game(0.15)
	assert_true(near.health.hp < after_spin, "the shockwave is a second hit of its own")
	assert_true(is_equal_approx(near._nudge_offset.length(), 5.2),
			"then the high tier Whirlwind is pushed 5.2 m, the radius of its air rush")
	near.free()
	commander.free()
	await get_tree().process_frame


## On a phone the swords pick an enemy by themselves, except while a finger on the field steers them.
func test_blade_rain_aims_itself() -> void:
	print("\n[GROUP] Blade Rain on a phone goes for an enemy by itself while no finger steers it")
	var was_phone := PhoneInput.enabled
	PhoneInput.enabled = true
	var commander := _new_commander()
	var near := _new_enemy(GRUNT, Vector3(4.0, 0, 0))
	var far := _new_enemy(GRUNT, Vector3(-8.0, 0, 0))
	var outside := _new_enemy(GRUNT, Vector3(0, 0, GameConfig.skill_blade_rain_range + 2.0))
	await get_tree().physics_frame
	var fx := SkillFxManager.new()
	add_child(fx)
	fx._commander = commander
	commander.tap_point = Vector3.INF
	assert_true(fx._rain_aim(0.0) == near.global_position, "From the cast on they go for the nearest enemy")
	near.global_position = Vector3(9.0, 0, 0)
	assert_true(fx._rain_aim(0.0) == near.global_position, "They keep it while it is in range, a nearer one or not")
	commander.tap_point = Vector3(0, 0, -5.0)
	commander.field_held = true
	assert_true(fx._rain_aim(0.0) == Vector3(0, 0, -5.0), "A finger on the field takes them over")
	commander.field_held = false
	assert_true(fx._rain_aim(0.0) == near.global_position, "The moment it lifts they aim by themselves again")
	near.free()
	assert_true(fx._rain_aim(0.0) == far.global_position, "With their enemy gone they pick the next one")
	far.free()
	assert_true(fx._rain_aim(0.0) == Vector3(0, 0, -5.0), "With none in range they stay where the finger was")
	commander.tap_point = Vector3.INF
	assert_true(fx._rain_aim(0.0) == null, "Or round the spot of the cast before any finger")
	PhoneInput.enabled = false
	assert_true(fx._rain_aim(0.0) == fx._cursor_on_floor(0.0), "On a PC they follow the cursor as before")
	PhoneInput.enabled = was_phone
	fx.free()
	outside.free()
	commander.free()
	await get_tree().process_frame


func test_skill_armor_resist() -> void:
	print("\n[GROUP] Boss armour: skills and the sword take the same resist, set by the damage type")
	for path in ["res://data/bosses/bulwark_boss.tres", "res://data/bosses/skeletal_centipede_boss.tres"]:
		var data := load(path) as BossData
		for type: int in Enums.DamageType.values():
			var boss := BulwarkResistProbe.new(data)
			var sword := DamageInfo.new(100, type)
			var skill := DamageInfo.skill_hit(100.0, 1.0, type, null, Vector3.ZERO)
			skill.raw = 100.0
			DamageCalc.resolve(sword, boss)
			DamageCalc.resolve(skill, boss)
			assert_true(is_equal_approx(sword.resist, skill.resist) and sword.resist > 0.0,
				"%s, %s: a skill and the sword take the same resist (%.2f), never 0" % [data.id, Enums.damage_type_key(type), sword.resist])
			boss.free()
	var info := DamageInfo.skill_hit(100.0, 1.0, Enums.DamageType.MAGIC, null, Vector3.ZERO)
	assert_true(info.is_skill and not DamageInfo.new(10).is_skill, "only skill hits are marked as skills")


## A bare node that answers get_resist for an armored boss, so DamageCalc can be read without a scene.
class BulwarkResistProbe extends Node:
	var _data: BossData

	func _init(data: BossData) -> void:
		_data = data

	func get_resist(type: Enums.DamageType) -> float:
		return _data.get_resist(type, Enums.BossPhase.ARMORED)


func test_sword_damage_type() -> void:
	print("\n[GROUP] Sword hits take the equipped weapon's damage type")
	var commander := _new_commander()
	commander._equipped_weapon_data = null
	assert_true(commander.get_sword_damage_type() == Enums.DamageType.PHYSICAL, "no weapon: Physical")
	commander._equipped_weapon_data = load("res://data/weapons/rampage.tres")
	assert_true(commander.get_sword_damage_type() == Enums.DamageType.PHYSICAL, "Rage sword: Physical")
	commander._equipped_weapon_data = load("res://data/weapons/burn.tres")
	assert_true(commander.get_sword_damage_type() == Enums.DamageType.MAGIC, "burn sword: Magic")
	commander.free()
	await get_tree().process_frame


func test_blade_rain_seeks() -> void:
	print("\n[GROUP] Blade Rain swords go for enemies near the cursor; the high tier ends on the one nearest the caster")
	var commander := _new_commander()
	var near_cursor := _new_enemy(GRUNT, Vector3(10.0, 0, 2.0))
	var far_cursor := _new_enemy(GRUNT, Vector3(10.0, 0, 6.0))
	var near_fox := _new_enemy(GRUNT, Vector3(3.0, 0, 0))
	await get_tree().physics_frame
	var area := SkillAreaFx.new()
	add_child(area)
	var cursor := Vector3(10.0, 0, 0)
	var found := area._enemies_near(cursor, area.rain_seek_radius)
	assert_true(is_equal_approx(area.rain_seek_radius, 3.0) and found == [near_cursor],
			"only the enemy within 3 m of the cursor is a mark")
	var fx := {"end": 6.2, "released": false, "high_tier": false, "caster": commander}
	assert_true(area._rain_prey(fx, 3.0, cursor) == [near_cursor], "the low tier chases round the cursor")
	fx.high_tier = true
	fx.end = 9.2
	assert_true(area._rain_prey(fx, 5.0, cursor) == [near_cursor], "the high tier also goes round the cursor early in the chase")
	var late := area._rain_prey(fx, 9.2 - area.rain_high_seek_time + 0.1, cursor)
	assert_true(not late.is_empty() and late[0] == near_fox, "in its last seconds it goes for the enemies nearest the caster")
	assert_true(area._rain_prey(fx, 1.0, cursor).is_empty(), "nothing is a mark while the swords rise")
	var reach := GameConfig.skill_blade_rain_range
	fx["origin"] = Vector3.ZERO
	fx["target"] = func() -> Vector3: return Vector3(40.0, 1.0, 0.0)
	assert_true(area._rain_target(fx).is_equal_approx(commander.global_position * Vector3(1, 0, 1) + Vector3(reach, 1.0, 0.0)),
			"a far cursor is held to the Blade Rain range from the caster")
	fx["target"] = func() -> Vector3: return Vector3(5.0, 0.0, 0.0)
	assert_true(area._rain_target(fx).is_equal_approx(Vector3(5.0, 0.0, 0.0)), "a near cursor is followed as it is")
	area.free()
	for node in [near_cursor, far_cursor, near_fox, commander]:
		node.free()
	await get_tree().process_frame


func test_triple_dash_shockwave() -> void:
	print("\n[GROUP] Triple Dash high tier: a shockwave after the turn, a hit of its own, then a push")
	var commander := _new_commander()
	var enemy := _new_enemy(GRUNT, Vector3(2.0, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var data := load("res://data/skills/triple_dash.tres") as SkillData
	commander.is_using_skill = true
	var dash := TimedSkill.spawn(TripleDashSkill.new(), commander, data, 1, 1.0, Vector3.ZERO, true) as TripleDashSkill
	dash.set_physics_process(false)
	var hits: Array[int] = []
	var on_hit := func(amount: int, _info: DamageInfo) -> void: hits.append(amount)
	enemy.health.damaged.connect(on_hit)
	dash._ring_at = Vector3.ZERO
	dash._advance(TripleDashSkill.ring_time() - 0.01, TripleDashSkill.ring_time())
	var after_turn := hits.size()
	assert_true(after_turn == 1 and enemy._nudge_offset == Vector3.ZERO, "the turn hits once and pushes nothing")
	dash._advance(TripleDashSkill.ring_time(), TripleDashSkill.ring_time() + TripleDashSkill.WAVE_DELAY - 0.05)
	assert_true(hits.size() == 1, "no shockwave until WAVE_DELAY after the turn")
	dash._advance(TripleDashSkill.ring_time() + TripleDashSkill.WAVE_DELAY - 0.05, TripleDashSkill.ring_time() + TripleDashSkill.WAVE_DELAY)
	assert_true(hits.size() == 2, "the shockwave is a hit of its own")
	assert_true(is_equal_approx(enemy._nudge_offset.length(), dash._reach()),
			"then it is pushed as far as the turn's reach")
	enemy.health.damaged.disconnect(on_hit)
	dash.free()
	commander.is_using_skill = false
	enemy.free()
	commander.free()
	await get_tree().process_frame


func test_pull_stops_own_steps() -> void:
	print("\n[GROUP] A pulled enemy takes no steps of its own; a push does not stop them")
	var enemy := _new_enemy(GRUNT, Vector3(4.0, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var targets: Array[Node3D] = [enemy]
	TimedSkill.pull_towards(targets, Vector3.ZERO, 0.3, 0.05)
	assert_true(enemy._pulled and enemy._nudge_timer > 0.0, "the pull marks the enemy as pulled")
	enemy.velocity = Vector3(3.0, 0.0, 0.0)
	enemy._physics_process(0.02)
	assert_true(is_zero_approx(enemy.velocity.x) and is_zero_approx(enemy.velocity.z), "while pulled its own steps are zero")
	enemy._tick_sword_nudge(1.0)
	assert_true(not enemy._pulled, "the mark goes when the pull ends")
	TimedSkill.push_out(targets, Vector3.ZERO, 6.0, 0.2)
	assert_true(not enemy._pulled, "a push does not stop its steps")
	enemy.free()
	await get_tree().process_frame


func test_quick_cast() -> void:
	print("
[GROUP] A skill with no cast of its own roots the commander for 0.3 s; only a dodge cuts it")
	var commander := _new_commander()
	EventBus.reward_picked.emit(&"ground_pound", &"ACTIVE", 1)
	assert_true(is_equal_approx(commander.quick_cast_time(), 0.3), "the short cast lasts 0.3 s")
	commander._try_skill(0)
	assert_true(commander.is_using_skill and commander._skill_locks_movement and is_equal_approx(commander._skill_timer, 0.3),
			"Ground Pound roots the commander for its 0.3 s cast")
	commander.apply_stun(1.0)
	assert_true(commander.is_using_skill and commander._quick_cast, "a stun does not cut the short cast")
	commander.status.clear()
	commander.free()
	commander = _new_commander()
	commander.aim_dir = Vector3.RIGHT
	var enemy := _new_enemy(GRUNT, Vector3(5.0, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	EventBus.reward_picked.emit(&"sword_wave", &"ACTIVE", 1)
	var before := enemy.health.hp
	commander._try_skill(0)
	var camera := get_viewport().get_camera_3d()
	commander._try_dodge(camera)
	assert_true(not commander._quick_cast and commander.is_dodging, "a dodge cuts the short cast")
	_fly_waves(commander, 1.0)
	assert_true(enemy.health.hp < before, "the Sword Wave sent before the dodge still flies and hits")
	commander.free()
	enemy.free()
	await get_tree().process_frame


func test_dodge_keeps_effects() -> void:
	print("
[GROUP] Cast times; a dodge cuts any cast and keeps the effect but Triple Dash's and Sky Blade's")
	var cast: Dictionary = (load("res://entities/commander/commander.gd") as GDScript).get_script_constant_map()
	assert_true(is_equal_approx(float(cast.CAST_SKILLS[&"vortex_pull"].time), 0.5), "Vortex Pull casts for 0.5 s")
	assert_true(is_equal_approx(float(cast.CAST_SKILLS[&"gravity_well"].time), GravityWellSkill.FULL_TIME),
			"Gravity Well casts until its sphere is full size")
	assert_true(is_equal_approx(float(cast.HELD_SKILLS[&"blade_rain"]), BladeRainSkill.LIFT_TIME),
			"Blade Rain holds the commander only while its swords rise")
	var commander := _new_commander()
	var cut: Array[StringName] = []
	var on_cut := func(id: StringName) -> void: cut.append(id)
	EventBus.skill_cast_interrupted.connect(on_cut)
	for id: StringName in [&"blade_rain", &"vortex_pull", &"gravity_well", &"blade_tempest", &"whirlwind"]:
		commander._cut_effect(id, true)
	assert_true(cut.is_empty(), "a dodge leaves the effect of every other skill playing")
	commander._cut_effect(&"triple_dash", true)
	commander._cut_effect(&"sky_blade", true)
	assert_true(cut == [&"triple_dash", &"sky_blade"], "a dodge takes Triple Dash's and Sky Blade's effect away")
	cut.clear()
	commander._cut_effect(&"vortex_pull", false)
	assert_true(cut == [&"vortex_pull"], "a stun still cuts the effect")
	EventBus.skill_cast_interrupted.disconnect(on_cut)
	commander.is_using_skill = true
	commander._spin_loop_left = 0.5
	assert_true(commander._dodge_cuts_skill(), "a dodge may cut Blade Tempest's spin")
	commander._spin_loop_left = 0.0
	commander._start_held_skill(&"blade_rain")
	assert_true(commander._dodge_cuts_skill() and is_equal_approx(commander._skill_timer, BladeRainSkill.LIFT_TIME),
			"a dodge may cut Blade Rain's summon, which lasts until the swords have risen")
	commander._end_skill()
	commander.free()
	await get_tree().process_frame


func test_triple_dash_iframe() -> void:
	print("
[GROUP] Triple Dash: short gaps between the dashes, no damage taken until it is over")
	assert_true(is_equal_approx(TripleDashSkill.DASH_GAP, 0.25) and TripleDashSkill.DASH_GAP - TripleDashSkill.DASH_TIME <= 0.05 + 0.0001,
			"a dash starts 0.25 s after the last, 0.05 s after it ends")
	assert_true(is_equal_approx(TripleDashSkill.BUSY_TIME, TripleDashSkill.ring_time() + TripleDashSkill.RING_LIFE),
			"the commander is busy until the ring has faded (%.2f s)" % TripleDashSkill.BUSY_TIME)
	var fx := SkillAreaFx.new()
	assert_true(is_equal_approx(fx.dash_duration(TripleDashSkill.DASH_COUNT - 1), TripleDashSkill.LAST_DASH_TIME) and fx.dash_spin_pause <= 0.1,
			"the spin comes %.2f s after the last dash starts, the same in the skill and its VFX" % TripleDashSkill.LAST_DASH_TIME)
	fx.free()
	var commander := _new_commander()
	commander.is_using_skill = true
	commander._start_held_skill(&"triple_dash")
	var hp: int = commander.health.hp
	commander.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL))
	assert_true(commander.health.hp == hp, "no damage from the cast on, before the first dash")
	commander.skill_dash(0, Vector3.RIGHT, TripleDashSkill.DASH_LENGTH, TripleDashSkill.DASH_TIME)
	commander._end_skill_dash()
	commander.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL))
	assert_true(commander.health.hp == hp, "no damage between two dashes")
	commander.take_damage(DamageInfo.true_damage(10))
	assert_true(commander.health.hp == hp - 10, "true damage still lands")
	commander._end_skill()
	commander.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL))
	assert_true(commander.health.hp < hp - 10, "damage lands again once the skill is over")
	commander.free()
	await get_tree().process_frame


func test_cast_halves_damage() -> void:
	print("
[GROUP] Any skill cast: the commander takes half of each hit")
	var plain := await _hit_taken(false, DamageInfo.new(100))
	var cast := await _hit_taken(true, DamageInfo.new(100))
	assert_true(plain > 1 and cast == ceili(plain * GameConfig.skill_cast_damage_taken),
			"a hit of 100 takes %d, and %d during a cast (%.0f%%)" % [plain, cast, GameConfig.skill_cast_damage_taken * 100.0])
	assert_true(await _hit_taken(true, DamageInfo.true_damage(100)) == 100, "true damage is not halved")


## Health a fresh commander loses to one hit, casting or not.
func _hit_taken(casting: bool, hit: DamageInfo) -> int:
	var commander := _new_commander()
	commander.is_using_skill = casting
	var hp: int = commander.health.hp
	commander.take_damage(hit)
	var taken: int = hp - commander.health.hp
	commander.is_using_skill = false
	commander.free()
	await get_tree().process_frame
	return taken


func test_dodge_recovery() -> void:
	print("
[GROUP] Speed-up and speed lines while the dodge recharges, no purple shell")
	var commander := _new_commander()
	commander._dodge_cooldown_timer = 1.0
	commander._update_cooldowns_and_timers(0.1)
	assert_true(_glowing_meshes(commander) == 0, "the body gets no purple shell while the dodge cools down")
	commander.is_dodging = true
	commander._update_cooldowns_and_timers(0.1)
	commander.is_dodging = false
	commander._update_cooldowns_and_timers(0.1)
	var base_speed: float = commander.get_stat(&"move_speed", 6.0)
	assert_true(is_equal_approx(commander.get_move_speed(), base_speed * GameConfig.dodge_recovery_speed_mult),
			"the commander runs %.0f%% faster while the dodge recharges" % ((GameConfig.dodge_recovery_speed_mult - 1.0) * 100.0))
	commander._play_run()
	assert_true(commander._anim_player.current_animation == commander.ANIM_RUN
			and is_equal_approx(commander._anim_player.get_playing_speed(), GameConfig.dodge_recovery_speed_mult * GameConfig.dodge_recovery_run_anim_mult),
			"the run clip plays faster than the speed-up itself")
	var lines := commander.find_child("DodgeSpeedLines", true, false) as MeshInstance3D
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	assert_true(lines != null and lines.mesh != null and float(ShaderParams.get_param(lines, &"intensity")) > 0.9,
			"speed lines stream behind the body while it recharges")
	commander._dodge_cooldown_timer = 0.0
	commander._update_cooldowns_and_timers(0.1)
	assert_true(is_equal_approx(commander.get_move_speed(), base_speed), "the speed-up ends when the dodge is ready")
	commander._play_run()
	assert_true(is_equal_approx(commander._anim_player.get_playing_speed(), GameConfig.run_anim_mult), "the run clip is back to normal speed")
	await get_tree().create_timer(0.3).timeout
	assert_true(float(ShaderParams.get_param(lines, &"intensity")) < 0.05, "the speed lines fade out")
	var dust := commander.get_node("FootDust") as FootDust
	commander.velocity = Vector3(3.0, 0.0, 0.0)
	commander._update_cooldowns_and_timers(0.1)
	assert_true(dust.emitting == commander.is_on_floor(), "dust rises only while moving on the ground")
	commander.velocity = Vector3.ZERO
	commander._update_cooldowns_and_timers(0.1)
	assert_true(not dust.emitting, "no dust while standing still")
	assert_true(is_equal_approx(commander._hit_range(7), commander._hit_range(1) * commander.stats.combo_hit3_range_mult)
			and is_equal_approx(commander._hit_range(2), commander._hit_range(1)),
			"the seventh hit reaches combo_hit3_range_mult times as far, the first two the plain reach")
	var trails := commander.find_child("FoxSlashTrails", true, false)
	if trails != null:
		var ribbon: GeometryInstance3D = trails._ribbons.keys()[0]
		ShaderParams.set_param(ribbon, &"trail_time", 20.0)
		trails.set_skill_hidden(true)
		trails.set_skill_hidden(false)
		assert_true(trails._ribbons[ribbon].blocked and float(ShaderParams.get_param(ribbon, &"opacity")) == 0.0,
				"a ribbon the skill's clip swung stays see-through after the skill")
		ribbon.visible = true
		ShaderParams.set_param(ribbon, &"trail_time", 1.0)
		trails._track(ribbon, trails._ribbons[ribbon], 0.016)
		assert_true(not trails._ribbons[ribbon].blocked and float(ShaderParams.get_param(ribbon, &"opacity")) == 1.0,
				"its next swing shows it again")
	commander.free()
	await get_tree().process_frame


func _glowing_meshes(commander: Node) -> int:
	var count := 0
	for mesh in HitReactionManager.body_meshes(commander):
		var overlay := (mesh as GeometryInstance3D).material_overlay as ShaderMaterial
		if overlay != null and overlay.shader == preload("res://art/shaders/boss_blade_glow.gdshader"):
			count += 1
	return count


func test_sky_blade_column() -> void:
	print("
[GROUP] Sky Blade high tier: a glowing X hits once more 0.8 s after the first blade lands")
	var commander := _new_commander()
	var enemy := _new_enemy(GRUNT, Vector3(4.0, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var data := load("res://data/skills/sky_blade.tres") as SkillData
	var cut: float = commander.get_sky_blade_cut_time()
	for high in [false, true]:
		var skill := TimedSkill.spawn(SkyBladeSkill.new(), commander, data, 1, 1.0, Vector3(4.0, 0, 0), high) as SkyBladeSkill
		skill.set_physics_process(false)
		enemy.health.hp = enemy.health.max_hp
		skill.tick(cut + SkyBladeSkill.FALL_TIME + SkyBladeSkill.STAGGER + 0.02)
		var blades := enemy.health.max_hp - enemy.health.hp
		skill.tick(SkyBladeSkill.WAVE_DELAY - SkyBladeSkill.STAGGER - 0.02 + 0.05)
		var after := enemy.health.max_hp - enemy.health.hp
		if high:
			assert_true(after - blades > 0,
					"the X hits for its own damage after the two blades (%d then %d more)" % [blades, after - blades])
		else:
			assert_true(after == blades, "the low tier has no third hit")
		if is_instance_valid(skill):
			skill.free()
	var fx := SkillFxManager.new()
	add_child(fx)
	fx.play_sky_pillar(Vector3(4.0, 0, 0))
	assert_true(fx._effects.size() == 1 and fx._effects[0].mesh != null and fx._effects[0].cross != null, "the glowing X is two arches on the cuts")
	fx.queue_free()
	enemy.free()
	commander.free()
	await get_tree().process_frame


func test_blade_rain_marks() -> void:
	print("
[GROUP] Blade Rain high tier: each small sword hovers over its own enemy, the rest slant onto any")
	var area := SkillAreaFx.new()
	add_child(area)
	var centre := Vector3(20.0, 0.0, 0.0)
	var near := _new_enemy(GRUNT, centre + Vector3(2.0, 0, 1.0))
	var other := _new_enemy(GRUNT, centre + Vector3(-3.0, 0, -2.0))
	var outside := _new_enemy(GRUNT, centre + Vector3(area.rain_circle_radius + 3.0, 0, 0))
	await get_tree().physics_frame
	var swords: Array = []
	for i in 5:
		swords.append({"finale_spot": centre + Vector3(0, 0, float(i))})
	var kept := swords.map(func(sw: Dictionary) -> Vector3: return sw.finale_spot)
	area._mark_enemies(swords, centre)
	var marked := swords.filter(func(sw: Dictionary) -> bool: return sw.get("finale_marked", false))
	assert_true(marked.size() == 2, "two enemies in the circle mark two swords, the one outside marks none (%d)" % marked.size())
	var spots := marked.map(func(sw: Dictionary) -> Vector3: return sw.finale_spot)
	var want := [Vector3(22.0, 0.0, 1.0), Vector3(17.0, 0.0, -2.0)]
	assert_true(want.all(func(v: Vector3) -> bool: return spots.any(func(s: Vector3) -> bool: return s.is_equal_approx(v))),
			"each marked sword hovers over a different enemy's spot")
	var unmarked := swords.filter(func(sw: Dictionary) -> bool: return not sw.get("finale_marked", false))
	assert_true(unmarked.size() == 3 and unmarked.all(func(sw: Dictionary) -> bool: return kept.has(sw.finale_spot)),
			"swords with no enemy keep their own spots")
	var fx := {"finish_at": centre}
	var free_sword: Dictionary = unmarked[0]
	area._pick_slant_target(fx, free_sword)
	var landed: Vector3 = free_sword.finale_spot
	assert_true(free_sword.slant and (landed.is_equal_approx(want[0]) or landed.is_equal_approx(want[1]) or landed.is_equal_approx(near.global_position * Vector3(1, 0, 1))),
			"an unmarked sword stabs at an enemy in the circle on a slant")
	var marked_sword: Dictionary = marked[0]
	var marked_spot: Vector3 = marked_sword.finale_spot
	area._pick_slant_target(fx, marked_sword)
	assert_true(not marked_sword.slant and marked_sword.finale_spot == marked_spot, "a marked sword drops straight on its own enemy")
	near.free()
	other.free()
	outside.free()
	var empty_sword := {"finale_spot": centre}
	area._pick_slant_target(fx, empty_sword)
	await get_tree().process_frame
	assert_true(not empty_sword.slant, "with no enemy left in the circle it drops straight down")
	area.free()
	await get_tree().process_frame


func test_swing_step() -> void:
	print("
[GROUP] Every swing steps 0.2 m forward, eased in and out")
	var commander := _new_commander()
	commander.aim_dir = Vector3.RIGHT
	commander._start_attack(1)
	assert_true(commander._shift_velocity.length() >= commander.SWORD_STEP_MIN - 0.0001 and commander._shift_velocity.x > 0.0,
			"a swing with the enemy already in reach steps %.2f m along the aim" % commander._shift_velocity.length())
	var eased: float = commander._ease_in_out(0.25)
	assert_true(eased > 0.0 and eased < 0.25 and is_equal_approx(commander._ease_in_out(0.5), 0.5) and is_equal_approx(commander._ease_in_out(1.0), 1.0),
			"the step starts slowly and settles instead of jerking")
	commander.free()
	await get_tree().process_frame


func test_lunge() -> void:
	print("
[GROUP] A swing finds a target up to 15 m away (on the way to the cursor, at the cursor, else ahead) and lunges at most 1 m")
	var commander := _new_commander()
	commander.aim_dir = Vector3.RIGHT
	var ahead := _new_enemy(GRUNT, Vector3(10.0, 0, 0))
	var by_cursor := _new_enemy(GRUNT, Vector3(0.0, 0, 8.0))
	var too_far := _new_enemy(GRUNT, Vector3(-16.0, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var reach: float = commander.get_stat(&"sword_range", 2.2) - commander.stats.sword_step_reach_cut
	var lunge_max: float = commander.stats.sword_lunge_max
	commander.aim_point = Vector3(0.0, 0, 8.0)
	commander._start_attack(1)
	var hit_point: Vector3 = by_cursor.get_flat_hit_point(commander.global_position) - commander.global_position
	hit_point.y = 0.0
	assert_true(commander._attack_strike_dir.is_equal_approx(hit_point.normalized())
			and is_equal_approx(commander._shift_velocity.length(), lunge_max),
			"with the cursor on an enemy 8 m away the swing turns to it and runs only %.1f m (%.1f m)" % [lunge_max, commander._shift_velocity.length()])
	assert_true(commander._strike_timer >= commander._shift_duration - 0.0001 and commander._attack_timer > commander._strike_timer,
			"the strike waits for the arrival")
	commander._end_attack()
	commander._stop_shift()
	var in_the_way := _new_enemy(GRUNT, Vector3(0.5, 0, 5.0))
	await get_tree().physics_frame
	commander._start_attack(1)
	var way_point: Vector3 = in_the_way.get_flat_hit_point(commander.global_position) - commander.global_position
	way_point.y = 0.0
	assert_true(commander._attack_strike_dir.is_equal_approx(way_point.normalized()),
			"an enemy standing on the way to the cursor comes first, the nearest one")
	commander._end_attack()
	commander._stop_shift()
	in_the_way.free()
	await get_tree().physics_frame
	commander.aim_point = Vector3.INF
	commander._start_attack(1)
	assert_true(commander._attack_strike_dir.is_equal_approx(Vector3.RIGHT) and is_equal_approx(commander._shift_velocity.length(), lunge_max),
			"with no cursor it turns to the enemy ahead, 10 m away, and lunges %.1f m (%.1f m)" % [lunge_max, commander._shift_velocity.length()])
	commander._end_attack()
	commander._stop_shift()
	ahead.global_position = Vector3(2.6, 0, 0)
	await get_tree().physics_frame
	commander._start_attack(1)
	var near_point: Vector3 = ahead.get_flat_hit_point(commander.global_position) - commander.global_position
	near_point.y = 0.0
	assert_true(is_equal_approx(commander._shift_velocity.length(), near_point.length() - reach + commander.stats.sword_step_margin),
			"an enemy within reach plus 1 m gets just the gap (%.1f m)" % commander._shift_velocity.length())
	commander._end_attack()
	commander._stop_shift()
	ahead.free()
	by_cursor.free()
	await get_tree().physics_frame
	commander._start_attack(1)
	assert_true(is_equal_approx(commander._shift_velocity.length(), commander.SWORD_STEP_MIN),
			"an enemy 16 m away is out of range: only the plain step")
	too_far.free()
	commander.free()
	await get_tree().process_frame


func test_vortex_pull() -> void:
	print("\n[GROUP] Vortex Pull: slow, damage bit by bit; the high tier pulls and bursts")
	var data := load("res://data/skills/vortex_pull.tres") as SkillData
	var commander := _new_commander()
	var enemy := _new_enemy(GRUNT, Vector3(3.0, 0, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var low := TimedSkill.spawn(VortexPullSkill.new(), commander, data, 1, 1.0, Vector3.ZERO) as VortexPullSkill
	low.set_physics_process(false)
	var before := enemy.health.hp
	low.tick(0.45)
	assert_true(enemy.health.hp == before, "no damage before the first tick")
	assert_true(is_equal_approx(enemy.get_slow_factor(), 0.7), "the low tier slows 30% at level 1")
	low.tick(0.1)
	assert_true(enemy.health.hp < before, "the first tick lands at 0.5 s")
	for i in 60:
		if is_instance_valid(low) and not low.is_queued_for_deletion():
			low.tick(0.05)
	var low_total := before - enemy.health.hp
	assert_true(low_total >= 54 and low_total <= 62, "the low tier deals about its 58 damage over the cast (got %d)" % low_total)
	enemy.health.hp = enemy.health.max_hp

	before = enemy.health.hp
	var high := TimedSkill.spawn(VortexPullSkill.new(), commander, data, 1, 1.0, Vector3.ZERO, true) as VortexPullSkill
	high.set_physics_process(false)
	high.tick(0.45)
	assert_true(is_equal_approx(enemy.get_slow_factor(), 0.6), "the high tier slows 40% at level 1")
	for i in 31:
		high.tick(0.05)
	var ticks := before - enemy.health.hp
	assert_true(ticks > 0 and ticks < 73 / 2 + 3, "the high tier ticks until the streaks (got %d)" % ticks)
	assert_true(commander._skill_guard_left <= 0.0, "the caster takes full damage while the high tier pulls")
	high.tick(0.1)
	var total := before - enemy.health.hp
	assert_true(total >= 70 and total <= 76, "the burst brings the rest of the high tier's 73 damage (got %d)" % total)
	high.free()
	enemy.health.hp = enemy.health.max_hp

	before = enemy.health.hp
	var cut := TimedSkill.spawn(VortexPullSkill.new(), commander, data, 1, 1.0, Vector3.ZERO, true) as VortexPullSkill
	cut.set_physics_process(false)
	cut.tick(1.2)
	EventBus.skill_cast_interrupted.emit(&"vortex_pull")
	assert_true(is_instance_valid(cut) and not cut.is_queued_for_deletion(), "a cut after the full circle keeps the effect")
	for i in 40:
		if is_instance_valid(cut) and not cut.is_queued_for_deletion():
			cut.tick(0.05)
	var cut_total := before - enemy.health.hp
	assert_true(cut_total >= 70 and cut_total <= 76, "cut after the full circle, the high tier still deals its 73 damage (got %d)" % cut_total)
	var early := TimedSkill.spawn(VortexPullSkill.new(), commander, data, 1, 1.0, Vector3.ZERO, true) as VortexPullSkill
	early.set_physics_process(false)
	early.tick(0.6)
	EventBus.skill_cast_interrupted.emit(&"vortex_pull")
	assert_true(early.is_queued_for_deletion(), "a cut before the full circle takes the effect away")
	await get_tree().process_frame
	for node in [cut, enemy, commander]:
		if is_instance_valid(node):
			node.free()
	await get_tree().process_frame


func test_gravity_well_pull() -> void:
	print("\n[GROUP] Gravity Well: a cut after the full sphere keeps the effect")
	var data := load("res://data/skills/gravity_well.tres") as SkillData
	var commander := _new_commander()
	var kept := TimedSkill.spawn(GravityWellSkill.new(), commander, data, 1, 1.0, Vector3(5, 0, 0)) as GravityWellSkill
	kept.set_physics_process(false)
	kept.tick(0.6)
	EventBus.skill_cast_interrupted.emit(&"gravity_well")
	assert_true(not kept.is_queued_for_deletion(), "cut after 0.5 s, the well plays on")
	var lost := TimedSkill.spawn(GravityWellSkill.new(), commander, data, 1, 1.0, Vector3(5, 0, 0)) as GravityWellSkill
	lost.set_physics_process(false)
	lost.tick(0.3)
	EventBus.skill_cast_interrupted.emit(&"gravity_well")
	assert_true(lost.is_queued_for_deletion(), "cut before the sphere is full, the well goes")
	await get_tree().process_frame
	kept.free()
	commander.free()
	await get_tree().process_frame


func test_boss_intro_lock() -> void:
	print("\n[GROUP 7] BOSS_INTRO locks skills, attacks, damage and Emergency Repair")
	var fortress: Fortress = FORTRESS_SCENE.instantiate()
	add_child(fortress)
	var commander := _new_commander()
	var enemy := _new_enemy(GRUNT, Vector3(1.5, 0, 0))
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 1)
	await get_tree().process_frame
	EventBus.state_changed.emit(&"BOSS_INTRO", GameState.wave_state)
	var hp := enemy.health.hp
	await _press_and_step(commander, &"skill_1")
	assert_true(enemy.health.hp == hp and commander.skill_runner.get_cooldown_left(0) == 0.0, "skill key is refused")
	await _press_and_step(commander, &"attack")
	assert_true(enemy.health.hp == hp and not commander.is_attacking, "attack is refused")
	var commander_hp: int = commander.health.hp
	commander.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL))
	assert_true(commander.health.hp == commander_hp, "the commander loses no HP")

	var repair: EmergencyRepair = commander.get_node("EmergencyRepair")
	var charges_before := repair.charges
	var denied: Array[StringName] = []
	var on_denied := func(reason: StringName) -> void: denied.append(reason)
	EventBus.emergency_repair_denied.connect(on_denied)
	fortress.health.hp = 500
	var key := InputEventAction.new()
	key.action = &"emergency_repair"
	key.pressed = true
	repair._unhandled_input(key)
	EventBus.emergency_repair_denied.disconnect(on_denied)
	assert_true(denied == [EmergencyRepair.REASON_BOSS_INTRO], "R is denied with BOSS_INTRO")
	assert_true(fortress.get_hp() == 500 and repair.charges == charges_before, "the Fortress is not repaired and no charge is spent")

	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	await _press_and_step(commander, &"skill_1")
	assert_true(enemy.health.hp < hp, "after BOSS_INTRO the skill works again")
	await get_tree().physics_frame
	enemy.free()
	commander.free()
	fortress.free()
	await get_tree().process_frame


func test_reward_slots() -> void:
	print("\n[GROUP 8] RewardService fills the slots and announces them")
	var pool := RewardPool.new()
	var skills: Array[SkillData] = [load("res://data/skills/whirlwind.tres"), load("res://data/skills/sword_wave.tres")]
	pool.skills = skills
	pool.cards_per_pick = 3
	var service := RewardService.new()
	service.pool = pool
	add_child(service)
	var emitted: Array = []
	var on_slots := func(active: Array, passive: Array, levels: Dictionary) -> void:
		emitted.append({"active": active, "passive": passive, "levels": levels})
	EventBus.skill_slots_changed.connect(on_slots)

	_pick(service, &"sword_wave")
	var last: Dictionary = emitted[-1]
	assert_true(last.active == [&"sword_wave", &"", &""], "the first card takes slot 1")
	assert_true(last.levels == {&"sword_wave": 1}, "levels hold only ids that sit in a slot")
	_pick(service, &"whirlwind")
	assert_true(service.state.active == [&"sword_wave", &"whirlwind", &""], "the next card takes the lowest empty slot")
	_pick(service, &"whirlwind")
	last = emitted[-1]
	assert_true(last.levels == {&"sword_wave": 1, &"whirlwind": 2}, "picking an owned card raises it from 1 to 2")
	assert_true(last.active == [&"sword_wave", &"whirlwind", &""], "the slots do not move on a level-up")

	emitted.clear()
	EventBus.run_started.emit()
	assert_true(emitted.size() == 1 and emitted[0].active == [&"", &"", &""] and emitted[0].levels.is_empty(), "a new run announces empty slots")
	EventBus.skill_slots_changed.disconnect(on_slots)
	service.free()
	await get_tree().process_frame


## Draws sets until the card shows up, then takes it for free (the test has no gold).
func _pick(service: RewardService, card_id: StringName) -> bool:
	for i in 80:
		for card in service.refresh_offer():
			if card.get("id") == card_id:
				card["price"] = 0
				return service.pick(card_id)
		service.state.rerolls_used += 1
	return false


## Flies every Sword Wave sweep beside caster on by seconds of game time.
func _fly_waves(caster: Node, seconds := 1.0) -> void:
	for node in caster.get_parent().get_children():
		if node is SwordWaveSkill.Sweep and not node.is_queued_for_deletion():
			node.tick(seconds)
