extends Node
## Runner for the single tier active skills (Lightning Strike, Fox Fire, Wind Step, Torrent, Mirror Fox,
## Spirit Shield, Spirit Talisman, Nine Tails, Soul Lantern, Blood Pact, After Image, Moon Beat, Soul Swap) and for the Phantom Echo passive: the single tier flag in the skill runner, then each skill's hit, status and timing.
## Prints PASS/FAIL then quits.

const GRUNT := "res://entities/enemy/grunt.tscn"
const BULWARK := "res://entities/enemy/bulwark.tscn"
## A patch of the field of its own for the Star Chart cases.
const CHART_FIELD := Vector3(-200.0, 0.0, 200.0)

var passes: int = 0
var fails: int = 0


## Stand-in effect: counts second presses and can opt into ending with the commander.
class ProbeSkill extends TimedSkill:
	var repress_count := 0
	var takes_repress := true
	var carried := false

	func accepts_repress() -> bool:
		return takes_repress

	func repress() -> void:
		repress_count += 1

	func ends_with_commander() -> bool:
		return carried

	func _advance(_from: float, _to: float) -> bool:
		return true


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
	await test_spirit_talisman()
	await test_nine_tails()
	await test_soul_lantern()
	await test_blood_pact()
	await test_eclipse()
	await test_spirit_line()
	await test_mirror_array()
	await test_ice_lotus()
	await test_chain_bolt()
	await test_star_shower()
	await test_after_image()
	await test_moon_stride()
	await test_moon_beat()
	await test_soul_swap()
	await test_star_chart()
	await test_shared_base()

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
		&"spirit_talisman": [SkillAim.Shape.AROUND, SpiritTalismanSkill.AIM_REACH],
		&"nine_tails": [SkillAim.Shape.LINE, 7.0],
		&"spirit_line": [SkillAim.Shape.LINE, 10.0],
		&"mirror_array": [SkillAim.Shape.LINE, 7.5],
		&"ice_lotus": [SkillAim.Shape.POINT, 10.0],
		&"after_image": [SkillAim.Shape.AROUND, 3.0],
		&"soul_swap": [SkillAim.Shape.AROUND, 3.0],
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


func test_spirit_talisman() -> void:
	print("\n[GROUP 11b] Spirit Talisman")
	var data := _skill("spirit_talisman")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"spirit_talisman") == RewardConfig.Tier.B, "the skill file is single tier, valid, known and on the B tier")
	assert_true(data.get_value(&"damage", 1) == 55.0 and data.get_value(&"damage", 2) == 72.0 and data.get_value(&"damage", 3) == 88.0
			and data.get_value(&"radius", 1) == 1.5 and data.get_value(&"duration", 1) == 8.0, "55, 72 and 88 percent a talisman, a 1.5 m blast, 8 s")
	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	var per := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var slots: Array[Vector3] = []
	for i in SpiritTalismanSkill.TALISMAN_COUNT:
		slots.append(SpiritTalismanSkill.fan_slot(Vector3.ZERO, Vector3.FORWARD, i))
	assert_true(slots.all(func(at: Vector3) -> bool: return at.z > 0.0 and is_equal_approx(at.y, SpiritTalismanSkill.FAN_HEIGHT))
			and slots[0].distance_to(slots[1]) > 0.1, "the fan hangs behind the commander at shoulder height, one slot apart")
	var target := _new_enemy(GRUNT, Vector3(0, 0, -4))
	var inside := _new_enemy(GRUNT, Vector3(1.0, 0, -4))
	var outside := _new_enemy(GRUNT, Vector3(2.6, 0, -4))
	var other := _new_enemy(GRUNT, Vector3(-6, 0, 0))
	await _settle()
	var effect := TimedSkill.spawn(SpiritTalismanSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritTalismanSkill
	assert_true(effect.effect_length() == 8.0 and effect.cooldown_from_end() and effect.ends_with_commander() and effect.fan_count() == 8,
			"eight talismans for 8 s, the cooldown runs from the end, carried on the commander")
	var blasts: Array = []
	effect.blast.connect(func(index: int, point: Vector3, is_last: bool) -> void: blasts.append([index, point, is_last]))
	var feel := SkillFeelFx.new()
	add_child(feel)
	var fx := SpiritTalismanFx.new()
	add_child(fx)
	fx.setup(effect, feel, RewardConfig.Tier.B, data.get_value(&"radius", 1), 1.0)
	await _settle()
	assert_true(fx._mm.visible_instance_count == 8, "the picture shows the eight talismans of the fan")
	var start := target.global_position
	# One swing hit two enemies: one talisman, at the nearest, LAUNCH_DELAY after the swing.
	# Stepped by hand: the checks in mid flight must not depend on how long a frame takes.
	effect.set_physics_process(false)
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [target, other])
	effect.tick(SpiritTalismanSkill.LAUNCH_DELAY - 0.08)
	assert_true(effect.launched_count() == 0 and effect.flight_states().is_empty() and effect.fan_count() == 8, "nothing leaves the fan before LAUNCH_DELAY")
	effect.tick(0.1)
	await get_tree().process_frame
	await get_tree().process_frame
	var flying := effect.flight_states()
	assert_true(effect.launched_count() == 1 and flying.size() == 1 and effect.fan_count() == 7, "one talisman is in the air, seven hang in the fan")
	assert_true(flying.size() == 1 and (flying[0].pos as Vector3).distance_to(slots[0]) < 5.0 and fx._mm.visible_instance_count == 8,
			"the effect can read where the flying one is and still draws all eight")
	effect.set_physics_process(true)
	await TimeManager.wait_game(0.6)
	assert_true(target.health.max_hp - target.health.hp == per, "the talisman blasts its enemy once (%d vs %d)" % [target.health.max_hp - target.health.hp, per])
	assert_true(inside.health.max_hp - inside.health.hp == per, "an enemy inside the blast takes it too")
	assert_true(outside.health.hp == outside.health.max_hp, "an enemy outside the blast does not")
	assert_true(other.health.hp == other.health.max_hp and effect.launched_count() == 1, "the second enemy of the swing gets no talisman")
	assert_true(blasts.size() == 1 and not blasts[0][2], "the first blast is not the last one")
	assert_true(target.global_position == start and target._nudge_timer <= 0.0 and target.slow_timer <= 0.0 and target.poise_break_timer <= 0.0,
			"the enemy is not moved, slowed or stunned")
	# The enemy is gone on the way: the talisman still lands at the last place it was seen.
	var gone := _new_enemy(GRUNT, Vector3(0, 0, -7))
	var bystander := _new_enemy(GRUNT, Vector3(0.8, 0, -7))
	await _settle()
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [gone])
	await TimeManager.wait_game(SpiritTalismanSkill.LAUNCH_DELAY + 0.1)
	gone.free()
	await TimeManager.wait_game(0.8)
	assert_true(bystander.health.max_hp - bystander.health.hp == per and blasts.size() == 2, "a talisman whose enemy is gone blasts where it stood")
	effect.free()
	fx.free()
	feel.free()

	# Only eight, and the last blast ends the cast.
	target.health.hp = target.health.max_hp
	var full := TimedSkill.spawn(SpiritTalismanSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritTalismanSkill
	var all: Array = []
	full.blast.connect(func(index: int, _point: Vector3, is_last: bool) -> void: all.append([index, is_last]))
	for i in 10:
		EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [target])
	await TimeManager.wait_game(SpiritTalismanSkill.LAUNCH_DELAY + 0.8)
	assert_true(target.health.max_hp - target.health.hp == 8 * per, "ten swings, eight talismans (%d vs %d)" % [target.health.max_hp - target.health.hp, 8 * per])
	assert_true(all.size() == 8 and all.filter(func(entry: Array) -> bool: return entry[1]).size() == 1 and all[7][1], "only the last blast is marked as the last")
	assert_true(not is_instance_valid(full) or full.is_queued_for_deletion(), "the cast ends when the last talisman has landed")

	# Time up: a talisman already called still lands, the swings after are ignored, the ones left do nothing.
	target.health.hp = target.health.max_hp
	var late := TimedSkill.spawn(SpiritTalismanSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritTalismanSkill
	late.elapsed = 7.95
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [target])
	await TimeManager.wait_game(0.1)
	assert_true(not late.is_sending(), "after the time is up no new talisman is taken")
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [target])
	await TimeManager.wait_game(0.8)
	assert_true(target.health.max_hp - target.health.hp == per, "the one called in time landed, the later swing did nothing (%d vs %d)" % [target.health.max_hp - target.health.hp, per])
	assert_true(not is_instance_valid(late) or late.is_queued_for_deletion(), "the cast ends once it has landed, the unused talismans do nothing")

	# The commander's death takes the carried effect away.
	var carried := TimedSkill.spawn(SpiritTalismanSkill.new(), commander, data, 1, 1.0, commander.global_position, true)
	await get_tree().physics_frame
	EventBus.commander_died.emit()
	assert_true(carried.is_queued_for_deletion(), "the effect goes when the commander dies")

	# Through the runner: instant cast, cooldown from the end of the effect.
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_slot(&"spirit_talisman", 0, 1)
	var cast_data := runner.activate(0)
	assert_true(cast_data != null and runner.is_effect_running(0), "the runner casts it and tracks the effect")
	var total := SkillRunner.REWARD_CONFIG.tier_cooldown(RewardConfig.Tier.B)
	assert_true(absf(runner.get_cooldown_left(0) - (total + 8.0)) < 0.2, "the cooldown shows the effect's length on top while it runs")
	for node: Node in commander.get_parent().get_children():
		if node is SpiritTalismanSkill:
			node.queue_free()
	await _settle()
	runner.tick(0.0)
	assert_true(not runner.is_effect_running(0) and runner.get_cooldown_left(0) <= total + 0.01 and runner.get_cooldown_left(0) > 0.0,
			"when the effect ends the cooldown is the skill's own, from then")
	for node: Node in [commander, target, inside, outside, other, bystander]:
		node.free()


func _tick_to(effect: TimedSkill, seconds: float) -> void:
	effect.tick(seconds - effect.elapsed)


## The ground-plane direction from from to to, unit length.
func _flat_to(from: Vector3, to: Vector3) -> Vector3:
	var offset := to - from
	offset.y = 0.0
	return offset.normalized()


