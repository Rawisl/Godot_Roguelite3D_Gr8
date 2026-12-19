extends Node
## Runner for the single tier active skills (Lightning Strike, Fox Fire, Wind Step, Torrent, Mirror Fox,
## Spirit Shield) and for the Phantom Echo passive: the single tier flag in the skill runner, then each skill's hit, status and timing.
## Prints PASS/FAIL then quits.

const GRUNT := "res://entities/enemy/grunt.tscn"
const BULWARK := "res://entities/enemy/bulwark.tscn"

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	print("\n=======================================================")
	print("          SINGLE TIER SKILLS VERIFICATION               ")
	print("=======================================================")

	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0, 10, 10)
	camera.rotation_degrees = Vector3(-45, 0, 0)
	camera.make_current()

	test_single_tier_runner()
	await test_lightning_strike()
	await test_fox_fire()
	await test_wind_step()
	await test_torrent()
	await test_mirror_fox()
	await test_mirror_fox_chase()
	await test_spirit_shield()
	await test_phantom_echo()
	await test_arcane_lance()
	await test_celestial_rupture()
	await test_hit_stop()
	test_cast_previews()

	print("=======================================================")
	print("SINGLE TIER SKILLS TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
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


func test_single_tier_runner() -> void:
	print("\n[GROUP 1] Single tier flag in the skill runner")
	var data := SkillData.new()
	data.id = &"single_test"
	data.single_tier = true
	var config := SkillRunner.REWARD_CONFIG
	config.card_tiers[data.id] = RewardConfig.Tier.B
	var runner := SkillRunner.new()
	add_child(runner)
	runner.catalog = [data]
	assert_true(runner.is_high_tier(data.id), "a single tier skill plays at its high tier with no rank up in the state")
	assert_true(is_equal_approx(runner.cooldown_of(data.id), config.tier_cooldown(RewardConfig.Tier.B)),
			"its cooldown is the one of its own tier, not the next")
	var pair := SkillData.new()
	pair.id = &"pair_test"
	config.card_tiers[pair.id] = RewardConfig.Tier.B
	runner.catalog = [data, pair]
	assert_true(not runner.is_high_tier(pair.id), "a skill with two tiers stays low until it ranks up")
	runner.high_tier[pair.id] = true
	assert_true(is_equal_approx(runner.cooldown_of(pair.id), config.tier_cooldown(RewardConfig.Tier.A)),
			"a pair at its high tier keeps the next tier's cooldown")
	config.card_tiers.erase(data.id)
	config.card_tiers.erase(pair.id)
	runner.free()


func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func _skill(id: String) -> SkillData:
	return load("res://data/skills/%s.tres" % id) as SkillData


func test_lightning_strike() -> void:
	print("\n[GROUP 2] Lightning Strike")
	var data := _skill("lightning_strike")
	assert_true(data.single_tier and data.validate().is_empty(), "the skill file is single tier and valid")
	assert_true(SkillRunner.SKILLS.has(data), "SkillRunner knows Lightning Strike")
	var commander := _new_commander()
	var radius := data.get_value(&"radius", 1)
	var centre := Vector3(6, 0, 0)
	var inside := _new_enemy(GRUNT, centre)
	var edge := _new_enemy(GRUNT, centre + Vector3(radius - 0.6, 0, 0))
	var outside := _new_enemy(GRUNT, centre + Vector3(radius + 1.5, 0, 0))
	var brute := _new_enemy("res://entities/enemy/brute.tscn", centre + Vector3(0, 0, radius - 0.8))
	await _settle()
	var hits := LightningStrikeSkill.cast(commander, data, 1, 1.0, centre)
	assert_true(hits == 3, "the bolt hits the enemies in the circle and no one outside (got %d)" % hits)
	assert_true(inside.health.hp < inside.health.max_hp and edge.health.hp < edge.health.max_hp, "enemies in the circle lose health")
	assert_true(outside.health.hp == outside.health.max_hp, "an enemy outside the circle is not hurt")
	assert_true(inside.current_state == Enums.EnemyState.STAGGER and edge.current_state == Enums.EnemyState.STAGGER, "the bolt stuns")
	assert_true(brute.knockback_immune and brute.health.hp < brute.health.max_hp and brute.current_state == Enums.EnemyState.STAGGER,
			"a knockback-immune unit is hurt and stunned all the same")
	assert_true(is_equal_approx(inside.stagger_timer, minf(data.get_value(&"stun", 1), GameConfig.enemy_stun_max_time)), "the stun lasts the skill's stun time")
	var far := LightningStrikeSkill.strike_point(Vector3.ZERO, Vector3(50, 0, 0), 10.0)
	assert_true(is_equal_approx(far.length(), 10.0), "a far aim is clamped to the cast range")
	assert_true(LightningStrikeSkill.strike_point(Vector3.ZERO, Vector3(3, 0, 0), 10.0) == Vector3(3, 0, 0), "a near aim lands on the cursor")
	assert_true(LightningStrikeSkill.cast(null, data, 1, 1.0, centre) == 0, "no caster, no hit")
	for node: Node in [commander, inside, edge, outside, brute]:
		node.free()


func test_fox_fire() -> void:
	print("\n[GROUP 3] Fox Fire")
	var data := _skill("fox_fire")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data), "the skill file is single tier, valid and known")
	var range_m := data.get_value(&"range", 1)
	var commander := _new_commander()
	var enemies: Array[Node3D] = []
	for i in 5:
		enemies.append(_new_enemy(GRUNT, Vector3(1.0 + i * 0.7, 0, 0)))
	var far := _new_enemy(GRUNT, Vector3(range_m + 3.0, 0, 0))
	await _settle()
	var everyone: Array[Node3D] = []
	everyone.append_array(enemies)
	everyone.append(far)
	var picked := FoxFireSkill.pick_targets(Vector3.ZERO, everyone, range_m, 4)
	assert_true(picked.size() == 4 and picked == enemies.slice(0, 4), "the four nearest enemies are picked, nearest first")
	assert_true(not picked.has(far), "an enemy beyond the range is never picked")
	var only_far: Array[Node3D] = [far]
	assert_true(FoxFireSkill.pick_targets(Vector3.ZERO, only_far, range_m, 4).is_empty(), "no enemy in range, no target")
	for node: Node in everyone:
		node.free()

	# One target on the +x line with a second enemy behind it (inside the straight run) and a third past it.
	var target := _new_enemy(GRUNT, Vector3(3, 0, 0))
	var behind := _new_enemy(GRUNT, Vector3(8, 0, 0))
	var beyond := _new_enemy(GRUNT, Vector3(8 + FoxFireSkill.STRAIGHT_RANGE, 0, 0))
	await _settle()
	var effect := TimedSkill.spawn(FoxFireSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as FoxFireSkill
	assert_true(effect.effect_length() == 0.0, "the orbs are shots: the cooldown runs from the cast")
	await TimeManager.wait_game(FoxFireSkill.ORBIT_TIME - 0.1)
	assert_true(effect.launched_count() == 0, "no orb leaves before the cast is over")
	await TimeManager.wait_game(0.2)
	assert_true(effect.launched_count() == 1, "the first orb leaves when the cast ends")
	await TimeManager.wait_game(FoxFireSkill.LAUNCH_GAP)
	assert_true(effect.launched_count() == 2, "the next one leaves LAUNCH_GAP seconds later")
	await TimeManager.wait_game(FoxFireSkill.LAUNCH_GAP)
	assert_true(effect.launched_count() == 3, "then the third")
	await TimeManager.wait_game(FoxFireSkill.LAUNCH_GAP)
	assert_true(effect.launched_count() == 4, "then the fourth, no more")
	assert_true(effect.checks_done <= 12, "the orbs look at their target every 0.5 s, not every frame (%d looks)" % effect.checks_done)
	await TimeManager.wait_game(FoxFireSkill.MAX_HOMING_TIME + FoxFireSkill.STRAIGHT_RANGE / FoxFireSkill.ORB_SPEED + 0.5)
	var per := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	assert_true(1000 - target.health.hp == 4 * per, "each orb hits the target once (%d vs %d)" % [1000 - target.health.hp, 4 * per])
	assert_true(1000 - behind.health.hp == 4 * per, "the orbs pierce: the enemy behind the target is hit by each too")
	assert_true(beyond.health.hp == beyond.health.max_hp, "an orb stops STRAIGHT_RANGE metres after it flies straight")
	assert_true(target.burn_timer > 0.0, "the orbs set the enemy on fire")
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the effect frees itself when the last orb is spent")

	# No enemy in range: the orbs circle the caster and go at the first enemy that comes in range; with
	# none for WAIT_TIME seconds they are gone. A caster that goes mid-flight takes the effect with it.
	target.global_position = Vector3(90, 0, 0)
	behind.global_position = Vector3(90, 0, 4)
	var empty := TimedSkill.spawn(FoxFireSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as FoxFireSkill
	await TimeManager.wait_game(FoxFireSkill.LAST_LAUNCH + 0.3)
	assert_true(is_instance_valid(empty) and empty.waiting_indices().size() == FoxFireSkill.ORB_COUNT, "with no enemy in range every orb waits round the caster")
	target.global_position = Vector3(3, 0, 0)
	await TimeManager.wait_game(0.15)
	assert_true(empty.orb_positions().size() == 1 and empty.waiting_indices().size() == FoxFireSkill.ORB_COUNT - 1, "waiting orbs leave one at a time, not together")
	await TimeManager.wait_game(FoxFireSkill.LAUNCH_GAP * FoxFireSkill.ORB_COUNT)
	assert_true(empty.waiting_indices().is_empty(), "an enemy that walks into range gets all the waiting orbs")
	await TimeManager.wait_game(FoxFireSkill.MAX_HOMING_TIME + FoxFireSkill.STRAIGHT_RANGE / FoxFireSkill.ORB_SPEED + 0.5)
	target.global_position = Vector3(90, 0, 0)
	var lonely := TimedSkill.spawn(FoxFireSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as FoxFireSkill
	await TimeManager.wait_game(FoxFireSkill.LAST_LAUNCH + FoxFireSkill.WAIT_TIME + 0.3)
	assert_true(not is_instance_valid(lonely) or lonely.is_queued_for_deletion(), "orbs that found no target for WAIT_TIME seconds are gone")
	target.global_position = Vector3(3, 0, 0)
	await _settle()
	var cut := TimedSkill.spawn(FoxFireSkill.new(), commander, data, 1, 1.0, commander.global_position, true)
	await TimeManager.wait_game(FoxFireSkill.ORBIT_TIME + 0.1)
	commander.free()
	await _settle()
	assert_true(not is_instance_valid(cut) or cut.is_queued_for_deletion(), "the effect goes when its caster is gone")
	for node: Node in [target, behind, beyond]:
		node.free()


func test_wind_step() -> void:
	print("\n[GROUP 4] Wind Step")
	var data := _skill("wind_step")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data), "the skill file is single tier, valid and known")
	var commander := _new_commander()
	var stats: StatBlock = commander.stat_block
	var base_speed := stats.get_value(&"move_speed")
	var radius := data.get_value(&"radius", 1)
	var near := _new_enemy(GRUNT, Vector3(radius - 1.0, 0, 0))
	var wall := _new_enemy(BULWARK, Vector3(-(radius - 1.0), 0, 0))
	var far := _new_enemy(GRUNT, Vector3(radius + 3.0, 0, 0))
	await _settle()
	var effect := TimedSkill.spawn(WindStepSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as WindStepSkill
	await get_tree().physics_frame
	assert_true(is_equal_approx(stats.get_value(&"move_speed"), base_speed * (1.0 + data.get_value(&"speed", 1))), "the caster runs faster while it lasts")
	assert_true(effect.effect_length() == WindStepSkill.DURATION, "the cooldown waits for the buff")
	await TimeManager.wait_game(WindStepSkill.PULSE + 0.1)
	var per := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	assert_true(1000 - near.health.hp == per, "the first pulse hits an enemy in the circle once (%d vs %d)" % [1000 - near.health.hp, per])
	assert_true(near._nudge_timer > 0.0 and is_equal_approx(near._nudge_offset.length(), data.get_value(&"push", 1)), "the pulse slides it out by push metres")
	assert_true(wall.knockback_immune and wall._nudge_timer <= 0.0 and wall.health.hp < wall.health.max_hp, "a knockback-immune unit stays put and still takes damage")
	assert_true(far.health.hp == far.health.max_hp, "an enemy outside the circle is not hit")
	await TimeManager.wait_game(WindStepSkill.DURATION)
	assert_true(is_equal_approx(stats.get_value(&"move_speed"), base_speed), "the speed is given back when it ends")
	assert_true(1000 - near.health.hp == 6 * per, "six pulses in all (%d vs %d)" % [1000 - near.health.hp, 6 * per])
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the effect frees itself")
	# A caster that goes mid-buff leaves no speed behind on its block.
	var cut := TimedSkill.spawn(WindStepSkill.new(), commander, data, 1, 1.0, commander.global_position, true)
	await get_tree().physics_frame
	assert_true(stats.get_value(&"move_speed") > base_speed, "a second cast buffs again")
	cut.free()
	assert_true(is_equal_approx(stats.get_value(&"move_speed"), base_speed), "an effect taken away gives the speed back")
	for node: Node in [commander, near, wall, far]:
		node.free()


func test_torrent() -> void:
	print("\n[GROUP 5] Torrent")
	var data := _skill("torrent")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data), "the skill file is single tier, valid and known")
	var commander := _new_commander()
	var radius := data.get_value(&"radius", 1)
	var centre := Vector3(5, 0, 0)
	var inside := _new_enemy(GRUNT, centre + Vector3(1.0, 0, 0))
	var wall := _new_enemy(BULWARK, centre + Vector3(-1.0, 0, 0))
	var outside := _new_enemy(GRUNT, centre + Vector3(radius + 2.0, 0, 0))
	await _settle()
	var effect := TimedSkill.spawn(TorrentSkill.new(), commander, data, 1, 1.0, centre, true) as TorrentSkill
	assert_true(effect.effect_length() == 0.0, "the pool is left on the field: the cooldown runs from the cast")
	await _settle()
	var per := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	assert_true(1000 - inside.health.hp == per, "an enemy in the circle takes the damage once (%d vs %d)" % [1000 - inside.health.hp, per])
	assert_true(inside._slows.has(TorrentSkill.SLOW_SOURCE), "it is slowed")
	assert_true(inside._nudge_timer > 0.0 and is_equal_approx(inside._nudge_offset.length(), data.get_value(&"push", 1)), "and slid out by push metres")
	assert_true(wall.knockback_immune and wall._nudge_timer <= 0.0 and wall.health.hp < wall.health.max_hp, "a knockback-immune unit stays put but is hurt")
	assert_true(outside.health.hp == outside.health.max_hp and not outside._slows.has(TorrentSkill.SLOW_SOURCE), "an enemy outside is untouched")
	var per_tick := DamageInfo.skill_hit(data.get_value(&"pool_damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	await TimeManager.wait_game(TorrentSkill.POOL_TICK + 0.1)
	assert_true(1000 - inside.health.hp == per + per_tick, "the pool hits once each POOL_TICK (%d vs %d)" % [1000 - inside.health.hp, per + per_tick])
	await TimeManager.wait_game(data.get_value(&"pool_time", 1) - 0.4 - TorrentSkill.POOL_TICK - 0.1)
	assert_true(inside._slows.size() == 1 and inside._slows.has(TorrentSkill.SLOW_SOURCE), "standing in the pool only refreshes the one slow")
	assert_true(is_instance_valid(effect) and not effect.is_queued_for_deletion(), "the pool is still there before its time is up")
	await TimeManager.wait_game(0.6)
	assert_true(1000 - inside.health.hp == per + 4 * per_tick, "the pool hits four times in all (%d vs %d)" % [1000 - inside.health.hp, per + 4 * per_tick])
	assert_true(outside.health.hp == outside.health.max_hp, "the pool never reaches outside its circle")
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the pool goes after pool_time")
	assert_true(is_equal_approx(TorrentSkill.fall_point(Vector3.ZERO, Vector3(99, 0, 0), 12.0).length(), 12.0), "the column is kept within the cast range")
	for node: Node in [commander, inside, wall, outside]:
		node.free()


func test_mirror_fox() -> void:
	print("\n[GROUP 6] Mirror Fox")
	var data := _skill("mirror_fox")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data), "the skill file is single tier, valid and known")
	assert_true(MirrorFoxSkill.back_point(Vector3.ZERO, Vector3.FORWARD, 3.0).is_equal_approx(Vector3(0, 0, 3)), "the step back is 3 m opposite the aim")
	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	var radius := data.get_value(&"radius", 1)
	var near := _new_enemy(GRUNT, Vector3(radius - 1.5, 0, 0))
	var far := _new_enemy(GRUNT, Vector3(radius + 4.0, 0, 0))
	var boss := _new_enemy("res://entities/enemy/bulwark.tscn", Vector3(0, 0, -(radius - 1.5)))
	await _settle()
	var decoy := TimedSkill.spawn(MirrorFoxSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MirrorFoxSkill
	assert_true(decoy.effect_length() == 0.0, "the decoy is left on the field: the cooldown runs from the cast")
	await _settle()
	assert_true(commander._pull_velocity.dot(Vector3.BACK) > 0.0, "the caster is pulled back from the aim")
	assert_true(near.taunted_by_player and near.current_target == decoy and near.taunt_anchor == decoy, "an enemy in the circle is taunted onto the decoy")
	assert_true(near._is_target_valid(decoy), "the decoy that taunted a unit is a valid target for it, so the unit goes for it")
	assert_true(not far.taunted_by_player, "an enemy outside the circle is not taunted")
	assert_true(boss.is_boss() and not boss.taunted_by_player, "a boss ignores the taunt")
	assert_true(near._taunt_target() == decoy, "a taunted unit keeps going for the decoy, not the commander")
	var per_pulse := DamageInfo.skill_hit(data.get_value(&"pulse_damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var per_blast := DamageInfo.skill_hit(data.get_value(&"explode_damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	await TimeManager.wait_game(MirrorFoxSkill.PULSE + 0.1)
	assert_true(1000 - near.health.hp == per_pulse, "the first pulse cuts once (%d vs %d)" % [1000 - near.health.hp, per_pulse])
	await TimeManager.wait_game(MirrorFoxSkill.DURATION)
	var pulses := MirrorFoxSkill.PULSE_COUNT
	assert_true(pulses == 4 and MirrorFoxSkill.DURATION == 5.0 and pulses * MirrorFoxSkill.PULSE < MirrorFoxSkill.DURATION, "five seconds: a pulse each second for four, then the blast alone")
	assert_true(1000 - near.health.hp == pulses * per_pulse + per_blast, "every pulse and the blast (%d vs %d)" % [1000 - near.health.hp, pulses * per_pulse + per_blast])
	assert_true(far.health.hp == far.health.max_hp, "an enemy outside the circle is not hurt")
	assert_true(not is_instance_valid(decoy) or decoy.is_queued_for_deletion(), "the decoy is gone after its time")
	await _settle()
	assert_true(near._taunt_target() == null, "a taunt on a decoy that is gone ends")
	var gone := TimedSkill.spawn(MirrorFoxSkill.new(), commander, data, 1, 1.0, commander.global_position, true)
	commander.free()
	await _settle()
	assert_true(not is_instance_valid(gone) or gone.is_queued_for_deletion(), "the decoy goes when its caster is gone")
	for node: Node in [near, far, boss]:
		node.free()


func test_spirit_shield() -> void:
	print("\n[GROUP 7] Spirit Shield")
	var data := _skill("spirit_shield")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data), "the skill file is single tier, valid and known")
	var commander := _new_commander()
	var hits := roundi(data.get_value(&"hits", 1))
	var attacker := _new_enemy(GRUNT, Vector3(2, 0, 0))
	var wall := _new_enemy(BULWARK, Vector3(-2, 0, 0))
	await _settle()
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_level(&"spirit_shield", 1)
	var hp: int = commander.health.hp
	var lone := CommanderShield.new()
	lone.start(3, 10.0, 1.0, Enums.DamageType.MAGIC)
	var tick := DamageInfo.outgoing(5.0, 1.0, Enums.DamageType.PHYSICAL, attacker, 0.0, Vector3.ZERO, true)
	assert_true(not lone.absorb(tick, commander) and lone.hits_left == 3, "a burn or poison tick is not blocked and uses up none of the shield")
	var blow := func() -> DamageInfo:
		var info := DamageInfo.new(40, Enums.DamageType.PHYSICAL, attacker, 8.0, Vector3.LEFT)
		return info
	commander.take_damage(blow.call())
	assert_true(commander.health.hp < hp, "without the shield a blow goes through")
	hp = commander.health.hp
	commander._knockback_velocity = Vector3.ZERO
	var data_used := runner.activate(0)
	assert_true(data_used == data, "the runner casts it")
	assert_true(is_equal_approx(runner.get_cooldown_left(0), runner.cooldown_of(&"spirit_shield") + SpiritShieldSkill.DURATION), "the cooldown waits for the shield: its own plus the shield time")
	await _settle()
	var per := DamageInfo.skill_hit(data.get_value(&"reflect", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var pos: Vector3 = commander.global_position
	var enemy_hp: int = attacker.health.hp
	commander.take_damage(blow.call())
	assert_true(commander.health.hp == hp, "a blow is blocked whole")
	assert_true(commander._knockback_velocity.is_zero_approx() and commander.global_position == pos, "a blocked blow does not push the commander")
	assert_true(enemy_hp - attacker.health.hp == per, "the blow is sent back at its source (%d vs %d)" % [enemy_hp - attacker.health.hp, per])
	assert_true(not commander.apply_stun(1.0) and not commander.is_stunned, "a stun is held off while the shield is up")
	assert_true(wall._nudge_timer <= 0.0, "the burst has not gone off yet")
	for i in hits - 1:
		commander.take_damage(blow.call())
	assert_true(commander.health.hp == hp and commander.shield.broke, "the shield takes its blows and breaks (hp %d of %d)" % [commander.health.hp, hp])
	await _settle()
	assert_true(attacker._nudge_timer > 0.0 and is_equal_approx(attacker._nudge_offset.length(), data.get_value(&"burst_push", 1)),
			"the burst slides the enemies round it out by burst_push")
	assert_true(wall.knockback_immune and wall._nudge_timer <= 0.0, "a knockback-immune unit stays put")
	assert_true(runner.get_cooldown_left(0) <= runner.cooldown_of(&"spirit_shield") + 0.05,
			"a shield that broke early starts the cooldown from the break (%.2f)" % runner.get_cooldown_left(0))
	await TimeManager.wait_game(CommanderShield.CONTROL_GRACE + 0.05)
	commander.take_damage(blow.call())
	assert_true(commander.health.hp < hp, "once it is over a blow goes through again")
	# A shield that runs out of time bursts too, and hands the cooldown over at the end.
	commander.health.hp = commander.health.max_hp
	attacker._nudge_timer = 0.0
	attacker.health.hp = attacker.health.max_hp
	var blast := DamageInfo.skill_hit(data.get_value(&"burst_damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	runner.reset_cooldowns()
	runner.activate(0)
	await _settle()
	assert_true(attacker._nudge_timer <= 0.0, "the burst has not gone off while the shield stands")
	await TimeManager.wait_game(SpiritShieldSkill.DURATION + 0.2)
	assert_true(not commander.shield.active and not commander.shield.broke, "a shield that times out is not broken")
	assert_true(attacker._nudge_timer > 0.0, "a shield that runs out of time bursts too")
	assert_true(attacker.health.max_hp - attacker.health.hp == blast, "the burst hurts the enemies round it (%d vs %d)" % [attacker.health.max_hp - attacker.health.hp, blast])
	assert_true(runner.get_cooldown_left(0) <= runner.cooldown_of(&"spirit_shield") + 0.05, "the cooldown at its end is the skill's own")
	assert_true(commander.apply_stun(0.5), "the stun is no longer held off after the shield")
	for node: Node in [commander, attacker, wall]:
		node.free()


func test_phantom_echo() -> void:
	print("\n[GROUP 7] Phantom Echo")
	var data := _skill("phantom_echo")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data) and SkillRunner.REWARD_CONFIG.tier_of(&"phantom_echo") == RewardConfig.Tier.S,
			"the skill file is single tier, valid, known and on the S tier")
	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	var reach := PhantomEchoSkill.WAVE_DISTANCE
	var stand := PhantomEchoSkill.stand_point(commander.global_position, Vector3.FORWARD)
	var inside := _new_enemy(GRUNT, stand + Vector3(0, 0, -(reach - 1.0)))
	var behind := _new_enemy(GRUNT, stand + Vector3(0, 0, 2.0))
	var beyond := _new_enemy(GRUNT, stand + Vector3(0, 0, -(reach + 3.0)))
	await _settle()
	var one := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var echo := TimedSkill.spawn(PhantomEchoSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as PhantomEchoSkill
	var scheduled: Array[float] = []
	EventBus.phantom_echo_scheduled.connect(func(_step: int, _dir: Vector3, start_in: float, _speed: float, _reach: float, _arc: float) -> void: scheduled.append(start_in))
	var swing := {"combo_step": 1, "origin": commander.global_position, "direction": Vector3.FORWARD, "reach": 2.2, "arc_deg": 100.0,
			"speed": 1.0, "strike_in": 0.2, "length": 0.45}
	EventBus.commander_swing_started.emit(swing)
	assert_true(scheduled.size() == 1 and is_equal_approx(scheduled[0], PhantomEchoSkill.ECHO_DELAY), "the phantom repeats a swing ECHO_DELAY after it starts")
	EventBus.commander_swing_started.emit(swing)
	assert_true(scheduled.size() == 2 and is_equal_approx(scheduled[1], PhantomEchoSkill.ECHO_DELAY + 0.45), "a swing that comes while it is busy waits for the one before: no second phantom, no gap")
	assert_true(inside.health.hp == inside.health.max_hp, "nothing is hit before the first echo lands")
	# The echo's swing strikes strike_in after it starts; its wave then flies out to the enemy.
	var flight := (reach - 1.0) / GameConfig.skill_sword_wave_speed + 0.1
	await TimeManager.wait_game(PhantomEchoSkill.ECHO_DELAY + 0.2 + flight)
	assert_true(inside.health.max_hp - inside.health.hp == one, "the wave of the first echo hits for damage (%d vs %d)" % [inside.health.max_hp - inside.health.hp, one])
	await TimeManager.wait_game(0.45 + 0.05)
	assert_true(inside.health.max_hp - inside.health.hp == one * 2, "the second echo hits right after the first")
	assert_true(behind.health.hp == behind.health.max_hp, "an enemy behind the phantom is not hit")
	assert_true(beyond.health.hp == beyond.health.max_hp, "an enemy past the end of the wave is not hit")
	var count := scheduled.size()
	echo.elapsed = data.get_value(&"duration", 1) + 1.0
	EventBus.commander_swing_started.emit(swing)
	assert_true(scheduled.size() == count, "no swing is repeated once the time is up")
	for node: Node in [commander, inside, behind, beyond]:
		node.free()


func test_arcane_lance() -> void:
	print("\n[GROUP 8] Arcane Lance")
	var data := _skill("arcane_lance")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data) and SkillRunner.REWARD_CONFIG.tier_of(&"arcane_lance") == RewardConfig.Tier.A,
			"the skill file is single tier, valid, known and on the A tier")
	var max_range := data.get_value(&"range", 1)
	assert_true(is_equal_approx(ArcaneLanceSkill.reach_distance(Vector3.ZERO, Vector3(0, 0, -1.0), max_range), ArcaneLanceSkill.MIN_RANGE)
			and is_equal_approx(ArcaneLanceSkill.reach_distance(Vector3.ZERO, Vector3(0, 0, -9.0), max_range), 9.0)
			and is_equal_approx(ArcaneLanceSkill.reach_distance(Vector3.ZERO, Vector3(0, 0, -40.0), max_range), max_range)
			and is_equal_approx(ArcaneLanceSkill.reach_distance(Vector3.ZERO, Vector3.INF, max_range), max_range)
			and is_equal_approx(ArcaneLanceSkill.flight_length(Vector3.ZERO, Vector3.INF, max_range), max_range - ArcaneLanceSkill.START_OFFSET),
			"the flight follows the cursor: at least MIN_RANGE, at most range, range with no cursor")
	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	var length := max_range - ArcaneLanceSkill.START_OFFSET
	var first := _new_enemy(GRUNT, Vector3(0, 0, -4.0))
	# Out of reach of the burst at the end of the flight (5 m round it), so only the lances hit it.
	var second := _new_enemy(GRUNT, Vector3(0, 0, -6.0))
	var aside := _new_enemy(GRUNT, Vector3(4.0, 0, -6.0))
	var at_end := _new_enemy(GRUNT, Vector3(0, 0, -(ArcaneLanceSkill.START_OFFSET + length + 3.0)))
	await _settle()
	var one := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var blast := DamageInfo.skill_hit(data.get_value(&"burst_damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var launches: Array[float] = []
	var places: Array[Vector3] = []
	var clock := [0.0]
	EventBus.skill_moment.connect(func(id: StringName, moment: StringName, point: Vector3) -> void:
		if id == &"arcane_lance" and moment == &"launch":
			launches.append(clock[0])
			places.append(point))
	var lance := TimedSkill.spawn(ArcaneLanceSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as ArcaneLanceSkill
	lance.lateral = 0.0
	var step := 0.05
	await TimeManager.wait_game(ArcaneLanceSkill.CHARGE * 0.5)
	assert_true(launches.is_empty() and first.health.hp == first.health.max_hp, "no lance has left while the caster gathers")
	clock[0] = ArcaneLanceSkill.CHARGE * 0.5
	var pairs := ArcaneLanceSkill.LANCES / 2
	for i in int((ArcaneLanceSkill.CHARGE * 0.5 + ArcaneLanceSkill.PAIR_GAP * pairs + length / ArcaneLanceSkill.SPEED + 0.4) / step):
		await TimeManager.wait_game(step)
		clock[0] += step
	assert_true(launches.size() == ArcaneLanceSkill.LANCES, "every lance leaves (%d of %d)" % [launches.size(), ArcaneLanceSkill.LANCES])
	assert_true(launches.size() > 2 and absf((launches[1] - launches[0]) - ArcaneLanceSkill.LANCE_GAP) <= step + 0.001, "the two lances of a pair leave LANCE_GAP apart")
	assert_true(launches.size() > 2 and absf((launches[2] - launches[0]) - ArcaneLanceSkill.PAIR_GAP) <= step + 0.001, "a pair starts PAIR_GAP after the one before")
	assert_true(first.health.max_hp - first.health.hp == one * ArcaneLanceSkill.LANCES, "each lance hits the first enemy in the line once (%d vs %d)" % [first.health.max_hp - first.health.hp, one * ArcaneLanceSkill.LANCES])
	assert_true(second.health.max_hp - second.health.hp == one * ArcaneLanceSkill.LANCES, "the lances go through: the one behind is hit by each too")
	assert_true(aside.health.hp == aside.health.max_hp, "an enemy off the line is not hit")
	assert_true(at_end.health.max_hp - at_end.health.hp == blast * ArcaneLanceSkill.LANCES, "the burst at the end of each lance hits what stands there (%d vs %d)" % [at_end.health.max_hp - at_end.health.hp, blast * ArcaneLanceSkill.LANCES])
	# With the default spread the lances start to either side of the caster, never farther than LATERAL.
	places.clear()
	TimedSkill.spawn(ArcaneLanceSkill.new(), commander, data, 1, 1.0, commander.global_position, true)
	await TimeManager.wait_game(ArcaneLanceSkill.CHARGE + ArcaneLanceSkill.PAIR_GAP * pairs + 0.1)
	var widest := 0.0
	for place in places:
		widest = maxf(widest, absf(place.x))
	assert_true(places.size() == ArcaneLanceSkill.LANCES and widest <= ArcaneLanceSkill.LATERAL + 0.001 and widest > 0.0, "the lances start up to LATERAL to the side (%.2f)" % widest)
	var spaced := places.size() == ArcaneLanceSkill.LANCES
	for i in range(0, places.size() - 1, 2):
		spaced = spaced and absf(places[i].x - places[i + 1].x) >= ArcaneLanceSkill.PAIR_SPACING - 0.001
	assert_true(spaced, "the two lances of a pair start at least PAIR_SPACING apart sideways")
	for node: Node in [commander, first, second, aside, at_end]:
		node.free()


func test_celestial_rupture() -> void:
	print("\n[GROUP 9] Celestial Rupture")
	var data := _skill("celestial_rupture")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data) and SkillRunner.REWARD_CONFIG.tier_of(&"celestial_rupture") == RewardConfig.Tier.S,
			"the skill file is single tier, valid, known and on the S tier")
	var reach := data.get_value(&"cast_range", 1)
	assert_true(CelestialRuptureSkill.strike_point(Vector3.ZERO, Vector3(0, 0, -5.0), reach).is_equal_approx(Vector3(0, 0, -5.0))
			and is_equal_approx(CelestialRuptureSkill.strike_point(Vector3.ZERO, Vector3(0, 0, -50.0), reach).z, -reach),
			"the strike falls on the cursor, kept within cast_range of the caster")
	var commander := _new_commander()
	var point := Vector3(0, 0, -reach)
	var radius := data.get_value(&"radius", 1)
	var inside := _new_enemy(GRUNT, point + Vector3(radius - 2.0, 0, 0))
	var centre := _new_enemy(GRUNT, point)
	var outside := _new_enemy(GRUNT, point + Vector3(radius + 3.0, 0, 0))
	await _settle()
	var one := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var struck: Array[Vector3] = []
	var pulses := [0]
	EventBus.skill_moment.connect(func(id: StringName, moment: StringName, at: Vector3) -> void:
		if id == &"celestial_rupture" and moment == &"strike":
			struck.append(at)
		elif id == &"celestial_rupture" and moment == &"pulse":
			pulses[0] += 1)
	TimedSkill.spawn(CelestialRuptureSkill.new(), commander, data, 1, 1.0, point, true)
	var times := CelestialRuptureSkill.HIT_TIMES
	var shares := CelestialRuptureSkill.HIT_SHARES
	await TimeManager.wait_game(times[0] * 0.5)
	assert_true(pulses[0] == 0 and struck.is_empty() and centre.health.hp == centre.health.max_hp, "nothing is hit while the circle shows")
	var dealt := 0
	var at := times[0] * 0.5
	for i in times.size():
		await TimeManager.wait_game(times[i] - at + 0.05)
		at = times[i] + 0.05
		var expected := 0
		for k in i + 1:
			expected += DamageInfo.skill_hit(data.get_value(&"damage", 1) * shares[k], 1.0, data.damage_type, commander, Vector3.FORWARD).amount
		dealt = centre.health.max_hp - centre.health.hp
		assert_true(absi(dealt - expected) <= i + 1, "after burst %d the enemy has taken the shares so far (%d vs %d)" % [i + 1, dealt, expected])
	assert_true(pulses[0] == times.size() - 1 and struck.size() == 1 and struck[0].is_equal_approx(point), "two bursts then the strike, on the circle")
	assert_true(inside.health.max_hp - inside.health.hp == dealt, "every enemy in the circle takes every burst")
	assert_true(dealt <= one + 2 and dealt >= one - 2, "the three bursts add up to the skill's damage (%d vs %d)" % [dealt, one])
	assert_true(outside.health.hp == outside.health.max_hp, "an enemy outside the circle is not hit")
	await TimeManager.wait_game(0.5)
	assert_true(centre.health.max_hp - centre.health.hp == dealt, "it hits no more after the last burst")
	for node: Node in [commander, inside, centre, outside]:
		node.free()


func test_hit_stop() -> void:
	print("\n[GROUP 10] Global hit stop")
	TimeManager.reset()
	TimeManager.hit_stop(0.05)
	assert_true(TimeManager.is_hit_stopped() and Engine.time_scale < 0.1, "a hit stop holds the game all but still")
	TimeManager.hit_stop(5.0)
	await TimeManager.wait_real(0.08)
	assert_true(TimeManager.is_hit_stopped(), "a longer hit stop asked while one runs lengthens it, capped at HIT_STOP_MAX")
	await TimeManager.wait_real(TimeManager.HIT_STOP_MAX + 0.1)
	assert_true(not TimeManager.is_hit_stopped() and is_equal_approx(Engine.time_scale, float(TimeManager.get_time_scale())), "the game runs again at its own speed afterwards")
	TimeManager.hit_stop(0.05)
	assert_true(not TimeManager.is_hit_stopped(), "no hit stop starts right after one ended")
	await TimeManager.wait_real(TimeManager.HIT_STOP_GAP + 0.05)
	TimeManager.hit_stop(0.05)
	assert_true(TimeManager.is_hit_stopped(), "one starts again once the gap has passed")
	TimeManager.reset()
	assert_true(not TimeManager.is_hit_stopped() and is_equal_approx(Engine.time_scale, 1.0), "a reset lets go of it")
	var config := load("res://data/config/skill_feel.tres") as SkillFeelConfig
	assert_true(is_equal_approx(config.hit_stop_of(RewardConfig.Tier.S), 0.1) and config.hit_stop_of(RewardConfig.Tier.C) == 0.0, "the config gives a hit stop per tier")


func test_cast_previews() -> void:
	print("\n[GROUP 11] Cast previews")
	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	var expect := {
		&"spirit_shield": [SkillAim.Shape.AROUND, 6.0],
		&"phantom_echo": [SkillAim.Shape.AROUND, PhantomEchoSkill.OFFSET + PhantomEchoSkill.WAVE_DISTANCE],
		&"arcane_lance": [SkillAim.Shape.LINE, 12.0],
		&"celestial_rupture": [SkillAim.Shape.POINT, 12.0],
	}
	for id: StringName in expect:
		runner.set_skill_slot(id, 0, 1)
		var aim := SkillAim.of(runner, 0)
		assert_true(aim != null and aim.shape == expect[id][0] and is_equal_approx(aim.reach, expect[id][1]) and aim.area > 0.0,
				"%s has a cast preview of the right shape and size" % id)
	runner.set_skill_slot(&"arcane_lance", 0, 1)
	var lance_aim := SkillAim.of(runner, 0)
	var lance_end := lance_aim.landing(&"arcane_lance", commander, Vector3(0, 0, -9.0), Vector3.FORWARD)
	assert_true(lance_aim.follows_spot and is_equal_approx(lance_end.z, -9.0)
			and is_equal_approx(lance_aim.landing(&"arcane_lance", commander, Vector3(0, 0, -50.0), Vector3.FORWARD).z, -12.0)
			and is_equal_approx(lance_aim.landing(&"arcane_lance", commander, Vector3(0, 0, -1.0), Vector3.FORWARD).z, -ArcaneLanceSkill.MIN_RANGE),
			"the lance's preview ends at the cursor, kept between MIN_RANGE and range")
	runner.set_skill_slot(&"celestial_rupture", 0, 1)
	var spot := SkillAim.of(runner, 0).landing(&"celestial_rupture", commander, Vector3(0, 0, -40.0), Vector3.FORWARD)
	assert_true(is_equal_approx(spot.z, -12.0), "the strike's preview lands where the skill does, within cast_range")
	commander.free()


## The units a decoy taunts really go for it (physics on): they chase and hit it instead of walking on to the Fortress,
## and those the crowd limit holds back wait on the ring round the decoy.
func test_mirror_fox_chase() -> void:
	print("\n[GROUP 6b] Mirror Fox: the taunted units go for the decoy")
	var data := _skill("mirror_fox")
	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	var spot := Vector3(-3.0, 0, 0)
	var units: Array[Enemy] = []
	for i in 3:
		var unit := _new_enemy(GRUNT, Vector3(2.0, 0, float(i) * 1.5 - 1.5))
		unit.set_physics_process(true)
		units.append(unit)
	var limit := GameConfig.max_aggro_melee
	GameConfig.max_aggro_melee = 1
	await _settle()
	var decoy := TimedSkill.spawn(MirrorFoxSkill.new(), commander, data, 1, 1.0, spot, true)
	await TimeManager.wait_game(1.5)
	var advancing := units.filter(func(u: Enemy) -> bool: return u.current_state == Enums.EnemyState.ADVANCE)
	var holders := units.filter(func(u: Enemy) -> bool: return u.current_state == Enums.EnemyState.CHASE or u.current_state == Enums.EnemyState.ATTACK)
	var waiting := units.filter(func(u: Enemy) -> bool: return u.current_state == Enums.EnemyState.WAIT)
	assert_true(advancing.is_empty() and holders.size() >= 1, "taunted units chase the decoy instead of walking on (%d chasing, %d advancing)" % [holders.size(), advancing.size()])
	var near_ring := not waiting.is_empty()
	for unit: Enemy in waiting:
		# Level ground only: the test world has no floor, the units fall.
		var flat := Vector2(unit.global_position.x - decoy.global_position.x, unit.global_position.z - decoy.global_position.z)
		near_ring = near_ring and flat.length() <= GameConfig.crowd_wait_ring + 1.0
	assert_true(near_ring, "the units the crowd limit holds back wait on the ring round the decoy (%d waiting)" % waiting.size())
	GameConfig.max_aggro_melee = limit
	for node: Node in [commander, decoy] + units:
		node.free()