func test_nine_tails() -> void:
	print("\n[GROUP 11c] Nine Tails")
	var data := _skill("nine_tails")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"nine_tails") == RewardConfig.Tier.S, "the skill file is single tier, valid, known and on the S tier")
	assert_true(data.get_value(&"damage", 1) == 55.0 and data.get_value(&"damage", 2) == 72.0 and data.get_value(&"damage", 3) == 88.0
			and data.get_value(&"final_damage", 1) == 180.0 and data.get_value(&"final_damage", 2) == 235.0 and data.get_value(&"final_damage", 3) == 290.0
			and data.get_value(&"range", 1) == 7.0 and data.get_value(&"width", 1) == 1.5, "55, 72, 88 percent a stab, 180, 235, 290 for the ninth, strips 1.5 m by 7 m")
	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	var per := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var last := DamageInfo.skill_hit(data.get_value(&"final_damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var total := 8 * per + last

	# One enemy in the cone takes every stab and the ninth tail.
	var solo := _new_enemy(GRUNT, Vector3(0, 0, -4))
	var behind_range := _new_enemy(GRUNT, Vector3(0, 0, -8.2))
	var out_of_cone := _new_enemy(GRUNT, Vector3(-4.5, 0, -1.0))
	await _settle()
	var start := solo.global_position
	var effect := TimedSkill.spawn(NineTailsSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as NineTailsSkill
	effect.set_physics_process(false)
	assert_true(not effect.cooldown_from_end() and effect.effect_length() == 0.0 and effect.ends_with_commander(),
			"the cooldown counts from the cast and the effect is carried on the commander")
	var stabs: Array = []
	effect.stab.connect(func(index: int, origin: Vector3, dir: Vector3, points: PackedVector3Array) -> void:
		stabs.append({"index": index, "origin": origin, "dir": dir, "points": points}))
	var finals: Array = []
	effect.final_sweep.connect(func(origin: Vector3, dir: Vector3, points: PackedVector3Array) -> void:
		finals.append({"origin": origin, "dir": dir, "points": points}))
	var feel := SkillFeelFx.new()
	add_child(feel)
	var fx := NineTailsFx.new()
	add_child(fx)
	fx.setup(effect, feel, RewardConfig.Tier.S, 1.0)
	fx.set_process(false)
	fx._time = 0.6
	fx._update()
	assert_true(fx._mm.visible_instance_count == 9 and fx._mm.mesh.get_faces().size() >= 3 * 2 * 32, "the picture shows nine tails of one finely cut ribbon")
	_tick_to(effect, 0.49)
	assert_true(stabs.is_empty() and solo.health.hp == solo.health.max_hp, "nothing stabs before the tails have opened")
	fx._time = 0.51
	_tick_to(effect, 0.51)
	assert_true(stabs.size() == 1 and stabs[0].index == 0, "the first stab comes at 0.5 s")
	# The tips: a stab's tail ends exactly range metres out along its strip, the ninth tail is twice as wide.
	fx._remember()
	fx._time = fx._tails[0].start + fx.reach_time + 0.02
	var pose := fx._pose(0, fx._tails[0])
	var tip: Vector3 = fx._root() + (pose.dir as Vector3) * float(pose.length)
	var flat := Vector2(tip.x - stabs[0].origin.x, tip.z - stabs[0].origin.z)
	assert_true(is_equal_approx(float(pose.reach), 1.0) and is_zero_approx(float(pose.bend)) and absf(flat.length() - 7.0) < 0.01,
			"a stabbing tail is straight and its tip is 7 m from where the caster stood")
	fx._time = fx._tails[0].start + fx.reach_time + fx.hold_time + fx.dissolve_time + 0.01
	fx._update()
	assert_true(fx._tails[0].gone and fx._mm.visible_instance_count == 8,
			"a tail that has stabbed dissolves and leaves the fan")
	fx._time = 0.51
	_tick_to(effect, 0.64)
	assert_true(stabs.size() == 1, "the second stab is not yet there at 0.64 s")
	_tick_to(effect, 0.66)
	assert_true(stabs.size() == 2, "the stabs come 0.15 s apart")
	_tick_to(effect, 1.54)
	assert_true(stabs.size() == 7 and finals.is_empty(), "seven stabs by 1.54 s and no ninth tail")
	_tick_to(effect, 1.56)
	assert_true(stabs.size() == 8 and finals.is_empty(), "the eighth stab comes at 1.55 s")
	_tick_to(effect, 1.84)
	assert_true(finals.is_empty(), "the ninth tail waits 0.3 s after the eighth")
	_tick_to(effect, 1.86)
	assert_true(finals.size() == 1 and (not is_instance_valid(effect) or effect.is_queued_for_deletion()), "the ninth tail sweeps once and the cast ends")
	assert_true(stabs.all(func(entry: Dictionary) -> bool: return (entry.dir as Vector3).dot(Vector3.FORWARD) > 0.99 and (entry.points as PackedVector3Array).size() == 1),
			"with one enemy in the cone every stab goes at it and touches only it")
	assert_true(solo.health.max_hp - solo.health.hp == total, "eight stabs and the ninth tail (%d vs %d)" % [solo.health.max_hp - solo.health.hp, total])
	assert_true(behind_range.health.hp == behind_range.health.max_hp and out_of_cone.health.hp == out_of_cone.health.max_hp,
			"an enemy past 7 m and one outside the cone take nothing")
	assert_true(solo.global_position == start and solo._nudge_timer <= 0.0 and solo.slow_timer <= 0.0 and solo.poise_break_timer <= 0.0,
			"the enemy is not moved, slowed or stunned")

	# The ninth tail is twice as wide and ends its sweep at the far edge of the cone.
	fx._time = fx._tails[8].start + fx.sweep_time
	var big := fx._pose(8, fx._tails[8])
	var big_tip: Vector3 = fx._root() + (big.dir as Vector3) * float(big.length)
	var edge: Vector3 = (big_tip - (finals[0].origin as Vector3)) * Vector3(1, 0, 1)
	var wanted := (finals[0].dir as Vector3).rotated(Vector3.UP, -deg_to_rad(NineTailsSkill.CONE_DEG) * 0.5)
	assert_true(absf(edge.length() - 7.0) < 0.01 and edge.normalized().dot(wanted) > 0.999, "the ninth tail ends its sweep on the far edge of the cone at 7 m")
	fx.set_process(true)
	fx.free()
	feel.free()

	# Several enemies share the stabs: the least stabbed first, the nearest on a tie.
	solo.free()
	behind_range.free()
	out_of_cone.free()
	var near := _new_enemy(GRUNT, Vector3(0, 0, -3))
	var middle := _new_enemy(GRUNT, Vector3(3, 0, -3))
	var far := _new_enemy(GRUNT, Vector3(-3.5, 0, -4))
	await _settle()
	var share := TimedSkill.spawn(NineTailsSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as NineTailsSkill
	share.set_physics_process(false)
	var order: Array = []
	share.stab.connect(func(_index: int, origin: Vector3, dir: Vector3, _points: PackedVector3Array) -> void:
		var best := 0
		var best_dot := -1.0
		for i in 3:
			var dot := dir.dot(_flat_to(origin, [near, middle, far][i].global_position))
			if dot > best_dot:
				best = i
				best_dot = dot
		order.append(best))
	_tick_to(share, 1.56)
	assert_true(order == [0, 1, 2, 0, 1, 2, 0, 1], "three enemies are stabbed in turn, nearest first (%s)" % str(order))
	share.free()

	# A strip goes through everything on its line and hits each enemy once a stab.
	near.global_position = Vector3(0, 0, -3)
	middle.global_position = Vector3(0, 0, -6)
	far.global_position = Vector3(-4.5, 0, -1.0)
	for enemy: Enemy in [near, middle, far]:
		enemy.health.hp = enemy.health.max_hp
	await _settle()
	var pierce := TimedSkill.spawn(NineTailsSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as NineTailsSkill
	pierce.set_physics_process(false)
	_tick_to(pierce, 1.86)
	assert_true(near.health.max_hp - near.health.hp == total and middle.health.max_hp - middle.health.hp == total,
			"two enemies on one line take every stab once each and the ninth tail (%d, %d vs %d)" % [near.health.max_hp - near.health.hp, middle.health.max_hp - middle.health.hp, total])
	assert_true(far.health.hp == far.health.max_hp, "an enemy off every strip and outside the cone is left alone")

	# No enemy in the cone: the strips fan out from left to right and still hit what they touch.
	middle.global_position = Vector3(40, 0, 0)
	near.global_position = Vector3(40, 0, 10)
	var edge_dir := Vector3(-sin(deg_to_rad(60.0)), 0.0, -cos(deg_to_rad(60.0)))
	far.global_position = edge_dir * 5.0 + edge_dir.rotated(Vector3.UP, deg_to_rad(90.0)) * 0.6
	for enemy: Enemy in [near, middle, far]:
		enemy.health.hp = enemy.health.max_hp
	await _settle()
	var fan := TimedSkill.spawn(NineTailsSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as NineTailsSkill
	fan.set_physics_process(false)
	var fanned: Array[Vector3] = []
	fan.stab.connect(func(_index: int, _origin: Vector3, dir: Vector3, _points: PackedVector3Array) -> void: fanned.append(dir))
	_tick_to(fan, 1.56)
	assert_true(fanned.size() == 8 and fanned[0].dot(edge_dir) > 0.999 and fanned[7].dot(Vector3(-edge_dir.x, 0.0, edge_dir.z)) > 0.999,
			"with nobody in the cone the strips run from its left edge to its right edge")
	var left_to_right := true
	for i in range(1, fanned.size()):
		left_to_right = left_to_right and fanned[i].x > fanned[i - 1].x
	assert_true(left_to_right and fanned[3].dot(Vector3.FORWARD) > 0.5 and fanned[4].dot(Vector3.FORWARD) > 0.5,
			"the strips turn steadily from left to right and the middle ones point ahead")
	assert_true(far.health.max_hp - far.health.hp == per, "an enemy just outside the cone is still hit by the strip that passes over it, once (%d vs %d)" % [far.health.max_hp - far.health.hp, per])
	fan.free()

	# Each stab looks where the caster stands and looks at that moment.
	middle.global_position = Vector3(0, 0, -4)
	near.global_position = Vector3(4, 0, 0)
	far.global_position = Vector3(40, 0, 0)
	await _settle()
	var turn := TimedSkill.spawn(NineTailsSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as NineTailsSkill
	turn.set_physics_process(false)
	var seen: Array = []
	turn.stab.connect(func(_index: int, origin: Vector3, dir: Vector3, _points: PackedVector3Array) -> void: seen.append([origin, dir]))
	_tick_to(turn, 0.51)
	commander.aim_dir = Vector3.RIGHT
	commander.global_position = Vector3(1, 0, 0)
	_tick_to(turn, 0.66)
	assert_true(seen.size() == 2 and (seen[0][1] as Vector3).dot(Vector3.FORWARD) > 0.99 and (seen[1][1] as Vector3).dot(Vector3.RIGHT) > 0.99
			and (seen[1][0] as Vector3) == Vector3(1, 0, 0), "the cone follows the caster's place and look at each stab, not at the cast")
	commander.aim_dir = Vector3.FORWARD
	commander.global_position = Vector3.ZERO
	turn.free()

	# A cut cast: the stabs not yet made are lost; and the fx dissolves the tails it never sent.
	near.health.hp = near.health.max_hp
	middle.health.hp = middle.health.max_hp
	await _settle()
	var cut := TimedSkill.spawn(NineTailsSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as NineTailsSkill
	cut.set_physics_process(false)
	var cut_feel := SkillFeelFx.new()
	add_child(cut_feel)
	var cut_fx := NineTailsFx.new()
	add_child(cut_fx)
	cut_fx.setup(cut, cut_feel, RewardConfig.Tier.S, 1.0)
	cut_fx.set_process(false)
	await get_tree().physics_frame
	EventBus.commander_died.emit()
	assert_true(cut.is_queued_for_deletion(), "the effect goes when the commander dies")
	cut_fx._process(0.1)
	cut_fx._process(cut_fx.cut_dissolve_time + 0.1)
	cut_fx._process(1.0)
	assert_true(near.health.hp == near.health.max_hp and middle.health.hp == middle.health.max_hp, "a cut cast hits nobody")
	assert_true(cut_fx.is_queued_for_deletion(), "the tails of a cut cast dissolve and the effect frees itself")
	cut_fx.free()
	cut_feel.free()

	# Through the runner: instant cast, the cooldown counts from the press.
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_slot(&"nine_tails", 0, 1)
	var cast_data := runner.activate(0)
	assert_true(cast_data != null and runner.is_effect_running(0), "the runner casts it and tracks the effect")
	assert_true(absf(runner.get_cooldown_left(0) - SkillRunner.REWARD_CONFIG.tier_cooldown(RewardConfig.Tier.S)) < 0.2,
			"the cooldown is the tier's own, with no effect time added")
	for node: Node in commander.get_parent().get_children():
		if node is NineTailsSkill:
			node.free()
	for node: Node in [commander, near, middle, far]:
		node.free()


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


## Emits the death of an enemy that was killed (or not, with source OTHER) at pos.
func _died(pos: Vector3, source := &"HERO", in_hazard := false) -> void:
	EventBus.enemy_died.emit(&"grunt", 1, 0, 0.0, 0, pos, source, true, in_hazard)


func test_soul_lantern() -> void:
	print("\n[GROUP 11d] Soul Lantern")
	var data := _skill("soul_lantern")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"soul_lantern") == RewardConfig.Tier.S, "the skill file is single tier, valid, known and on the S tier")
	assert_true(data.get_value(&"damage", 1) == 630.0 and data.get_value(&"damage", 2) == 820.0 and data.get_value(&"damage", 3) == 1010.0
			and data.get_value(&"soul_damage", 1) == 80.0 and data.get_value(&"soul_damage", 2) == 104.0 and data.get_value(&"soul_damage", 3) == 128.0
			and data.get_value(&"radius", 1) == 4.0 and is_equal_approx(data.get_value(&"radius_per_soul", 1), 0.3)
			and data.get_value(&"range", 1) == 8.0 and data.get_value(&"duration", 1) == 8.0, "630, 820, 1010 percent plus 80, 104, 128 a soul, 4 m plus 0.3 m a soul, souls from 8 m, 8 s")
	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	var inside := _new_enemy(GRUNT, Vector3(5.4, 0, 0))
	var outside := _new_enemy(GRUNT, Vector3(6.6, 0, 0))
	var fragile := _new_enemy(GRUNT, Vector3(2.0, 0, 3.0))
	fragile.health.max_hp = 1
	fragile.health.hp = 1
	await _settle()
	var effect := TimedSkill.spawn(SoulLanternSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SoulLanternSkill
	effect.set_physics_process(false)
	assert_true(effect.effect_length() == 8.0 and not effect.cooldown_from_end() and effect.ends_with_commander(),
			"the cooldown is the 8 s of the lantern plus the tier's own, and the lantern is carried on the commander")
	var gathered: Array = []
	effect.soul_gathered.connect(func(index: int, point: Vector3) -> void: gathered.append([index, point]))
	var blasts: Array = []
	effect.blast.connect(func(point: Vector3, radius: float, souls: int) -> void: blasts.append([point, radius, souls]))
	var feel := SkillFeelFx.new()
	add_child(feel)
	var fx := SoulLanternFx.new()
	add_child(fx)
	fx.setup(effect, feel, RewardConfig.Tier.S, 1.0)

	# Which deaths give a soul: killed within 8 m of the commander, on its side of the Hazard Trial.
	_died(Vector3(7.9, 0, 0))
	_died(Vector3(0, 0, -6))
	assert_true(effect.soul_count() == 2 and gathered.size() == 2 and gathered[1][0] == 1, "two deaths within 8 m give two souls, whoever killed them")
	_died(Vector3(8.5, 0, 0))
	_died(Vector3(1, 0, 1), &"OTHER")
	_died(Vector3(1, 0, 2), &"HERO", true)
	assert_true(effect.soul_count() == 2, "a death too far, a cull and a death in the Hazard Trial give nothing")
	effect.tick(1.0)
	_died(Vector3(2, 0, 0), &"TOWER")
	_died(Vector3(-2, 0, 0))
	_died(Vector3(0, 0, 3))
	_died(Vector3(0, 0, 4))
	assert_true(effect.soul_count() == 6 and effect.is_gathering() and is_equal_approx(effect.time_left(), 7.0), "six souls, seven seconds left")
	assert_true(is_equal_approx(effect.blast_radius(), 5.8), "the blast is 4 m plus 0.3 m for each of six souls")
	var per := DamageInfo.skill_hit(data.get_value(&"damage", 1) + 6.0 * data.get_value(&"soul_damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(fx._wisp_mm.visible_instance_count == 6, "the picture shows a wisp for each soul that has fallen")
	var ring_half := effect.blast_radius() + fx.ring_margin
	assert_true(not fx._ring.visible, "no ring on the ground before the last second")

	# The last second: the ring edge sits on the exact radius and follows the commander.
	effect.tick(6.2)
	commander.global_position = Vector3(0.5, 0, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	var outer: float = ShaderParams.get_param(fx._ring, &"outer")
	assert_true(fx._ring.visible and is_equal_approx(outer * (effect.blast_radius() + fx.ring_margin), effect.blast_radius())
			and is_equal_approx(fx._ring.global_position.x, 0.5), "in the last second the ring's outer edge is on the radius and it follows the commander")

	# Deaths during the rise give no soul; the blast is at the commander's place when it goes off.
	effect.tick(0.2)
	assert_true(effect.is_gathering() and is_equal_approx(effect.time_left(), 0.6), "the gathering lasts the full 8 s")
	effect.tick(0.7)
	assert_true(not effect.is_gathering() and effect.rise_progress() > 0.0 and blasts.is_empty(), "the lantern is rising and has not blasted")
	_died(Vector3(0, 0, 1))
	assert_true(effect.soul_count() == 6, "a death while the lantern rises gives no soul")
	commander.global_position = Vector3.ZERO
	effect.tick(SoulLanternSkill.BLAST_DELAY)
	assert_true(blasts.size() == 1 and (blasts[0][0] as Vector3).is_zero_approx() and is_equal_approx(blasts[0][1], 5.8) and blasts[0][2] == 6,
			"the blast is at the commander's place with six souls")
	assert_true(inside.health.max_hp - inside.health.hp == per, "an enemy inside the radius takes damage plus six souls once (%d vs %d)" % [inside.health.max_hp - inside.health.hp, per])
	assert_true(outside.health.hp == outside.health.max_hp, "an enemy past the radius takes nothing")
	assert_true(effect.soul_count() == 6 and (not is_instance_valid(fragile) or fragile.is_dead), "an enemy the blast kills gives no soul")
	assert_true(inside.global_position == Vector3(5.4, 0, 0) and inside._nudge_timer <= 0.0 and inside.slow_timer <= 0.0 and inside.poise_break_timer <= 0.0,
			"the enemy is not moved, slowed or stunned")
	await get_tree().process_frame
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the cast is over after the blast")
	assert_true(fx._wisps.filter(func(wisp: Dictionary) -> bool: return wisp.state == SoulLanternFx.DRIFTING).size() == 6 and not fx._lantern.visible,
			"six wisps drift up and the lantern is gone")
	await TimeManager.wait_game(2.5)
	assert_true(not is_instance_valid(fx) or fx.is_queued_for_deletion(), "the picture frees itself when the wisps have faded")

	# At most ten souls, and one more makes no difference.
	inside.health.hp = inside.health.max_hp
	var full := TimedSkill.spawn(SoulLanternSkill.new(), commander, data, 3, 1.0, commander.global_position, true) as SoulLanternSkill
	full.set_physics_process(false)
	for i in 14:
		_died(Vector3(1, 0, 0))
	assert_true(full.soul_count() == SoulLanternSkill.SOUL_CAP and is_equal_approx(full.blast_radius(), 7.0), "ten souls at most, and a 7 m blast")
	assert_true(is_equal_approx(full.blast_damage(), 1010.0 + 10.0 * 128.0), "a level 3 lantern with ten souls hits for 1010 plus 1280 percent")
	full.tick(8.5)
	await get_tree().process_frame
	assert_true(inside.health.hp < inside.health.max_hp, "a level 3 blast reaches an enemy 5.4 m away")

	# The commander dies first: the lantern goes without a blast.
	inside.health.hp = inside.health.max_hp
	var cut := TimedSkill.spawn(SoulLanternSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SoulLanternSkill
	cut.set_physics_process(false)
	var cut_blasts: Array = []
	cut.blast.connect(func(_point: Vector3, _radius: float, _souls: int) -> void: cut_blasts.append(1))
	_died(Vector3(1, 0, 0))
	EventBus.commander_died.emit()
	await get_tree().process_frame
	assert_true((not is_instance_valid(cut) or cut.is_queued_for_deletion()) and cut_blasts.is_empty() and inside.health.hp == inside.health.max_hp, "a dead commander ends the lantern with no blast")
	feel.free()


func commander_scene_instants() -> Array[StringName]:
	var probe := _new_commander()
	var ids: Array[StringName] = probe.INSTANT_SKILLS
	probe.free()
	return ids


func test_blood_pact() -> void:
	print("\n[GROUP 11e] Blood Pact")
	var data := _skill("blood_pact")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"blood_pact") == RewardConfig.Tier.A, "the skill file is single tier, valid, known and on the A tier")
	assert_true(data.get_value(&"damage", 1) == 300.0 and data.get_value(&"damage", 2) == 390.0 and data.get_value(&"damage", 3) == 480.0
			and data.get_value(&"radius", 1) == 5.0 and is_equal_approx(data.get_value(&"cost_pct", 1), 0.2)
			and is_equal_approx(data.get_value(&"low_hp_mult", 1), 1.6) and is_equal_approx(data.get_value(&"low_hp_pct", 1), 0.25),
			"300, 390, 480 percent, 5 m, a fifth of the HP, up to x1.6 at a quarter")
	assert_true(commander_scene_instants().has(&"blood_pact"), "it is cast at the press with no clip")

	# The multiplier line: x1 at full HP, x1.32 at 60%, x1.6 at 25% and below.
	var top := data.get_value(&"low_hp_mult", 1)
	var top_share := data.get_value(&"low_hp_pct", 1)
	assert_true(is_equal_approx(BloodPactSkill.multiplier_for(1.0, top, top_share), 1.0)
			and is_equal_approx(BloodPactSkill.multiplier_for(0.6, top, top_share), 1.32)
			and is_equal_approx(BloodPactSkill.multiplier_for(0.25, top, top_share), 1.6)
			and is_equal_approx(BloodPactSkill.multiplier_for(0.1, top, top_share), 1.6), "x1.0 at full, x1.32 at 60%, x1.6 at 25% and at 10%")

	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	await _settle()
	var health: HealthComponent = commander.health
	health.max_hp = 100
	health.hp = 100
	var hp_events: Array[int] = []
	health.hp_changed.connect(func(hp: int, _max: int) -> void: hp_events.append(hp))
	var hits_taken: Array[int] = []
	health.damaged.connect(func(amount: int, _info: DamageInfo) -> void: hits_taken.append(amount))
	var deaths: Array[int] = []
	health.died.connect(func() -> void: deaths.append(1))
	var low_flags: Array[bool] = []
	EventBus.commander_low_hp_changed.connect(func(low: bool) -> void: low_flags.append(low))

	# The price goes round armour, shield charges and i-frames, and is no hit.
	commander.stat_block.set_add(&"armor_pct", &"_test_pact", 0.5)
	commander.shield.start(3, 0.0, 1.0, Enums.DamageType.MAGIC)
	commander._cast_iframe = true
	commander.is_attacking = true
	var paid_swing := TimedSkill.spawn(BloodPactSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as BloodPactSkill
	paid_swing.set_physics_process(false)
	assert_true(paid_swing.paid_amount() == 20 and health.hp == 80, "at 100 HP a fifth is paid, round armour and i-frames (%d HP left)" % health.hp)
	assert_true(commander.shield.hits_left == 3 and commander.shield.active and not commander.shield.broke, "the spirit shield keeps its charges")
	assert_true(hits_taken.is_empty() and deaths.is_empty() and hp_events == [80], "no hit is announced; the HUD is told the new HP once")
	assert_true(commander.is_attacking and not commander.is_using_skill and not commander.is_dead, "a swing in progress is not cut and the commander is no skill-caster")
	commander.is_attacking = false
	commander._cast_iframe = false
	commander.stat_block.clear_source(&"_test_pact")
	commander.shield.end()
	assert_true(is_equal_approx(paid_swing.hp_share(), 0.8) and is_equal_approx(paid_swing.multiplier(), 1.16), "80% left gives x1.16")

	# The multiplier is fixed at the press: HP changes in the wind-up do not move it.
	var inside := _new_enemy(GRUNT, Vector3(4.5, 0, 0))
	var edge_out := _new_enemy(GRUNT, Vector3(6.5, 0, 0))
	await _settle()
	health.heal(15)
	assert_true(health.hp == 95 and is_equal_approx(paid_swing.multiplier(), 1.16), "healing in the wind-up does not change the multiplier")
	var per := DamageInfo.skill_hit(300.0 * 1.16, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	assert_true(not paid_swing.cooldown_from_end() and paid_swing.effect_length() == 0.0 and paid_swing.ends_with_commander(),
			"the cooldown counts from the cast and the skill is carried on the commander")
	var bursts: Array = []
	paid_swing.burst.connect(func(point: Vector3, radius: float, mult: float) -> void: bursts.append([point, radius, mult]))
	paid_swing.tick(0.4)
	assert_true(bursts.is_empty() and inside.health.hp == inside.health.max_hp, "nothing hits before the half second is up")
	commander.global_position = Vector3(1.0, 0, 0)
	paid_swing.tick(0.1)
	assert_true(bursts.size() == 1 and (bursts[0][0] as Vector3).is_equal_approx(Vector3(1.0, 0, 0)) and is_equal_approx(bursts[0][1], 5.0),
			"the burst is round where the commander stands then, 5 m wide")
	assert_true(inside.health.max_hp - inside.health.hp == per, "an enemy inside takes damage times the multiplier once (%d vs %d)" % [inside.health.max_hp - inside.health.hp, per])
	assert_true(edge_out.health.hp == edge_out.health.max_hp, "an enemy past the radius takes nothing")
	assert_true(inside.global_position == Vector3(4.5, 0, 0) and inside._nudge_timer <= 0.0 and inside.slow_timer <= 0.0 and inside.poise_break_timer <= 0.0,
			"the enemy is not moved, slowed or stunned")
	await get_tree().process_frame
	assert_true(not is_instance_valid(paid_swing) or paid_swing.is_queued_for_deletion(), "the cast is over after the burst")

	# Payments at 3 and at 1 HP, and at the lowest: it never kills.
	commander.global_position = Vector3.ZERO
	health.hp = 3
	var at_three := TimedSkill.spawn(BloodPactSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as BloodPactSkill
	at_three.set_physics_process(false)
	assert_true(at_three.paid_amount() == 1 and health.hp == 2, "at 3 HP one is paid and two stay (%d)" % health.hp)
	assert_true(is_equal_approx(at_three.multiplier(), 1.6), "2% left is the top multiplier")
	at_three.queue_free()
	health.hp = 1
	var at_one := TimedSkill.spawn(BloodPactSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as BloodPactSkill
	at_one.set_physics_process(false)
	assert_true(at_one.paid_amount() == 0 and health.hp == 1 and not commander.is_dead and deaths.is_empty(), "at 1 HP it costs nothing and does not kill")
	var at_one_bursts: Array = []
	at_one.burst.connect(func(_point: Vector3, _radius: float, _mult: float) -> void: at_one_bursts.append(1))
	at_one.tick(0.5)
	assert_true(at_one_bursts.size() == 1, "it still casts at 1 HP")
	health.hp = 100
	assert_true(commander.pay_health(0.99) == 99 and health.hp == 1 and deaths.is_empty() and hits_taken.is_empty(), "even a price of nearly everything leaves 1 HP")
	assert_true(low_flags.has(true), "the low HP warning follows the HP left")
	health.hp = 100
	health.max_hp = 100

	# The picture: the spikes end on the radius, the seal opens on it, and it frees itself.
	var feel := SkillFeelFx.new()
	add_child(feel)
	var effect := TimedSkill.spawn(BloodPactSkill.new(), commander, data, 3, 1.0, commander.global_position, true) as BloodPactSkill
	effect.set_physics_process(false)
	var fx := BloodPactFx.new()
	add_child(fx)
	fx.setup(effect, feel, RewardConfig.Tier.A, 5.0, 1.0)
	await get_tree().process_frame
	var half := 5.0 + fx.seal_margin
	var edge: float = ShaderParams.get_param(fx._seal, &"edge")
	assert_true(is_equal_approx(edge * half, 5.0), "the seal's outer ring starts exactly on the 5 m radius")
	effect.tick(0.25)
	await get_tree().process_frame
	var mid: float = ShaderParams.get_param(fx._seal, &"edge")
	effect.tick(0.2)
	await get_tree().process_frame
	var late: float = ShaderParams.get_param(fx._seal, &"edge")
	assert_true(mid < edge and late < mid and (edge - mid) < (mid - late), "the seal closes, slowly at first and then fast")
	effect.tick(0.05)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(fx._spikes.size() == 24 and fx._mm.visible_instance_count == 24, "24 spikes come up in one multimesh")
	var reach := 0.0
	for spike in fx._spikes:
		var offset := (spike.pos as Vector3) - commander.global_position
		reach = maxf(reach, Vector2(offset.x, offset.z).length() + fx.spike_width * 0.5)
	assert_true(is_equal_approx(reach, 5.0), "the last ring of spikes ends on the 5 m edge (%f)" % reach)
	await TimeManager.wait_game(1.6)
	assert_true(not is_instance_valid(fx) or fx.is_queued_for_deletion(), "the picture frees itself once the spikes have crumbled")

	# A cut before the burst: no burst, nothing left drawn.
	health.hp = 100
	var cut := TimedSkill.spawn(BloodPactSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as BloodPactSkill
	cut.set_physics_process(false)
	var cut_fx := BloodPactFx.new()
	add_child(cut_fx)
	cut_fx.setup(cut, feel, RewardConfig.Tier.A, 5.0, 1.0)
	inside.health.hp = inside.health.max_hp
	EventBus.commander_died.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true((not is_instance_valid(cut) or cut.is_queued_for_deletion()) and inside.health.hp == inside.health.max_hp,
			"a dead commander ends the cast with no burst")
	assert_true(not is_instance_valid(cut_fx) or cut_fx.is_queued_for_deletion() or not cut_fx._seal.visible, "the seal goes with it")
	feel.free()


func _hp_lost(enemy: Enemy) -> int:
	return enemy.health.max_hp - enemy.health.hp


func test_eclipse() -> void:
	print("\n[GROUP 11f] Eclipse")
	var data := _skill("eclipse")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"eclipse") == RewardConfig.Tier.S, "the skill file is single tier, valid, known and on the S tier")
	assert_true(data.get_value(&"close_damage", 1) == 220.0 and data.get_value(&"close_damage", 2) == 285.0 and data.get_value(&"close_damage", 3) == 350.0
			and data.get_value(&"burst_damage", 1) == 400.0 and data.get_value(&"burst_damage", 2) == 520.0 and data.get_value(&"burst_damage", 3) == 640.0
			and data.get_value(&"radius", 1) == 8.0, "220, 285, 350 percent closing, 400, 520, 640 bursting, 8 m")
	assert_true(commander_scene_instants().has(&"eclipse"), "it is cast at the press with no clip")

	# The ring: 8 m at the press, shut at 1 s, shut through the hold, 8 m again at 1.5 s, slow then fast.
	var r0 := EclipseSkill.ring_radius_at(0.0, 8.0)
	assert_true(is_equal_approx(r0, 8.0) and is_zero_approx(EclipseSkill.ring_radius_at(1.0, 8.0))
			and is_zero_approx(EclipseSkill.ring_radius_at(1.1, 8.0)) and is_zero_approx(EclipseSkill.ring_radius_at(1.15, 8.0))
			and is_equal_approx(EclipseSkill.ring_radius_at(1.5, 8.0), 8.0) and is_equal_approx(EclipseSkill.ring_radius_at(9.0, 8.0), 8.0),
			"the ring is 8 m at the press and at 1.5 s, shut from 1.0 to 1.15 s")
	assert_true(8.0 - EclipseSkill.ring_radius_at(0.5, 8.0) < EclipseSkill.ring_radius_at(0.5, 8.0) - EclipseSkill.ring_radius_at(1.0, 8.0),
			"it closes slowly at first and then faster")

	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	var close_hit := DamageInfo.skill_hit(220.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var burst_hit := DamageInfo.skill_hit(400.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var near := _new_enemy(GRUNT, Vector3(2.0, 0, 0))
	var middle := _new_enemy(GRUNT, Vector3(0, 0, 5.0))
	var far := _new_enemy(GRUNT, Vector3(-7.0, 0, 0))
	var outside := _new_enemy(GRUNT, Vector3(0, 0, -11.0))
	await _settle()
	var effect := TimedSkill.spawn(EclipseSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as EclipseSkill
	effect.set_physics_process(false)
	assert_true(not effect.cooldown_from_end() and effect.effect_length() == 0.0 and effect.ends_with_commander(),
			"the cooldown counts from the cast and the skill is carried on the commander")
	var moments: Array[StringName] = []
	var moment_listener := func(id: StringName, moment: StringName, _point: Vector3) -> void:
		if id == &"eclipse":
			moments.append(moment)
	EventBus.skill_moment.connect(moment_listener)
	var bursts: Array = []
	effect.burst.connect(func(point: Vector3, radius: float) -> void: bursts.append([point, radius]))

	# Pass one: each enemy is hit when the ring comes in to its distance, once, and not before.
	var near_at := EclipseSkill.flat_distance(commander.global_position, near)
	var middle_at := EclipseSkill.flat_distance(commander.global_position, middle)
	var far_at := EclipseSkill.flat_distance(commander.global_position, far)
	var near_time := sqrt(1.0 - near_at / 8.0)
	var middle_time := sqrt(1.0 - middle_at / 8.0)
	var far_time := sqrt(1.0 - far_at / 8.0)
	var first_hit := {}
	var elapsed := 0.0
	while elapsed < 0.999:
		elapsed = minf(elapsed + 0.02, 1.0)
		_tick_to(effect, elapsed)
		for enemy: Enemy in [near, middle, far]:
			if _hp_lost(enemy) > 0 and not first_hit.has(enemy):
				first_hit[enemy] = elapsed
	assert_true(first_hit.size() == 3 and absf(first_hit[far] - far_time) < 0.04 and absf(first_hit[middle] - middle_time) < 0.04
			and absf(first_hit[near] - near_time) < 0.04, "each enemy is hit the moment the ring comes in to its distance (%s vs %f %f %f)" % [first_hit.values(), far_time, middle_time, near_time])
	assert_true(first_hit[far] < first_hit[middle] and first_hit[middle] < first_hit[near], "the farthest is crossed first")
	assert_true(_hp_lost(near) == close_hit and _hp_lost(middle) == close_hit and _hp_lost(far) == close_hit,
			"each takes the closing damage once (%d %d %d vs %d)" % [_hp_lost(near), _hp_lost(middle), _hp_lost(far), close_hit])
	assert_true(_hp_lost(outside) == 0, "an enemy outside the ring while it closes takes nothing from this pass")
	assert_true(moments.is_empty() or not moments.has(&"burst"), "the burst has not gone off yet")
	_tick_to(effect, 1.1)
	assert_true(moments == [&"hold"] and _hp_lost(near) == close_hit, "the hold is announced once and nothing is hit in it")

	# Pass two: the ring reaches each enemy on the way out, once.
	_tick_to(effect, 1.15)
	assert_true(moments == [&"hold", &"burst"] and bursts.size() == 1 and is_equal_approx(bursts[0][1], 8.0), "the burst is announced at 1.15 s, 8 m wide")
	var after_burst := {}
	elapsed = 1.15
	while elapsed < 1.499:
		elapsed = minf(elapsed + 0.02, 1.5)
		_tick_to(effect, elapsed)
		for enemy: Enemy in [near, middle, far]:
			if _hp_lost(enemy) > close_hit and not after_burst.has(enemy):
				after_burst[enemy] = elapsed
	assert_true(after_burst.size() == 3 and after_burst[near] < after_burst[middle] and after_burst[middle] < after_burst[far],
			"the ring reaches the nearest first on the way out")
	assert_true(_hp_lost(near) == close_hit + burst_hit and _hp_lost(middle) == close_hit + burst_hit and _hp_lost(far) == close_hit + burst_hit,
			"each takes both passes once (%d vs %d)" % [_hp_lost(far), close_hit + burst_hit])
	assert_true(_hp_lost(outside) == 0, "an enemy past 8 m is never hit")
	assert_true(near.global_position == Vector3(2.0, 0, 0) and near._nudge_timer <= 0.0 and near.slow_timer <= 0.0 and near.poise_break_timer <= 0.0,
			"the enemy is not moved, slowed or stunned")
	await get_tree().process_frame
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the cast is over at 1.5 s")
	EventBus.skill_moment.disconnect(moment_listener)

	# One long frame: both passes hit everyone once, and not the enemy past 8 m.
	var long_a := _new_enemy(GRUNT, Vector3(1.0, 0, 1.0))
	var long_b := _new_enemy(GRUNT, Vector3(-4.0, 0, 3.0))
	var long_c := _new_enemy(GRUNT, Vector3(7.0, 0, 0))
	var long_out := _new_enemy(GRUNT, Vector3(0, 0, 12.0))
	for gone in [near, middle, far, outside]:
		gone.queue_free()
	await _settle()
	var long_effect := TimedSkill.spawn(EclipseSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as EclipseSkill
	long_effect.set_physics_process(false)
	long_effect.tick(2.0)
	assert_true(_hp_lost(long_a) == close_hit + burst_hit and _hp_lost(long_b) == close_hit + burst_hit and _hp_lost(long_c) == close_hit + burst_hit,
			"a single 2 second frame hits everyone inside once in each pass (%d %d %d)" % [_hp_lost(long_a), _hp_lost(long_b), _hp_lost(long_c)])
	assert_true(_hp_lost(long_out) == 0, "and not the one past 8 m")
	for gone in [long_a, long_b, long_c, long_out]:
		gone.queue_free()
	await _settle()

	# An enemy standing on the commander is hit by the time the ring reaches the centre.
	var on_feet := _new_enemy(GRUNT, Vector3.ZERO)
	await _settle()
	var centred := TimedSkill.spawn(EclipseSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as EclipseSkill
	centred.set_physics_process(false)
	_tick_to(centred, 1.0)
	assert_true(_hp_lost(on_feet) == close_hit, "an enemy on the commander is hit at the latest when the ring reaches 0 (%d)" % _hp_lost(on_feet))
	centred.queue_free()
	on_feet.queue_free()
	await _settle()

	# An enemy walking out through the closing ring is hit once as the ring crosses it; one that walks in behind the ring is not.
	var walker_out := _new_enemy(GRUNT, Vector3(3.0, 0, 0))
	var walker_in := _new_enemy(GRUNT, Vector3(0, 0, 9.0))
	await _settle()
	var walk := TimedSkill.spawn(EclipseSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as EclipseSkill
	walk.set_physics_process(false)
	_tick_to(walk, 0.4)
	assert_true(_hp_lost(walker_out) == 0 and _hp_lost(walker_in) == 0, "nothing is hit before the ring reaches anyone")
	# At 0.5 s the ring is 6 m. The first enemy steps out to 7.5 m (through the line); the second comes in from 9 m to 6.8 m, still behind it.
	walker_out.global_position = Vector3(7.5, 0, 0)
	walker_in.global_position = Vector3(0, 0, 6.8)
	_tick_to(walk, 0.5)
	assert_true(_hp_lost(walker_out) == close_hit, "an enemy that walks out through the ring is hit once as it crosses (%d)" % _hp_lost(walker_out))
	assert_true(_hp_lost(walker_in) == 0, "an enemy that walks in behind the ring is not hit by the closing pass")
	_tick_to(walk, 1.1)
	assert_true(_hp_lost(walker_out) == close_hit and _hp_lost(walker_in) == 0, "neither is hit again by the end of the closing")
	_tick_to(walk, 1.5)
	assert_true(_hp_lost(walker_out) == close_hit + burst_hit and _hp_lost(walker_in) == burst_hit, "the opening pass reaches both once")
	walker_out.queue_free()
	walker_in.queue_free()
	await _settle()

	# The commander moves while the ring closes: the ring is centred on it all the time and an enemy it walks up to is crossed by the ring.
	var stay := _new_enemy(GRUNT, Vector3(7.0, 0, 0))
	await _settle()
	var moving := TimedSkill.spawn(EclipseSkill.new(), commander, data, 1, 1.0, Vector3.ZERO, true) as EclipseSkill
	moving.set_physics_process(false)
	_tick_to(moving, 0.3)
	commander.global_position = Vector3(5.0, 0, 0)
	_tick_to(moving, 0.4)
	assert_true(moving.global_position.is_equal_approx(Vector3(5.0, 0, 0)), "the ring follows the commander")
	assert_true(_hp_lost(stay) == 0, "an enemy the commander walked up to is not crossed before the ring comes in to it")
	var stay_at := EclipseSkill.flat_distance(commander.global_position, stay)
	var stay_time := sqrt(1.0 - stay_at / 8.0)
	_tick_to(moving, stay_time - 0.05)
	assert_true(_hp_lost(stay) == 0, "still not before the ring reaches its new distance")
	_tick_to(moving, stay_time + 0.05)
	assert_true(_hp_lost(stay) == close_hit, "the ring crosses it at the distance from the commander's new place (%d)" % _hp_lost(stay))
	moving.queue_free()
	commander.global_position = Vector3.ZERO
	stay.queue_free()
	await _settle()

	# The picture: the ring's edge is on the radius that hits, the ground is under enemy markers and dark by at most a quarter.
	var feel := SkillFeelFx.new()
	add_child(feel)
	var cast := TimedSkill.spawn(EclipseSkill.new(), commander, data, 3, 1.0, commander.global_position, true) as EclipseSkill
	cast.set_physics_process(false)
	var fx := EclipseFx.new()
	add_child(fx)
	fx.setup(cast, feel, RewardConfig.Tier.S, 8.0, 1.0)
	var half := 8.0 + fx.ground_margin
	await get_tree().process_frame
	assert_true(is_equal_approx(float(ShaderParams.get_param(fx._ground, &"edge")) * half, 8.0), "the ring's outer edge starts exactly on the 8 m radius")
	_tick_to(cast, 0.5)
	await get_tree().process_frame
	assert_true(absf(float(ShaderParams.get_param(fx._ground, &"edge")) * half - EclipseSkill.ring_radius_at(0.5, 8.0)) < 0.001
			and absf(fx._curtain.scale.x - EclipseSkill.ring_radius_at(0.5, 8.0)) < 0.001, "the ring and its curtain are at the skill's radius at that time")
	assert_true(float(ShaderParams.get_param(fx._ground, &"dim")) <= 0.25 + 0.0001 and float(ShaderParams.get_param(fx._ground, &"dim")) > 0.0,
			"the ground inside is dark by at most a quarter")
	var marker: ShaderMaterial = load("res://art/materials/telegraph_ring.tres")
	assert_true(fx.ring_material.render_priority < marker.render_priority and fx.ground_lift < 0.05,
			"the ground is drawn before and lies under the enemy markers")
	assert_true(fx._curtain.mesh is CylinderMesh and is_equal_approx((fx._curtain.mesh as CylinderMesh).height, 0.6), "the curtain is 0.6 m high")
	_tick_to(cast, 1.08)
	await get_tree().process_frame
	assert_true(float(ShaderParams.get_param(fx._ground, &"eclipse")) > 0.9 and not fx._curtain.visible, "at the hold a small eclipse shows under the feet and the curtain is gone")
	cast.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await TimeManager.wait_game(0.8)
	assert_true(not is_instance_valid(fx) or fx.is_queued_for_deletion(), "a cut cast takes the ring away and the picture frees itself")

	# A dead commander ends the cast: nothing more is hit.
	var late := _new_enemy(GRUNT, Vector3(3.0, 0, 0))
	await _settle()
	var cut := TimedSkill.spawn(EclipseSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as EclipseSkill
	cut.set_physics_process(false)
	EventBus.commander_died.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true((not is_instance_valid(cut) or cut.is_queued_for_deletion()) and _hp_lost(late) == 0, "a dead commander ends the cast with no hit")
	late.queue_free()
	feel.free()



func test_spirit_line() -> void:
	print("\n[GROUP 11g] Spirit Line")
	var data := _skill("spirit_line")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"spirit_line") == RewardConfig.Tier.A, "the skill file is single tier, valid, known and on the A tier")
	assert_true(data.get_value(&"damage", 1) == 80.0 and data.get_value(&"damage", 2) == 104.0 and data.get_value(&"damage", 3) == 128.0
			and data.get_value(&"range", 1) == 10.0 and is_equal_approx(data.get_value(&"width", 1), 0.8) and data.get_value(&"duration", 1) == 4.0,
			"80, 104, 128 percent a tick, 10 m between the posts at most, 0.8 m wide, 4 s")
	assert_true(commander_scene_instants().has(&"spirit_line"), "it is cast at the press with no clip")

	# The far post: the way to the cursor, between 3 m and range, along the facing when the cursor is on the commander.
	var origin := Vector3(1.0, 0, 2.0)
	assert_true(SpiritLineSkill.far_post(origin, Vector3(1.0, 0, -6.0), Vector3.RIGHT, 10.0).is_equal_approx(Vector3(1.0, 0, -6.0)),
			"a cursor 8 m away puts the post on the cursor")
	assert_true(SpiritLineSkill.far_post(origin, Vector3(1.0, 0, 1.0), Vector3.RIGHT, 10.0).is_equal_approx(Vector3(1.0, 0, -1.0)),
			"a cursor nearer than 3 m puts the post 3 m away on the way to it")
	assert_true(SpiritLineSkill.far_post(origin, Vector3(31.0, 0, 2.0), Vector3.RIGHT, 10.0).is_equal_approx(Vector3(11.0, 0, 2.0)),
			"a cursor farther than range puts the post range away on the way to it")
	assert_true(SpiritLineSkill.far_post(origin, origin, Vector3.RIGHT, 10.0).is_equal_approx(Vector3(4.0, 0, 2.0)),
			"a cursor on the commander puts the post 3 m away along the way it faces")
	assert_true(SpiritLineSkill.far_post(origin, Vector3.INF, Vector3.BACK, 10.0).is_equal_approx(Vector3(1.0, 0, 5.0)), "no cursor follows the facing too")
	assert_true(SpiritLineSkill.far_post(origin, Vector3(1.0, 5.0, -6.0), Vector3.RIGHT, 10.0).y == origin.y, "the post stands at the commander's height")

	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	commander.aim_point = Vector3(0, 0, -8.0)
	var tick_hit := DamageInfo.skill_hit(80.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var held := _new_enemy(GRUNT, Vector3(0, 0, -4.0))
	await _settle()
	var effect := TimedSkill.spawn(SpiritLineSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritLineSkill
	effect.set_physics_process(false)
	assert_true(effect.post_from().is_equal_approx(Vector3.ZERO) and effect.post_to().is_equal_approx(Vector3(0, 0, -8.0)),
			"one post at the commander's feet and one at the cursor")
	assert_true(not effect.cooldown_from_end() and effect.effect_length() == 0.0 and not effect.ends_with_commander(),
			"the cooldown counts from the cast and the line is left on the field")
	var moments: Array[StringName] = []
	var moment_listener := func(id: StringName, moment: StringName, _point: Vector3) -> void:
		if id == &"spirit_line":
			moments.append(moment)
	EventBus.skill_moment.connect(moment_listener)

	# Standing on the line: a tick the moment the line stands, then every 0.5 s, five in all.
	var tick_times: Array[float] = []
	var seen_hp := 0
	var clock := 0.0
	_tick_to(effect, 0.05)
	if _hp_lost(held) > seen_hp:
		tick_times.append(0.05)
		seen_hp = _hp_lost(held)
	while clock < 3.99:
		clock = minf(clock + 0.05, 4.0)
		if clock >= 4.0 or not is_instance_valid(effect) or effect.is_queued_for_deletion():
			break
		_tick_to(effect, clock)
		if _hp_lost(held) > seen_hp:
			tick_times.append(clock)
			seen_hp = _hp_lost(held)
	assert_true(tick_times.size() == 5 and tick_times[0] <= 0.05 + 0.0001, "the first tick comes at once (%s)" % [tick_times])
	var gaps_ok := true
	for i in range(1, tick_times.size()):
		gaps_ok = gaps_ok and absf(tick_times[i] - tick_times[i - 1] - 0.5) < 0.06
	assert_true(gaps_ok, "then one every 0.5 s (%s)" % [tick_times])
	assert_true(_hp_lost(held) == 5 * tick_hit, "an enemy standing on the line takes exactly 5 ticks of 80 percent (%d vs %d)" % [_hp_lost(held), 5 * tick_hit])
	assert_true(held.global_position == Vector3(0, 0, -4.0) and held._nudge_timer <= 0.0 and held.slow_timer <= 0.0 and held.poise_break_timer <= 0.0,
			"the enemy is not moved, slowed or stunned")
	assert_true(moments.size() >= 2 and moments[0] == &"connect" and moments.has(&"tick") and not moments.has(&"end"), "the join and the ticks are announced, the end is not yet")
	_tick_to(effect, 4.0)
	assert_true(moments.back() == &"end" and effect.is_done() and _hp_lost(held) == 5 * tick_hit, "at 4 s the line ends with no more ticks")
	EventBus.skill_moment.disconnect(moment_listener)
	await get_tree().process_frame
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the skill is freed when the time is up")
	held.queue_free()
	await _settle()

	# One long frame: still five ticks, and a longer line (a card level) keeps the cap of five.
	var long_one := _new_enemy(GRUNT, Vector3(0, 0, -4.0))
	await _settle()
	var long_effect := TimedSkill.spawn(SpiritLineSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritLineSkill
	long_effect.set_physics_process(false)
	long_effect.tick(4.0)
	assert_true(_hp_lost(long_one) == 5 * tick_hit, "one 4 second frame gives the same five ticks, none skipped, none doubled (%d)" % _hp_lost(long_one))
	long_one.queue_free()
	var longer_data := data.duplicate(true) as SkillData
	longer_data.values = longer_data.values.duplicate()
	longer_data.values[&"duration"] = PackedFloat32Array([9.0, 9.0, 9.0])
	var standing := _new_enemy(GRUNT, Vector3(0, 0, -4.0))
	await _settle()
	var longer := TimedSkill.spawn(SpiritLineSkill.new(), commander, longer_data, 1, 1.0, commander.global_position, true) as SpiritLineSkill
	longer.set_physics_process(false)
	var step_clock := 0.0
	while step_clock < 8.9:
		step_clock += 0.25
		_tick_to(longer, step_clock)
	assert_true(_hp_lost(standing) == 5 * tick_hit, "a line that stands 9 s still gives at most 5 ticks (%d)" % _hp_lost(standing))
	standing.queue_free()
	await _settle()

	# Crossing: 0.3 s on the line gives one tick; stepping off and on within 0.5 s gives no second one before 0.5 s.
	var crosser := _new_enemy(GRUNT, Vector3(0, 0, -2.0))
	var hopper := _new_enemy(GRUNT, Vector3(0, 0, -6.0))
	await _settle()
	var cross := TimedSkill.spawn(SpiritLineSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritLineSkill
	cross.set_physics_process(false)
	_tick_to(cross, 0.05)
	assert_true(_hp_lost(crosser) == tick_hit and _hp_lost(hopper) == tick_hit, "both are hit at once on touching the line")
	_tick_to(cross, 0.2)
	crosser.global_position = Vector3(5.0, 0, -2.0)
	hopper.global_position = Vector3(5.0, 0, -6.0)
	await _settle()
	_tick_to(cross, 0.35)
	hopper.global_position = Vector3(0, 0, -6.0)
	await _settle()
	_tick_to(cross, 0.45)
	assert_true(_hp_lost(hopper) == tick_hit, "an enemy that steps off and back within 0.5 s gains no tick (%d)" % _hp_lost(hopper))
	_tick_to(cross, 0.55)
	assert_true(_hp_lost(hopper) == 2 * tick_hit, "it takes the next one when 0.5 s have passed since its last")
	_tick_to(cross, 2.0)
	assert_true(_hp_lost(crosser) == tick_hit, "the one that crossed in 0.3 s took exactly one tick (%d)" % _hp_lost(crosser))
	cross.queue_free()
	crosser.queue_free()
	hopper.queue_free()
	await _settle()

	# The ends and the sides: a hurt box 0.1 m inside is hit, 0.1 m outside is not (capsule radius 0.4, line 0.8 m wide).
	var spots := {
		"just inside the far post": Vector3(0, 0, -8.3), "just outside the far post": Vector3(0, 0, -8.5),
		"just inside the near post": Vector3(0, 0, 0.3), "just outside the near post": Vector3(0, 0, 0.5),
		"just inside the side": Vector3(0.7, 0, -4.0), "just outside the side": Vector3(0.9, 0, -4.0),
	}
	var edge_enemies := {}
	for label: String in spots:
		edge_enemies[label] = _new_enemy(GRUNT, spots[label])
	await _settle()
	var edges := TimedSkill.spawn(SpiritLineSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritLineSkill
	edges.set_physics_process(false)
	_tick_to(edges, 0.05)
	for label: String in spots:
		var lost := _hp_lost(edge_enemies[label])
		assert_true((lost == tick_hit) == label.begins_with("just inside"), "%s (%s: %d)" % [label, "hit" if lost > 0 else "not hit", lost])
	edges.queue_free()
	for label: String in spots:
		(edge_enemies[label] as Node).queue_free()
	await _settle()

	# Level 3 damage and a cut: the commander dying or entering Commander mode does not end the line.
	var third := _new_enemy(GRUNT, Vector3(0, 0, -4.0))
	await _settle()
	var level_three := TimedSkill.spawn(SpiritLineSkill.new(), commander, data, 3, 1.0, commander.global_position, true) as SpiritLineSkill
	level_three.set_physics_process(false)
	_tick_to(level_three, 0.05)
	var big_hit := DamageInfo.skill_hit(128.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	assert_true(_hp_lost(third) == big_hit, "level 3 ticks for 128 percent (%d vs %d)" % [_hp_lost(third), big_hit])
	await get_tree().physics_frame
	EventBus.commander_died.emit()
	EventBus.town_state_changed.emit(true)
	await get_tree().process_frame
	assert_true(not level_three.is_queued_for_deletion(), "the commander dying or entering Commander mode does not end the line")
	_tick_to(level_three, 0.55)
	assert_true(_hp_lost(third) == 2 * big_hit, "and it keeps hitting after that (%d)" % _hp_lost(third))
	level_three.queue_free()
	third.queue_free()
	await _settle()

	# The cursor nearer than 3 m or farther than range, through the real cast.
	commander.aim_point = Vector3(0, 0, -1.0)
	var near_cast := TimedSkill.spawn(SpiritLineSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritLineSkill
	commander.aim_point = Vector3(0, 0, -40.0)
	var far_cast := TimedSkill.spawn(SpiritLineSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritLineSkill
	assert_true(near_cast.post_to().is_equal_approx(Vector3(0, 0, -3.0)) and far_cast.post_to().is_equal_approx(Vector3(0, 0, -10.0)),
			"the posts end 3 m and 10 m away for a cursor at 1 m and at 40 m")
	near_cast.queue_free()
	far_cast.queue_free()

	# The preview shows the real line: a lane as wide as the line that ends at the far post.
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_slot(&"spirit_line", 0, 1)
	var aim := SkillAim.of(runner, 0)
	assert_true(aim.shape == SkillAim.Shape.LINE and aim.follows_spot and is_equal_approx(aim.reach, 10.0) and is_equal_approx(aim.area, 0.4),
			"the preview is a lane 0.8 m wide that follows the cursor up to 10 m")
	assert_true(aim.landing(&"spirit_line", commander, Vector3(0, 0, -1.0), Vector3.FORWARD).is_equal_approx(Vector3(0, 0, -3.0))
			and aim.landing(&"spirit_line", commander, Vector3(0, 0, -40.0), Vector3.FORWARD).is_equal_approx(Vector3(0, 0, -10.0)),
			"it ends where the far post stands, at least 3 m and at most 10 m away")

	# The picture: the band lies on the ground exactly as long as the line and as wide as it hits; the runes go out with the time.
	commander.aim_point = Vector3(0, 0, -8.0)
	var feel := SkillFeelFx.new()
	add_child(feel)
	var cast := TimedSkill.spawn(SpiritLineSkill.new(), commander, data, 3, 1.0, commander.global_position, true) as SpiritLineSkill
	cast.set_physics_process(false)
	var fx := SpiritLineFx.new()
	add_child(fx)
	fx.setup(cast, feel, RewardConfig.Tier.A, 1.0)
	await get_tree().process_frame
	var band := fx._ground.mesh as QuadMesh
	assert_true(is_equal_approx(band.size.x, 8.0) and is_equal_approx(band.size.y, 0.8) and fx._ground.global_position.is_equal_approx(Vector3(0, fx.ground_lift, -4.0)),
			"the ground band is 8 m by 0.8 m between the posts")
	assert_true(fx._posts.multimesh.instance_count == 2 and is_equal_approx((fx._posts.multimesh.mesh as BoxMesh).size.y, 1.8), "two posts 1.8 m tall")
	var marker: ShaderMaterial = load("res://art/materials/telegraph_ring.tres")
	assert_true(fx.ground_material.render_priority < marker.render_priority and fx.ground_lift < 0.05, "the band is drawn before and lies under the enemy markers")
	_tick_to(cast, 2.0)
	await get_tree().process_frame
	assert_true(is_equal_approx(float(ShaderParams.get_param(fx._posts, &"remaining")), 0.5), "halfway through, half of the runes are lit")
	cast.tick(2.0)
	await get_tree().process_frame
	assert_true(float(ShaderParams.get_param(fx._ribbon, &"crack")) >= 0.0 and fx._stage == SpiritLineFx.Stage.BREAKING, "at the end the ribbon starts to break")
	await get_tree().process_frame
	await get_tree().process_frame
	await TimeManager.wait_game(1.2)
	assert_true(not is_instance_valid(fx) or fx.is_queued_for_deletion(), "the picture frees itself after the dust")
	var cut_cast := TimedSkill.spawn(SpiritLineSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritLineSkill
	cut_cast.set_physics_process(false)
	var cut_fx := SpiritLineFx.new()
	add_child(cut_fx)
	cut_fx.setup(cut_cast, feel, RewardConfig.Tier.A, 1.0)
	cut_cast.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await TimeManager.wait_game(0.8)
	assert_true(not is_instance_valid(cut_fx) or cut_fx.is_queued_for_deletion(), "a line cut short takes the picture away at once")
	feel.free()
	commander.free()


func test_mirror_array() -> void:
	print("\n[GROUP 11h] Mirror Array")
	var data := _skill("mirror_array")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"mirror_array") == RewardConfig.Tier.A, "the skill file is single tier, valid, known and on the A tier")
	assert_true(data.get_value(&"damage", 1) == 120.0 and data.get_value(&"damage", 2) == 156.0 and data.get_value(&"damage", 3) == 192.0
			and data.get_value(&"shatter_damage", 1) == 160.0 and data.get_value(&"shatter_damage", 2) == 208.0 and data.get_value(&"shatter_damage", 3) == 256.0
			and data.get_value(&"width", 1) == 1.0 and data.get_value(&"radius", 1) == 2.0,
			"120, 156, 192 percent a beam pass, 160, 208, 256 a blast, the beam 1 m wide, the blast 2 m")
	assert_true(commander_scene_instants().has(&"mirror_array"), "it is cast at the press with no clip")

	# The layout: 1.5 m steps along the aim, 2 m off it, the left side first, then alternating.
	var origin := Vector3(1.0, 0, 2.0)
	var places := MirrorArraySkill.mirror_places(origin, Vector3.FORWARD)
	var layout_ok := places.size() == 5
	for i in places.size():
		var expected := origin + Vector3.FORWARD * (1.5 * float(i + 1)) + Vector3.LEFT * (2.0 if i % 2 == 0 else -2.0)
		layout_ok = layout_ok and places[i].is_equal_approx(expected)
	assert_true(layout_ok, "five mirrors 1.5, 3, 4.5, 6 and 7.5 m along the aim, 2 m off it, left first and alternating")
	var turned := MirrorArraySkill.mirror_places(Vector3.ZERO, Vector3.RIGHT)
	assert_true(turned[0].is_equal_approx(Vector3(1.5, 0, -2.0)) and turned[1].is_equal_approx(Vector3(3.0, 0, 2.0)) and turned[4].is_equal_approx(Vector3(7.5, 0, -2.0)),
			"the layout turns with the aim, the left of the aim first")
	assert_true(MirrorArraySkill.mirror_places(Vector3.ZERO, Vector3(0, 5, 0))[0].is_equal_approx(Vector3(-2.0, 0, -1.5)), "an aim straight up falls back to forward")
	var facings := MirrorArraySkill.mirror_facings(origin, places)
	var law_ok := facings.size() == 5
	for i in places.size():
		var way_in := (places[i] - (origin if i == 0 else places[i - 1])).normalized()
		var way_out := ((places[i + 1] if i < 4 else places[3]) - places[i]).normalized()
		law_ok = law_ok and way_in.bounce(facings[i]).is_equal_approx(way_out)
	assert_true(law_ok, "each mirror faces so that the beam coming in leaves along the next leg")
	assert_true(is_equal_approx(MirrorArraySkill.leg_start(0), 0.3) and is_equal_approx(MirrorArraySkill.leg_start(9), 1.38)
			and is_equal_approx(MirrorArraySkill.shatter_time(4), 1.38) and is_equal_approx(MirrorArraySkill.shatter_time(0), 1.62),
			"the beam starts at 0.3 s, goes 9 legs of 0.12 s, then the mirrors shatter far to near, 0.06 s apart")
	var back_leg := MirrorArraySkill.leg_ends(5, origin, places)
	assert_true(back_leg[0].is_equal_approx(places[4]) and back_leg[1].is_equal_approx(places[3])
			and MirrorArraySkill.leg_ends(8, origin, places)[1].is_equal_approx(places[0]) and MirrorArraySkill.leg_ends(0, origin, places)[0].is_equal_approx(origin),
			"the beam goes commander, mirror 1 to 5, and back to mirror 1")

	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	var beam_hit_amount := DamageInfo.skill_hit(120.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var blast_hit_amount := DamageInfo.skill_hit(160.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var axis_hp: Array[Enemy] = []
	for along in [2.0, 4.0, 6.0]:
		axis_hp.append(_new_enemy(GRUNT, Vector3(0, 0, -along)))
	await _settle()
	var effect := TimedSkill.spawn(MirrorArraySkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MirrorArraySkill
	effect.set_physics_process(false)
	assert_true(not effect.cooldown_from_end() and effect.effect_length() == 0.0 and not effect.ends_with_commander(),
			"the cooldown counts from the cast and the mirrors are left on the field")
	var moments: Array[StringName] = []
	var moment_listener := func(id: StringName, moment: StringName, _point: Vector3) -> void:
		if id == &"mirror_array":
			moments.append(moment)
	EventBus.skill_moment.connect(moment_listener)
	var bounces: Array[int] = []
	var shatters: Array[int] = []
	var shatter_times: Array[float] = []
	effect.bounced.connect(func(index: int, _point: Vector3, _back: bool) -> void: bounces.append(index))
	effect.shattered.connect(func(index: int, _point: Vector3) -> void:
		shatters.append(index)
		shatter_times.append(effect.elapsed))

	# Nothing before the beam starts; the beam takes the axis one leg at a time; the blasts come after the last leg.
	var clock := 0.0
	var stepped_ok := true
	while clock < 1.7:
		clock += 0.01
		_tick_to(effect, clock)
		if clock < 0.29:
			stepped_ok = stepped_ok and _hp_lost(axis_hp[0]) == 0
	assert_true(stepped_ok, "the beam does not hit before the mirrors have risen")
	for i in axis_hp.size():
		var along: float = [2.0, 4.0, 6.0][i]
		assert_true(_hp_lost(axis_hp[i]) == 2 * beam_hit_amount + blast_hit_amount,
				"an enemy on the axis %d m out takes the beam out, the beam back and one blast (%d vs %d)" % [int(along), _hp_lost(axis_hp[i]), 2 * beam_hit_amount + blast_hit_amount])
	assert_true(bounces.size() == 9 and bounces.slice(0, 5) == [0, 1, 2, 3, 4] and bounces.slice(5) == [3, 2, 1, 0], "the beam reaches the mirrors in order, out and back (%s)" % [bounces])
	assert_true(shatters == [4, 3, 2, 1, 0], "the mirrors shatter from the far one to the near one (%s)" % [shatters])
	var gaps_ok := shatter_times.size() == 5
	for i in range(1, shatter_times.size()):
		gaps_ok = gaps_ok and absf(shatter_times[i] - shatter_times[i - 1] - 0.06) < 0.0101
	assert_true(gaps_ok and absf(shatter_times[0] - 1.38) < 0.0101, "0.06 s apart, the first at 1.38 s (%s)" % [shatter_times])
	assert_true(moments.count(&"bounce") == 9 and moments.count(&"shatter") == 5, "the bounces and shatters are announced for the sound")
	assert_true(effect.is_done(), "the skill is done after the last blast")
	for enemy in axis_hp:
		assert_true(enemy.global_position.x == 0.0 and enemy._nudge_timer <= 0.0 and enemy.slow_timer <= 0.0 and enemy.poise_break_timer <= 0.0,
				"the enemy is not moved, slowed or stunned")
	EventBus.skill_moment.disconnect(moment_listener)
	await get_tree().process_frame
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the skill is freed after the last shatter")
	for enemy in axis_hp:
		enemy.queue_free()
	await _settle()

	# One long frame gives the same hits as small steps: none skipped, none doubled.
	var long_axis: Array[Enemy] = []
	for along in [2.0, 4.0, 6.0]:
		long_axis.append(_new_enemy(GRUNT, Vector3(0, 0, -along)))
	await _settle()
	var long_effect := TimedSkill.spawn(MirrorArraySkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MirrorArraySkill
	long_effect.set_physics_process(false)
	long_effect.tick(5.0)
	var long_ok := true
	for enemy in long_axis:
		long_ok = long_ok and _hp_lost(enemy) == 2 * beam_hit_amount + blast_hit_amount
	assert_true(long_ok, "one 5 second frame gives the same three hits (%d)" % _hp_lost(long_axis[0]))
	for enemy in long_axis:
		enemy.queue_free()
	await _settle()

	# At most one hit each way and one blast, wherever it stands: at a mirror (crossed by two legs and in its blast),
	# and between two mirrors that both reach it.
	var places_now := MirrorArraySkill.mirror_places(Vector3.ZERO, Vector3.FORWARD)
	var at_mirror := _new_enemy(GRUNT, places_now[2])
	var between := _new_enemy(GRUNT, Vector3(0, 0, -3.75))
	await _settle()
	var cross_effect := TimedSkill.spawn(MirrorArraySkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MirrorArraySkill
	cross_effect.set_physics_process(false)
	var step_clock := 0.0
	while step_clock < 1.7:
		step_clock += 0.05
		_tick_to(cross_effect, step_clock)
	assert_true(_hp_lost(at_mirror) == 2 * beam_hit_amount + blast_hit_amount, "an enemy on a mirror, crossed by two legs each way, still takes one hit each way and one blast (%d)" % _hp_lost(at_mirror))
	assert_true(_hp_lost(between) == 2 * beam_hit_amount + blast_hit_amount, "an enemy two blasts reach takes only one (%d)" % _hp_lost(between))
	at_mirror.queue_free()
	between.queue_free()
	await _settle()

	# The beam hits only what it has passed, and only within its width (1 m, a hurt box 0.4 m).
	var near_mirror := _new_enemy(GRUNT, places_now[0])
	var mid := (Vector3.ZERO + places_now[0]) * 0.5
	var side := (places_now[0] - Vector3.ZERO).normalized().cross(Vector3.UP)
	var inside := _new_enemy(GRUNT, mid - side * 0.8)
	var outside := _new_enemy(GRUNT, mid - side * 1.0)
	await _settle()
	var sweep := TimedSkill.spawn(MirrorArraySkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MirrorArraySkill
	sweep.set_physics_process(false)
	_tick_to(sweep, 0.3 + 0.06)
	assert_true(_hp_lost(near_mirror) == 0, "halfway along the first leg the beam has not reached the mirror")
	_tick_to(sweep, 0.3 + 0.12)
	assert_true(_hp_lost(near_mirror) == beam_hit_amount, "when the leg is done the mirror's enemy is hit (%d)" % _hp_lost(near_mirror))
	_tick_to(sweep, 1.3)
	assert_true(_hp_lost(inside) == beam_hit_amount and _hp_lost(outside) == 0,
			"0.8 m beside the first leg is hit, 1.0 m beside it not (%d, %d)" % [_hp_lost(inside), _hp_lost(outside)])
	sweep.queue_free()
	for enemy in [near_mirror, inside, outside]:
		enemy.queue_free()
	await _settle()

	# The blast: radius 2 m round the mirror to the hurt box (0.4 m); one enemy off the beam's way takes just the blast.
	var far_mirror := places_now[4]
	var way_out := Vector3.LEFT
	var blast_in := _new_enemy(GRUNT, far_mirror + way_out * 2.3)
	var blast_out := _new_enemy(GRUNT, far_mirror + way_out * 2.5)
	await _settle()
	var blast_effect := TimedSkill.spawn(MirrorArraySkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MirrorArraySkill
	blast_effect.set_physics_process(false)
	blast_effect.tick(3.0)
	assert_true(_hp_lost(blast_in) == blast_hit_amount and _hp_lost(blast_out) == 0,
			"2.3 m from a mirror takes the blast, 2.5 m does not (%d, %d)" % [_hp_lost(blast_in), _hp_lost(blast_out)])
	blast_in.queue_free()
	blast_out.queue_free()
	await _settle()

	# Fixed at the cast: the commander walks on and the corridor stays; dying or entering Commander mode does not end it.
	var held := _new_enemy(GRUNT, Vector3(0, 0, -4.0))
	await _settle()
	var fixed := TimedSkill.spawn(MirrorArraySkill.new(), commander, data, 3, 1.0, commander.global_position, true) as MirrorArraySkill
	fixed.set_physics_process(false)
	commander.global_position = Vector3(30.0, 0, 30.0)
	commander.aim_dir = Vector3.RIGHT
	await get_tree().physics_frame
	EventBus.commander_died.emit()
	EventBus.town_state_changed.emit(true)
	await get_tree().process_frame
	assert_true(not fixed.is_queued_for_deletion(), "the commander dying or entering Commander mode does not end the array")
	fixed.tick(3.0)
	var big_beam := DamageInfo.skill_hit(192.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var big_blast := DamageInfo.skill_hit(256.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	assert_true(fixed.places()[0].is_equal_approx(Vector3(-2.0, 0, -1.5)) and _hp_lost(held) == 2 * big_beam + big_blast,
			"the places stay where the cast put them, and level 3 hits for 192, 192 and 256 (%d vs %d)" % [_hp_lost(held), 2 * big_beam + big_blast])
	held.queue_free()
	commander.global_position = Vector3.ZERO
	commander.aim_dir = Vector3.FORWARD
	await _settle()

	# The preview is the corridor between the two rows, as long as the farthest mirror.
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_slot(&"mirror_array", 0, 1)
	var aim := SkillAim.of(runner, 0)
	assert_true(aim.shape == SkillAim.Shape.LINE and not aim.follows_spot and is_equal_approx(aim.reach, 7.5) and is_equal_approx(aim.length, 7.5) and is_equal_approx(aim.area, 2.0),
			"the preview is a lane 7.5 m long and 4 m wide, both rows of mirrors")
	assert_true(aim.landing(&"mirror_array", commander, Vector3(0, 0, -3.0), Vector3.FORWARD).is_equal_approx(Vector3(0, 0, -7.5)), "it ends at the farthest mirror along the aim")

	# The picture: five mirrors turned by the bisector, nine legs, a band as wide as the beam, a ring as wide as the blast.
	var feel := SkillFeelFx.new()
	add_child(feel)
	var cast := TimedSkill.spawn(MirrorArraySkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MirrorArraySkill
	cast.set_physics_process(false)
	var fx := MirrorArrayFx.new()
	add_child(fx)
	fx.setup(cast, feel, RewardConfig.Tier.A, 1.0)
	await get_tree().process_frame
	assert_true(fx._mirrors.multimesh.instance_count == 5 and fx._ribbon.multimesh.instance_count == 9 and fx._band.multimesh.instance_count == 9
			and is_equal_approx((fx._mirrors.multimesh.mesh as QuadMesh).size.y, 1.6), "one MultiMesh of five mirrors 1.6 m tall and nine beam legs")
	var band_transform := fx._band_transforms[0]
	assert_true(is_equal_approx(band_transform.basis.z.length(), 1.0) and is_equal_approx(band_transform.basis.x.length(), (cast.places()[0]).length()),
			"the band on the ground is as wide as the beam and as long as the leg")
	assert_true(fx.floor_material.render_priority < (load("res://art/materials/telegraph_ring.tres") as ShaderMaterial).render_priority and fx.floor_lift < 0.05,
			"the band is drawn before and lies under the enemy markers")
	var last_leg := (cast.places()[4] - cast.places()[3]).normalized()
	assert_true(fx._facings[1].is_equal_approx(MirrorArraySkill.mirror_facings(cast.origin(), cast.places())[1]) and is_equal_approx(absf(fx._facings[4].dot(last_leg)), 1.0),
			"a mirror in the picture faces along the bisector, the farthest one straight at the beam")
	_tick_to(cast, 1.37)
	await get_tree().process_frame
	assert_true(not fx._beat_played, "no main beat before a mirror shatters")
	_tick_to(cast, 1.62)
	await get_tree().process_frame
	var shards := _live_sprites(fx._sprites, SkillSprites.KIND_FRAGMENT).size()
	assert_true(fx._beat_played and shards > 0 and shards <= 60, "the main beat plays once at the first shatter and the shards number at most 60 (%d)" % shards)
	var ring_sizes := _live_sprites(fx._sprites, SkillSprites.KIND_RING).map(func(p: Dictionary) -> float: return p.size)
	assert_true(ring_sizes.any(func(size: float) -> bool: return is_equal_approx(size, 2.0 * 2.0 / 0.95)), "the ground ring of a blast reaches the blast's radius")
	await TimeManager.wait_game(1.5)
	assert_true(not is_instance_valid(fx) or fx.is_queued_for_deletion(), "the picture frees itself after the shards fade")
	var cut_cast := TimedSkill.spawn(MirrorArraySkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MirrorArraySkill
	cut_cast.set_physics_process(false)
	var cut_fx := MirrorArrayFx.new()
	add_child(cut_fx)
	cut_fx.setup(cut_cast, feel, RewardConfig.Tier.A, 1.0)
	cut_cast.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await TimeManager.wait_game(0.8)
	assert_true(not is_instance_valid(cut_fx) or cut_fx.is_queued_for_deletion(), "an array cut short takes the picture away at once")
	feel.free()
	commander.free()


func test_ice_lotus() -> void:
	print("\n[GROUP 11i] Ice Lotus")
	var data := _skill("ice_lotus")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"ice_lotus") == RewardConfig.Tier.B, "the skill file is single tier, valid, known and on the B tier")
	assert_true(data.get_value(&"damage", 1) == 40.0 and data.get_value(&"damage", 2) == 52.0 and data.get_value(&"damage", 3) == 64.0
			and data.get_value(&"shatter_damage", 1) == 40.0 and data.get_value(&"shatter_damage", 2) == 52.0 and data.get_value(&"shatter_damage", 3) == 64.0
			and data.get_value(&"layer_bonus", 1) == 40.0 and data.get_value(&"layer_bonus", 2) == 52.0 and data.get_value(&"layer_bonus", 3) == 64.0
			and data.get_value(&"radius", 1) == 4.0 and data.get_value(&"duration", 1) == 6.0 and data.get_value(&"cast_range", 1) == 10.0,
			"40, 52, 64 percent a layer, a shatter and a bonus, 4 m, 6 s, 10 m cast range")
	assert_true(not commander_scene_instants().has(&"ice_lotus"), "it has a cast clip, so it is not an instant skill")
	var probe := _new_commander()
	var clip: Dictionary = probe.CAST_SKILLS.get(&"ice_lotus", {})
	assert_true(not clip.is_empty() and is_equal_approx(float(clip.time), 0.5) and clip.clip == probe.CAST_SKILLS[&"lightning_strike"].clip,
			"it casts for 0.5 s with the same clip as Lightning Strike")
	probe.free()

	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_slot(&"ice_lotus", 0, 1)
	var aim := SkillAim.of(runner, 0)
	assert_true(aim.shape == SkillAim.Shape.POINT and is_equal_approx(aim.reach, 10.0) and is_equal_approx(aim.area, 4.0),
			"the preview is a 4 m circle at the cursor, at most 10 m away")
	assert_true(aim.landing(&"ice_lotus", commander, Vector3(30, 0, 0), Vector3.FORWARD).is_equal_approx(Vector3(10, 0, 0)), "a far cursor is clamped to the cast range")

	# Three layers on one enemy in each ring, the shatter after the third.
	var centre := Vector3(6, 0, 0)
	var near := _new_enemy(GRUNT, centre + Vector3(1.0, 0, 0))
	var middle := _new_enemy(GRUNT, centre + Vector3(2.8, 0, 0))
	var rim := _new_enemy(GRUNT, centre + Vector3(3.8, 0, 0))
	var away := _new_enemy(GRUNT, centre + Vector3(6.0, 0, 0))
	await _settle()
	var layer_hit := DamageInfo.skill_hit(40.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var shatter_hit := DamageInfo.skill_hit(160.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var effect := TimedSkill.spawn(IceLotusSkill.new(), commander, data, 1, 1.0, centre, true) as IceLotusSkill
	effect.set_physics_process(false)
	assert_true(not effect.cooldown_from_end() and effect.effect_length() == 0.0 and not effect.ends_with_commander() and not effect.stops_with_cast(),
			"the cooldown counts from the cast and the bud is left on the field")
	assert_true(is_equal_approx(effect.layer_reach(0), 2.0) and is_equal_approx(effect.layer_reach(1), 3.0) and is_equal_approx(effect.layer_reach(2), 4.0),
			"the layers reach 2, 3 and 4 m")
	var moments: Array[StringName] = []
	var moment_listener := func(id: StringName, moment: StringName, _point: Vector3) -> void:
		if id == &"ice_lotus":
			moments.append(moment)
	EventBus.skill_moment.connect(moment_listener)
	effect.tick(0.0)
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [near])
	assert_true(effect.layers() == 1 and _hp_lost(near) == layer_hit, "the first swing opens a layer that hits the nearest enemy (%d vs %d)" % [_hp_lost(near), layer_hit])
	assert_true(_hp_lost(middle) == 0 and _hp_lost(rim) == 0 and _hp_lost(away) == 0, "the first layer does not reach 2.8 m, 3.8 m or 6 m")
	_tick_to(effect, 0.35)
	EventBus.commander_sword_hit.emit(2, Vector3.FORWARD, [near])
	assert_true(effect.layers() == 2 and _hp_lost(near) == 2 * layer_hit and _hp_lost(middle) == layer_hit and _hp_lost(rim) == 0,
			"the second layer reaches 3 m: the middle enemy is hit, the one at 3.8 m is not")
	_tick_to(effect, 0.7)
	EventBus.commander_sword_hit.emit(3, Vector3.FORWARD, [near])
	assert_true(effect.layers() == 3 and _hp_lost(near) == 3 * layer_hit and _hp_lost(middle) == 2 * layer_hit and _hp_lost(rim) == layer_hit and _hp_lost(away) == 0,
			"the third layer reaches 4 m, each enemy took one hit per layer that reached it, none outside")
	_tick_to(effect, 0.8)
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [near])
	assert_true(effect.layers() == 3 and _hp_lost(near) == 3 * layer_hit, "a swing after the third layer does nothing")
	_tick_to(effect, 1.09)
	assert_true(not effect.is_done() and _hp_lost(near) == 3 * layer_hit, "the shatter waits 0.4 s after the third layer")
	_tick_to(effect, 1.1)
	assert_true(effect.is_done() and _hp_lost(near) == 3 * layer_hit + shatter_hit, "the shatter hits with the base plus three bonuses (%d)" % _hp_lost(near))
	assert_true(_hp_lost(middle) == 2 * layer_hit + shatter_hit and _hp_lost(rim) == layer_hit + shatter_hit and _hp_lost(away) == 0,
			"every enemy within 4 m takes the shatter once, the far one does not")
	assert_true(near.global_position == centre + Vector3(1.0, 0, 0) and near._nudge_timer <= 0.0 and near.slow_timer <= 0.0 and near.poise_break_timer <= 0.0,
			"the enemy is not moved, slowed or stunned")
	assert_true(moments == [&"plant", &"bloom", &"bloom", &"bloom", &"shatter"], "the plant, the three layers and the shatter are announced (%s)" % [moments])
	EventBus.skill_moment.disconnect(moment_listener)
	await get_tree().process_frame
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the skill is freed after the shatter")
	for node: Node in [near, middle, rim, away]:
		node.free()

	# The time running out: 0, 1, 2 and 3 layers give the shatter of that many layers.
	for opened in 4:
		var target := _new_enemy(GRUNT, centre + Vector3(1.0, 0, 0))
		await _settle()
		var timed := TimedSkill.spawn(IceLotusSkill.new(), commander, data, 1, 1.0, centre, true) as IceLotusSkill
		timed.set_physics_process(false)
		var swing_times: Array[float] = [5.2, 5.5, 5.8]
		for i in opened:
			_tick_to(timed, swing_times[i])
			EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [target])
		assert_true(timed.layers() == opened, "%d layers open before the time runs out" % opened)
		_tick_to(timed, 5.99)
		var before := _hp_lost(target)
		assert_true(not timed.is_done() and before == opened * layer_hit, "nothing shatters before 6 s (%d layers)" % opened)
		_tick_to(timed, 6.0)
		var expect := DamageInfo.skill_hit(40.0 + 40.0 * opened, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
		assert_true(timed.is_done() and _hp_lost(target) - before == expect, "at 6 s it shatters at once with %d layers (%d vs %d)" % [opened, _hp_lost(target) - before, expect])
		target.free()

	# One long frame still shatters once, and a cast cut by a dodge leaves the bud.
	var lone := _new_enemy(GRUNT, centre + Vector3(1.0, 0, 0))
	await _settle()
	var long_one := TimedSkill.spawn(IceLotusSkill.new(), commander, data, 1, 1.0, centre, true) as IceLotusSkill
	long_one.set_physics_process(false)
	long_one.tick(0.5)
	EventBus.skill_cast_interrupted.emit(&"ice_lotus")
	long_one.tick(0.1)
	assert_true(not long_one.is_queued_for_deletion(), "a dodge that cuts the cast leaves the lotus playing")
	long_one.tick(20.0)
	assert_true(long_one.is_done() and _hp_lost(lone) == DamageInfo.skill_hit(40.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount,
			"one long frame shatters once, with no layers")
	lone.free()

	# What opens a layer.
	var inside := _new_enemy(GRUNT, centre + Vector3(1.0, 0, 0))
	var second := _new_enemy(GRUNT, centre + Vector3(-1.0, 0, 1.0))
	var third := _new_enemy(GRUNT, centre + Vector3(0.0, 0, -1.5))
	var distant := _new_enemy(GRUNT, centre + Vector3(5.0, 0, 0))
	await _settle()
	var gap := TimedSkill.spawn(IceLotusSkill.new(), commander, data, 1, 1.0, centre, true) as IceLotusSkill
	gap.set_physics_process(false)
	gap.tick(0.0)
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [inside])
	_tick_to(gap, 0.1)
	EventBus.commander_sword_hit.emit(2, Vector3.FORWARD, [inside])
	assert_true(gap.layers() == 1, "two swings 0.1 s apart open one layer")
	_tick_to(gap, 0.29)
	assert_true(gap.layers() == 1, "the dropped swing is not kept for later")
	EventBus.commander_sword_hit.emit(3, Vector3.FORWARD, [inside])
	assert_true(gap.layers() == 1, "a swing 0.29 s after the layer is still too soon")
	_tick_to(gap, 0.3)
	EventBus.commander_sword_hit.emit(3, Vector3.FORWARD, [inside])
	assert_true(gap.layers() == 2, "a swing 0.3 s after the layer opens the next")
	gap.queue_free()
	var apart := TimedSkill.spawn(IceLotusSkill.new(), commander, data, 1, 1.0, centre, true) as IceLotusSkill
	apart.set_physics_process(false)
	apart.tick(0.0)
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [distant])
	assert_true(apart.layers() == 0, "a swing that hit only an enemy 5 m from the bud opens nothing")
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [inside, second, third])
	assert_true(apart.layers() == 1, "a swing that hit three enemies near the bud opens one layer")
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [distant, third])
	assert_true(apart.layers() == 1, "the layers wait their 0.3 s even when the swing counts")
	apart.queue_free()

	# A layer that kills must not break the walk, and a swing that kills its target still counts.
	for enemy: Enemy in [second, third]:
		enemy.health.max_hp = 5
		enemy.health.hp = 5
	var slain := TimedSkill.spawn(IceLotusSkill.new(), commander, data, 1, 1.0, centre, true) as IceLotusSkill
	slain.set_physics_process(false)
	slain.tick(0.0)
	inside.health.max_hp = 5
	inside.health.hp = 5
	inside.take_damage(DamageInfo.skill_hit(500.0, 1.0, data.damage_type, commander, Vector3.FORWARD))
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [inside])
	assert_true(slain.layers() == 1, "a swing that killed its target still opens a layer")
	assert_true(second.is_dead and third.is_dead, "the layer killed the weak enemies in its circle and went on to the end")
	slain.queue_free()
	await _settle()
	for node: Node in [inside, second, third, distant]:
		if is_instance_valid(node):
			node.free()

	# The meta level of the card stretches every layer.
	var wide := data.duplicate(true) as SkillData
	wide.values = wide.values.duplicate()
	wide.values[&"radius"] = PackedFloat32Array([6.0, 6.0, 6.0])
	var widened := TimedSkill.spawn(IceLotusSkill.new(), commander, wide, 1, 1.0, centre, true) as IceLotusSkill
	assert_true(is_equal_approx(widened.layer_reach(0), 3.0) and is_equal_approx(widened.layer_reach(1), 4.5) and is_equal_approx(widened.layer_reach(2), 6.0),
			"a 6 m radius gives layers of 3, 4.5 and 6 m")
	widened.queue_free()

	# Through the runner: the bud lands on the cursor within the cast range, the cooldown counts from the cast.
	commander.aim_point = Vector3(30, 0, 0)
	var cast_data := runner.activate(0)
	assert_true(cast_data == data, "the runner casts it")
	var planted: IceLotusSkill = null
	for node: Node in commander.get_parent().get_children():
		if node is IceLotusSkill and node != effect:
			planted = node
	assert_true(planted != null and planted.global_position.is_equal_approx(Vector3(10, 0, 0)), "the bud stands 10 m out on the way to a far cursor")
	var cooldown := SkillRunner.REWARD_CONFIG.tier_cooldown(RewardConfig.Tier.B)
	assert_true(absf(runner.get_cooldown_left(0) - cooldown) < 0.2, "the cooldown is the skill's own, from the cast")
	if planted != null:
		planted.queue_free()
	commander.free()
	await get_tree().process_frame


func _chain_hit(data: SkillData, commander: Node3D, index: int, share := 1.0) -> int:
	var percent := data.get_value(&"damage", 1) * pow(ChainBoltSkill.STRIKE_GROWTH, float(index)) * share
	return DamageInfo.skill_hit(percent, 1.0, data.damage_type, commander, Vector3.FORWARD).amount


## Spawns a chain bolt for the commander, stepped by hand; its struck signals fill log with [index, kind, where].
func _chain_cast(data: SkillData, commander: Node3D, log: Array) -> ChainBoltSkill:
	var effect := TimedSkill.spawn(ChainBoltSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as ChainBoltSkill
	effect.set_physics_process(false)
	effect.struck.connect(func(index: int, _from: Vector3, to: Vector3, _value: float, kind: ChainBoltSkill.Kind) -> void: log.append([index, kind, to]))
	return effect


func test_chain_bolt() -> void:
	print("\n[GROUP 11j] Chain Bolt")
	var data := _skill("chain_bolt")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"chain_bolt") == RewardConfig.Tier.B, "the skill file is single tier, valid, known and on the B tier")
	assert_true(data.get_value(&"damage", 1) == 25.0 and data.get_value(&"damage", 2) == 32.0 and data.get_value(&"damage", 3) == 40.0
			and data.get_value(&"range", 1) == 8.0 and data.get_value(&"jump_range", 1) == 5.0 and data.get_value(&"radius", 1) == 2.5,
			"25, 32 and 40 percent for the first strike, 8 m range, 5 m jump, 2.5 m round the cursor")
	assert_true(not commander_scene_instants().has(&"chain_bolt"), "it has a cast clip, so it is not an instant skill")
	var probe := _new_commander()
	var clip: Dictionary = probe.SKILL_CLIPS.get(&"chain_bolt", {})
	assert_true(not clip.is_empty() and clip == probe.SKILL_CLIPS[&"firebomb"] and not probe.CAST_SKILLS.has(&"chain_bolt"),
			"it plays the same clip, with the same numbers, as Firebomb")
	probe.free()

	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_slot(&"chain_bolt", 0, 1)
	var aim := SkillAim.of(runner, 0)
	assert_true(aim.shape == SkillAim.Shape.POINT and is_equal_approx(aim.reach, 8.0) and is_equal_approx(aim.area, 2.5),
			"the preview is a 2.5 m circle at the cursor, at most 8 m away")
	assert_true(aim.landing(&"chain_bolt", commander, Vector3(30, 0, 0), Vector3.FORWARD).is_equal_approx(Vector3(8, 0, 0)), "a far cursor is clamped to the range")

	# Six enemies in a row: six rising strikes in order, 0.08 s apart, the first at 0.1 s.
	commander.aim_dir = Vector3.FORWARD
	commander.aim_point = Vector3(0, 0, -3)
	var row: Array[Enemy] = []
	for i in 6:
		row.append(_new_enemy(GRUNT, Vector3(0, 0, -3.0 - 1.5 * i)))
	await _settle()
	var log: Array = []
	var effect := _chain_cast(data, commander, log)
	var moments: Array[StringName] = []
	var moment_listener := func(id: StringName, moment: StringName, _point: Vector3) -> void:
		if id == &"chain_bolt":
			moments.append(moment)
	EventBus.skill_moment.connect(moment_listener)
	assert_true(not effect.cooldown_from_end() and effect.effect_length() == 0.0 and not effect.ends_with_commander() and not effect.stops_with_cast(),
			"the cooldown counts from the cast and the bolt runs to its end once thrown")
	effect.tick(0.0999)
	assert_true(log.is_empty() and _hp_lost(row[0]) == 0, "nothing falls before 0.1 s")
	effect.tick(0.0002)
	assert_true(log.size() == 1 and _hp_lost(row[0]) == _chain_hit(data, commander, 0), "the first strike falls at 0.1 s on the enemy at the cursor (%d)" % _hp_lost(row[0]))
	for n in range(1, 6):
		_tick_to(effect, ChainBoltSkill.strike_time(n) + 0.001)
		assert_true(log.size() == n + 1 and _hp_lost(row[n]) == _chain_hit(data, commander, n) and _hp_lost(row[mini(n + 1, 5)]) == (0 if n < 5 else _hp_lost(row[5])),
				"strike %d hits the next enemy of the row for %d (%d)" % [n, _chain_hit(data, commander, n), _hp_lost(row[n])])
	var rising := true
	for n in range(1, 6):
		rising = rising and _chain_hit(data, commander, n) > _chain_hit(data, commander, n - 1)
	assert_true(rising and _chain_hit(data, commander, 5) > 2.5 * _chain_hit(data, commander, 0), "the values rise from 25 to about 76 percent at level 1")
	assert_true(log.map(func(entry: Array) -> int: return entry[0]) == [0, 1, 2, 3, 4, 5] and log[0][1] == ChainBoltSkill.Kind.FIRST and log[3][1] == ChainBoltSkill.Kind.JUMP,
			"the strikes come in order, the first one as a first strike and the rest as jumps")
	assert_true(effect.is_done() and moments.count(&"strike") == 6 and moments.back() == &"final", "six strike moments and a final one are announced (%s)" % [moments])
	assert_true(row[2].global_position == Vector3(0, 0, -6.0) and row[2]._nudge_timer <= 0.0 and row[2].slow_timer <= 0.0 and row[2].poise_break_timer <= 0.0,
			"the enemy is not moved, slowed or stunned")
	EventBus.skill_moment.disconnect(moment_listener)
	for enemy in row:
		enemy.free()

	# Two enemies: two full strikes, then four at half on the second.
	var first := _new_enemy(GRUNT, Vector3(0, 0, -3))
	var second := _new_enemy(GRUNT, Vector3(0, 0, -6))
	await _settle()
	log.clear()
	var pair := _chain_cast(data, commander, log)
	_tick_to(pair, ChainBoltSkill.strike_time(5) + 0.001)
	var expect := 0
	for n in range(1, 6):
		expect += _chain_hit(data, commander, n, 1.0 if n == 1 else ChainBoltSkill.REPEAT_SHARE)
	assert_true(_hp_lost(first) == _chain_hit(data, commander, 0), "the first enemy took only the first strike")
	assert_true(_hp_lost(second) == expect and log.size() == 6, "the second enemy took one full strike and four at half (%d vs %d)" % [_hp_lost(second), expect])
	assert_true(log[1][1] == ChainBoltSkill.Kind.JUMP and log[2][1] == ChainBoltSkill.Kind.REPEAT and log[5][1] == ChainBoltSkill.Kind.REPEAT, "the strikes after the jump are marked as repeats")

	# One long frame gives the same result as small steps.
	var first_lost := _hp_lost(first)
	var second_lost := _hp_lost(second)
	first.health.hp = first.health.max_hp
	second.health.hp = second.health.max_hp
	log.clear()
	var long_frame := _chain_cast(data, commander, log)
	long_frame.tick(5.0)
	assert_true(_hp_lost(first) == first_lost and _hp_lost(second) == second_lost and log.size() == 6 and long_frame.is_done(),
			"one long frame gives the same hits as small steps")

	# The last enemy dying ends the chain; a target killed by its strike still passes the bolt on.
	second.health.hp = second.health.max_hp
	first.health.hp = first.health.max_hp
	second.health.max_hp = 5
	second.health.hp = 5
	log.clear()
	var ending := _chain_cast(data, commander, log)
	_tick_to(ending, 1.0)
	assert_true(second.is_dead and log.size() == 2 and ending.is_done() and _hp_lost(first) == _chain_hit(data, commander, 0),
			"the second enemy dies of its strike and the chain ends there (%d strikes)" % log.size())
	second.free()
	second = _new_enemy(GRUNT, Vector3(0, 0, -6))
	first.health.hp = first.health.max_hp
	first.health.max_hp = 5
	first.health.hp = 5
	await _settle()
	log.clear()
	var passing := _chain_cast(data, commander, log)
	_tick_to(passing, ChainBoltSkill.strike_time(1) + 0.001)
	assert_true(first.is_dead and log.size() == 2 and _hp_lost(second) == _chain_hit(data, commander, 1), "an enemy killed by its strike still passes the bolt on")
	first.free()

	# An enemy 5.5 m from the last one is not reached, one at 4 m is.
	var anchor_enemy := _new_enemy(GRUNT, Vector3(0, 0, -3))
	var far := _new_enemy(GRUNT, Vector3(0, 0, -8.5))
	second.health.hp = second.health.max_hp
	second.global_position = Vector3(8, 0, -3)
	await _settle()
	log.clear()
	var reach := _chain_cast(data, commander, log)
	_tick_to(reach, 1.0)
	assert_true(_hp_lost(far) == 0 and _hp_lost(second) == 0 and _hp_lost(anchor_enemy) > 0,
			"an enemy 5.5 m from the last one is out of reach, so the strikes fall again on the first (%d %d %d)" % [_hp_lost(far), _hp_lost(second), _hp_lost(anchor_enemy)])
	far.global_position = Vector3(0, 0, -7.0)
	await _settle()
	var near_log: Array = []
	var near := _chain_cast(data, commander, near_log)
	_tick_to(near, 1.0)
	assert_true(_hp_lost(far) > 0, "an enemy 4 m from the last one is reached")
	for node: Node in [anchor_enemy, far, second]:
		node.free()

	# Picking the first enemy.
	var by_cursor := _new_enemy(GRUNT, Vector3(2.0, 0, -5))
	var by_front := _new_enemy(GRUNT, Vector3(0, 0, -2))
	await _settle()
	commander.aim_point = Vector3(2.0, 0, -6.5)
	log.clear()
	var picked := _chain_cast(data, commander, log)
	# A phone cast or a picked target sets the aim only while the skill is cast: what it is later must not matter.
	commander.aim_point = Vector3(0, 0, -2)
	commander.aim_dir = Vector3.BACK
	picked.tick(0.101)
	commander.aim_dir = Vector3.FORWARD
	assert_true(_hp_lost(by_cursor) == _chain_hit(data, commander, 0) and _hp_lost(by_front) == 0,
			"the first strike takes the enemy nearest the cursor, not the one nearest the commander")
	by_cursor.free()
	by_front.free()
	var ahead := _new_enemy(GRUNT, Vector3(0, 0, -4))
	var beside := _new_enemy(GRUNT, Vector3(-5, 0, -4))
	var behind := _new_enemy(GRUNT, Vector3(0, 0, 3))
	await _settle()
	commander.aim_point = Vector3(-6, 0, 0)
	log.clear()
	var in_front := _chain_cast(data, commander, log)
	in_front.tick(0.101)
	assert_true(_hp_lost(ahead) == _chain_hit(data, commander, 0), "with nobody near the cursor, the nearest enemy in front is struck (%d %d %d %s)" % [_hp_lost(ahead), _hp_lost(beside), _hp_lost(behind), log])
	beside.free()
	ahead.free()
	var wide := _new_enemy(GRUNT, Vector3(4, 0, -3))
	var out_of_range := _new_enemy(GRUNT, Vector3(0, 0, -9.5))
	await _settle()
	log.clear()
	commander.aim_point = Vector3(0, 0, -9.5)
	var none_ahead := _chain_cast(data, commander, log)
	none_ahead.tick(0.101)
	assert_true(_hp_lost(wide) == 0 and _hp_lost(behind) == 0 and _hp_lost(out_of_range) == 0 and log.size() == 1 and log[0][1] == ChainBoltSkill.Kind.GROUND,
			"an enemy at 53 degrees, one behind and one past 8 m are not picked: the bolt falls on the ground")
	for node: Node in [wide, behind, out_of_range]:
		node.free()

	# Nobody in range: the bolt strikes the ground at the aim point held to 8 m, does nothing, ends, and the cooldown runs.
	commander.aim_point = Vector3(30, 0, 0)
	var spots: Array[Vector3] = []
	var ground_listener := func(_index: int, _from: Vector3, to: Vector3, value: float, kind: ChainBoltSkill.Kind) -> void:
		if kind == ChainBoltSkill.Kind.GROUND and value == 0.0:
			spots.append(to)
	var finishes: Array[int] = []
	var cast_data := runner.activate(0)
	var cast_effect: ChainBoltSkill = null
	for node: Node in commander.get_parent().get_children():
		if node is ChainBoltSkill and node != effect:
			cast_effect = node
	assert_true(cast_data == data and cast_effect != null, "the runner casts it")
	if cast_effect != null:
		cast_effect.set_physics_process(false)
		cast_effect.struck.connect(ground_listener)
		cast_effect.finished.connect(func(_point: Vector3, strikes: int) -> void: finishes.append(strikes))
		cast_effect.tick(0.2)
		assert_true(spots.size() == 1 and spots[0].is_equal_approx(Vector3(8, 0, 0)) and finishes == [0] and cast_effect.is_done(),
				"with nobody in reach the bolt strikes the ground 8 m out and ends with no hit")
	var cooldown := SkillRunner.REWARD_CONFIG.tier_cooldown(RewardConfig.Tier.B)
	assert_true(absf(runner.get_cooldown_left(0) - cooldown) < 0.2, "the cooldown is the skill's own, from the cast, even though nothing was hit")
	commander.free()
	await get_tree().process_frame


## Spawns a Star Shower for the commander at spot, stepped by hand; its signals fill marks and lands with [index, point, radius, final].
func _shower_cast(data: SkillData, commander: Node3D, spot: Vector3, marks: Array, lands: Array) -> StarShowerSkill:
	var effect := TimedSkill.spawn(StarShowerSkill.new(), commander, data, 1, 1.0, spot, true) as StarShowerSkill
	effect.set_physics_process(false)
	effect.star_marked.connect(func(index: int, point: Vector3, radius: float, is_final: bool) -> void: marks.append([index, point, radius, is_final]))
	effect.star_landed.connect(func(index: int, point: Vector3, radius: float, is_final: bool) -> void: lands.append([index, point, radius, is_final]))
	return effect


func _shower_hit(data: SkillData, commander: Node3D, key: StringName) -> int:
	return DamageInfo.skill_hit(data.get_value(key, 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount


func test_star_shower() -> void:
	print("\n[GROUP 11k] Star Shower")
	var data := _skill("star_shower")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"star_shower") == RewardConfig.Tier.A, "the skill file is single tier, valid, known and on the A tier")
	assert_true(data.get_value(&"damage", 1) == 30.0 and data.get_value(&"damage", 2) == 39.0 and data.get_value(&"damage", 3) == 48.0
			and data.get_value(&"final_damage", 1) == 130.0 and data.get_value(&"final_damage", 2) == 170.0 and data.get_value(&"final_damage", 3) == 208.0
			and data.get_value(&"radius", 1) == 2.0 and data.get_value(&"cast_range", 1) == 12.0 and not data.values.has(&"final_radius"),
			"30, 39, 48 percent a star, 130, 170, 208 for the last, 2 m, 12 m cast range, and no second radius key")
	assert_true(not commander_scene_instants().has(&"star_shower"), "it has a cast clip, so it is not an instant skill")
	var probe := _new_commander()
	var clip: Dictionary = probe.CAST_SKILLS.get(&"star_shower", {})
	assert_true(not clip.is_empty() and is_equal_approx(float(clip.time), 2.0) and is_equal_approx(float(clip.clip_time), 0.5)
			and clip.clip == probe.CAST_SKILLS[&"ice_lotus"].clip and is_equal_approx(float(clip.clip_to), float(probe.CAST_SKILLS[&"ice_lotus"].clip_to)),
			"it raises the hand over 0.5 s with the same clip as Ice Lotus and holds it for 2 s")
	assert_true(probe.DODGE_TAKES_EFFECT.has(&"star_shower") and not probe.DODGE_TAKES_EFFECT.has(&"ice_lotus"),
			"a dodge tells it the cast was cut, unlike the lotus")
	var cuts: Array[StringName] = []
	var on_cut := func(id: StringName) -> void: cuts.append(id)
	EventBus.skill_cast_interrupted.connect(on_cut)
	probe._cut_effect(&"star_shower", true)
	probe._cut_effect(&"ice_lotus", true)
	EventBus.skill_cast_interrupted.disconnect(on_cut)
	assert_true(cuts == [&"star_shower"], "a dodge cut reaches Star Shower and leaves the lotus alone")
	probe.free()
	assert_true(SkillRunner.keep_after(&"star_shower", true) == 0.0, "a cut cast keeps its stars from the first second")

	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_slot(&"star_shower", 0, 1)
	var aim := SkillAim.of(runner, 0)
	assert_true(aim.shape == SkillAim.Shape.POINT and is_equal_approx(aim.reach, 12.0) and is_equal_approx(aim.area, 2.0),
			"the preview is a 2 m circle at the cursor, at most 12 m away")
	assert_true(aim.landing(&"star_shower", commander, Vector3(30, 0, 0), Vector3.FORWARD).is_equal_approx(Vector3(12, 0, 0)), "a far cursor is clamped to the cast range")

	var small := _shower_hit(data, commander, &"damage")
	var final_hit := _shower_hit(data, commander, &"final_damage")
	var centre := Vector3(6, 0, 0)

	# A still cursor puts all ten stars on one enemy; the circles end at 2 m and 3.5 m.
	var core := _new_enemy(GRUNT, centre + Vector3(1.0, 0, 0))
	var wide := _new_enemy(GRUNT, centre + Vector3(3.0, 0, 0))
	var away := _new_enemy(GRUNT, centre + Vector3(5.5, 0, 0))
	await _settle()
	commander.aim_point = centre
	var marks: Array = []
	var lands: Array = []
	var effect := _shower_cast(data, commander, centre, marks, lands)
	assert_true(not effect.cooldown_from_end() and effect.effect_length() == 0.0 and not effect.ends_with_commander() and effect.stops_with_cast(),
			"the cooldown counts from the cast, the stars are left on the field and a cut reaches it")
	var moments: Array[StringName] = []
	var moment_listener := func(id: StringName, moment: StringName, _point: Vector3) -> void:
		if id == &"star_shower":
			moments.append(moment)
	EventBus.skill_moment.connect(moment_listener)
	effect.tick(0.0)
	assert_true(marks.size() == 1 and effect.mark_count() == 1 and marks[0][1].is_equal_approx(centre), "the first star is marked at the moment of the cast")
	for i in range(1, 10):
		_tick_to(effect, 0.2 * float(i) - 0.01)
		assert_true(effect.mark_count() == i, "mark %d does not come before its time" % (i + 1))
		_tick_to(effect, 0.2 * float(i))
		assert_true(effect.mark_count() == i + 1, "mark %d comes at %.1f s" % [i + 1, 0.2 * float(i)])
	assert_true(lands.size() == 8 and _hp_lost(core) == 8 * small and _hp_lost(wide) == 0, "eight stars have landed by 1.8 s, each hit the enemy once (%d)" % _hp_lost(core))
	_tick_to(effect, 2.14)
	assert_true(lands.size() == 9 and not effect.is_queued_for_deletion(), "the last star is still falling at 2.14 s")
	_tick_to(effect, 2.15)
	assert_true(lands.size() == 10 and lands[9][3] and lands[9][0] == 9, "the last star lands 0.35 s after its mark")
	assert_true(_hp_lost(core) == 9 * small + final_hit, "all ten stars on one enemy: nine small and the big one (%d vs %d)" % [_hp_lost(core), 9 * small + final_hit])
	assert_true(_hp_lost(wide) == final_hit, "at 3 m only the big star reaches (%d)" % _hp_lost(wide))
	assert_true(_hp_lost(away) == 0, "5.5 m away is outside every star")
	assert_true(is_equal_approx(float(marks[0][2]), 2.0) and is_equal_approx(float(marks[9][2]), 3.5) and not marks[8][3] and marks[9][3],
			"the first nine reach 2 m and the tenth 3.5 m")
	assert_true(core.global_position == centre + Vector3(1.0, 0, 0) and core._nudge_timer <= 0.0 and core.slow_timer <= 0.0 and core.poise_break_timer <= 0.0,
			"the enemy is not moved, slowed or stunned")
	var expected: Array[StringName] = []
	for i in 9:
		expected.append(&"star")
	expected.append(&"final")
	assert_true(moments == expected, "nine small landings and the last one are announced (%s)" % [moments])
	EventBus.skill_moment.disconnect(moment_listener)
	await get_tree().process_frame
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the skill is freed after the last star")
	for node: Node in [core, wide, away]:
		node.free()

	# A moving cursor draws the path: every mark is where the cursor was when it was made.
	var first := _new_enemy(GRUNT, Vector3(1.0, 0, 0))
	var last := _new_enemy(GRUNT, Vector3(11.8, 0, 0))
	await _settle()
	var path_marks: Array = []
	var path_lands: Array = []
	commander.aim_point = Vector3(1.0, 0, 0)
	var path := _shower_cast(data, commander, Vector3(1.0, 0, 0), path_marks, path_lands)
	path.tick(0.0)
	for i in range(1, 10):
		commander.aim_point = Vector3(1.0 + 1.2 * float(i), 0, 0)
		_tick_to(path, 0.2 * float(i))
	_tick_to(path, 3.0)
	var on_path := path_marks.size() == 10
	for i in path_marks.size():
		on_path = on_path and path_marks[i][1].is_equal_approx(Vector3(1.0 + 1.2 * float(i), 0, 0))
	assert_true(on_path, "the ten marks lie along the path of the cursor")
	assert_true(_hp_lost(first) > 0 and _hp_lost(first) % small == 0 and _hp_lost(first) < 4 * small, "the enemy at the start only meets the small stars near it (%d)" % _hp_lost(first))
	assert_true(_hp_lost(last) >= final_hit, "the enemy at the end of the path meets the big star")
	for node: Node in [first, last]:
		node.free()

	# A cut at 1.0 s keeps the stars marked by then and never lands the big one.
	var lone := _new_enemy(GRUNT, centre + Vector3(1.0, 0, 0))
	await _settle()
	commander.aim_point = centre
	var cut_marks: Array = []
	var cut_lands: Array = []
	var cut := _shower_cast(data, commander, centre, cut_marks, cut_lands)
	cut.tick(0.0)
	_tick_to(cut, 1.0)
	EventBus.skill_cast_interrupted.emit(&"star_shower")
	assert_true(not cut.is_queued_for_deletion(), "a cut cast does not remove the stars already marked")
	_tick_to(cut, 3.0)
	assert_true(cut_marks.size() == 6 and cut_lands.size() == 6 and _hp_lost(lone) == 6 * small,
			"the six stars marked by 1.0 s land and nothing else (%d marks, %d lost)" % [cut_marks.size(), _hp_lost(lone)])
	assert_true(not cut_lands.any(func(land: Array) -> bool: return land[3]) and cut.is_queued_for_deletion() or not is_instance_valid(cut),
			"the big star never falls on a cut cast, and the skill ends after the last landing")
	lone.free()

	# Leaving for the town, a dead commander and a stun end the marking the same way.
	for reason in [&"town", &"death", &"stun"]:
		var other := _shower_cast(data, commander, centre, [], [])
		other.tick(0.0)
		_tick_to(other, 0.5)
		match reason:
			&"town":
				EventBus.town_state_changed.emit(true)
			&"death":
				EventBus.commander_died.emit()
			&"stun":
				EventBus.skill_cast_interrupted.emit(&"star_shower")
		_tick_to(other, 1.5)
		assert_true(other.mark_count() == 3 and other.marking_over(), "%s stops new marks after the three marked by 0.5 s" % reason)
		other.queue_free()
		await get_tree().process_frame
	var inside_town := _shower_cast(data, commander, centre, [], [])
	inside_town.tick(0.0)
	EventBus.town_state_changed.emit(false)
	_tick_to(inside_town, 0.5)
	assert_true(inside_town.mark_count() == 3 and not inside_town.marking_over(), "leaving the town gate the other way does not stop it")
	inside_town.queue_free()
	await get_tree().process_frame

	# A cursor past 12 m is clamped, each mark on its own bearing.
	commander.aim_point = Vector3(30, 0, 0)
	var far_cast := runner.activate(0)
	var planted: StarShowerSkill = null
	for node: Node in commander.get_parent().get_children():
		if node is StarShowerSkill:
			planted = node
	assert_true(far_cast == data and planted != null and planted.global_position.is_equal_approx(Vector3(12, 0, 0)), "the runner casts it and the first star is 12 m out on the way to a far cursor")
	var clamped: Array = []
	if planted != null:
		planted.set_physics_process(false)
		planted.star_marked.connect(func(_index: int, point: Vector3, _radius: float, _final: bool) -> void: clamped.append(point))
		planted.tick(0.0)
		commander.aim_point = Vector3(0, 0, -40)
		_tick_to(planted, 0.2)
		commander.aim_point = Vector3(20, 0, 20)
		_tick_to(planted, 0.4)
		assert_true(clamped.size() == 3 and clamped[0].is_equal_approx(Vector3(12, 0, 0)) and clamped[1].is_equal_approx(Vector3(0, 0, -12))
				and clamped[2].is_equal_approx(Vector3(20, 0, 20).normalized() * 12.0), "every mark past 12 m sits 12 m out on the way to the cursor")
		planted.queue_free()
	var cooldown := SkillRunner.REWARD_CONFIG.tier_cooldown(RewardConfig.Tier.A)
	assert_true(absf(runner.get_cooldown_left(0) - cooldown) < 0.2, "the cooldown is the skill's own, from the cast")
	await get_tree().process_frame

	# One long frame skips no star.
	var steady := _new_enemy(GRUNT, centre + Vector3(1.0, 0, 0))
	await _settle()
	commander.aim_point = centre
	var long_marks: Array = []
	var long_lands: Array = []
	var long_one := _shower_cast(data, commander, centre, long_marks, long_lands)
	long_one.tick(5.0)
	assert_true(long_marks.size() == 10 and long_lands.size() == 10 and _hp_lost(steady) == 9 * small + final_hit,
			"one 5 s frame still makes and lands all ten stars, once each (%d marks, %d lands)" % [long_marks.size(), long_lands.size()])
	await get_tree().process_frame
	assert_true(not is_instance_valid(long_one) or long_one.is_queued_for_deletion(), "and the skill ends in that frame")
	steady.free()

	# With no live cursor (a phone) every star falls on the spot of the cast.
	commander.aim_point = Vector3.INF
	var phone_marks: Array = []
	var phone := _shower_cast(data, commander, Vector3(4, 0, 3), phone_marks, [])
	phone.tick(0.0)
	_tick_to(phone, 1.0)
	assert_true(phone_marks.size() == 6 and phone_marks.all(func(mark: Array) -> bool: return mark[1].is_equal_approx(Vector3(4, 0, 3))),
			"without a cursor the stars keep falling on the spot of the cast")
	phone.queue_free()
	await get_tree().process_frame

	# A spot the game picked while the cursor sat elsewhere holds until the player moves the cursor.
	commander.aim_point = Vector3(-5, 0, 0)
	var auto_marks: Array = []
	var auto_cast := _shower_cast(data, commander, Vector3(4, 0, 3), auto_marks, [])
	auto_cast.tick(0.0)
	_tick_to(auto_cast, 0.45)
	commander.aim_point = Vector3(-5.2, 0, 0.1)
	_tick_to(auto_cast, 0.65)
	assert_true(auto_marks.size() == 4 and auto_marks.all(func(mark: Array) -> bool: return mark[1].is_equal_approx(Vector3(4, 0, 3))),
			"a cursor that stays still leaves a picked spot where it was")
	commander.aim_point = Vector3(-8, 0, 2)
	_tick_to(auto_cast, 0.85)
	_tick_to(auto_cast, 1.05)
	assert_true(auto_marks.size() == 6 and auto_marks[4][1].is_equal_approx(Vector3(-8, 0, 2)) and auto_marks[5][1].is_equal_approx(Vector3(-8, 0, 2))
			and auto_marks[3][1].is_equal_approx(Vector3(4, 0, 3)), "once the player moves the cursor the stars follow it")
	auto_cast.queue_free()
	await get_tree().process_frame

	# The meta level of the card: one radius stretches both sizes.
	var grown := data.duplicate(true) as SkillData
	grown.values = grown.values.duplicate()
	grown.values[&"radius"] = PackedFloat32Array([4.0, 4.0, 4.0])
	var big_cast := TimedSkill.spawn(StarShowerSkill.new(), commander, grown, 1, 1.0, centre, true) as StarShowerSkill
	assert_true(is_equal_approx(big_cast.star_radius(0), 4.0) and is_equal_approx(big_cast.star_radius(8), 4.0) and is_equal_approx(big_cast.star_radius(9), 7.0),
			"a 4 m radius gives small stars of 4 m and a last one of 7 m")
	big_cast.queue_free()
	commander.free()
	await get_tree().process_frame


func _image_cast(data: SkillData, commander: Node3D, bursts: Array) -> AfterImageSkill:
	var effect := TimedSkill.spawn(AfterImageSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as AfterImageSkill
	effect.set_physics_process(false)
	effect.burst.connect(func(index: int, point: Vector3, main_beat: bool) -> void: bursts.append([index, point, main_beat]))
	return effect


func _gone(node: Node) -> bool:
	return not is_instance_valid(node) or node.is_queued_for_deletion()


func test_after_image() -> void:
	print("\n[GROUP 11l] After Image")
	var data := _skill("after_image")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"after_image") == RewardConfig.Tier.B, "the skill file is single tier, valid, known and on the B tier")
	assert_true(data.get_value(&"damage", 1) == 130.0 and data.get_value(&"damage", 2) == 170.0 and data.get_value(&"damage", 3) == 210.0
			and data.get_value(&"radius", 1) == 3.0 and data.get_value(&"duration", 1) == 6.0 and data.damage_type == 3,
			"130, 170 and 210 percent an image, a 3 m burst, 6 s, magic damage")
	assert_true(commander_scene_instants().has(&"after_image"), "it has no cast clip, so it is an instant skill")
	var commander := _new_commander()
	var per := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var spot := Vector3(8, 0, 0)
	var core := _new_enemy(GRUNT, spot)
	var inside := _new_enemy(GRUNT, spot + Vector3(2.5, 0, 0))
	var outside := _new_enemy(GRUNT, spot + Vector3(3.6, 0, 0))
	await _settle()

	# A dodge before the cast leaves nothing.
	EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	var bursts: Array = []
	var effect := _image_cast(data, commander, bursts)
	assert_true(effect.effect_length() == 6.0 and not effect.cooldown_from_end() and not effect.ends_with_commander()
			and not effect.accepts_repress(), "6 s of effect, the cooldown counts from the cast, the node is not freed with the commander")
	effect.tick(1.0)
	assert_true(effect.image_count() == 0 and bursts.is_empty() and core.health.hp == core.health.max_hp, "a dodge before the cast left no image")

	# Things that are not a dodge leave nothing.
	EventBus.commander_sword_hit.emit(1, Vector3.RIGHT, [core])
	EventBus.skill_cast.emit(&"triple_dash", 0, 1, spot, 3.0)
	assert_true(effect.image_count() == 0, "a sword hit or another skill's cast leaves no image")
	effect.free()

	# One image: it waits 0.5 s, then every enemy in the reach takes it once and nobody is moved.
	bursts.clear()
	var moments: Array[StringName] = []
	var moment_listener := func(id: StringName, moment: StringName, _point: Vector3) -> void:
		if id == &"after_image":
			moments.append(moment)
	EventBus.skill_moment.connect(moment_listener)
	effect = _image_cast(data, commander, bursts)
	var lefts: Array = []
	effect.image_left.connect(func(index: int, origin: Vector3) -> void: lefts.append([index, origin]))
	effect.tick(1.0)
	EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	assert_true(lefts.size() == 1 and lefts[0][0] == 0 and lefts[0][1] == spot and effect.image_count() == 1, "a dodge leaves one image at its origin")
	assert_true(effect.image_states()[0].made == 1.0 and is_equal_approx(float(effect.image_states()[0].at), 1.5), "it bursts 0.5 s later")
	effect.tick(0.49)
	assert_true(bursts.is_empty() and core.health.hp == core.health.max_hp, "nothing bursts before 0.5 s")
	effect.tick(0.02)
	assert_true(bursts.size() == 1 and bursts[0][2], "the image bursts at 0.5 s and is the main beat")
	assert_true(core.health.max_hp - core.health.hp == per, "the enemy under the image takes it once (%d vs %d)" % [core.health.max_hp - core.health.hp, per])
	assert_true(inside.health.max_hp - inside.health.hp == per, "an enemy inside the 3 m reach takes it too")
	assert_true(outside.health.hp == outside.health.max_hp, "an enemy outside the reach does not")
	assert_true(core.global_position == spot and core._nudge_timer <= 0.0 and core.slow_timer <= 0.0 and core.poise_break_timer <= 0.0,
			"the enemy is not moved, slowed or stunned")
	assert_true(moments == [&"burst"], "the burst is announced for the sound")
	assert_true(effect.image_count() == 0 and not _gone(effect), "the time is not up, so the node waits for more dodges")

	# Two images overlapping on one enemy deal two hits; only the first one that hit is the main beat.
	bursts.clear()
	core.health.hp = core.health.max_hp
	effect.tick(0.1)
	EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	EventBus.commander_dodged.emit(spot + Vector3(1, 0, 0), Vector3.RIGHT)
	effect.tick(0.5)
	assert_true(bursts.size() == 2 and not bursts[0][2] and not bursts[1][2], "later images play their burst without the main beat")
	assert_true(core.health.max_hp - core.health.hp == 2 * per, "two images over one enemy deal two hits (%d vs %d)" % [core.health.max_hp - core.health.hp, 2 * per])

	# Four dodges 1.5 s apart: four hits on the enemy, and the main beat goes to the first image that hit an enemy.
	core.health.hp = core.health.max_hp
	bursts.clear()
	var empty_effect := _image_cast(data, commander, bursts)
	EventBus.commander_dodged.emit(Vector3(-30, 0, 0), Vector3.RIGHT)
	empty_effect.tick(0.5)
	assert_true(bursts.size() == 1 and not bursts[0][2], "an image that hits nobody is not the main beat")
	EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	empty_effect.tick(0.5)
	EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	empty_effect.tick(0.5)
	assert_true(bursts.size() == 3 and bursts[1][2] and not bursts[2][2], "the first image that hits takes the beat, the next does not")
	assert_true(core.health.max_hp - core.health.hp == 2 * per, "both landed on the enemy")
	empty_effect.free()

	# The most images waiting at once.
	core.health.hp = core.health.max_hp
	bursts.clear()
	var crowded := _image_cast(data, commander, bursts)
	for i in 7:
		EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	assert_true(crowded.image_count() == AfterImageSkill.MAX_IMAGES, "no more than five images wait at once")
	crowded.tick(0.5)
	assert_true(bursts.size() == 5 and core.health.max_hp - core.health.hp == 5 * per, "all five burst and each hits the enemy")
	crowded.free()
	effect.free()
	EventBus.skill_moment.disconnect(moment_listener)

	# Time up: a dodge at 5.9 s still bursts at 6.4 s; one after 6 s leaves nothing.
	core.health.hp = core.health.max_hp
	bursts.clear()
	var late := _image_cast(data, commander, bursts)
	late.tick(5.9)
	EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	assert_true(late.image_count() == 1 and is_equal_approx(float(late.image_states()[0].at), 6.4), "a dodge at 5.9 s leaves an image set to burst at 6.4 s")
	late.tick(0.2)
	assert_true(not late.is_active() and not _gone(late), "after 6 s no new image is taken, but the node waits for the last one")
	EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	assert_true(late.image_count() == 1, "a dodge after 6 s left nothing")
	late.tick(0.29)
	assert_true(bursts.is_empty() and not _gone(late), "still waiting at 6.39 s")
	late.tick(0.02)
	assert_true(bursts.size() == 1 and core.health.max_hp - core.health.hp == per, "it bursts at 6.4 s with full damage")
	assert_true(late.is_queued_for_deletion(), "the node ends after the last image")
	late.free()

	# Commander dies 0.2 s after a dodge: the image still bursts, no new one is taken.
	core.health.hp = core.health.max_hp
	bursts.clear()
	var dying := _image_cast(data, commander, bursts)
	EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	dying.tick(0.2)
	EventBus.commander_died.emit()
	assert_true(not _gone(dying) and not dying.is_active(), "the commander's death does not free the node")
	EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	assert_true(dying.image_count() == 1, "no image is taken after the death")
	dying.tick(0.31)
	assert_true(bursts.size() == 1 and core.health.max_hp - core.health.hp == per, "the image on the ground still bursts")
	assert_true(dying.is_queued_for_deletion(), "then the node ends")
	dying.free()

	# Entering Commander mode is the same.
	core.health.hp = core.health.max_hp
	bursts.clear()
	var entering := _image_cast(data, commander, bursts)
	EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	entering.tick(0.1)
	EventBus.town_state_changed.emit(true)
	entering.tick(0.41)
	assert_true(bursts.size() == 1 and entering.is_queued_for_deletion(), "entering the quarter stops new images, the one left still bursts")
	entering.free()

	# A long frame does not skip a burst or fire it twice.
	core.health.hp = core.health.max_hp
	bursts.clear()
	var long_frame := _image_cast(data, commander, bursts)
	EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	long_frame.tick(10.0)
	assert_true(bursts.size() == 1 and core.health.max_hp - core.health.hp == per and long_frame.is_queued_for_deletion(), "one frame of 10 s: one burst, one hit, the node ends")
	long_frame.free()

	# Through the runner: instant cast, cooldown counts the 6 s on top, the extra half second changes nothing.
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_slot(&"after_image", 0, 1)
	var aim := SkillAim.of(runner, 0)
	assert_true(aim.shape == SkillAim.Shape.AROUND and is_equal_approx(aim.reach, 3.0), "the preview is the burst's 3 m round the commander")
	var cast_data := runner.activate(0)
	assert_true(cast_data != null and runner.is_effect_running(0), "the runner casts it and tracks the effect")
	var total := SkillRunner.REWARD_CONFIG.tier_cooldown(RewardConfig.Tier.B)
	assert_true(absf(runner.get_cooldown_left(0) - (total + 6.0)) < 0.2, "the cooldown is the tier's own plus the 6 s of effect")
	var live: AfterImageSkill = null
	for node: Node in commander.get_parent().get_children():
		if node is AfterImageSkill and not node.is_queued_for_deletion():
			live = node
	assert_true(live != null, "the effect is on the field")
	if live != null:
		live.set_physics_process(false)
		live.tick(5.9)
		EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
		live.tick(0.2)
		runner.tick(0.0)
		assert_true(runner.is_effect_running(0) and not live.is_active(), "after 6 s the slot stays locked while the last image waits")
		live.tick(0.4)
	await get_tree().process_frame
	runner.tick(0.0)
	assert_true(not runner.is_effect_running(0) and runner.get_cooldown_left(0) > total + 5.0,
			"when the node ends the cooldown is not cut short")

	# The picture: a frozen copy per image, one shared material, nothing animated, everything freed.
	core.health.hp = core.health.max_hp
	var feel := SkillFeelFx.new()
	add_child(feel)
	var shown_bursts: Array = []
	var shown := _image_cast(data, commander, shown_bursts)
	var fx := AfterImageFx.new()
	add_child(fx)
	fx.setup(shown, feel, RewardConfig.Tier.B, 1.0)
	EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	assert_true(fx.ghost_count() == 2, "two images, two copies")
	var ghost: Node3D = fx._images[0].ghost
	var meshes: Array[Node] = ghost.find_children("*", "MeshInstance3D", true, false) if ghost != null else []
	assert_true(not meshes.is_empty() and meshes.all(func(mesh: Node) -> bool: return (mesh as MeshInstance3D).material_override == fx._images[0].material),
			"every part of a copy wears the one material")
	# A skeleton adds an idle bone simulator of its own when it enters the tree; it does nothing unless bones are simulated.
	var modifiers := ghost.find_children("*", "SkeletonModifier3D", true, false).filter(func(node: Node) -> bool: return not node is PhysicalBoneSimulator3D)
	assert_true(ghost.find_children("*", "AnimationMixer", true, false).is_empty() and modifiers.is_empty()
			and ghost.process_mode == Node.PROCESS_MODE_DISABLED, "nothing animates the copy")
	assert_true(fx._images[0].material != fx._images[1].material, "each image has its own cracks")
	assert_true(is_equal_approx(float(fx._rings.material_override.get_shader_parameter(&"ring_m")), data.get_value(&"radius", 1)),
			"the ring on the ground lies on the burst's reach")
	for i in fx.settle_frames + 1:
		await get_tree().process_frame
	assert_true((fx._images[0].skeletons as Array).all(func(skeleton: Skeleton3D) -> bool: return skeleton.process_mode == Node.PROCESS_MODE_DISABLED),
			"the skeleton of a copy is stopped once it has its pose")
	shown.tick(0.5)
	await get_tree().process_frame
	assert_true(shown_bursts.size() == 2 and fx.ghost_count() == 0 and fx.shard_count() > 0 and fx.shard_count() <= AfterImageFx.SHARD_POOL,
			"both copies break into shards when the images burst (%d shards)" % fx.shard_count())
	assert_true(not is_instance_valid(ghost) or ghost.is_queued_for_deletion(), "the copy is freed at the burst")
	# Five images at once: the shards stay within their pool.
	for i in 5:
		EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	shown.tick(0.5)
	assert_true(fx.shard_count() <= AfterImageFx.SHARD_POOL, "five bursts never make more than 40 shards (%d)" % fx.shard_count())
	# The skill is cut with copies standing: they are freed at once.
	EventBus.commander_dodged.emit(spot, Vector3.RIGHT)
	var standing: Node3D = fx._images[0].ghost
	shown.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(fx.ghost_count() == 0 and (not is_instance_valid(standing) or standing.is_queued_for_deletion()), "a skill that is cut frees every copy")
	if is_instance_valid(fx) and not fx.is_queued_for_deletion():
		fx.free()
	feel.free()
	for node: Node in [commander, core, inside, outside]:
		node.free()


func _moon_cast(data: SkillData, commander: Node3D) -> MoonStrideSkill:
	var effect := TimedSkill.spawn(MoonStrideSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MoonStrideSkill
	effect.set_physics_process(false)
	return effect


## The commander walks metres along +X in seconds of game time while a move key is held.
func _moon_walk(effect: MoonStrideSkill, commander: Node3D, metres: float, seconds: float) -> void:
	commander.global_position += Vector3(metres, 0, 0)
	effect.tick(seconds)


## Puts the commander at spot with no walk counted.
func _moon_place(effect: MoonStrideSkill, commander: Node3D, spot: Vector3) -> void:
	commander.global_position = spot
	effect.tick(0.0)


## A moon that is full: five dodges of 4 m (1.5 s), so it needs no move key.
func _moon_full(data: SkillData, commander: Node3D) -> MoonStrideSkill:
	var effect := _moon_cast(data, commander)
	commander.is_dodging = true
	for i in 5:
		_moon_walk(effect, commander, 4.0, 0.3)
	commander.is_dodging = false
	_moon_place(effect, commander, Vector3.ZERO)
	return effect


func _moon_swing(direction: Vector3, strike_in: float) -> void:
	EventBus.commander_swing_started.emit({"combo_step": 1, "origin": Vector3.ZERO, "direction": direction, "reach": 2.2,
			"arc_deg": 90.0, "speed": 1.0, "strike_in": strike_in, "length": 0.6})


func test_moon_stride() -> void:
	print("\n[GROUP 11m] Moon Stride")
	var data := _skill("moon_stride")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"moon_stride") == RewardConfig.Tier.B, "the skill file is single tier, valid, known and on the B tier")
	assert_true(data.get_value(&"damage", 1) == 440.0 and data.get_value(&"damage", 2) == 570.0 and data.get_value(&"damage", 3) == 705.0
			and data.get_value(&"range", 1) == 8.0 and data.get_value(&"width", 1) == 4.0 and data.get_value(&"duration", 1) == 10.0
			and data.damage_type == Enums.DamageType.PHYSICAL, "440, 570 and 705 percent, 8 m long, 4 m wide, 10 s, physical damage")
	assert_true(commander_scene_instants().has(&"moon_stride"), "it has no cast clip, so it is an instant skill")
	var commander := _new_commander()
	commander.aim_dir = Vector3.RIGHT
	# What one hit takes off a unit of the crowd: the enemy resolves resist and armour itself, so the reference takes a hit too.
	var reference := _new_enemy(GRUNT, Vector3(30, 0, 30))
	reference.take_damage(DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.RIGHT))
	var per: int = reference.health.max_hp - reference.health.hp
	var near := _new_enemy(GRUNT, Vector3(2, 0, 0))
	var far := _new_enemy(GRUNT, Vector3(7, 0, 0))
	var wide := _new_enemy(GRUNT, Vector3(4, 0, 1.6))
	var past := _new_enemy(GRUNT, Vector3(4, 0, 3.2))
	await _settle()
	Input.action_press(&"move_up")

	# The charge counts only the commander's own steps; 19.9 m is not full and 20 m is.
	var moments: Array[StringName] = []
	var listener := func(id: StringName, moment: StringName, _point: Vector3) -> void:
		if id == &"moon_stride":
			moments.append(moment)
	EventBus.skill_moment.connect(listener)
	var effect := _moon_cast(data, commander)
	assert_true(effect.effect_length() == 10.0 and effect.cooldown_from_end() and effect.ends_with_commander() and not effect.accepts_repress(),
			"10 s of effect, the cooldown counts from its end, the node goes with the commander, no second press")
	var fills := [0]
	effect.filled.connect(func() -> void: fills[0] += 1)
	_moon_walk(effect, commander, 9.9, 2.0)
	_moon_walk(effect, commander, 10.0, 2.0)
	assert_true(is_equal_approx(effect.charge_metres(), 19.9) and not effect.is_full() and fills[0] == 0, "19.9 m does not fill the moon")
	_moon_walk(effect, commander, 0.1, 0.05)
	assert_true(effect.is_full() and effect.charge_share() == 1.0 and fills[0] == 1 and moments == [&"full"], "20 m fills it, once, with the bell")
	_moon_place(effect, commander, Vector3.ZERO)
	effect.free()

	# A teleport, a pull, a swing's step and a wall add nothing.
	effect = _moon_cast(data, commander)
	_moon_walk(effect, commander, 10.0, 0.5)
	assert_true(effect.charge_metres() == 0.0, "a 10 m teleport in half a second adds nothing")
	commander._knockback_velocity = Vector3(8, 0, 0)
	_moon_walk(effect, commander, 2.0, 0.5)
	commander._knockback_velocity = Vector3.ZERO
	assert_true(effect.charge_metres() == 0.0, "a knockback or pull adds nothing, though a move key is held")
	commander._shift_timer = 0.1
	_moon_walk(effect, commander, 0.5, 0.2)
	commander._shift_timer = 0.0
	assert_true(effect.charge_metres() == 0.0, "the step of a sword swing adds nothing")
	effect.tick(1.0)
	assert_true(effect.charge_metres() == 0.0, "standing against a wall, where the real displacement is nothing, adds nothing")
	Input.action_release(&"move_up")
	_moon_walk(effect, commander, 3.0, 0.5)
	assert_true(effect.charge_metres() == 0.0, "a displacement with no move key and no dodge adds nothing")
	_moon_walk(effect, commander, 3.0, 1.0)
	Input.action_press(&"move_up")
	_moon_walk(effect, commander, 3.0, 1.0)
	assert_true(is_equal_approx(effect.charge_metres(), 3.0), "a plain walk of 3 m in 1 s adds 3 m")
	effect.free()

	# A dodge's distance counts, with no move key held.
	Input.action_release(&"move_up")
	effect = _moon_cast(data, commander)
	commander.is_dodging = true
	for i in 5:
		_moon_walk(effect, commander, 4.0, 0.3)
	commander.is_dodging = false
	assert_true(effect.is_full(), "five dodges of 4 m fill the moon")
	_moon_place(effect, commander, Vector3.ZERO)
	effect.free()
	Input.action_press(&"move_up")

	# A long frame still counts the walk and a moon that waxes fast is not skipped.
	effect = _moon_cast(data, commander)
	_moon_walk(effect, commander, 20.0, 5.0)
	assert_true(effect.is_full(), "one long frame of 20 m walked fills the moon")
	effect.free()

	# A swing already running when the moon fills does not send it; the next one does, at its strike, though it hits nobody.
	effect = _moon_cast(data, commander)
	commander.is_attacking = true
	_moon_swing(Vector3.RIGHT, 0.2)
	_moon_walk(effect, commander, 20.0, 4.0)
	_moon_place(effect, commander, Vector3.ZERO)
	effect.tick(0.5)
	assert_true(effect.is_full() and not effect.is_flying() and not effect.has_pending_launch(), "a swing begun before the moon was full sends nothing")
	moments.clear()
	var launches: Array = []
	effect.launched.connect(func(origin: Vector3, dir: Vector3) -> void: launches.append([origin, dir]))
	_moon_swing(Vector3(0, 0, 1), 0.2)
	assert_true(effect.has_pending_launch(), "the next swing is waiting for its strike")
	effect.tick(0.19)
	assert_true(launches.is_empty(), "nothing leaves before the blade strikes")
	effect.tick(0.02)
	assert_true(launches.size() == 1 and (launches[0][1] as Vector3).is_equal_approx(Vector3(0, 0, 1)) and effect.is_flying(),
			"the moon leaves at the strike along the swing's direction, though the swing hit nobody")
	assert_true(moments == [&"launch"], "the launch is announced for the sound")
	effect.free()

	# A swing cut by a dodge before it strikes keeps the moon for the next one.
	effect = _moon_full(data, commander)
	_moon_swing(Vector3.RIGHT, 0.3)
	effect.tick(0.1)
	EventBus.commander_dodged.emit(Vector3.ZERO, Vector3.LEFT)
	effect.tick(0.5)
	assert_true(effect.is_full() and not effect.is_flying() and not effect.has_pending_launch(), "a swing cut by a dodge keeps the moon")
	_moon_swing(Vector3.RIGHT, 0.1)
	effect.tick(0.2)
	assert_true(effect.is_flying(), "the next swing sends it")
	effect.free()
	effect = _moon_full(data, commander)
	_moon_swing(Vector3.RIGHT, 0.3)
	commander.is_attacking = false
	effect.tick(0.5)
	assert_true(effect.is_full() and not effect.is_flying(), "a swing that is no longer on at its strike keeps the moon too")
	commander.is_attacking = true
	effect.free()

	# The flight: 8 m, 4 m wide, each enemy once, nobody moved, the first enemy is the main beat.
	for enemy in [near, far, wide, past]:
		enemy.health.hp = enemy.health.max_hp
	effect = _moon_full(data, commander)
	var beats: Array = []
	effect.moon_hit.connect(func(point: Vector3, main_beat: bool) -> void: beats.append([point, main_beat]))
	moments.clear()
	_moon_swing(Vector3.RIGHT, 0.0)
	effect.tick(0.01)
	assert_true(effect.is_flying() and is_equal_approx(effect.flight_end(), MoonStrideSkill.START_OFFSET + 8.0), "the moon flies 8 m past its start offset")
	assert_true(is_equal_approx(effect.width_at(MoonStrideSkill.START_OFFSET + MoonStrideSkill.GROW_DISTANCE), 4.0)
			and effect.width_at(MoonStrideSkill.START_OFFSET) < 4.0, "it widens to exactly 4 m over its first metres")
	effect.tick(0.1)
	assert_true(near.health.max_hp - near.health.hp == per, "the first enemy takes the hit (%d vs %d)" % [near.health.max_hp - near.health.hp, per])
	assert_true(beats.size() == 1 and beats[0][1], "the first enemy touched is the main beat")
	effect.tick(1.0)
	assert_true(far.health.max_hp - far.health.hp == per and wide.health.max_hp - wide.health.hp == per and beats.size() >= 3 and beats.filter(func(beat: Array) -> bool: return beat[1]).size() == 1,
			"an enemy farther on and one near the edge take it, and only the first is the main beat")
	assert_true(past.health.hp == past.health.max_hp, "an enemy beyond the 4 m width is not hit")
	assert_true(near.health.max_hp - near.health.hp == per and _gone(effect), "each enemy takes the moon once, and the effect ends at the end of the flight")
	assert_true(moments == [&"launch", &"hit"], "the sound hears the launch and the first hit only")
	assert_true(near.global_position == Vector3(2, 0, 0) and near._nudge_timer <= 0.0 and near.slow_timer <= 0.0 and near.poise_break_timer <= 0.0,
			"the enemy is not moved, slowed or stunned")
	assert_true(_gone(effect), "the node is freed when the flight is over")
	for enemy in [near, far, wide, past]:
		enemy.health.hp = enemy.health.max_hp

	# One long frame covers the whole path and skips nobody.
	effect = _moon_full(data, commander)
	_moon_swing(Vector3.RIGHT, 0.0)
	effect.tick(3.0)
	assert_true(near.health.max_hp - near.health.hp == per and far.health.max_hp - far.health.hp == per and _gone(effect), "one long frame hits everyone on the way once")
	for enemy in [near, far, wide, past]:
		enemy.health.hp = enemy.health.max_hp

	# A wall stops the moon, like Sword Wave's.
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(0.5, 3.0, 8.0)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	wall.collision_layer = 1
	add_child(wall)
	wall.global_position = Vector3(5, 1.5, 0)
	await _settle()
	effect = _moon_full(data, commander)
	_moon_swing(Vector3.RIGHT, 0.0)
	effect.tick(0.01)
	assert_true(effect.flight_end() < 5.0, "a wall in the way shortens the flight (%.2f m)" % effect.flight_end())
	effect.tick(3.0)
	assert_true(near.health.max_hp - near.health.hp == per and far.health.hp == far.health.max_hp, "the enemy behind the wall is not hit")
	wall.queue_free()
	await _settle()
	for enemy in [near, far, wide, past]:
		enemy.health.hp = enemy.health.max_hp

	# The time running out: a full moon goes along the aim, one that is not full fades without damage.
	commander.aim_dir = Vector3.RIGHT
	effect = _moon_full(data, commander)
	var auto: Array = []
	effect.launched.connect(func(_origin: Vector3, dir: Vector3) -> void: auto.append(dir))
	effect.tick(8.0)
	assert_true(auto.is_empty() and effect.is_full(), "a full moon waits for a swing until the time is up")
	effect.tick(1.0)
	assert_true(auto.size() == 1 and (auto[0] as Vector3).is_equal_approx(Vector3.RIGHT) and effect.elapsed >= 10.0, "at 10 s it goes by itself along the aim")
	effect.tick(3.0)
	assert_true(near.health.max_hp - near.health.hp == per and _gone(effect), "it hits on its way and ends at the end of the flight")
	for enemy in [near, far, wide, past]:
		enemy.health.hp = enemy.health.max_hp
	effect = _moon_cast(data, commander)
	_moon_walk(effect, commander, 10.0, 2.0)
	_moon_place(effect, commander, Vector3.ZERO)
	effect.tick(7.9)
	assert_true(not _gone(effect) and not effect.is_flying(), "a half moon is still waxing just before the time is up")
	effect.tick(1.0)
	assert_true(_gone(effect) and not effect.is_flying(), "a moon that is not full fades at 10 s and ends")
	assert_true(near.health.hp == near.health.max_hp and far.health.hp == far.health.max_hp, "a faded moon does no damage")

	# Carried until it is sent: death and the town end it before the launch; after it, it flies on.
	effect = _moon_full(data, commander)
	EventBus.commander_died.emit()
	assert_true(_gone(effect), "the commander dying before the launch ends the moon")
	commander.is_attacking = true
	effect = _moon_full(data, commander)
	EventBus.town_state_changed.emit(true)
	assert_true(_gone(effect), "entering the town before the launch ends it too")
	EventBus.town_state_changed.emit(false)
	commander.is_attacking = true
	effect = _moon_full(data, commander)
	_moon_swing(Vector3.RIGHT, 0.0)
	effect.tick(0.01)
	EventBus.commander_died.emit()
	EventBus.town_state_changed.emit(true)
	assert_true(not _gone(effect) and effect.is_flying(), "a moon already sent does not depend on the commander")
	effect.tick(3.0)
	assert_true(near.health.max_hp - near.health.hp == per and _gone(effect), "it still hits and ends at the end of its flight")
	EventBus.town_state_changed.emit(false)

	# The skill runner keeps the slot locked while the moon is out and counts the cooldown from its end.
	commander = _new_commander()
	var runner: SkillRunner = commander.skill_runner
	runner.catalog = [data]
	runner.set_skill_level(data.id, 1)
	runner.reset_cooldowns()
	runner.activate(0)
	assert_true(runner.is_effect_running(0), "the cast leaves the moon running on the commander")
	var cast_effect: MoonStrideSkill
	for node in commander.get_parent().get_children():
		if node is MoonStrideSkill and not node.is_queued_for_deletion():
			cast_effect = node
	assert_true(cast_effect != null and cast_effect.cooldown_from_end(), "the runner spawns the skill and counts the cooldown from its end")
	if cast_effect != null:
		cast_effect.tick(11.0)
		await _settle()
		runner.tick(0.1)
		assert_true(not runner.is_effect_running(0) and runner.get_cooldown_left(0) <= runner.cooldown_of(&"moon_stride"),
				"when the moon fades the effect is over and the cooldown runs")
	EventBus.skill_moment.disconnect(listener)
	Input.action_release(&"move_up")
	for enemy in [reference, near, far, wide, past]:
		enemy.queue_free()
	await _settle()


## A Moon Beat cast on its own clock, with an enemy at 2 m, 5 m and 7.5 m. presses are the seconds of the cast
## at which the key is pressed again; the clock runs to until. Returns the effect, the enemies, the waves seen
## (clock, radius, on_beat, main_beat) and the sound moments.
func _beat_run(data: SkillData, commander: CharacterBody3D, presses: Array[float], until: float, level := 1) -> Dictionary:
	var near := _new_enemy(GRUNT, Vector3(2.0, 0, 0))
	var middle := _new_enemy(GRUNT, Vector3(5.0, 0, 0))
	var far := _new_enemy(GRUNT, Vector3(7.5, 0, 0))
	await _settle()
	var effect := TimedSkill.spawn(MoonBeatSkill.new(), commander, data, level, 1.0, commander.global_position, true) as MoonBeatSkill
	effect.set_physics_process(false)
	effect.hold_clock()
	var waves: Array = []
	effect.wave.connect(func(_point: Vector3, radius: float, on_beat: bool, main_beat: bool) -> void:
		waves.append([effect.clock_elapsed(), radius, on_beat, main_beat]))
	var moments: Array[StringName] = []
	var listener := func(id: StringName, moment: StringName, _point: Vector3) -> void:
		if id == &"moon_beat":
			moments.append(moment)
	EventBus.skill_moment.connect(listener)
	for at in presses:
		effect.set_clock(at)
		effect.repress()
		effect.set_clock(at)
	effect.set_clock(until)
	EventBus.skill_moment.disconnect(listener)
	return {"effect": effect, "near": near, "middle": middle, "far": far, "waves": waves, "moments": moments}


func _beat_free(run: Dictionary) -> void:
	for key in ["near", "middle", "far"]:
		(run[key] as Node).queue_free()
	var effect: Variant = run["effect"]
	if is_instance_valid(effect):
		(effect as Node).queue_free()


## The live sprites of one kind in a pool: {kind, size, color, life}.
func _live_sprites(sprites: SkillSprites, kind: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in sprites.active_particles():
		if sprites._kind[i] == kind:
			out.append({"kind": kind, "size": sprites._size[i], "color": sprites._color[i], "life": sprites._life[i]})
	return out


func test_moon_beat() -> void:
	print("\n[GROUP 11n] Moon Beat")
	var data := _skill("moon_beat")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"moon_beat") == RewardConfig.Tier.B, "the skill file is single tier, valid, known and on the B tier")
	assert_true(data.get_value(&"damage", 1) == 150.0 and data.get_value(&"damage", 2) == 195.0 and data.get_value(&"damage", 3) == 240.0
			and data.get_value(&"radius", 1) == 6.0 and data.damage_type == Enums.DamageType.MAGIC,
			"150, 195 and 240 percent a wave on the beat, 6 m, magic damage")
	assert_true(commander_scene_instants().has(&"moon_beat"), "it has no cast clip, so it is an instant skill")
	assert_true(is_equal_approx(MoonBeatSkill.ring_radius_at(0.0), 4.0) and is_equal_approx(MoonBeatSkill.ring_radius_at(0.4), 2.5)
			and absf(MoonBeatSkill.ring_radius_at(0.7999) - 1.0) < 0.001 and is_equal_approx(MoonBeatSkill.ring_radius_at(0.8), 4.0)
			and absf(MoonBeatSkill.ring_radius_at(2.3999) - 1.0) < 0.001 and is_equal_approx(MoonBeatSkill.ring_radius_at(2.4), 1.0)
			and is_equal_approx(MoonBeatSkill.ring_radius_at(2.5), 1.0), "the ring is 4 m at each beat's start and on the 1 m line at its end")
	assert_true(is_equal_approx(MoonBeatSkill.ring_radius_at(0.2) - MoonBeatSkill.ring_radius_at(0.4), MoonBeatSkill.ring_radius_at(0.4) - MoonBeatSkill.ring_radius_at(0.6))
			and is_equal_approx(MoonBeatSkill.ring_radius_at(1.0) - MoonBeatSkill.ring_radius_at(1.2), MoonBeatSkill.ring_radius_at(0.2) - MoonBeatSkill.ring_radius_at(0.4)),
			"it closes at a constant speed, the same in every beat")
	assert_true(is_equal_approx(MoonBeatSkill.beat_end(0), 0.8) and is_equal_approx(MoonBeatSkill.beat_end(1), 1.6)
			and is_equal_approx(MoonBeatSkill.beat_end(2), 2.4) and absf(MoonBeatSkill.total_time() - 2.52) < 0.001, "the beats end at 0.8, 1.6 and 2.4 s and the effect at 2.52 s")

	var commander := _new_commander()
	commander.aim_dir = Vector3.RIGHT
	var full := DamageInfo.skill_hit(150.0, 1.0, data.damage_type, commander, Vector3.RIGHT).amount
	var half := DamageInfo.skill_hit(75.0, 1.0, data.damage_type, commander, Vector3.RIGHT).amount
	var big := MoonBeatSkill.beat_end(0)

	# The window round a beat: 0.12 s either side counts, 0.13 s does not.
	for case: Array in [[-0.13, false], [-0.12, true], [0.0, true], [0.12, true], [0.13, false]]:
		var at: float = big + float(case[0])
		var run := await _beat_run(data, commander, [at], 1.0)
		var effect := run.effect as MoonBeatSkill
		var on: bool = case[1]
		assert_true((effect.result_of(0) == MoonBeatSkill.Result.HIT) == on and (effect.result_of(0) == MoonBeatSkill.Result.MISS) != on,
				"a press %+.2f s round the beat is %s" % [float(case[0]), "on the beat" if on else "a miss"])
		assert_true(_hp_lost(run.near) == (full if on else half) and _hp_lost(run.middle) == (full if on else 0) and _hp_lost(run.far) == 0,
				"%+.2f s: %s wave, 6 m with full damage or 3.5 m with half (%d %d %d)" % [float(case[0]), "the big" if on else "the small", _hp_lost(run.near), _hp_lost(run.middle), _hp_lost(run.far)])
		_beat_free(run)
		await _settle()

	# The wave goes off at the press (the next step), not at the end of the beat, and the miss at the end of the window.
	var early := await _beat_run(data, commander, [0.7], 0.75)
	assert_true(early.waves.size() == 1 and absf(float(early.waves[0][0]) - 0.7) < 0.0001 and _hp_lost(early.near) == full,
			"a press 0.1 s early sets the wave off at once, at the press, with its damage")
	_beat_free(early)
	await _settle()
	var timing := await _beat_run(data, commander, [], MoonBeatSkill.window_end(0) - 0.001)
	assert_true(timing.waves.is_empty(), "the small wave waits for the end of the window")
	timing.effect.set_clock(MoonBeatSkill.window_end(0) + 0.001)
	assert_true(timing.waves.size() == 1 and not bool(timing.waves[0][2]), "and goes off when the window is over")
	_beat_free(timing)
	await _settle()
	var none := await _beat_run(data, commander, [], 3.0)
	var small_radius := 6.0 * MoonBeatSkill.MISS_RADIUS_SHARE
	assert_true(none.waves.size() == 3 and not none.waves.any(func(w: Array) -> bool: return bool(w[2]) or bool(w[3]) or not is_equal_approx(float(w[1]), small_radius)),
			"no press: three small waves of 3.5 m and no main beat (%s)" % [none.waves])
	assert_true(_hp_lost(none.near) == 3 * half and _hp_lost(none.middle) == 0 and _hp_lost(none.far) == 0
			and none.effect.result_of(0) == MoonBeatSkill.Result.MISS and none.effect.result_of(2) == MoonBeatSkill.Result.MISS,
			"three half hits on the near enemy, none beyond 3.5 m, all three beats missed (%d vs %d)" % [_hp_lost(none.near), 3 * half])
	assert_true(none.moments.count(&"miss") == 3 and none.moments.count(&"bell") == 3 and none.moments.count(&"tick") == 2 and not none.moments.has(&"wave"),
			"a jump of three seconds still gives two ticks, three bells and three misses (%s)" % [none.moments])
	await get_tree().process_frame
	assert_true(none.effect.is_queued_for_deletion(), "the effect is over after the last window")
	_beat_free(none)
	await _settle()

	# All three on time: three big waves, only the third is the main beat.
	var all := await _beat_run(data, commander, [MoonBeatSkill.beat_end(0), MoonBeatSkill.beat_end(1), MoonBeatSkill.beat_end(2)], 3.0)
	assert_true(all.waves.size() == 3 and all.waves.all(func(w: Array) -> bool: return bool(w[2]) and is_equal_approx(float(w[1]), 6.0))
			and not bool(all.waves[0][3]) and not bool(all.waves[1][3]) and bool(all.waves[2][3]), "three waves of 6 m, the main beat on the third only")
	assert_true(_hp_lost(all.near) == 3 * full and _hp_lost(all.middle) == 3 * full and _hp_lost(all.far) == 0,
			"each wave hits each enemy once: three full hits, none beyond 6 m (%d %d)" % [_hp_lost(all.near), _hp_lost(all.middle)])
	assert_true(all.moments == [&"bell", &"tick", &"wave", &"bell", &"tick", &"wave", &"bell", &"wave"],
			"a bell at each end, a tick at the start of beats 2 and 3, a wave at each press (%s)" % [all.moments])
	assert_true(all.near.global_position == Vector3(2.0, 0, 0) and all.near._nudge_timer <= 0.0 and all.near.slow_timer <= 0.0 and all.near.poise_break_timer <= 0.0,
			"the enemy is not moved, slowed or stunned")
	_beat_free(all)
	await _settle()

	# Two on time and one missed: 2.5 big hits.
	var mixed := await _beat_run(data, commander, [MoonBeatSkill.beat_end(0), MoonBeatSkill.beat_end(2)], 3.0)
	assert_true(_hp_lost(mixed.near) == 2 * full + half and mixed.effect.result_of(1) == MoonBeatSkill.Result.MISS,
			"two on the beat and one miss take 2.5 times the damage (%d vs %d)" % [_hp_lost(mixed.near), 2 * full + half])
	_beat_free(mixed)
	await _settle()

	# A second press is swallowed; an early press then one on the beat stays a miss.
	var twice := await _beat_run(data, commander, [big, big + 0.05, big + 0.1], 1.0)
	assert_true(twice.waves.size() == 1 and _hp_lost(twice.near) == full and twice.effect.result_of(1) == MoonBeatSkill.Result.PENDING
			and twice.effect.accepts_repress(), "a double press gives one wave and does not spend the next beat, and presses are still taken")
	_beat_free(twice)
	await _settle()
	var wrong := await _beat_run(data, commander, [0.3, big], 1.0)
	assert_true(wrong.effect.result_of(0) == MoonBeatSkill.Result.MISS and wrong.waves.size() == 1 and not bool(wrong.waves[0][2])
			and _hp_lost(wrong.near) == half, "an early press and then one on the beat stays a miss, with the small wave")
	_beat_free(wrong)
	await _settle()
	# The first 0.12 s of the next beat belong to the beat that just ended when it has no press; not otherwise.
	var spill := await _beat_run(data, commander, [big + 0.1], 1.0)
	assert_true(spill.effect.result_of(0) == MoonBeatSkill.Result.HIT and spill.effect.result_of(1) == MoonBeatSkill.Result.PENDING,
			"a press 0.1 s into the next beat counts for the beat before")
	_beat_free(spill)
	await _settle()
	var late := await _beat_run(data, commander, [MoonBeatSkill.beat_end(2) + 0.1], 3.0)
	assert_true(late.effect.result_of(2) == MoonBeatSkill.Result.HIT and late.waves.size() == 3 and _hp_lost(late.near) == full + 2 * half,
			"the last window runs on to 2.52 s: a press at 2.5 s is on the beat (%d)" % _hp_lost(late.near))
	_beat_free(late)
	await _settle()

	# Level 3 hits harder, with the same radius; the small wave is half of that.
	var third := await _beat_run(data, commander, [big], 1.0, 3)
	var top := DamageInfo.skill_hit(240.0, 1.0, data.damage_type, commander, Vector3.RIGHT).amount
	assert_true(_hp_lost(third.near) == top and _hp_lost(third.middle) == top and _hp_lost(third.far) == 0, "level 3 takes 240 percent in the same 6 m")
	_beat_free(third)
	await _settle()

	# The window is the same at every game speed: the game's delta never moves the clock, and the real clock is what counts.
	var saved_clock := TimeManager.pausable_real_time
	for scale in [1.0, 2.0, 3.0]:
		Engine.time_scale = scale
		var timed := TimedSkill.spawn(MoonBeatSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MoonBeatSkill
		timed.set_physics_process(false)
		var origin := TimeManager.pausable_real_time
		timed.tick(5.0 * scale)
		assert_true(is_zero_approx(timed.elapsed) and timed.result_of(0) == MoonBeatSkill.Result.PENDING,
				"x%d: a long game delta does not move the beat" % int(scale))
		TimeManager.pausable_real_time = origin + big - MoonBeatSkill.WINDOW
		timed.repress()
		assert_true(timed.result_of(0) == MoonBeatSkill.Result.HIT and is_equal_approx(timed.clock_elapsed(), big - MoonBeatSkill.WINDOW),
				"x%d: a press 0.12 s early on the real clock is on the beat" % int(scale))
		timed.free()
		timed = TimedSkill.spawn(MoonBeatSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MoonBeatSkill
		timed.set_physics_process(false)
		origin = TimeManager.pausable_real_time
		TimeManager.pausable_real_time = origin + big + 0.13
		timed.repress()
		timed.tick(0.0)
		assert_true(timed.result_of(0) == MoonBeatSkill.Result.MISS and timed.result_of(1) == MoonBeatSkill.Result.MISS,
				"x%d: a press 0.13 s late is a miss, and it is an early press of the next beat" % int(scale))
		timed.free()
	Engine.time_scale = 1.0
	TimeManager.pausable_real_time = saved_clock

	# Pause holds the clock in the middle of a beat.
	var held := TimedSkill.spawn(MoonBeatSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MoonBeatSkill
	held.set_physics_process(false)
	await get_tree().process_frame
	get_tree().paused = true
	await get_tree().process_frame
	var before := held.clock_elapsed()
	for i in 5:
		await get_tree().process_frame
	var after := held.clock_elapsed()
	get_tree().paused = false
	assert_true(absf(after - before) < 0.000001, "the beat stands still while the game is paused (%f vs %f)" % [before, after])
	held.free()

	# Through the commander: the press that casts is no beat press, holding the key counts once, a stunned press is refused.
	var runner: SkillRunner = commander.skill_runner
	runner.catalog = [data]
	runner.set_skill_level(data.id, 1)
	runner.reset_cooldowns()
	var input: CommanderInput = commander.command_input()
	var key := InputEventAction.new()
	key.action = &"skill_1"
	key.pressed = true
	input._unhandled_input(key)
	assert_true(not runner.is_effect_running(0), "the key press that casts does not start anything by itself")
	key.pressed = false
	input._unhandled_input(key)
	commander._try_skill(0)
	var cast := runner._effects[&"moon_beat"] as MoonBeatSkill
	cast.set_physics_process(false)
	cast.hold_clock()
	assert_true(runner.is_effect_running(0) and cast.result_of(0) == MoonBeatSkill.Result.PENDING and cast.result_of(1) == MoonBeatSkill.Result.PENDING
			and cast.result_of(2) == MoonBeatSkill.Result.PENDING, "the cast press is not a beat press")
	assert_true(cast.cooldown_from_end() and cast.ends_with_commander() and cast.accepts_repress() and is_equal_approx(cast.effect_length(), MoonBeatSkill.total_time()),
			"the cooldown counts from the end, the node goes with the commander, a second press is taken")
	cast.set_clock(big)
	key.pressed = true
	input._unhandled_input(key)
	assert_true(cast.result_of(0) == MoonBeatSkill.Result.HIT and input.aiming == &"" and input.get_buffered() == &"",
			"a press on the beat through the key counts at once, with no aim and nothing buffered")
	key.pressed = false
	input._unhandled_input(key)
	cast.set_clock(1.0)
	var echo := InputEventKey.new()
	echo.physical_keycode = KEY_1
	echo.pressed = true
	echo.echo = true
	for i in 3:
		input._unhandled_input(echo)
	assert_true(cast.result_of(1) == MoonBeatSkill.Result.PENDING, "holding the key counts once")
	commander.apply_stun(1.0)
	cast.set_clock(MoonBeatSkill.beat_end(1))
	assert_true(commander.is_stunned and not runner.press_again(0) and cast.result_of(1) == MoonBeatSkill.Result.PENDING, "a stunned commander cannot press")
	cast.set_clock(MoonBeatSkill.window_end(1) + 0.01)
	assert_true(cast.result_of(1) == MoonBeatSkill.Result.MISS, "so that beat is a miss")
	commander.status.clear()
	cast.set_clock(MoonBeatSkill.beat_end(2))
	assert_true(runner.press_again(0) and cast.result_of(2) == MoonBeatSkill.Result.HIT, "after the stun a press on the beat counts")
	cast.set_clock(3.0)
	await get_tree().process_frame
	runner.tick(0.0)
	assert_true(not runner.is_effect_running(0) and runner.get_cooldown_left(0) <= runner.cooldown_of(data.id) + 0.001 and runner.get_cooldown_left(0) > runner.cooldown_of(data.id) - 0.5,
			"the cooldown is the skill's own, counted from the end of the effect (%f vs %f, running %s)" % [runner.get_cooldown_left(0), runner.cooldown_of(data.id), runner.is_effect_running(0)])
	runner.reset_cooldowns()

	# The commander dies: nothing more goes off.
	var victim := _new_enemy(GRUNT, Vector3(2.0, 0, 0))
	await _settle()
	var cut := TimedSkill.spawn(MoonBeatSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MoonBeatSkill
	cut.set_physics_process(false)
	cut.hold_clock()
	EventBus.commander_died.emit()
	await get_tree().process_frame
	if is_instance_valid(cut):
		cut.set_clock(3.0)
	assert_true((not is_instance_valid(cut) or cut.is_queued_for_deletion()) and _hp_lost(victim) == 0, "a dead commander ends the cast with no wave")
	victim.queue_free()
	await _settle()

	# The picture: the ring, the line, the pips and the wave edge are the skill's own.
	var feel := SkillFeelFx.new()
	add_child(feel)
	var drawn := TimedSkill.spawn(MoonBeatSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MoonBeatSkill
	drawn.set_physics_process(false)
	drawn.hold_clock()
	var fx := MoonBeatFx.new()
	add_child(fx)
	fx.setup(drawn, feel, RewardConfig.Tier.B, 1.0)
	drawn.set_clock(0.3)
	await _settle()
	assert_true(is_equal_approx(float(ShaderParams.get_param(fx._ground, &"ring")), MoonBeatSkill.ring_radius_at(0.3))
			and is_equal_approx(float(ShaderParams.get_param(fx._ground, &"target")), 1.0), "the ring is at the skill's distance and the line at 1 m (%s %s)" % [ShaderParams.get_param(fx._ground, &"ring"), ShaderParams.get_param(fx._ground, &"target")])
	assert_true(float(ShaderParams.get_param(fx._ground, &"counting")) == 0.0, "the line is thin outside the window")
	drawn.set_clock(big - 0.11)
	await _settle()
	assert_true(float(ShaderParams.get_param(fx._ground, &"counting")) == 1.0, "the line is thick while a press counts")
	drawn.set_clock(big - 0.03)
	drawn.repress()
	drawn.set_clock(big - 0.03)
	await _settle()
	var pips: Vector3 = ShaderParams.get_param(fx._ground, &"pips")
	assert_true(float(ShaderParams.get_param(fx._ground, &"counting")) == 0.0 and pips == Vector3(1, 0, 0), "after the beat took its press the line is thin again and the first pip shows a hit")
	var layers := _live_sprites(fx._sprites, SkillSprites.KIND_RING).filter(func(p: Dictionary) -> bool: return absf(float(p.size) * MoonBeatFx.WAVE_EDGE * 0.5 - 6.0) < 0.001)
	assert_true(layers.size() == 2 and (layers[1].color as Color).v >= (layers[0].color as Color).v - 0.001
			and float(layers[0].life) != float(layers[1].life), "a wave on the beat is two layers, both ending on the 6 m radius, the second brighter")
	drawn.set_clock(MoonBeatSkill.window_end(1) + 0.01)
	await _settle()
	pips = ShaderParams.get_param(fx._ground, &"pips")
	layers = _live_sprites(fx._sprites, SkillSprites.KIND_RING).filter(func(p: Dictionary) -> bool: return absf(float(p.size) * MoonBeatFx.WAVE_EDGE * 0.5 - small_radius) < 0.001)
	assert_true(pips == Vector3(1, 2, 0) and layers.size() == 1 and (layers[0].color as Color).a < 1.0, "a miss shows its pip and one dim layer ending on 3.5 m")
	drawn.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await TimeManager.wait_game(1.0)
	assert_true(not is_instance_valid(fx) or fx.is_queued_for_deletion(), "a cut cast takes the picture away and it frees itself")
	feel.free()
	commander.free()


## A soul left by the commander where it stands.
func _swap_cast(data: SkillData, commander: Node3D, level := 1) -> SoulSwapSkill:
	var effect := TimedSkill.spawn(SoulSwapSkill.new(), commander, data, level, 1.0, commander.global_position, true) as SoulSwapSkill
	effect.set_physics_process(false)
	return effect


## An invisible wall on the world layer, size metres across, centred on at.
func _swap_wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.add_child(shape)
	add_child(wall)
	wall.global_position = at + Vector3.UP * size.y * 0.5
	return wall


## Presses the key again with the commander at where, then steps the skill once.
func _swap_press(effect: SoulSwapSkill, commander: Node3D, where: Vector3) -> void:
	commander.global_position = where
	effect.repress()
	effect.tick(0.016)


func test_soul_swap() -> void:
	print("\n[GROUP 11o] Soul Swap")
	var data := _skill("soul_swap")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"soul_swap") == RewardConfig.Tier.A, "the skill file is single tier, valid, known and on the A tier")
	assert_true(data.get_value(&"damage", 1) == 400.0 and data.get_value(&"damage", 2) == 520.0 and data.get_value(&"damage", 3) == 640.0
			and data.get_value(&"soul_damage", 1) == 150.0 and data.get_value(&"soul_damage", 2) == 195.0 and data.get_value(&"soul_damage", 3) == 240.0
			and data.get_value(&"width", 1) == 2.0 and data.get_value(&"radius", 1) == 3.0 and data.get_value(&"duration", 1) == 5.0
			and data.damage_type == Enums.DamageType.MAGIC, "400, 520, 640 percent on the line and 150, 195, 240 on the soul, 2 m wide, 3 m burst, 5 s, magic damage")
	assert_true(commander_scene_instants().has(&"soul_swap"), "it has no cast clip, so it is an instant skill")
	var commander := _new_commander()
	var field := Vector3(120, 0, -120)
	commander.global_position = field
	commander.aim_dir = Vector3.RIGHT
	var line_hit := DamageInfo.skill_hit(400.0, 1.0, data.damage_type, commander, Vector3.RIGHT).amount
	var soul_hit := DamageInfo.skill_hit(150.0, 1.0, data.damage_type, commander, Vector3.RIGHT).amount
	var on_line := _new_enemy(GRUNT, field + Vector3(4.0, 0, 0))
	var both := _new_enemy(GRUNT, field + Vector3(1.5, 0, 0))
	var circle_only := _new_enemy(GRUNT, field + Vector3(0, 0, -2.5))
	var side_in := _new_enemy(GRUNT, field + Vector3(5.0, 0, 0.9))
	var edge_in := _new_enemy(GRUNT, field + Vector3(7.0, 0, 1.3))
	var side_out := _new_enemy(GRUNT, field + Vector3(6.0, 0, -1.5))
	var behind_soul := _new_enemy(GRUNT, field + Vector3(-4.0, 0, 0))
	var behind_start := _new_enemy(GRUNT, field + Vector3(12.0, 0, 0))
	var crowd: Array[Enemy] = [on_line, both, circle_only, side_in, edge_in, side_out, behind_soul, behind_start]
	await _settle()
	var moments: Array[StringName] = []
	var moment_listener := func(id: StringName, moment: StringName, _point: Vector3) -> void:
		if id == &"soul_swap":
			moments.append(moment)
	EventBus.skill_moment.connect(moment_listener)
	var dodges := [0]
	var on_dodge := func(_origin: Vector3, _direction: Vector3) -> void: dodges[0] += 1
	EventBus.commander_dodged.connect(on_dodge)
	var towns := [0]
	var on_town := func(_inside: bool) -> void: towns[0] += 1
	EventBus.town_state_changed.connect(on_town)

	# The first press leaves the soul where the commander stands and takes nothing from anyone.
	var effect := _swap_cast(data, commander)
	assert_true(effect.effect_length() == 5.0 and effect.cooldown_from_end() and effect.ends_with_commander() and effect.accepts_repress()
			and effect.soul_point() == field and effect.is_open(), "5 s of effect, the cooldown counts from its end, the node goes with the commander, a second press is taken")
	effect.tick(1.0)
	assert_true(is_equal_approx(effect.time_left(), 4.0) and crowd.all(func(e: Enemy) -> bool: return e.health.hp == e.health.max_hp)
			and moments.is_empty(), "the soul stands and nobody takes damage before the second press")
	var swaps: Array = []
	effect.swapped.connect(func(from: Vector3, to: Vector3, landing: Vector3, moved: bool) -> void: swaps.append([from, to, landing, moved]))
	var bursts: Array = []
	effect.soul_burst.connect(func(point: Vector3, weak: bool) -> void: bursts.append([point, weak]))

	# The second press: asked at once, done in the next step, the commander lands exactly on the soul.
	var away := field + Vector3(8.0, 0, 0)
	commander.global_position = away
	effect.repress()
	assert_true(commander.global_position == away and moments.is_empty() and not effect.accepts_repress(),
			"the press only asks: nothing moves or hurts until the next physics step, and a third press is not taken")
	effect.tick(0.016)
	assert_true(commander.global_position.is_equal_approx(field), "the commander is moved exactly to the soul (%s)" % [commander.global_position])
	assert_true(swaps.size() == 1 and swaps[0][0] == away and swaps[0][1] == field and swaps[0][2].is_equal_approx(field) and swaps[0][3]
			and bursts.size() == 1 and bursts[0][0] == field and not bursts[0][1], "the move and the burst are told once, the burst not weak")
	assert_true(_hp_lost(on_line) == line_hit and _hp_lost(side_in) == line_hit and _hp_lost(edge_in) == line_hit,
			"an enemy on the line takes the line's damage once (%d %d %d vs %d)" % [_hp_lost(on_line), _hp_lost(side_in), _hp_lost(edge_in), line_hit])
	assert_true(_hp_lost(both) == line_hit + soul_hit, "an enemy on the line and in the circle takes both, each once (%d vs %d)" % [_hp_lost(both), line_hit + soul_hit])
	assert_true(_hp_lost(circle_only) == soul_hit, "an enemy only in the circle takes the soul's burst (%d vs %d)" % [_hp_lost(circle_only), soul_hit])
	assert_true(_hp_lost(side_out) == 0 and _hp_lost(behind_soul) == 0 and _hp_lost(behind_start) == 0,
			"1.1 m beside the line plus its hurt box, behind the soul and behind the start are not hit")
	assert_true(on_line.global_position == field + Vector3(4.0, 0, 0) and on_line._nudge_timer <= 0.0 and on_line.slow_timer <= 0.0 and on_line.poise_break_timer <= 0.0
			and both.global_position == field + Vector3(1.5, 0, 0), "no enemy is moved, slowed or stunned")
	assert_true(moments == [&"swap", &"burst"] and dodges[0] == 0 and towns[0] == 0,
			"the sound hears the swap and the burst; no dodge or town change was announced (%s)" % [moments])
	assert_true(effect.is_queued_for_deletion() and not effect.is_open(), "the soul is gone after the burst")
	effect.free()
	for enemy in crowd:
		enemy.health.hp = enemy.health.max_hp

	# Level 3 numbers.
	var line3 := DamageInfo.skill_hit(640.0, 1.0, data.damage_type, commander, Vector3.RIGHT).amount
	var soul3 := DamageInfo.skill_hit(240.0, 1.0, data.damage_type, commander, Vector3.RIGHT).amount
	commander.global_position = field
	effect = _swap_cast(data, commander, 3)
	_swap_press(effect, commander, away)
	assert_true(_hp_lost(both) == line3 + soul3 and _hp_lost(on_line) == line3 and _hp_lost(circle_only) == soul3,
			"level 3 hits for 640 on the line and 240 on the soul (%d %d %d)" % [_hp_lost(both), _hp_lost(on_line), _hp_lost(circle_only)])
	effect.free()
	for enemy in crowd:
		enemy.health.hp = enemy.health.max_hp

	# The string: 14.9 m holds, 15.0 holds, 15.1 m snaps with no move and only the soul bursts, at once.
	for case: Array in [[14.9, true], [15.0, true], [15.1, false]]:
		commander.global_position = field
		effect = _swap_cast(data, commander)
		var far_at := field + Vector3(float(case[0]), 0, 0)
		var held: bool = case[1]
		effect.tick(0.5)
		commander.global_position = far_at
		effect.tick(0.016)
		assert_true(effect.is_queued_for_deletion() == not held, "%.1f m from the soul the string %s" % [float(case[0]), "holds" if held else "snaps at once, with no press"])
		if held:
			effect.repress()
			effect.tick(0.016)
			assert_true(commander.global_position.is_equal_approx(field), "%.1f m: the press takes the commander to the soul" % float(case[0]))
		else:
			assert_true(commander.global_position == far_at and _hp_lost(circle_only) == soul_hit and _hp_lost(on_line) == 0 and _hp_lost(both) == soul_hit,
					"15.1 m: no move, no line, the soul bursts alone (%d %d %d)" % [_hp_lost(circle_only), _hp_lost(on_line), _hp_lost(both)])
		effect.free()
		for enemy in crowd:
			enemy.health.hp = enemy.health.max_hp

	# A press that arrives when the commander has gone past 15 m in the same step is a snap, not a move.
	commander.global_position = field
	effect = _swap_cast(data, commander)
	bursts.clear()
	effect.soul_burst.connect(func(point: Vector3, weak: bool) -> void: bursts.append([point, weak]))
	_swap_press(effect, commander, field + Vector3(20.0, 0, 0))
	assert_true(commander.global_position == field + Vector3(20.0, 0, 0) and bursts.size() == 1 and bursts[0][1] and _hp_lost(on_line) == 0,
			"a press past 15 m does not move the commander: only the weak soul burst")
	effect.free()
	for enemy in crowd:
		enemy.health.hp = enemy.health.max_hp

	# The time running out snaps the string: no move, a weak soul burst; a press just before it still counts.
	commander.global_position = field
	effect = _swap_cast(data, commander)
	bursts.clear()
	effect.soul_burst.connect(func(point: Vector3, weak: bool) -> void: bursts.append([point, weak]))
	effect.tick(4.99)
	assert_true(not effect.is_queued_for_deletion() and bursts.is_empty() and effect.is_open(), "4.99 s: the soul still stands")
	commander.global_position = away
	effect.tick(0.02)
	assert_true(effect.is_queued_for_deletion() and bursts.size() == 1 and bursts[0][1] and commander.global_position == away
			and _hp_lost(circle_only) == soul_hit and _hp_lost(on_line) == 0, "5 s: the soul bursts alone and weak, the commander stays")
	assert_true(not effect.accepts_repress(), "a press after the end is not taken")
	effect.free()
	for enemy in crowd:
		enemy.health.hp = enemy.health.max_hp
	commander.global_position = field
	effect = _swap_cast(data, commander)
	effect.tick(4.99)
	commander.global_position = away
	effect.repress()
	effect.tick(0.02)
	assert_true(commander.global_position.is_equal_approx(field) and _hp_lost(on_line) == line_hit, "a press at 4.99 s is taken in the step that also ends the time")
	effect.free()
	for enemy in crowd:
		enemy.health.hp = enemy.health.max_hp

	# Going into or out of the Hazard room between the presses ends the string, whatever the distance.
	commander.global_position = field
	effect = _swap_cast(data, commander)
	commander.hazard_trial_state._in_room = true
	commander.global_position = field + Vector3(3.0, 0, 0)
	effect.tick(0.016)
	assert_true(effect.is_queued_for_deletion() and commander.global_position == field + Vector3(3.0, 0, 0) and _hp_lost(circle_only) == soul_hit,
			"entering the room 3 m away snaps the string: only the soul bursts")
	commander.hazard_trial_state._in_room = false
	effect.free()
	for enemy in crowd:
		enemy.health.hp = enemy.health.max_hp

	# The landing spot: the soul's place when it is free, else the nearest free spot within 2 m, at the soul's height.
	commander.global_position = field
	var pillar := _swap_wall(field, Vector3(1.5, 2.0, 1.5))
	await _settle()
	effect = _swap_cast(data, commander)
	_swap_press(effect, commander, away)
	var gap := Vector2(commander.global_position.x - field.x, commander.global_position.z - field.z).length()
	assert_true(is_equal_approx(gap, 1.5) and commander.global_position.y == field.y,
			"a wall on the soul's place sends the commander to the nearest free spot, 1.5 m off, at the same height (%.2f m)" % gap)
	assert_true(_hp_lost(both) == line_hit + soul_hit, "the bursts still centre on the soul")
	effect.free()
	pillar.free()
	for enemy in crowd:
		enemy.health.hp = enemy.health.max_hp
	commander.global_position = field
	var block := _swap_wall(field, Vector3(10.0, 2.0, 10.0))
	await _settle()
	effect = _swap_cast(data, commander)
	moments.clear()
	swaps.clear()
	effect.swapped.connect(func(from: Vector3, to: Vector3, landing: Vector3, moved: bool) -> void: swaps.append([from, to, landing, moved]))
	_swap_press(effect, commander, away)
	assert_true(commander.global_position == away and swaps.size() == 1 and not swaps[0][3], "no free spot within 2 m: the commander does not move")
	assert_true(_hp_lost(on_line) == line_hit and _hp_lost(circle_only) == soul_hit and _hp_lost(both) == line_hit + soul_hit and moments == [&"swap", &"burst"],
			"both bursts still happen with no move")
	effect.free()
	block.free()
	for enemy in crowd:
		enemy.health.hp = enemy.health.max_hp

	# An enemy standing on the soul's place counts as taking it.
	var squatter := _new_enemy(GRUNT, field)
	await _settle()
	commander.global_position = field
	effect = _swap_cast(data, commander)
	_swap_press(effect, commander, away)
	var from_squatter := Vector2(commander.global_position.x - field.x, commander.global_position.z - field.z).length()
	assert_true(from_squatter >= 0.8 and from_squatter <= 2.0 and squatter.global_position == field,
			"an enemy on the soul's place keeps it: the commander lands 0.8 to 2 m off (%.2f m)" % from_squatter)
	effect.free()
	squatter.free()
	for enemy in crowd:
		enemy.health.hp = enemy.health.max_hp

	# The move is no dodge and gives no i-frames; it clears what was pushing the commander.
	commander.global_position = field
	effect = _swap_cast(data, commander)
	commander.is_dodging = true
	commander._dodge_timer = 0.2
	commander._knockback_velocity = Vector3(5, 0, 0)
	commander._pull_velocity = Vector3(2, 0, 0)
	commander._shift_timer = 0.1
	commander.velocity = Vector3(4, 0, 0)
	_swap_press(effect, commander, away)
	assert_true(not commander.is_dodging and not commander.has_iframe() and commander._knockback_velocity == Vector3.ZERO
			and commander._pull_velocity == Vector3.ZERO and commander._shift_timer <= 0.0 and commander.velocity == Vector3.ZERO,
			"the dodge ends with no i-frames, and the knockback, pull, step and speed are cleared")
	assert_true(dodges[0] == 0, "no dodge was announced")
	effect.free()
	for enemy in crowd:
		enemy.health.hp = enemy.health.max_hp

	# Death or Commander mode before the second press: the soul fades, nothing bursts, nobody is moved.
	for cut: String in ["death", "town"]:
		commander.global_position = field
		effect = _swap_cast(data, commander)
		moments.clear()
		effect.tick(1.0)
		if cut == "death":
			EventBus.commander_died.emit()
		else:
			EventBus.town_state_changed.emit(true)
		commander.global_position = away
		effect.repress()
		effect.tick(0.016)
		assert_true(effect.is_queued_for_deletion() and commander.global_position == away and moments.is_empty()
				and crowd.all(func(e: Enemy) -> bool: return e.health.hp == e.health.max_hp),
				"%s before the second press: the soul fades, nothing bursts, nobody is moved" % cut)
		effect.free()

	# Moon Stride does not count the jump.
	commander.global_position = field
	var soul := _swap_cast(data, commander)
	commander.global_position = field + Vector3(10.0, 0, 0)
	var moon := _moon_cast(_skill("moon_stride"), commander)
	Input.action_press(&"move_up")
	_moon_walk(moon, commander, 1.0, 0.2)
	var before := moon.charge_metres()
	_swap_press(soul, commander, field + Vector3(11.0, 0, 0))
	moon.tick(0.016)
	assert_true(before > 0.9 and commander.global_position.is_equal_approx(field) and moon.charge_metres() == before,
			"a 11 m jump adds nothing to the moon of Moon Stride, which keeps the metre walked before it (%.3f m)" % moon.charge_metres())
	Input.action_release(&"move_up")
	moon.free()
	soul.free()

	# The picture follows the skill and frees everything when it is over, with a burst or without one.
	commander.global_position = field
	effect = _swap_cast(data, commander)
	var fx := SoulSwapFx.new()
	add_child(fx)
	fx.setup(effect, null, RewardConfig.Tier.A, 1.0)
	fx.set_process(false)
	fx._process(0.1)
	assert_true(fx.has_soul() and not fx.shows_string(), "the soul stands, and no string shows while the commander is on it")
	commander.global_position = away
	fx._process(0.1)
	assert_true(fx.shows_string(), "a string shows once the commander has walked off")
	effect.repress()
	effect.tick(0.016)
	assert_true(not fx.has_soul() and fx.has_old_shape() and fx.shows_string(), "the second press: the soul goes, the dim shape stays where the commander left, the band shows")
	for i in 12:
		fx._process(0.1)
	assert_true(not fx.has_old_shape() and not fx.shows_string() and fx.is_queued_for_deletion(), "everything is freed after the bursts have played out")
	effect.free()
	fx.free()
	commander.global_position = field
	effect = _swap_cast(data, commander)
	fx = SoulSwapFx.new()
	add_child(fx)
	fx.setup(effect, null, RewardConfig.Tier.A, 1.0)
	fx.set_process(false)
	fx._process(0.5)
	EventBus.commander_died.emit()
	for i in 15:
		fx._process(0.1)
	assert_true(not fx.has_soul() and not fx.shows_string() and fx.is_queued_for_deletion(), "a skill cut with no burst fades the soul out and frees the picture")
	effect.free()
	fx.free()

	# Through the skill runner: the key, then the key again; the cooldown counts from the end.
	var runner: SkillRunner = commander.skill_runner
	runner.catalog = [data]
	runner.set_skill_level(data.id, 1)
	commander.global_position = field
	commander._try_skill(0)
	var cooldown := runner.cooldown_of(data.id)
	assert_true(runner.get_cooldown_left(0) > cooldown + 4.0, "the cooldown holds the 5 s of the effect on top of its own while the soul stands")
	commander.global_position = away
	assert_true(runner.press_again(0), "the second press of the key reaches the soul on cooldown")
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(commander.global_position.is_equal_approx(field), "the next physics step moved the commander to the soul (%s)" % [commander.global_position])
	assert_true(runner.get_cooldown_left(0) > 0.0 and runner.get_cooldown_left(0) <= cooldown + 0.01,
			"the cooldown is its own %.1f s from the end (%.2f s left)" % [cooldown, runner.get_cooldown_left(0)])
	assert_true(not runner.press_again(0), "the soul is gone, so no press is taken")
	EventBus.skill_moment.disconnect(moment_listener)
	EventBus.commander_dodged.disconnect(on_dodge)
	EventBus.town_state_changed.disconnect(on_town)
	for node: Node in [commander] + crowd:
		node.free()



## A commander on its own patch of the field with Star Chart in slot 0, Moon Beat in slot 1 and Chain Bolt in slot 2.
## The runner's own process is off, so the stars age only when a test ticks it.
func _chart_commander(level := 1) -> CharacterBody3D:
	var commander := _new_commander()
	commander.global_position = CHART_FIELD
	var runner: SkillRunner = commander.skill_runner
	runner.set_physics_process(false)
	runner.set_skill_level(&"star_chart", level)
	runner.set_skill_level(&"moon_beat", 1)
	runner.set_skill_level(&"chain_bolt", 1)
	return commander


## Presses Star Chart with a star at each of stars (offsets from the field) and returns the skill the press made.
func _chart_press(commander: CharacterBody3D, stars: Array[Vector3]) -> StarChartSkill:
	var runner: SkillRunner = commander.skill_runner
	for offset in stars:
		runner._recorder.add_star(CHART_FIELD + offset)
	runner.reset_cooldowns()
	var used := runner.activate(0)
	assert_true(used != null, "the press of Star Chart was taken")
	var effect := runner._effects.get(&"star_chart") as StarChartSkill
	if effect != null:
		effect.set_physics_process(false)
	return effect


func _chart_hit(commander: Node3D, data: SkillData, level: int, stars: int) -> int:
	var percent := data.get_value(&"damage", level) + float(stars) * data.get_value(&"star_damage", level)
	return DamageInfo.skill_hit(percent, 1.0, data.damage_type, commander, Vector3.FORWARD).amount


## Metres across a polygon at its narrowest.
func _outline_width(outline: PackedVector2Array) -> float:
	var points: Array[Vector2] = []
	for point in outline:
		points.append(point)
	return StarChartSkill.min_width(StarChartSkill.convex_hull(points))


func _outline_area(outline: PackedVector2Array) -> float:
	var area := 0.0
	for i in outline.size():
		area += outline[i].cross(outline[(i + 1) % outline.size()])
	return area * 0.5


func _outline_convex(outline: PackedVector2Array) -> bool:
	for i in outline.size():
		var turn := (outline[(i + 1) % outline.size()] - outline[i]).cross(outline[(i + 2) % outline.size()] - outline[(i + 1) % outline.size()])
		if turn < -0.0001:
			return false
	return true


func _outline_has(outline: PackedVector2Array, point: Vector3) -> bool:
	for i in outline.size():
		var side := (outline[(i + 1) % outline.size()] - outline[i]).cross(Vector2(point.x, point.z) - outline[i])
		if side < -0.0001:
			return false
	return true


func test_star_chart() -> void:
	print("\n[GROUP 11p] Star Chart")
	var data := _skill("star_chart")
	assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
			and SkillRunner.REWARD_CONFIG.tier_of(&"star_chart") == RewardConfig.Tier.S, "the skill file is single tier, valid, known and on the S tier")
	assert_true(data.get_value(&"damage", 1) == 460.0 and data.get_value(&"damage", 2) == 600.0 and data.get_value(&"damage", 3) == 735.0
			and data.get_value(&"star_damage", 1) == 80.0 and data.get_value(&"star_damage", 2) == 104.0 and data.get_value(&"star_damage", 3) == 128.0
			and data.get_value(&"radius", 1) == 3.0 and data.damage_type == Enums.DamageType.MAGIC,
			"460, 600, 735 percent and 80, 104, 128 for each star, a 3 m circle, magic damage")
	assert_true(commander_scene_instants().has(&"star_chart"), "it has no cast clip, so it is an instant skill")
	assert_true(StarChartRecorder.MAX_STARS == 4 and StarChartRecorder.STAR_TIME == 8.0 and StarChartRecorder.REACH == 15.0
			and StarChartSkill.BURST_DELAY == 0.6 and StarChartSkill.GROW == 1.0 and StarChartSkill.BAND_WIDTH == 3.0,
			"4 stars, 8 s, 15 m, a burst after 0.6 s, grown by 1 m, a band 3 m wide")

	test_star_chart_outline()
	test_star_chart_recorder()
	await test_star_chart_runner()
	await test_star_chart_cast(data)


## The outline: one function for the logic, the picture and these cases.
func test_star_chart_outline() -> void:
	print("  -- outline")
	var origin := Vector3(10.0, 2.0, -4.0)
	var lone := StarChartSkill.outline([origin], 3.0)
	var ring_ok := lone.size() == StarChartSkill.CIRCLE_SEGMENTS
	for point in lone:
		ring_ok = ring_ok and is_equal_approx(point.distance_to(Vector2(origin.x, origin.z)), 3.0)
	assert_true(ring_ok and _outline_convex(lone), "no star: a circle of radius 3 round the commander")
	var grown := StarChartSkill.outline([origin], 4.5)
	assert_true(is_equal_approx(grown[0].distance_to(Vector2(origin.x, origin.z)), 4.5), "the radius of the card makes the circle larger")

	var band := StarChartSkill.outline([origin, origin + Vector3(10.0, 0.0, 0.0)], 3.0)
	assert_true(band.size() == 4 and is_equal_approx(absf(_outline_area(band)), 30.0) and is_equal_approx(_outline_width(band), 3.0)
			and _outline_has(band, origin) and _outline_has(band, origin + Vector3(10.0, 0.0, 0.0)) and _outline_convex(band),
			"one star: a band 3 m wide from the commander to the star (area %f)" % _outline_area(band))

	var triangle := StarChartSkill.outline([origin, origin + Vector3(8.0, 0.0, 0.0), origin + Vector3(0.0, 0.0, 8.0)], 3.0)
	var expected_area := 32.0 + 8.0 * 2.0 + 8.0 * sqrt(2.0) + PI
	assert_true(absf(_outline_area(triangle) - expected_area) < 0.9 and _outline_convex(triangle),
			"two stars: the hull grown by 1 m (area %f vs %f)" % [_outline_area(triangle), expected_area])

	var line := StarChartSkill.outline([origin, origin + Vector3(5.0, 0.0, 0.0), origin + Vector3(10.0, 0.0, 0.0)], 3.0)
	assert_true(_outline_width(line) > 2.99 and _outline_has(line, origin + Vector3(5.0, 0.0, 0.0)) and _outline_convex(line),
			"corners in a line: at least 3 m wide (%f)" % _outline_width(line))
	var almost := StarChartSkill.outline([origin, origin + Vector3(5.0, 0.0, 0.2), origin + Vector3(10.0, 0.0, 0.0)], 3.0)
	assert_true(_outline_width(almost) > 2.99 and _outline_convex(almost), "corners almost in a line: still at least 3 m wide (%f)" % _outline_width(almost))
	var wide := StarChartSkill.outline([origin, origin + Vector3(6.0, 0.0, 0.0), origin + Vector3(6.0, 0.0, 6.0), origin + Vector3(0.0, 0.0, 6.0), origin + Vector3(-4.0, 0.0, 3.0)], 3.0)
	var holds_all := true
	for corner: Vector3 in [origin, origin + Vector3(6.0, 0.0, 0.0), origin + Vector3(6.0, 0.0, 6.0), origin + Vector3(0.0, 0.0, 6.0), origin + Vector3(-4.0, 0.0, 3.0)]:
		holds_all = holds_all and _outline_has(wide, corner)
	assert_true(holds_all and _outline_convex(wide) and _outline_width(wide) > 6.0, "four stars: every corner inside a convex area")

	var same_as_commander := StarChartSkill.outline([origin, origin + Vector3(0.2, 0.0, 0.1)], 3.0)
	assert_true(same_as_commander == lone, "a star at the commander's feet falls back to the circle")
	var same_star := StarChartSkill.outline([origin, origin + Vector3(10.0, 0.0, 0.0), origin + Vector3(10.2, 0.0, 0.1)], 3.0)
	assert_true(same_star == band, "two stars at one place count as one: the band")
	var same_star_far := StarChartSkill.outline([origin, origin + Vector3(8.0, 0.0, 0.0), origin + Vector3(0.0, 0.0, 8.0), origin + Vector3(8.2, 0.0, 0.1)], 3.0)
	assert_true(same_star_far == triangle, "a repeated corner does not change the hull")
	assert_true(StarChartSkill.outline([], 3.0).is_empty(), "no corner at all: no outline")

	var order := StarChartSkill.path_order([origin, origin + Vector3(8.0, 0.0, 0.0), origin + Vector3(0.0, 0.0, 8.0), origin + Vector3(8.3, 0.0, 0.0)])
	assert_true(order.size() == 3 and order[0] == origin, "the lines start at the commander and visit every distinct corner once")


func test_star_chart_recorder() -> void:
	print("  -- recorder")
	var recorder := StarChartRecorder.new()
	add_child(recorder)
	EventBus.skill_cast.emit(&"whirlwind", 0, 1, Vector3(1.0, 0.0, 0.0), 4.0)
	EventBus.skill_cast.emit(&"firebomb", 1, 1, Vector3(5.0, 0.0, 2.0), 3.0)
	assert_true(recorder.count() == 2 and recorder.points()[1] == Vector3(5.0, 0.0, 2.0), "every cast leaves a star at the origin it reports")
	EventBus.skill_cast.emit(&"star_chart", 2, 1, Vector3(9.0, 0.0, 9.0), 3.0)
	assert_true(recorder.count() == 2, "Star Chart's own cast leaves none")
	recorder.tick(7.9)
	assert_true(recorder.count() == 2, "a star waits 8 s")
	recorder.tick(0.2)
	assert_true(recorder.count() == 0, "and is gone after that")
	var changes := [0]
	recorder.stars_changed.connect(func() -> void: changes[0] += 1)
	for i in 5:
		EventBus.skill_cast.emit(&"whirlwind", 0, 1, Vector3(float(i), 0.0, 0.0), 4.0)
	assert_true(recorder.count() == 4 and recorder.points()[0] == Vector3(1.0, 0.0, 0.0) and recorder.points()[3] == Vector3(4.0, 0.0, 0.0),
			"at most 4 stars: the fifth pushes out the oldest")
	assert_true(changes[0] == 5, "each change is announced")
	recorder.clear()
	recorder.add_star(Vector3(3.0, 40.0, 4.0))
	recorder.add_star(Vector3(14.9, 0.0, 0.0))
	recorder.add_star(Vector3(15.1, 0.0, 0.0))
	assert_true(recorder.count_in_reach(Vector3.ZERO) == 2, "reach is measured on the ground plane, 15 m")
	var taken := recorder.take_in_reach(Vector3.ZERO)
	assert_true(taken.size() == 2 and taken[0] == Vector3(3.0, 40.0, 4.0) and recorder.count() == 1 and recorder.points()[0] == Vector3(15.1, 0.0, 0.0),
			"the stars in reach are taken, the farther one stays")
	assert_true(recorder.take_in_reach(Vector3(30.0, 0.0, 0.0)).size() == 1 and recorder.count() == 0, "a star out of reach once is taken from closer by")
	recorder.add_star(Vector3(INF, 0.0, 0.0))
	assert_true(recorder.count() == 0, "a place that is not a point leaves no star")

	# Everything that drops the stars.
	var drops: Array[Callable] = [
		func() -> void: EventBus.run_started.emit(),
		func() -> void: EventBus.commander_died.emit(),
		func() -> void: EventBus.town_state_changed.emit(true),
		func() -> void: EventBus.hazard_trial_entered.emit(1, []),
		func() -> void: EventBus.hazard_trial_exited.emit(&"BOSS_DIED", 0, 0, 0.0, 0),
	]
	for drop in drops:
		recorder.add_star(Vector3(1.0, 0.0, 0.0))
		drop.call()
		assert_true(recorder.count() == 0, "the stars are dropped (%d)" % drops.find(drop))
	recorder.add_star(Vector3(1.0, 0.0, 0.0))
	EventBus.town_state_changed.emit(false)
	assert_true(recorder.count() == 1, "leaving the town keeps them")
	recorder.free()
	EventBus.skill_cast.emit(&"whirlwind", 0, 1, Vector3.ZERO, 4.0)


func test_star_chart_runner() -> void:
	print("  -- runner")
	var commander := _chart_commander()
	var runner: SkillRunner = commander.skill_runner
	assert_true(runner._recorder != null and runner.get_tree().get_nodes_in_group(&"star_chart_recorder").size() >= 1, "the recorder exists while the skill sits in a slot")
	var charges: Array = []
	var on_charges := func(skill_id: StringName, count: int, most: int) -> void:
		charges.append([skill_id, count, most])
	EventBus.skill_charges_changed.connect(on_charges)

	# What leaves a star, and where.
	var casts: Array = []
	var on_cast := func(skill_id: StringName, _slot: int, _level: int, origin: Vector3, _radius: float) -> void:
		casts.append([skill_id, origin])
	EventBus.skill_cast.connect(on_cast)
	assert_true(runner.activate(1) != null and runner._recorder.count() == 1 and runner._recorder.points()[0] == CHART_FIELD,
			"a skill around the commander leaves a star at its feet")
	var effect := runner._effects.get(&"moon_beat") as TimedSkill
	if effect != null:
		effect.set_physics_process(false)
	runner.press_again(1)
	assert_true(runner._recorder.count() == 1, "a second press of the key leaves no extra star")
	assert_true(runner.activate(1) == null and runner._recorder.count() == 1, "a cast the runner refuses leaves none")
	assert_true(charges.size() > 0 and charges[-1] == [&"star_chart", 1, 4], "the HUD is told how many stars are in reach (%s)" % [charges])
	commander.aim_point = CHART_FIELD + Vector3(5.0, 0.0, 0.0)
	assert_true(runner.activate(2) != null and runner._recorder.count() == 2 and runner._recorder.points()[1].is_equal_approx(CHART_FIELD + Vector3(5.0, 0.0, 0.0)),
			"a skill thrown at a spot leaves its star at that spot")
	assert_true(casts[-1][1].is_equal_approx(CHART_FIELD + Vector3(5.0, 0.0, 0.0)), "and reports that spot as its origin")
	commander.aim_point = Vector3.INF
	var before: int = runner._recorder.count()
	runner.reset_cooldowns()
	assert_true(runner.activate(0) != null, "Star Chart is cast")
	assert_true(runner._recorder.count() == 0 and casts[-1][0] == &"star_chart", "it uses the stars up and leaves none of its own")
	var cooling := runner.get_cooldown_left(0)
	assert_true(cooling > 0.0 and is_equal_approx(cooling, runner.cooldown_of(&"star_chart")), "the cooldown counts from the cast")
	EventBus.skill_cast.emit(&"whirlwind", 1, 1, CHART_FIELD + Vector3(2.0, 0.0, 0.0), 4.0)
	assert_true(runner.get_cooldown_left(0) > 0.0 and runner._recorder.count() == 1, "stars are recorded during Star Chart's cooldown (%d before)" % before)
	var first_effect := runner._effects.get(&"star_chart") as TimedSkill
	if first_effect != null:
		first_effect.queue_free()
	await get_tree().process_frame

	# The stars in reach are told to the HUD, and follow the commander's walk.
	charges.clear()
	commander.global_position = CHART_FIELD + Vector3(40.0, 0.0, 0.0)
	runner.tick(0.0)
	assert_true(charges.size() == 1 and charges[0] == [&"star_chart", 0, 4], "walking out of reach tells the HUD none are in reach")
	commander.global_position = CHART_FIELD

	# Moving the skill to another slot keeps the stars; taking it out drops them.
	var recorder_before := runner._recorder
	runner.set_skill_slot(&"star_chart", 2, 1)
	assert_true(runner._recorder == recorder_before and runner._recorder.count() == 1, "the stars stay when the skill moves to another slot")
	runner.remove_skill(&"star_chart")
	assert_true(runner._recorder == null and recorder_before.is_queued_for_deletion(), "the recorder goes with the skill")
	assert_true(charges[-1] == [&"star_chart", 0, 0], "the HUD is told there is nothing to show")
	await get_tree().process_frame
	runner.set_skill_level(&"star_chart", 1)
	assert_true(runner._recorder != null and runner._recorder != recorder_before and runner._recorder.count() == 0, "put back, it starts with no stars")
	# Time, from the runner's own tick.
	runner._recorder.add_star(CHART_FIELD)
	runner.tick(7.9)
	assert_true(runner._recorder.count() == 1, "the runner ages the stars on game time")
	runner.tick(0.2)
	assert_true(runner._recorder.count() == 0, "a star is gone after 8 s")
	EventBus.skill_cast.disconnect(on_cast)
	EventBus.skill_charges_changed.disconnect(on_charges)
	# A new run takes the slots and the stars away.
	runner._recorder.add_star(CHART_FIELD)
	runner.reset()
	assert_true(runner._recorder == null, "a new run empties the slot, so the recorder goes")
	commander.free()
	await _settle()


func test_star_chart_cast(data: SkillData) -> void:
	print("  -- cast")
	var commander := _chart_commander()
	var runner: SkillRunner = commander.skill_runner
	var base := CHART_FIELD
	var plain := _chart_hit(commander, data, 1, 0)

	# No star: a circle of 3 m, hit once at 0.6 s and not before.
	var inside := _new_enemy(GRUNT, base + Vector3(2.0, 0, 0))
	var rim_in := _new_enemy(GRUNT, base + Vector3(0, 0, -2.9))
	var outside := _new_enemy(GRUNT, base + Vector3(-4.3, 0, 0))
	await _settle()
	var moments: Array[StringName] = []
	var moment_listener := func(id: StringName, moment: StringName, _point: Vector3) -> void:
		if id == &"star_chart":
			moments.append(moment)
	EventBus.skill_moment.connect(moment_listener)
	var effect := _chart_press(commander, [])
	var bursts: Array = []
	effect.burst.connect(func(point: Vector3, hit_points: PackedVector3Array) -> void: bursts.append([point, hit_points.size()]))
	assert_true(not effect.ends_with_commander() and effect.effect_length() == 0.0 and not effect.cooldown_from_end(),
			"the skill is left on the field and the cooldown counts from the cast")
	effect.tick(0.59)
	assert_true(_hp_lost(inside) == 0 and moments.is_empty(), "nothing is hit before 0.6 s")
	effect.tick(0.02)
	assert_true(_hp_lost(inside) == plain and _hp_lost(rim_in) == plain and _hp_lost(outside) == 0,
			"at 0.6 s the circle hits inside and not outside (%d %d %d vs %d)" % [_hp_lost(inside), _hp_lost(rim_in), _hp_lost(outside), plain])
	assert_true(moments == [&"burst"] and bursts.size() == 1 and bursts[0][1] == 2 and effect.star_count() == 0, "one burst, announced once, with the two enemies it hit")
	await get_tree().process_frame
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the skill is over after the burst")
	assert_true(inside.global_position == base + Vector3(2.0, 0, 0) and inside._nudge_timer <= 0.0 and inside.slow_timer <= 0.0 and inside.poise_break_timer <= 0.0,
			"the enemy is not moved, slowed or stunned")
	for gone in [inside, rim_in, outside]:
		gone.queue_free()
	await _settle()

	# One star: a band 3 m wide from the commander to the star.
	var on_band := _new_enemy(GRUNT, base + Vector3(5.0, 0, 1.2))
	var band_end := _new_enemy(GRUNT, base + Vector3(9.5, 0, -1.0))
	var off_band := _new_enemy(GRUNT, base + Vector3(5.0, 0, 3.2))
	var past_star := _new_enemy(GRUNT, base + Vector3(12.5, 0, 0))
	var behind := _new_enemy(GRUNT, base + Vector3(-2.5, 0, 0))
	await _settle()
	effect = _chart_press(commander, [Vector3(10.0, 0.0, 0.0)])
	effect.tick(0.6)
	var one := _chart_hit(commander, data, 1, 1)
	assert_true(effect.star_count() == 1 and _hp_lost(on_band) == one and _hp_lost(band_end) == one and _hp_lost(off_band) == 0
			and _hp_lost(past_star) == 0 and _hp_lost(behind) == 0, "one star: the band is hit, with 80 percent more (%d %d %d %d %d vs %d)" % [
			_hp_lost(on_band), _hp_lost(band_end), _hp_lost(off_band), _hp_lost(past_star), _hp_lost(behind), one])
	assert_true(one > plain, "a star adds damage")
	for gone in [on_band, band_end, off_band, past_star, behind]:
		gone.queue_free()
	await _settle()

	# Two stars: the hull of the three corners grown by 1 m. Inside, on the grown edge, past it.
	var in_hull := _new_enemy(GRUNT, base + Vector3(2.0, 0, 2.0))
	var on_edge := _new_enemy(GRUNT, base + Vector3(4.0 + sqrt(0.5), 0, 4.0 + sqrt(0.5)))
	var near_out := _new_enemy(GRUNT, base + Vector3(5.8, 0, 5.8))
	var low_in := _new_enemy(GRUNT, base + Vector3(4.0, 0, -0.8))
	var low_out := _new_enemy(GRUNT, base + Vector3(4.0, 0, -2.6))
	var corner_out := _new_enemy(GRUNT, base + Vector3(-2.6, 0, -2.6))
	await _settle()
	effect = _chart_press(commander, [Vector3(8.0, 0.0, 0.0), Vector3(0.0, 0.0, 8.0)])
	effect.tick(0.6)
	var two := _chart_hit(commander, data, 1, 2)
	assert_true(effect.star_count() == 2 and _hp_lost(in_hull) == two and _hp_lost(low_in) == two,
			"two stars: inside the hull and in the 1 m it is grown by is hit for 460 plus 2 x 80 (%d %d vs %d)" % [_hp_lost(in_hull), _hp_lost(low_in), two])
	assert_true(_hp_lost(on_edge) == two, "an enemy on the grown edge is hit (%d)" % _hp_lost(on_edge))
	assert_true(_hp_lost(near_out) == 0 and _hp_lost(low_out) == 0 and _hp_lost(corner_out) == 0, "and one past the grown edge is not (%d %d %d)" % [
			_hp_lost(near_out), _hp_lost(low_out), _hp_lost(corner_out)])
	for gone in [in_hull, on_edge, near_out, low_in, low_out, corner_out]:
		gone.queue_free()
	await _settle()

	# Stars in a line: the area is never narrower than 3 m.
	var line_in := _new_enemy(GRUNT, base + Vector3(11.2, 0, 0))
	var line_side := _new_enemy(GRUNT, base + Vector3(5.0, 0, 1.3))
	var line_wide := _new_enemy(GRUNT, base + Vector3(5.0, 0, 3.2))
	var line_far := _new_enemy(GRUNT, base + Vector3(13.8, 0, 0))
	await _settle()
	effect = _chart_press(commander, [Vector3(5.0, 0.0, 0.0), Vector3(10.0, 0.0, 0.0)])
	assert_true(_outline_width(effect.area_outline()) > 2.99, "stars in a line: the area is at least 3 m wide")
	effect.tick(0.6)
	assert_true(_hp_lost(line_in) == two and _hp_lost(line_side) == two and _hp_lost(line_wide) == 0 and _hp_lost(line_far) == 0,
			"the capsule round the line hits what is near it only (%d %d %d %d)" % [_hp_lost(line_in), _hp_lost(line_side), _hp_lost(line_wide), _hp_lost(line_far)])
	for gone in [line_in, line_side, line_wide, line_far]:
		gone.queue_free()
	await _settle()

	# Four stars, then a fifth: only four are used, the oldest was pushed out.
	var middle := _new_enemy(GRUNT, base + Vector3(3.0, 0, 3.0))
	await _settle()
	var recorder: StarChartRecorder = runner._recorder
	recorder.add_star(base + Vector3(30.0, 0.0, 0.0))
	effect = _chart_press(commander, [Vector3(6.0, 0.0, 0.0), Vector3(6.0, 0.0, 6.0), Vector3(0.0, 0.0, 6.0), Vector3(-5.0, 0.0, 3.0)])
	assert_true(effect.star_count() == 4 and recorder.count() == 0, "five stars stood and four were used: the oldest, 30 m away, was pushed out")
	assert_true(not effect.stars.has(base + Vector3(30.0, 0.0, 0.0)), "none of the stars used is the pushed out one")
	effect.tick(0.6)
	var four := _chart_hit(commander, data, 1, 4)
	assert_true(_hp_lost(middle) == four and four > two, "four stars add 4 x 80 percent (%d vs %d)" % [_hp_lost(middle), four])
	middle.queue_free()
	await _settle()

	# Two stars on one spot: both are used up, the area is the band of one.
	var spot_enemy := _new_enemy(GRUNT, base + Vector3(5.0, 0, 1.0))
	await _settle()
	effect = _chart_press(commander, [Vector3(10.0, 0.0, 0.0), Vector3(10.2, 0.0, 0.1)])
	assert_true(effect.star_count() == 2 and effect.area_outline().size() == 4, "two stars on one spot are both used and make one corner")
	effect.tick(0.6)
	assert_true(_hp_lost(spot_enemy) == two, "and both add their damage (%d vs %d)" % [_hp_lost(spot_enemy), two])
	spot_enemy.queue_free()
	await _settle()

	# A star at the commander's feet is the circle, still paying its damage.
	var feet_enemy := _new_enemy(GRUNT, base + Vector3(1.5, 0, 0))
	await _settle()
	effect = _chart_press(commander, [Vector3(0.1, 0.0, 0.0)])
	assert_true(effect.area_outline().size() == StarChartSkill.CIRCLE_SEGMENTS, "a star at the commander's feet leaves the circle")
	effect.tick(0.6)
	assert_true(_hp_lost(feet_enemy) == _chart_hit(commander, data, 1, 1), "and adds its damage")
	feet_enemy.queue_free()
	await _settle()

	# A star out of reach stays, and is used when the commander is near it later.
	var later_enemy := _new_enemy(GRUNT, base + Vector3(2.0, 0, 0))
	await _settle()
	effect = _chart_press(commander, [Vector3(40.0, 0.0, 0.0), Vector3(2.0, 0.0, 2.0)])
	assert_true(effect.star_count() == 1 and recorder.count() == 1 and recorder.points()[0] == base + Vector3(40.0, 0.0, 0.0),
			"a star out of reach is not used and stays")
	effect.tick(0.6)
	commander.global_position = base + Vector3(30.0, 0.0, 0.0)
	runner.reset_cooldowns()
	runner.activate(0)
	effect = runner._effects.get(&"star_chart") as StarChartSkill
	assert_true(effect != null and effect.star_count() == 1 and recorder.count() == 0, "from 10 m away it is in reach and is used later")
	if effect != null:
		effect.set_physics_process(false)
		effect.queue_free()
	commander.global_position = base
	later_enemy.queue_free()
	await _settle()

	# Star time: a star that waited out its 8 s is not used.
	recorder.add_star(base + Vector3(4.0, 0.0, 0.0))
	runner.tick(8.1)
	runner.reset_cooldowns()
	runner.activate(0)
	effect = runner._effects.get(&"star_chart") as StarChartSkill
	assert_true(effect != null and effect.star_count() == 0, "an expired star is not used")
	if effect != null:
		effect.set_physics_process(false)
		effect.queue_free()
	await get_tree().process_frame

	# The area is fixed at the press: the commander walks away, and the burst still lands where it was pressed.
	var stay := _new_enemy(GRUNT, base + Vector3(1.0, 0, 0))
	var follow := _new_enemy(GRUNT, base + Vector3(31.0, 0, 0))
	await _settle()
	effect = _chart_press(commander, [])
	commander.global_position = base + Vector3(30.0, 0.0, 0.0)
	effect.tick(0.6)
	assert_true(_hp_lost(stay) == plain and _hp_lost(follow) == 0, "the commander walked away: the burst still lands at the press")
	commander.global_position = base
	for gone in [stay, follow]:
		gone.queue_free()
	await _settle()

	# The commander dies before the burst: the skill is left on the field and bursts.
	var survivor := _new_enemy(GRUNT, base + Vector3(1.0, 0, 0))
	await _settle()
	effect = _chart_press(commander, [])
	commander.is_dead = true
	EventBus.commander_died.emit()
	EventBus.town_state_changed.emit(true)
	effect.tick(0.3)
	assert_true(is_instance_valid(effect) and not effect.is_queued_for_deletion(), "the skill outlives the commander's death and the town")
	effect.tick(0.31)
	assert_true(_hp_lost(survivor) == plain, "and bursts all the same")
	commander.is_dead = false
	survivor.queue_free()
	await _settle()

	# One long frame still bursts once; levels 2 and 3.
	for level in [2, 3]:
		runner.set_skill_level(&"star_chart", level)
		var leveled := _new_enemy(GRUNT, base + Vector3(2.0, 0, 0))
		await _settle()
		effect = _chart_press(commander, [Vector3(5.0, 0.0, 0.0)])
		effect.tick(3.0)
		assert_true(_hp_lost(leveled) == _chart_hit(commander, data, level, 1), "level %d: one long frame hits once for its own damage (%d vs %d)" % [
				level, _hp_lost(leveled), _chart_hit(commander, data, level, 1)])
		leveled.queue_free()
		await _settle()
	EventBus.skill_moment.disconnect(moment_listener)
	commander.free()
	await _settle()


func test_shared_base() -> void:
	print("\n[GROUP 12] Shared base: instant skills, second press, sword and dodge signals, cut rules")
	var config := SkillRunner.REWARD_CONFIG
	var data := _skill("spirit_talisman")
	config.card_tiers[data.id] = RewardConfig.Tier.B
	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	runner.catalog = [data]
	runner.set_skill_level(data.id, 1)
	var casts: Array[StringName] = []
	var on_cast := func(skill_id: StringName, _slot: int, _level: int, _origin: Vector3, _radius: float) -> void:
		casts.append(skill_id)
	EventBus.skill_cast.connect(on_cast)

	# An instant skill pressed mid-swing goes off at once and leaves the swing alone.
	commander._start_attack(2)
	assert_true(commander._command_busy_left(&"skill_1") == 0.0, "a skill key does not wait for the swing before it lands")
	commander._try_skill(0)
	assert_true(casts == [data.id], "the instant skill was cast during the swing")
	assert_true(commander.is_attacking and commander.current_combo_hit == 2 and not commander._has_struck, "the swing and its combo step go on")
	assert_true(not commander.is_using_skill and not commander._skill_locks_movement and not commander._quick_cast, "no cast state and no root")
	assert_true(runner.get_cooldown_left(0) > 0.0, "the cooldown started")
	commander._interrupt_attack()

	# Refused while dodging or casting another skill, as for any skill.
	runner.reset_cooldowns()
	commander.is_dodging = true
	commander._try_skill(0)
	assert_true(casts.size() == 1 and runner.get_cooldown_left(0) == 0.0, "no cast while dodging")
	commander.is_dodging = false
	commander.is_using_skill = true
	commander._try_skill(0)
	assert_true(casts.size() == 1, "no cast while another skill is being cast")
	commander.is_using_skill = false
	assert_true(commander._command_busy_left(&"skill_1") == 0.0, "a ready instant skill has no wait when the commander is free")
	EventBus.skill_cast.disconnect(on_cast)

	# Second press.
	var effect := TimedSkill.spawn(ProbeSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as ProbeSkill
	runner._track(data.id, effect)
	assert_true(runner.get_cooldown_left(0) > 0.0, "the slot is on cooldown while the effect runs")
	assert_true(runner.press_again(0) and effect.repress_count == 1, "a press on a running effect on cooldown reaches repress once")
	effect.takes_repress = false
	assert_true(not runner.press_again(0) and effect.repress_count == 1, "an effect that does not accept it is not called")
	effect.takes_repress = true
	commander.is_dodging = true
	commander._start_attack(1)
	assert_true(commander.repress_skill(0) and effect.repress_count == 2, "the second press works during a dodge and a swing")
	commander.is_dodging = false
	commander._interrupt_attack()
	var press := InputEventAction.new()
	press.action = &"skill_1"
	press.pressed = true
	var input: CommanderInput = commander.command_input()
	input._unhandled_input(press)
	assert_true(effect.repress_count == 3 and input.aiming == &"" and input.get_buffered() == &"", "the key press is taken at once: no aim, nothing buffered")
	press.pressed = false
	input._unhandled_input(press)
	input.next_command(func(_command: StringName) -> float: return 0.0)
	assert_true(effect.repress_count == 3, "letting go of the key does not repeat it")
	assert_true(runner.press_again(2) == false and runner.press_again(7) == false, "an empty or invalid slot is false")
	commander.apply_stun(1.0)
	assert_true(commander.is_stunned and not runner.press_again(0) and effect.repress_count == 3, "no second press while stunned")
	commander.status.clear()
	commander.is_dead = true
	assert_true(not runner.press_again(0), "no second press when dead")
	commander.is_dead = false
	var gone := TimedSkill.spawn(ProbeSkill.new(), commander, data, 1, 1.0, commander.global_position, true)
	runner._track(data.id, gone)
	effect.free()
	gone.free()
	assert_true(not runner.press_again(0), "no running effect, no second press")

	# Effects that ride on the commander end with it; the others play on.
	var rider_probe := ProbeSkill.new()
	rider_probe.carried = true
	var rider := TimedSkill.spawn(rider_probe, commander, data, 1, 1.0, commander.global_position, true) as ProbeSkill
	var placed := TimedSkill.spawn(ProbeSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as ProbeSkill
	await get_tree().physics_frame
	EventBus.town_state_changed.emit(false)
	assert_true(not rider.is_queued_for_deletion(), "leaving the fortress quarter does not cut it")
	EventBus.town_state_changed.emit(true)
	assert_true(rider.is_queued_for_deletion() and not placed.is_queued_for_deletion(), "entering Commander mode ends only the carried effect")
	var rider2_probe := ProbeSkill.new()
	rider2_probe.carried = true
	var rider2 := TimedSkill.spawn(rider2_probe, commander, data, 1, 1.0, commander.global_position, true) as ProbeSkill
	await get_tree().physics_frame
	EventBus.commander_died.emit()
	assert_true(rider2.is_queued_for_deletion() and not placed.is_queued_for_deletion(), "the commander's death ends only the carried effect")
	placed.free()

	# Sword hit signal: once per swing that hit, never on a miss, enemies only, nearest first.
	var swings: Array = []
	var on_hit := func(step: int, direction: Vector3, targets: Array) -> void:
		swings.append({"step": step, "direction": direction, "targets": targets})
	EventBus.commander_sword_hit.connect(on_hit)
	commander.aim_dir = Vector3.RIGHT
	commander._attack_strike_dir = Vector3.RIGHT
	var near := _new_enemy(GRUNT, Vector3(1.0, 0, 0))
	var next := _new_enemy(GRUNT, Vector3(1.6, 0, 0.2))
	await _settle()
	commander._execute_sword_strike(1)
	assert_true(swings.size() == 1, "one signal for a swing that hit two enemies (got %d)" % swings.size())
	if swings.size() == 1:
		var targets: Array = swings[0].targets
		assert_true(swings[0].step == 1 and swings[0].direction == Vector3.RIGHT, "it carries the combo step and the swing direction")
		assert_true(targets.size() == 2 and targets[0] == near and targets[1] == next, "both enemies, nearest first")
	near.global_position = Vector3(-20, 0, 0)
	next.global_position = Vector3(-24, 0, 0)
	await _settle()
	swings.clear()
	commander._execute_sword_strike(1)
	assert_true(swings.is_empty(), "no signal for a miss")
	EventBus.commander_sword_hit.disconnect(on_hit)

	# Dodge signal.
	var dodges: Array = []
	var on_dodge := func(origin: Vector3, direction: Vector3) -> void:
		dodges.append([origin, direction])
	EventBus.commander_dodged.connect(on_dodge)
	commander.global_position = Vector3(3, 0, 0)
	commander._start_dodge(get_viewport().get_camera_3d())
	assert_true(dodges.size() == 1 and dodges[0][0] == Vector3(3, 0, 0) and is_equal_approx(dodges[0][1].length(), 1.0),
			"a dodge announces its origin and a unit direction once")
	EventBus.commander_dodged.disconnect(on_dodge)
	config.card_tiers.erase(data.id)
	for node: Node in [commander, near, next]:
		node.free()
