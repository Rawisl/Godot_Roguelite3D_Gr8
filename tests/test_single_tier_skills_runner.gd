extends Node
## Runner for the single tier active skills (Lightning Strike, Fox Fire, Wind Step, Torrent, Mirror Fox,
## Spirit Shield, Spirit Talisman, Nine Tails, Soul Lantern, Blood Pact, After Image, Moon Beat) and for the Phantom Echo passive: the single tier flag in the skill runner, then each skill's hit, status and timing.
## Prints PASS/FAIL then quits.

const GRUNT := "res://entities/enemy/grunt.tscn"
const BULWARK := "res://entities/enemy/bulwark.tscn"
## A patch of the field of its own for the Star Chart cases.
const CHART_FIELD := Vector3(-200.0, 0.0, 200.0)

var passes: int = 0
var fails: int = 0


## Stand-in effect: counts second presses and can opt into being carried by the commander.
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
	await test_cast_again_while_running()
	await test_arcane_lance()
	await test_celestial_rupture()
	await test_hit_stop()
	test_cast_previews()
	test_new_skill_files()
	await test_spirit_talisman()
	await test_nine_tails()
	await test_nine_tails_bounce()
	await test_spirit_talisman_bounce()
	await test_soul_lantern_bounce()
	await test_soul_lantern()
	await test_blood_pact()
	await test_eclipse()
	await test_spirit_line()
	await test_mirror_array()
	await test_ice_lotus()
	await test_chain_bolt()
	await test_star_shower()
	await test_after_image()
	await test_moon_beat()
	await test_star_chart()
	await test_shared_base()
	test_sprite_room()
	test_stun_rules()
	await test_ice_over_frost_tint()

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


## Waits seconds of game time counted in physics frames, the clock the skills run on. A timer counts drawn frames, so
## at a low frame rate it can end several skill steps late.
func _wait_game(seconds: float) -> void:
	var left := seconds
	while left > 0.0001:
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()


## Waits for a picture to free itself, up to 10 s: it also lets its sounds play out, which takes real time.
func _goes_away(picture: Variant) -> bool:
	var until := TimeManager.real_time + 10.0
	while is_instance_valid(picture) and not (picture as Node).is_queued_for_deletion():
		if TimeManager.real_time > until:
			return false
		await get_tree().process_frame
	return true


## Waits until a picture has drawn too: at a low frame rate two physics frames can pass with no _process between.
func _settle_drawn() -> void:
	await _settle()
	await get_tree().process_frame
	await get_tree().process_frame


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
	assert_true(data.instant and not commander.CAST_SKILLS.has(&"fox_fire"), "it goes off at the press, with no cast")
	await _wait_game(0.1)
	assert_true(effect.launched_count() == 1, "the first orb leaves at once, the others not yet")
	await _wait_game(FoxFireSkill.LAUNCH_GAP)
	assert_true(effect.launched_count() == 2, "the next one leaves LAUNCH_GAP seconds later")
	await _wait_game(FoxFireSkill.LAUNCH_GAP)
	assert_true(effect.launched_count() == 3, "then the third")
	await _wait_game(FoxFireSkill.LAUNCH_GAP)
	assert_true(effect.launched_count() == 4, "then the fourth, no more")
	assert_true(effect.checks_done <= 12, "the orbs look at their target every 0.5 s, not every frame (%d looks)" % effect.checks_done)
	await _wait_game(FoxFireSkill.MAX_HOMING_TIME + FoxFireSkill.STRAIGHT_RANGE / FoxFireSkill.ORB_SPEED + 0.5)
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
	await _wait_game(FoxFireSkill.LAST_LAUNCH + 0.3)
	assert_true(is_instance_valid(empty) and empty.waiting_indices().size() == FoxFireSkill.ORB_COUNT, "with no enemy in range every orb waits round the caster")
	target.global_position = Vector3(3, 0, 0)
	await _wait_game(0.15)
	assert_true(empty.orb_positions().size() == 1 and empty.waiting_indices().size() == FoxFireSkill.ORB_COUNT - 1, "waiting orbs leave one at a time, not together")
	await _wait_game(FoxFireSkill.LAUNCH_GAP * FoxFireSkill.ORB_COUNT)
	assert_true(empty.waiting_indices().is_empty(), "an enemy that walks into range gets all the waiting orbs")
	await _wait_game(FoxFireSkill.MAX_HOMING_TIME + FoxFireSkill.STRAIGHT_RANGE / FoxFireSkill.ORB_SPEED + 0.5)
	target.global_position = Vector3(90, 0, 0)
	var lonely := TimedSkill.spawn(FoxFireSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as FoxFireSkill
	await _wait_game(FoxFireSkill.LAST_LAUNCH + FoxFireSkill.WAIT_TIME + 0.3)
	assert_true(not is_instance_valid(lonely) or lonely.is_queued_for_deletion(), "orbs that found no target for WAIT_TIME seconds are gone")
	target.global_position = Vector3(3, 0, 0)
	await _settle()
	var cut := TimedSkill.spawn(FoxFireSkill.new(), commander, data, 1, 1.0, commander.global_position, true)
	await _wait_game(0.1)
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
	assert_true(data.instant and not commander.CAST_SKILLS.has(&"wind_step"), "it goes off at the press, with no cast")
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
	await _wait_game(WindStepSkill.PULSE + 0.1)
	var per := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	assert_true(1000 - near.health.hp == per, "the first pulse hits an enemy in the circle once (%d vs %d)" % [1000 - near.health.hp, per])
	assert_true(near._nudge_timer > 0.0 and is_equal_approx(near._nudge_offset.length(), data.get_value(&"push", 1)), "the pulse slides it out by push metres")
	assert_true(wall.knockback_immune and wall._nudge_timer <= 0.0 and wall.health.hp < wall.health.max_hp, "a knockback-immune unit stays put and still takes damage")
	assert_true(far.health.hp == far.health.max_hp, "an enemy outside the circle is not hit")
	await _wait_game(WindStepSkill.DURATION)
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
	await _wait_game(TorrentSkill.POOL_TICK + 0.1)
	assert_true(1000 - inside.health.hp == per + per_tick, "the pool hits once each POOL_TICK (%d vs %d)" % [1000 - inside.health.hp, per + per_tick])
	await _wait_game(data.get_value(&"pool_time", 1) - 0.4 - TorrentSkill.POOL_TICK - 0.1)
	assert_true(inside._slows.size() == 1 and inside._slows.has(TorrentSkill.SLOW_SOURCE), "standing in the pool only refreshes the one slow")
	assert_true(is_instance_valid(effect) and not effect.is_queued_for_deletion(), "the pool is still there before its time is up")
	await _wait_game(0.6)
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
	await _wait_game(MirrorFoxSkill.PULSE + 0.1)
	assert_true(1000 - near.health.hp == per_pulse, "the first pulse cuts once (%d vs %d)" % [1000 - near.health.hp, per_pulse])
	await _wait_game(MirrorFoxSkill.DURATION)
	var pulses := MirrorFoxSkill.PULSE_COUNT
	assert_true(pulses == 7 and MirrorFoxSkill.DURATION == 5.0 and is_equal_approx((pulses + 1) * MirrorFoxSkill.PULSE, MirrorFoxSkill.DURATION), "five seconds: seven pulses evenly apart, then the blast alone")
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
	await _wait_game(CommanderShield.CONTROL_GRACE + 0.05)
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
	await _wait_game(SpiritShieldSkill.DURATION + 0.2)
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
	var interval: float = commander.get_stat(&"attack_interval", 0.45)
	var echo := TimedSkill.spawn(PhantomEchoSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as PhantomEchoSkill
	assert_true(data.get_value(&"attack_speed", 1) == 0.5 and is_equal_approx(commander.get_stat(&"attack_interval", 0.45), interval / 1.5),
			"for the buff the commander swings 1.5 times as often (%.3f s a swing, %.3f before)" % [commander.get_stat(&"attack_interval", 0.45), interval])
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
	await _wait_game(PhantomEchoSkill.ECHO_DELAY + 0.2 + flight)
	assert_true(inside.health.max_hp - inside.health.hp == one, "the wave of the first echo hits for damage (%d vs %d)" % [inside.health.max_hp - inside.health.hp, one])
	await _wait_game(0.45 + 0.05)
	assert_true(inside.health.max_hp - inside.health.hp == one * 2, "the second echo hits right after the first")
	assert_true(behind.health.hp == behind.health.max_hp, "an enemy behind the phantom is not hit")
	assert_true(beyond.health.hp == beyond.health.max_hp, "an enemy past the end of the wave is not hit")
	var count := scheduled.size()
	echo.elapsed = data.get_value(&"duration", 1) + 1.0
	EventBus.commander_swing_started.emit(swing)
	assert_true(scheduled.size() == count, "no swing is repeated once the time is up")
	echo.tick(0.02)
	assert_true(is_equal_approx(commander.get_stat(&"attack_interval", 0.45), interval), "the swing speed is given back when the time is up")
	for node: Node in [commander, inside, behind, beyond]:
		node.free()


## A skill swapped out and bought back can be cast again while its last effect is still on the field.
func test_cast_again_while_running() -> void:
	print("\n[GROUP 7] The same skill cast again while its effect runs")
	await _cast_shield_again()
	await _cast_wind_step_again()
	await _cast_phantom_echo_again()


func _cast_shield_again() -> void:
	var data := _skill("spirit_shield")
	var commander := _new_commander()
	var attacker := _new_enemy(GRUNT, Vector3(2, 0, 0))
	await _settle()
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_level(&"spirit_shield", 1)
	var events: Array[StringName] = []
	var on_moment := func(_id: StringName, moment: StringName, _point: Vector3) -> void: events.append(moment)
	var on_cast := func(_id: StringName, _slot: int, _level: int, _origin: Vector3, _radius: float) -> void: events.append(&"cast")
	EventBus.skill_moment.connect(on_moment)
	EventBus.skill_cast.connect(on_cast)
	var hits := roundi(data.get_value(&"hits", 1))
	var blast := DamageInfo.skill_hit(data.get_value(&"burst_damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	runner.activate(0)
	await _wait_game(1.0)
	runner.reset_cooldowns()
	runner.activate(0)
	assert_true(events == [&"cast", &"break", &"cast"], "the first shield bursts before the second goes up, so each burst breaks its own shell (%s)" % [events])
	assert_true(attacker.health.max_hp - attacker.health.hp == blast, "the first shield's burst hurts once (%d vs %d)" % [attacker.health.max_hp - attacker.health.hp, blast])
	await _wait_game(SpiritShieldSkill.DURATION - 0.5)
	assert_true(commander.shield.active and commander.shield.hits_left == hits, "the second shield stands with all its blows past the first one's time")
	assert_true(events.count(&"break") == 1, "nothing bursts again while it stands")
	await _wait_game(0.8)
	assert_true(not commander.shield.active and events.count(&"break") == 2, "it ends with its own burst when its own time is up")
	# The first shield runs out in the very frame of the second cast: it is freed after the second one is up.
	var first := TimedSkill.spawn(SpiritShieldSkill.new(), commander, data, 1, 1.0, commander.global_position, true)
	first.queue_free()
	var bursts := events.count(&"break")
	var second := TimedSkill.spawn(SpiritShieldSkill.new(), commander, data, 1, 1.0, commander.global_position, true)
	await _settle()
	assert_true(not is_instance_valid(first) and commander.shield.active, "a shield freed after the next cast leaves the new shield up")
	assert_true(events.count(&"break") == bursts, "a shield that was already over does not burst again")
	second.free()
	assert_true(not commander.shield.active, "a shield taken away still ends")
	EventBus.skill_moment.disconnect(on_moment)
	EventBus.skill_cast.disconnect(on_cast)
	for node: Node in [commander, attacker]:
		node.free()


func _cast_wind_step_again() -> void:
	var data := _skill("wind_step")
	var commander := _new_commander()
	var near := _new_enemy(GRUNT, Vector3(data.get_value(&"radius", 1) - 1.0, 0, 0))
	await _settle()
	var stats: StatBlock = commander.stat_block
	var base_speed := stats.get_value(&"move_speed")
	var fast := base_speed * (1.0 + data.get_value(&"speed", 1))
	var first := TimedSkill.spawn(WindStepSkill.new(), commander, data, 1, 1.0, commander.global_position, true)
	await _wait_game(1.0)
	var second := TimedSkill.spawn(WindStepSkill.new(), commander, data, 1, 1.0, commander.global_position, true)
	assert_true(is_equal_approx(stats.get_value(&"move_speed"), fast), "two winds at once do not add up their speed")
	await _wait_game(WindStepSkill.DURATION - 0.5)
	assert_true(not is_instance_valid(first) and is_instance_valid(second), "the first wind is over and the second still blows")
	assert_true(is_equal_approx(stats.get_value(&"move_speed"), fast), "the speed stays while the second wind blows")
	await _wait_game(0.8)
	assert_true(is_equal_approx(stats.get_value(&"move_speed"), base_speed), "the speed is given back when the second wind ends")
	var per := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	assert_true(near.health.max_hp - near.health.hp == 12 * per, "both winds made all their pulses (%d vs %d)" % [near.health.max_hp - near.health.hp, 12 * per])
	for node: Node in [commander, near]:
		node.free()


func _cast_phantom_echo_again() -> void:
	var data := _skill("phantom_echo")
	var commander := _new_commander()
	await _settle()
	var interval: float = commander.get_stat(&"attack_interval", 0.45)
	var first := TimedSkill.spawn(PhantomEchoSkill.new(), commander, data, 1, 1.0, commander.global_position, true)
	first.elapsed = data.get_value(&"duration", 1) - 0.1
	var second := TimedSkill.spawn(PhantomEchoSkill.new(), commander, data, 1, 1.0, commander.global_position, true)
	await _wait_game(0.3)
	assert_true(not is_instance_valid(first) and is_equal_approx(commander.get_stat(&"attack_interval", 0.45), interval / (1.0 + data.get_value(&"attack_speed", 1))),
			"the faster swings stay with the second echo when the first ends")
	second.free()
	assert_true(is_equal_approx(commander.get_stat(&"attack_interval", 0.45), interval), "the swing speed is given back when the second echo ends")
	commander.free()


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
	await _wait_game(ArcaneLanceSkill.CHARGE * 0.5)
	assert_true(launches.is_empty() and first.health.hp == first.health.max_hp, "no lance has left while the caster gathers")
	clock[0] = ArcaneLanceSkill.CHARGE * 0.5
	var pairs := ArcaneLanceSkill.LANCES / 2
	for i in int((ArcaneLanceSkill.CHARGE * 0.5 + ArcaneLanceSkill.PAIR_GAP * pairs + length / ArcaneLanceSkill.SPEED + 0.4) / step):
		await _wait_game(step)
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
	await _wait_game(ArcaneLanceSkill.CHARGE + ArcaneLanceSkill.PAIR_GAP * pairs + 0.1)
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
	await _wait_game(times[0] * 0.5)
	assert_true(pulses[0] == 0 and struck.is_empty() and centre.health.hp == centre.health.max_hp, "nothing is hit while the circle shows")
	var dealt := 0
	var at := times[0] * 0.5
	for i in times.size():
		await _wait_game(times[i] - at + 0.05)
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
	await _wait_game(0.5)
	assert_true(centre.health.max_hp - centre.health.hp == dealt, "it hits no more after the last burst")
	for node: Node in [commander, inside, centre, outside]:
		node.free()


func test_hit_stop() -> void:
	print("\n[GROUP 10] Global hit stop")
	# The real clock is moved by hand: at a low frame rate one frame is longer than the times checked here.
	var pass_real := func(seconds: float) -> void:
		TimeManager.real_time += seconds
		TimeManager._end_hit_stop_when_due()
	TimeManager.reset()
	TimeManager.hit_stop(0.05)
	assert_true(TimeManager.is_hit_stopped() and Engine.time_scale < 0.1, "a hit stop holds the game all but still")
	TimeManager.hit_stop(5.0)
	pass_real.call(0.08)
	assert_true(TimeManager.is_hit_stopped(), "a longer hit stop asked while one runs lengthens it, capped at HIT_STOP_MAX")
	pass_real.call(TimeManager.HIT_STOP_MAX + 0.1)
	assert_true(not TimeManager.is_hit_stopped() and is_equal_approx(Engine.time_scale, float(TimeManager.get_time_scale())), "the game runs again at its own speed afterwards")
	TimeManager.hit_stop(0.05)
	assert_true(not TimeManager.is_hit_stopped(), "no hit stop starts right after one ended")
	pass_real.call(TimeManager.HIT_STOP_GAP + 0.05)
	TimeManager.hit_stop(0.05)
	assert_true(TimeManager.is_hit_stopped(), "one starts again once the gap has passed")
	TimeManager.reset()
	assert_true(not TimeManager.is_hit_stopped() and is_equal_approx(Engine.time_scale, 1.0), "a reset lets go of it")
	var config := load("res://data/config/skill_feel.tres") as SkillFeelConfig
	assert_true(is_equal_approx(config.hit_stop_of(RewardConfig.Tier.S), 0.1) and is_equal_approx(config.hit_stop_of(RewardConfig.Tier.C), 0.04), "the config gives a hit stop per tier")


func test_cast_previews() -> void:
	print("\n[GROUP 11] Cast previews")
	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	var expect := {
		&"spirit_shield": [SkillAim.Shape.AROUND, 6.0],
		&"phantom_echo": [SkillAim.Shape.AROUND, PhantomEchoSkill.OFFSET + PhantomEchoSkill.WAVE_DISTANCE],
		&"arcane_lance": [SkillAim.Shape.LINE, 12.0],
		&"spirit_talisman": [SkillAim.Shape.AROUND, SpiritTalismanSkill.AIM_REACH],
		&"nine_tails": [SkillAim.Shape.AROUND, 12.0],
		&"spirit_line": [SkillAim.Shape.LINE, 10.0],
		&"mirror_array": [SkillAim.Shape.POINT, 8.0],
		&"ice_lotus": [SkillAim.Shape.POINT, 10.0],
		&"after_image": [SkillAim.Shape.AROUND, 5.2],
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


## The skill files of the newer single tier skills, in one table: each is single tier, valid, known to the runner,
## on its card tier and marked instant (cast at the press with no clip) or not.
func test_new_skill_files() -> void:
	print("\n[GROUP 11a] Skill files of the newer single tier skills")
	var expected: Dictionary[StringName, Array] = {
		&"spirit_talisman": [RewardConfig.Tier.B, true],
		&"nine_tails": [RewardConfig.Tier.S, true],
		&"soul_lantern": [RewardConfig.Tier.S, true],
		&"blood_pact": [RewardConfig.Tier.A, true],
		&"eclipse": [RewardConfig.Tier.S, true],
		&"spirit_line": [RewardConfig.Tier.A, true],
		&"mirror_array": [RewardConfig.Tier.A, true],
		&"ice_lotus": [RewardConfig.Tier.B, false],
		&"chain_bolt": [RewardConfig.Tier.B, false],
		&"star_shower": [RewardConfig.Tier.A, false],
		&"after_image": [RewardConfig.Tier.B, true],
		&"moon_beat": [RewardConfig.Tier.B, true],
		&"star_chart": [RewardConfig.Tier.S, true],
	}
	for id: StringName in expected:
		var data := _skill(String(id))
		var tier: RewardConfig.Tier = expected[id][0]
		var instant: bool = expected[id][1]
		assert_true(data.single_tier and data.validate().is_empty() and SkillRunner.SKILLS.has(data)
				and SkillRunner.REWARD_CONFIG.tier_of(id) == tier, "%s: the skill file is single tier, valid, known and on its tier" % id)
		assert_true(data.instant == instant, "%s: %s" % [id, "cast at the press with no clip" if instant else "it has a cast clip, so it is not instant"])


func test_spirit_talisman() -> void:
	print("\n[GROUP 11b] Spirit Talisman")
	var data := _skill("spirit_talisman")
	assert_true(data.get_value(&"damage", 1) == 108.0
			and data.get_value(&"radius", 1) == 3.75 and is_equal_approx(data.get_value(&"touch_radius", 1), 1.2) and data.get_value(&"duration", 1) == 8.0
			and data.get_value(&"red_mult", 1) == 2.0 and data.get_value(&"stun", 1) == 0.5 and data.get_value(&"slow", 1) == 0.5 and data.get_value(&"push", 1) == 2.0,
			"108 percent a talisman, a 3.75 m red blast and 1.2 m for the others, 8 s, red x2, yellow stuns 0.5 s, blue slows 50%, white pushes 2 m")
	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	var plain := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var per := DamageInfo.skill_hit(data.get_value(&"damage", 1) * data.get_value(&"red_mult", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var slots: Array[Vector3] = []
	for i in SpiritTalismanSkill.TALISMAN_COUNT:
		slots.append(SpiritTalismanSkill.fan_slot(Vector3.ZERO, Vector3.FORWARD, i))
	assert_true(slots.all(func(at: Vector3) -> bool: return at.z > 0.0 and is_equal_approx(at.y, SpiritTalismanSkill.FAN_HEIGHT))
			and slots[0].distance_to(slots[1]) > 0.1, "the fan hangs behind the commander at shoulder height, one slot apart")
	var target := _new_enemy(GRUNT, Vector3(0, 0, -4))
	var inside := _new_enemy(GRUNT, Vector3(1.0, 0, -4))
	var outside := _new_enemy(GRUNT, Vector3(5.0, 0, -4))
	var other := _new_enemy(GRUNT, Vector3(-6, 0, 0))
	await _settle()
	var effect := TimedSkill.spawn(SpiritTalismanSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritTalismanSkill
	effect._kinds.fill(SpiritTalismanSkill.Kind.RED)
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
	await _wait_game(0.6)
	assert_true(target.health.max_hp - target.health.hp == per, "the talisman blasts its enemy once (%d vs %d)" % [target.health.max_hp - target.health.hp, per])
	assert_true(inside.health.max_hp - inside.health.hp == per, "an enemy inside the red blast takes it too")
	assert_true(outside.health.hp == outside.health.max_hp, "an enemy outside the blast and the bounce does not")
	assert_true(other.health.hp == other.health.max_hp and effect.launched_count() == 1, "the second enemy of the swing gets no talisman")
	assert_true(blasts.size() == 1 and not blasts[0][2], "the first blast is not the last one")
	assert_true(target.global_position == start and target._nudge_timer <= 0.0 and target.slow_timer <= 0.0 and target.poise_break_timer <= 0.0,
			"a red talisman does not move, slow or stun")
	# The enemy is gone on the way: the talisman still lands at the last place it was seen.
	var gone := _new_enemy(GRUNT, Vector3(0, 0, -9))
	var bystander := _new_enemy(GRUNT, Vector3(0.8, 0, -9))
	await _settle()
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [gone])
	await _wait_game(SpiritTalismanSkill.LAUNCH_DELAY + 0.1)
	gone.free()
	await _wait_game(0.8)
	assert_true(bystander.health.max_hp - bystander.health.hp == per and blasts.size() == 2, "a talisman whose enemy is gone blasts where it stood")
	effect.free()
	fx.free()
	feel.free()

	# Only eight, and the last blast ends the cast.
	target.health.hp = target.health.max_hp
	var full := TimedSkill.spawn(SpiritTalismanSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritTalismanSkill
	full._kinds.fill(SpiritTalismanSkill.Kind.RED)
	var all: Array = []
	full.blast.connect(func(index: int, _point: Vector3, is_last: bool) -> void: all.append([index, is_last]))
	for i in 10:
		EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [target])
	await _wait_game(SpiritTalismanSkill.LAUNCH_DELAY + 0.8)
	assert_true(target.health.max_hp - target.health.hp == 8 * per, "ten swings, eight talismans (%d vs %d)" % [target.health.max_hp - target.health.hp, 8 * per])
	assert_true(all.size() == 8 and all.filter(func(entry: Array) -> bool: return entry[1]).size() == 1 and all[7][1], "only the last blast is marked as the last")
	assert_true(not is_instance_valid(full) or full.is_queued_for_deletion(), "the cast ends when the last talisman has landed")

	# Time up: a talisman already called still lands, the swings after are ignored, the ones left do nothing.
	target.health.hp = target.health.max_hp
	var late := TimedSkill.spawn(SpiritTalismanSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritTalismanSkill
	late._kinds.fill(SpiritTalismanSkill.Kind.RED)
	late.elapsed = 7.95
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [target])
	await _wait_game(0.1)
	assert_true(not late.is_sending(), "after the time is up no new talisman is taken")
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [target])
	await _wait_game(0.8)
	assert_true(target.health.max_hp - target.health.hp == per, "the one called in time landed, the later swing did nothing (%d vs %d)" % [target.health.max_hp - target.health.hp, per])
	assert_true(not is_instance_valid(late) or late.is_queued_for_deletion(), "the cast ends once it has landed, the unused talismans do nothing")

	# The other colours hit only the enemy they reach and add their own effect.
	var yellow_foe := _new_enemy(GRUNT, Vector3(12, 0, -4))
	var blue_foe := _new_enemy(GRUNT, Vector3(24, 0, -4))
	var white_foe := _new_enemy(GRUNT, Vector3(36, 0, -4))
	var white_mate := _new_enemy(GRUNT, Vector3(36, 0, -5.4))
	await _settle()
	var colours := TimedSkill.spawn(SpiritTalismanSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritTalismanSkill
	colours._kinds.assign([SpiritTalismanSkill.Kind.YELLOW, SpiritTalismanSkill.Kind.BLUE, SpiritTalismanSkill.Kind.WHITE])
	colours._kinds.resize(SpiritTalismanSkill.TALISMAN_COUNT)
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [yellow_foe])
	await _wait_game(SpiritTalismanSkill.LAUNCH_DELAY + 1.2)
	assert_true(not is_instance_valid(yellow_foe._stun_halo), "a stun of 0.5 s is too short for stars over the head")
	assert_true(yellow_foe.health.max_hp - yellow_foe.health.hp == plain and yellow_foe.current_state == Enums.EnemyState.STAGGER and yellow_foe.stagger_timer <= 0.5,
			"a yellow talisman hits for the plain damage and stuns for 0.5 s (%d vs %d)" % [yellow_foe.health.max_hp - yellow_foe.health.hp, plain])
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [blue_foe])
	await _wait_game(SpiritTalismanSkill.LAUNCH_DELAY + 1.5)
	assert_true(blue_foe.health.max_hp - blue_foe.health.hp == plain and blue_foe.slow_timer > 0.0 and is_equal_approx(blue_foe.get_slow_factor(), 0.5),
			"a blue talisman slows the enemy by half (%.2f)" % blue_foe.get_slow_factor())
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [white_foe])
	await _wait_game(SpiritTalismanSkill.LAUNCH_DELAY + 2.6)
	assert_true(white_foe.health.max_hp - white_foe.health.hp == plain and white_foe._nudge_timer > 0.0 and is_equal_approx(white_foe._nudge_offset.length(), 2.0),
			"a white talisman starts a 2 m push (%.2f m)" % white_foe._nudge_offset.length())
	assert_true(white_mate.health.max_hp - white_mate.health.hp == plain,
			"the non red blast leaves an enemy 1.4 m from the target alone; only the bounce hits it, once")
	colours.free()
	for node: Node in [yellow_foe, blue_foe, white_foe, white_mate]:
		node.free()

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


## Ticks effect to the game second seconds in small steps, so a fast fireball cannot jump over an enemy.
func _tick_steps(effect: TimedSkill, seconds: float, step := 0.02) -> void:
	while effect.elapsed < seconds - 0.0001 and is_instance_valid(effect) and not effect.is_queued_for_deletion():
		effect.tick(minf(step, seconds - effect.elapsed))


func test_nine_tails() -> void:
	print("\n[GROUP 11c] Nine Tails")
	var data := _skill("nine_tails")
	assert_true(data.get_value(&"damage", 1) == 34.0
			and data.get_value(&"duration", 1) == 6.0 and data.get_value(&"range", 1) == 12.0, "34 percent a fireball, 6 s, fireballs look 12 m round them")
	var commander := _new_commander()
	commander.face_toward(Vector3.FORWARD)
	commander.aim_dir = Vector3.FORWARD
	var per := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var solo := _new_enemy(GRUNT, Vector3(0, 0, -6))
	var out_of_range := _new_enemy(GRUNT, Vector3(0, 0, -40))
	solo.health.max_hp = 1000000
	solo.health.hp = 1000000
	await _settle()
	var effect := TimedSkill.spawn(NineTailsSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as NineTailsSkill
	effect.set_physics_process(false)
	assert_true(not effect.cooldown_from_end() and effect.effect_length() == 6.0 and effect.ends_with_commander(),
			"the cooldown counts from the cast and the effect is carried on the commander for 6 s")
	var hits: Array[Vector3] = []
	var fizzles: Array[Vector3] = []
	var launches: Array[Vector3] = []
	effect.fireball_hit.connect(func(point: Vector3) -> void: hits.append(point))
	effect.fireball_fizzled.connect(func(point: Vector3) -> void: fizzles.append(point))
	effect.fireball_launched.connect(func(point: Vector3) -> void: launches.append(point))
	var feel := SkillFeelFx.new()
	add_child(feel)
	var fx := NineTailsFx.new()
	add_child(fx)
	fx.setup(effect, feel, RewardConfig.Tier.S, 1.0)
	fx.set_process(false)
	fx._time = 0.6
	fx._update()
	assert_true(fx._mm.visible_instance_count == 9 and fx._mm.mesh.get_faces().size() >= 3 * 2 * 32, "the picture shows nine tails of one finely cut ribbon")
	var tips: Array[Vector3] = []
	for i in NineTailsSkill.TAIL_COUNT:
		tips.append(NineTailsSkill.tail_tip(Vector3.ZERO, effect.fan_facing(), i))
	assert_true(tips.all(func(tip: Vector3) -> bool: return tip.z > 0.0) and tips[0].distance_to(tips[8]) > 1.0,
			"the tails hang behind the model, spread across the fan")

	# The fireballs form one a tail a second, spread over the second.
	_tick_steps(effect, 0.49)
	assert_true(effect.fireballs_made() == 0, "nothing forms before the tails have opened")
	_tick_steps(effect, 0.52)
	assert_true(effect.fireballs_made() == 1, "the first tail makes a fireball at 0.5 s")
	_tick_steps(effect, 1.45)
	assert_true(effect.fireballs_made() == 9, "the nine tails have each made one by 1.45 s")
	_tick_steps(effect, 1.52)
	assert_true(effect.fireballs_made() == 10, "the first tail makes its second at 1.5 s")
	fx._time = 1.0
	fx._shed_trail(0.1)
	assert_true(fx._sprites.active_particles() > 0, "the picture draws the fireballs")

	# A fireball goes after the enemy and is gone when it touches it.
	_tick_steps(effect, 4.0)
	assert_true(not hits.is_empty() and launches.size() >= hits.size(), "fireballs leave their tails and touch the enemy")
	assert_true(solo.health.max_hp - solo.health.hp == hits.size() * per,
			"every touch is one hit of the fireball's damage (%d vs %d x %d)" % [solo.health.max_hp - solo.health.hp, hits.size(), per])
	assert_true(effect.fireball_states().all(func(state: Dictionary) -> bool: return not state.flying or (state.pos as Vector3).z < 8.0),
			"the fireballs in the air are still on their way, none stays on the enemy")
	assert_true(out_of_range.health.hp == out_of_range.health.max_hp, "an enemy past 12 m is left alone")
	assert_true(solo._nudge_timer <= 0.0 and solo.slow_timer <= 0.0 and solo.poise_break_timer <= 0.0, "the enemy is not moved, slowed or stunned")

	# The time up: no new fireball, the last ones fly out, then the effect ends. 6 s makes 50 fireballs.
	solo.global_position = Vector3(40, 0, 40)
	await _settle()
	_tick_steps(effect, 6.1)
	assert_true(effect.fireballs_made() == 50, "nine tails over 6 s make 50 fireballs (%d)" % effect.fireballs_made())
	_tick_steps(effect, 6.1 + NineTailsSkill.LAUNCH_DELAY + NineTailsSkill.FIREBALL_LIFE + 0.2)
	assert_true(effect.is_queued_for_deletion() and fizzles.size() > 0, "fireballs that find nobody fizzle and the effect ends once the last is gone")
	fx.set_process(true)
	fx.free()
	feel.free()

	# A cut cast takes the fireballs in the air with it.
	solo.global_position = Vector3(0, 0, -6)
	solo.health.hp = solo.health.max_hp
	await _settle()
	var cut := TimedSkill.spawn(NineTailsSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as NineTailsSkill
	cut.set_physics_process(false)
	await get_tree().physics_frame
	EventBus.commander_died.emit()
	assert_true(cut.is_queued_for_deletion(), "the effect goes when the commander dies")

	# Through the runner: instant cast, the cooldown is the tier's own plus the 6 s the tails stay.
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_slot(&"nine_tails", 0, 1)
	var cast_data := runner.activate(0)
	assert_true(cast_data != null and runner.is_effect_running(0), "the runner casts it and tracks the effect")
	assert_true(absf(runner.get_cooldown_left(0) - (SkillRunner.REWARD_CONFIG.tier_cooldown(RewardConfig.Tier.S) + 6.0)) < 0.2,
			"the cooldown is the tier's own with the 6 s of the effect added")
	for node: Node in commander.get_parent().get_children():
		if node is NineTailsSkill:
			node.free()
	for node: Node in [commander, solo, out_of_range]:
		node.free()


func test_spirit_talisman_bounce() -> void:
	print("\n[GROUP 11b2] Spirit Talisman: a talisman bounces on to the next enemy")
	var data := _skill("spirit_talisman")
	assert_true(data.get_value(&"bounces", 1) == 2.0 and data.get_value(&"bounce_range", 1) == 4.0, "two bounces of up to 4 m")
	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	var plain := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var row: Array[Enemy] = []
	for i in 4:
		row.append(_new_enemy(GRUNT, Vector3(0, 0, -4.0 - 3.5 * i)))
	await _settle()
	var effect := TimedSkill.spawn(SpiritTalismanSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritTalismanSkill
	effect._kinds.fill(SpiritTalismanSkill.Kind.YELLOW)
	var blasts: Array = []
	effect.blast.connect(func(index: int, point: Vector3, is_last: bool) -> void: blasts.append([index, point, is_last]))
	EventBus.commander_sword_hit.emit(1, Vector3.FORWARD, [row[0]])
	await TimeManager.wait_game(SpiritTalismanSkill.LAUNCH_DELAY + 1.5)
	var lost := row.map(func(enemy: Enemy) -> int: return enemy.health.max_hp - enemy.health.hp)
	assert_true(lost[0] == plain and lost[1] == plain and lost[2] == plain, "the talisman blasts its enemy and bounces on to the next two (%s)" % [lost])
	assert_true(lost[3] == 0, "after two bounces it is done (%s)" % [lost])
	assert_true(blasts.size() == 3 and blasts.all(func(entry: Array) -> bool: return entry[0] == 0), "one talisman, three blasts (%s)" % [blasts])
	assert_true(effect.launched_count() == 1 and effect.flight_states().is_empty(), "nothing more is in the air")
	effect.free()
	for node: Node in row + [commander]:
		node.free()


func test_soul_lantern_bounce() -> void:
	print("\n[GROUP 11d2] Soul Lantern: a soul bounces on to the enemies near the end of its dash")
	# One soul only, so each hit is of the same dash.
	var data := _skill("soul_lantern").duplicate(true) as SkillData
	data.values[&"soul_start"] = PackedFloat32Array([1.0])
	assert_true(data.get_value(&"bounces", 1) == 2.0 and data.get_value(&"bounce_range", 1) == 4.0 and data.get_value(&"hit_radius", 1) == 1.0,
			"two bounces of up to 4 m, a soul touches enemies within 1 m")
	var commander := _new_commander()
	commander.face_toward(Vector3.FORWARD)
	commander.aim_dir = Vector3.FORWARD
	# Side by side across the soul's way, 3 m apart: a dash at one does not touch the others, only a bounce does.
	var row: Array[Enemy] = []
	for x in [0.0, 3.0, 6.0, 9.0]:
		var enemy := _new_enemy(GRUNT, Vector3(x, 0, -5))
		enemy.health.max_hp = 1000000
		enemy.health.hp = 1000000
		row.append(enemy)
	await _settle()
	var per := DamageInfo.skill_hit(data.get_value(&"soul_damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var effect := TimedSkill.spawn(SoulLanternSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SoulLanternSkill
	effect.set_physics_process(false)
	var touches: Array[Vector3] = []
	effect.soul_hit.connect(func(point: Vector3) -> void: touches.append(point))
	# The one soul the lantern starts with: one attack, then it rests again.
	_tick_steps(effect, 1.9)
	var lost := row.map(func(enemy: Enemy) -> int: return enemy.health.max_hp - enemy.health.hp)
	assert_true(touches.size() == 3 and lost[0] == per and lost[1] == per and lost[2] == per,
			"the soul goes through the nearest enemy and bounces on to the next two (%s)" % [lost])
	assert_true(lost[3] == 0, "after two bounces it flies back (%s)" % [lost])
	effect.free()
	for node: Node in row + [commander]:
		node.free()


func test_nine_tails_bounce() -> void:
	print("\n[GROUP 11d] Nine Tails: a fireball bounces on to the enemies near the one it hit")
	var data := _skill("nine_tails")
	assert_true(data.get_value(&"bounces", 1) == 2.0 and data.get_value(&"bounce_range", 1) == 4.0, "two bounces of up to 4 m")
	var commander := _new_commander()
	commander.face_toward(Vector3.FORWARD)
	commander.aim_dir = Vector3.FORWARD
	var per := DamageInfo.skill_hit(data.get_value(&"damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var group: Array[Enemy] = []
	for spot in [Vector3(0, 0, -6), Vector3(1.5, 0, -6), Vector3(0, 0, -7.5), Vector3(-1.5, 0, -6)]:
		var enemy := _new_enemy(GRUNT, spot)
		enemy.health.max_hp = 1000000
		enemy.health.hp = 1000000
		group.append(enemy)
	var far := _new_enemy(GRUNT, Vector3(0, 0, 20))
	far.health.max_hp = 1000000
	far.health.hp = 1000000
	await _settle()
	var effect := TimedSkill.spawn(NineTailsSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as NineTailsSkill
	effect.set_physics_process(false)
	var hits: Array[Vector3] = []
	effect.fireball_hit.connect(func(point: Vector3) -> void: hits.append(point))
	_tick_steps(effect, 6.1 + NineTailsSkill.LAUNCH_DELAY + NineTailsSkill.FIREBALL_LIFE + 0.2)
	var made := effect.fireballs_made()
	var taken := 0
	for enemy in group:
		taken += enemy.health.max_hp - enemy.health.hp
	assert_true(hits.size() == 3 * made, "every fireball hits three enemies of the group: the one it went for and two bounces (%d hits, %d fireballs)" % [hits.size(), made])
	assert_true(taken == hits.size() * per, "each bounce hits for the fireball's full damage")
	assert_true(far.health.hp == far.health.max_hp, "no fireball bounces to an enemy farther than 4 m")
	for node: Node in commander.get_parent().get_children():
		if node is NineTailsSkill:
			node.free()
	for node: Node in group + [far, commander]:
		node.free()


## The units a decoy taunts really go for it (physics on): they chase and hit it instead of walking on to the Fortress,
## and those the crowd limit holds back wait on the ring round the decoy.
func test_mirror_fox_chase() -> void:
	print("\n[GROUP 6b] Mirror Fox: the taunted units go for the decoy")
	var data := _skill("mirror_fox")
	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	var spot := Vector3(-3.0, 0, 0)
	# The units walk with physics on: with no floor they fall off the map and are removed before the check.
	var ground := StaticBody3D.new()
	var ground_shape := CollisionShape3D.new()
	ground_shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(ground_shape)
	add_child(ground)
	var units: Array[Enemy] = []
	for i in 3:
		var unit := _new_enemy(GRUNT, Vector3(2.0, 0, float(i) * 1.5 - 1.5))
		unit.set_physics_process(true)
		units.append(unit)
	var limit := GameConfig.max_aggro_melee
	GameConfig.max_aggro_melee = 1
	await _settle()
	var decoy := TimedSkill.spawn(MirrorFoxSkill.new(), commander, data, 1, 1.0, spot, true)
	await _wait_game(1.5)
	var advancing := units.filter(func(u: Enemy) -> bool: return u.current_state == Enums.EnemyState.ADVANCE)
	var holders := units.filter(func(u: Enemy) -> bool: return u.current_state == Enums.EnemyState.CHASE or u.current_state == Enums.EnemyState.ATTACK)
	var waiting := units.filter(func(u: Enemy) -> bool: return u.current_state == Enums.EnemyState.WAIT)
	assert_true(advancing.is_empty() and holders.size() >= 1, "taunted units chase the decoy instead of walking on (%d chasing, %d advancing)" % [holders.size(), advancing.size()])
	var near_ring := not waiting.is_empty()
	for unit: Enemy in waiting:
		var flat := Vector2(unit.global_position.x - decoy.global_position.x, unit.global_position.z - decoy.global_position.z)
		near_ring = near_ring and flat.length() <= GameConfig.crowd_wait_ring + 1.0
	assert_true(near_ring, "the units the crowd limit holds back wait on the ring round the decoy (%d waiting)" % waiting.size())
	GameConfig.max_aggro_melee = limit
	for node: Node in [commander, decoy, ground] + units:
		node.free()


## Emits the death of an enemy that was killed (or not, with source OTHER) at pos.
func _died(pos: Vector3, source := &"HERO", in_hazard := false) -> void:
	EventBus.enemy_died.emit(&"grunt", 1, 0, 0.0, 0, pos, source, true, in_hazard)


func test_soul_lantern() -> void:
	print("\n[GROUP 11d] Soul Lantern")
	var data := _skill("soul_lantern")
	assert_true(data.get_value(&"soul_damage", 1) == 49.0
			and data.get_value(&"soul_start", 1) == 2.0
			and data.get_value(&"radius", 1) == 10.0 and data.get_value(&"range", 1) == 8.0 and data.get_value(&"duration", 1) == 12.0,
			"49 percent a soul hit, 2 souls to start, souls fight within 10 m, gather from 8 m, 12 s")
	var commander := _new_commander()
	commander.face_toward(Vector3.FORWARD)
	commander.aim_dir = Vector3.FORWARD
	var foe := _new_enemy(GRUNT, Vector3(0, 0, -5))
	foe.health.max_hp = 1000000
	foe.health.hp = 1000000
	var far := _new_enemy(GRUNT, Vector3(0, 0, -30))
	await _settle()
	var per := DamageInfo.skill_hit(data.get_value(&"soul_damage", 1), 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var effect := TimedSkill.spawn(SoulLanternSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SoulLanternSkill
	effect.set_physics_process(false)
	assert_true(effect.effect_length() == 12.0 and not effect.cooldown_from_end() and effect.ends_with_commander() and effect.soul_count() == 2,
			"the cooldown is the 12 s of the lantern plus the tier's own, it starts with two souls, and it is carried on the commander")
	var gathered: Array = []
	effect.soul_gathered.connect(func(index: int, point: Vector3) -> void: gathered.append([index, point]))
	var touches: Array[Vector3] = []
	effect.soul_hit.connect(func(point: Vector3) -> void: touches.append(point))
	var feel := SkillFeelFx.new()
	add_child(feel)
	var fx := SoulLanternFx.new()
	add_child(fx)
	fx.setup(effect, feel, RewardConfig.Tier.S, 1.0)

	# Which deaths give a soul: killed within 8 m of the commander, on its side of the Hazard Trial.
	_died(Vector3(7.9, 0, 0))
	assert_true(effect.soul_count() == 3 and gathered.size() == 1 and gathered[0][0] == 2, "a death within 8 m gives a soul, whoever killed it")
	_died(Vector3(8.5, 0, 0))
	_died(Vector3(1, 0, 1), &"OTHER")
	_died(Vector3(1, 0, 2), &"HERO", true)
	assert_true(effect.soul_count() == 3, "a death too far, a cull and a death in the Hazard Trial give nothing")
	for i in 20:
		_died(Vector3(1, 0, 0), &"TOWER")
	assert_true(effect.soul_count() == SoulLanternSkill.SOUL_CAP and SoulLanternSkill.SOUL_CAP == 8, "eight souls at most")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(fx._wisp_mm.visible_instance_count == 8, "the picture shows a wisp for each soul")

	# The souls fly in, rest 1 s, then each goes through the enemy and hits it once a dash.
	_tick_steps(effect, 0.5)
	assert_true(touches.size() <= 2, "only the souls the lantern started with have gone yet, the ones that just arrived rest first (%d hits)" % touches.size())
	_tick_steps(effect, 1.6)
	assert_true(not touches.is_empty() and foe.health.max_hp - foe.health.hp == touches.size() * per,
			"each pass through the enemy is one hit of the soul's damage (%d vs %d x %d)" % [foe.health.max_hp - foe.health.hp, touches.size(), per])
	assert_true(far.health.hp == far.health.max_hp, "an enemy past 10 m is left alone")
	var first_wave := touches.size()
	assert_true(first_wave <= effect.soul_count(), "a soul hits a given enemy once in a dash (%d hits, %d souls)" % [first_wave, effect.soul_count()])
	assert_true(effect.soul_states().all(func(state: Dictionary) -> bool: return state.state != SoulLanternSkill.DASHING or (state.pos as Vector3).z < 0.0),
			"the souls carry on through the enemy and are not used up")
	_tick_steps(effect, 4.0)
	assert_true(touches.size() > first_wave and effect.soul_count() == 8, "the souls go again after resting and are still all there")
	assert_true(foe._nudge_timer <= 0.0 and foe.slow_timer <= 0.0 and foe.poise_break_timer <= 0.0, "the enemy is not moved, slowed or stunned")

	# Running: the lantern trails behind its place, and the resting souls circle the lantern that is seen.
	var foe_at := foe.global_position
	foe.global_position = Vector3(0, 0, -40)
	await _settle()
	_tick_steps(effect, 7.0)
	commander.global_position = Vector3(3, 0, 0)
	_tick_steps(effect, 7.1)
	fx.set_process(false)
	fx._update(0.016)
	# Read from the effect: the headless renderer keeps no multimesh transforms.
	var widest := 0.0
	var raw := 0.0
	var resting := 0
	for soul: Dictionary in effect.soul_states():
		if soul.state != SoulLanternSkill.RESTING:
			continue
		resting += 1
		var at: Vector3 = fx._seen_at(soul.pos)
		widest = maxf(widest, Vector2(at.x - fx._lantern_pos.x, at.z - fx._lantern_pos.z).length())
		raw = maxf(raw, Vector2(soul.pos.x - fx._lantern_pos.x, soul.pos.z - fx._lantern_pos.z).length())
	assert_true(resting > 0 and raw > 1.0 and widest < SoulLanternSkill.ORBIT_RADIUS + 0.05,
			"resting souls stay round the trailing lantern (%.2f m from it as drawn, %.2f m before the carry)" % [widest, raw])
	fx.set_process(true)
	commander.global_position = Vector3.ZERO
	foe.global_position = foe_at
	await _settle()

	# The time up: the lantern and the souls go.
	_tick_steps(effect, 12.1)
	await get_tree().process_frame
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the cast is over after 12 s")
	await get_tree().process_frame
	assert_true(not fx._lantern.visible and fx._drifting.size() == 8, "the lantern is gone and eight wisps drift up")
	assert_true(await _goes_away(fx), "the picture frees itself when the wisps have faded")

	# The commander dies first: the lantern goes at once.
	foe.health.hp = foe.health.max_hp
	var cut := TimedSkill.spawn(SoulLanternSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SoulLanternSkill
	cut.set_physics_process(false)
	EventBus.commander_died.emit()
	await get_tree().process_frame
	assert_true(not is_instance_valid(cut) or cut.is_queued_for_deletion(), "a dead commander ends the lantern")
	feel.free()
	for node: Node in [commander, foe, far]:
		node.free()


func test_blood_pact() -> void:
	print("\n[GROUP 11e] Blood Pact")
	var data := _skill("blood_pact")
	assert_true(data.get_value(&"damage", 1) == 545.0
			and data.get_value(&"radius", 1) == 5.0 and is_equal_approx(data.get_value(&"cost_pct", 1), 0.2)
			and is_equal_approx(data.get_value(&"low_hp_mult", 1), 1.6) and is_equal_approx(data.get_value(&"low_hp_pct", 1), 0.25),
			"545 percent, 5 m, a fifth of the HP, up to x1.6 at a quarter")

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
	var per := DamageInfo.skill_hit(545.0 * 1.16, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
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
	assert_true(await _goes_away(fx), "the picture frees itself once the spikes have crumbled")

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
	assert_true(data.get_value(&"close_damage", 1) == 285.0
			and data.get_value(&"burst_damage", 1) == 520.0
			and data.get_value(&"radius", 1) == 8.0, "285 percent closing, 520 bursting, 8 m")

	assert_true(data.get_value(&"charge_cap", 1) == 8.0 and data.get_value(&"charge_bonus", 1) == 0.5 and data.get_value(&"centre_bonus", 1) == 0.5
			and data.get_value(&"shield", 1) == 32.0, "a charge of 8 for up to 50 percent more, a ward of 32")

	# The ring: 8 m at the press, shut from 1.0 to 1.4 s, 8 m again at 1.75 s, slow then fast.
	assert_true(is_equal_approx(EclipseSkill.ring_radius_at(0.0, 8.0), 8.0) and is_zero_approx(EclipseSkill.ring_radius_at(1.0, 8.0))
			and is_zero_approx(EclipseSkill.ring_radius_at(1.4, 8.0)) and is_equal_approx(EclipseSkill.ring_radius_at(1.75, 8.0), 8.0),
			"the ring is 8 m at the press and at 1.75 s, shut from 1.0 to 1.4 s")
	assert_true(8.0 - EclipseSkill.ring_radius_at(0.5, 8.0) < EclipseSkill.ring_radius_at(0.5, 8.0) - EclipseSkill.ring_radius_at(1.0, 8.0),
			"it closes slowly at first and then faster")

	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	var field := Vector3(300.0, 0, 300.0)
	commander.global_position = field
	var near := _new_enemy(GRUNT, field + Vector3(2.0, 0, 0))
	var far := _new_enemy(GRUNT, field + Vector3(-7.0, 0, 0))
	var elite := _new_enemy(GRUNT, field + Vector3(0, 0, 7.0))
	elite.is_elite = true
	var outside := _new_enemy(GRUNT, field + Vector3(0, 0, -11.0))
	await _settle()
	var effect := TimedSkill.spawn(EclipseSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as EclipseSkill
	effect.set_physics_process(false)
	assert_true(effect.cooldown_from_end() and is_equal_approx(effect.effect_length(), 1.75) and effect.ends_with_commander(),
			"the cooldown counts from the end of the cast and the skill is carried on the commander")
	var moments: Array[StringName] = []
	var moment_listener := func(id: StringName, moment: StringName, _point: Vector3) -> void:
		if id == &"eclipse":
			moments.append(moment)
	EventBus.skill_moment.connect(moment_listener)

	# While it closes: enemies inside are drawn in, an elite less, and nothing is hurt yet.
	_tick_to(effect, 0.0)
	assert_true(near._nudge_timer > 0.0 and far._nudge_timer > 0.0 and outside._nudge_timer <= 0.0, "the enemies within 8 m are drawn in, the one outside is not")
	assert_true(far._nudge_offset.length() > elite._nudge_offset.length() and far._nudge_offset.x > 0.0,
			"the pull is toward the commander and weaker on an elite (%.2f vs %.2f)" % [far._nudge_offset.length(), elite._nudge_offset.length()])
	_tick_to(effect, 0.99)
	assert_true(_hp_lost(near) == 0 and _hp_lost(far) == 0, "the closing hits only as the ring shuts")

	# It shuts: one hit, harder nearer the middle; marks, energy and the ward.
	_tick_to(effect, 1.0)
	var near_close := _hp_lost(near)
	var far_close := _hp_lost(far)
	var base := DamageInfo.skill_hit(285.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	assert_true(far_close > base and near_close > far_close, "the nearer an enemy the harder the closing hit (%d, %d, base %d)" % [near_close, far_close, base])
	assert_true(effect.charge() == 4 and effect.is_marked(near) and effect.is_marked(elite) and not effect.is_marked(outside),
			"two grunts give 1 each and an elite 2 (%d)" % effect.charge())
	assert_true(commander.ward_left() == 32 and moments.has(&"hold"), "the ward goes up as the ring shuts")
	var hp_before: int = commander.health.hp
	var soaks: Array = []
	var soak_listener := func(target: Node3D, amount: int) -> void: soaks.append([target, amount])
	EventBus.ward_soaked.connect(soak_listener)
	commander.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL))
	assert_true(commander.health.hp == hp_before and commander.ward_left() < 32, "the ward soaks a blow")
	assert_true(soaks.size() == 1 and soaks[0][0] == commander and soaks[0][1] == 32 - commander.ward_left() and commander.ward_max() == 32,
			"a blocked blow is announced with the points the ward soaked, for the blue number (%s)" % [soaks])

	# The burst: harder with the charge; the marked are pushed out and slowed, nobody is stunned.
	near._nudge_timer = 0.0
	_tick_to(effect, 1.74)
	var burst_hit := DamageInfo.skill_hit(520.0 * 1.25, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	assert_true(moments.has(&"burst") and _hp_lost(near) - near_close == burst_hit and _hp_lost(far) - far_close == burst_hit,
			"half a charge makes the burst a quarter harder (%d vs %d)" % [_hp_lost(near) - near_close, burst_hit])
	assert_true(near._nudge_timer > 0.0 and near._nudge_offset.x > 0.0 and near.slow_timer > 0.0 and near.poise_break_timer <= 0.0,
			"a marked enemy is pushed out and slowed, not stunned")
	assert_true(_hp_lost(outside) == 0, "an enemy past 8 m is never hit")
	_tick_to(effect, 1.75)
	assert_true(commander.ward_left() > 0 and is_equal_approx(commander.ward_time_left(), 3.0), "the ward outlives the cast, 3 s of it")
	commander._update_cooldowns_and_timers(3.1)
	assert_true(commander.ward_left() == 0 and commander.ward_max() == 0, "and runs out after 3 s")
	# A blow bigger than what is left: the ward takes what it has, the rest goes through.
	commander.set_ward(5, 2.0)
	soaks.clear()
	var hp_partial: int = commander.health.hp
	commander.take_damage(DamageInfo.new(60, Enums.DamageType.PHYSICAL))
	assert_true(soaks.size() == 1 and soaks[0][1] == 5 and commander.ward_left() == 0 and commander.health.hp < hp_partial,
			"a blow past the ward is soaked by its last points and the rest hurts (%s)" % [soaks])
	commander.health.hp = hp_partial
	EventBus.ward_soaked.disconnect(soak_listener)
	var numbers := DamageNumberLayer.new()
	add_child(numbers)
	EventBus.ward_soaked.emit(commander, 7)
	var shown := range(numbers._items.size()).filter(func(i: int) -> bool: return numbers._items[i] != null and numbers._items[i].kind == DamageNumberLayer.Kind.SHIELD)
	assert_true(shown.size() == 1 and numbers._labels[shown[0]].text == "7" and numbers._labels[shown[0]].label_settings.font_color == numbers.shield_color
			and numbers.shield_color.b > numbers.shield_color.r, "the soaked points show as a blue number over the commander")
	numbers.free()
	await get_tree().process_frame
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the cast is over at 1.75 s")
	EventBus.skill_moment.disconnect(moment_listener)
	for gone in [near, far, elite, outside]:
		gone.queue_free()
	await _settle()

	# Nobody about: both passes still run, with no charge; a full crowd caps the charge at 8.
	var alone := TimedSkill.spawn(EclipseSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as EclipseSkill
	alone.set_physics_process(false)
	alone.tick(1.2)
	assert_true(alone.charge() == 0 and commander.ward_left() == 32, "an empty cast has no charge but still wards")
	alone.tick(1.0)
	await get_tree().process_frame
	assert_true(commander.ward_left() == 32, "and ends, its ward still up")
	var cut_short := TimedSkill.spawn(EclipseSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as EclipseSkill
	cut_short.set_physics_process(false)
	cut_short.tick(1.2)
	cut_short.free()
	assert_true(commander.ward_left() == 0, "a cast cut short takes its ward with it")
	var crowd: Array[Enemy] = []
	for i in 10:
		crowd.append(_new_enemy(GRUNT, field + Vector3(2.0 + 0.4 * i, 0, 1.0)))
	await _settle()
	var full := TimedSkill.spawn(EclipseSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as EclipseSkill
	full.set_physics_process(false)
	full.tick(3.0)
	assert_true(full.charge() == 8, "ten enemies fill the charge to its cap of 8 (%d)" % full.charge())
	assert_true(crowd.all(func(foe: Enemy) -> bool: return _hp_lost(foe) > 0), "one long frame hits everyone")
	for gone in crowd:
		gone.queue_free()
	commander.set_ward(0)
	commander.global_position = Vector3.ZERO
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
	var full_ward: int = commander.ward_left()
	var cam := get_viewport().get_camera_3d()
	var over_head := cam.unproject_position(commander.global_position + Vector3.UP * fx.ward_bar_height)
	assert_true(full_ward > 0 and fx._ward_bar.visible and is_equal_approx(fx._ward_bar.value, 1.0)
			and (fx._ward_bar.position + fx.ward_bar_size * 0.5).distance_to(over_head) < 1.0, "a full bar of the ward stands over the fox's head")
	commander.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL))
	await get_tree().process_frame
	assert_true(fx._ward_bar.value < 1.0 and is_equal_approx(fx._ward_bar.value, float(commander.ward_left()) / float(full_ward)),
			"a blow on the ward empties the bar by what it soaked (%.2f)" % fx._ward_bar.value)
	assert_true(fx._voice.playing and fx._voice.stream.resource_path.ends_with("mirror_crack.ogg"), "and is heard as a mirror cracking")
	cast.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(await _goes_away(fx), "a cut cast takes the ring away, with the ward and its bar, and the picture frees itself")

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
	assert_true(data.get_value(&"damage", 1) == 104.0
			and data.get_value(&"range", 1) == 10.0 and is_equal_approx(data.get_value(&"width", 1), 3.0) and data.get_value(&"duration", 1) == 4.0
			and is_equal_approx(data.get_value(&"stun", 1), 1.5),
			"104 percent a tick, 10 m between the posts at most, 3 m wide, 4 s, a 1.5 s stun on the first touch")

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
	var tick_hit := DamageInfo.skill_hit(104.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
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
	assert_true(_hp_lost(held) == 5 * tick_hit, "an enemy standing on the line takes exactly 5 ticks of 104 percent (%d vs %d)" % [_hp_lost(held), 5 * tick_hit])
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

	# One long frame: still five ticks, and a longer line (a card upgrade) keeps the cap of five.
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

	# The ends and the sides: a hurt box 0.1 m inside is hit, 0.1 m outside is not (capsule radius 0.4, line 3 m wide).
	var spots := {
		"just inside the far post": Vector3(0, 0, -8.3), "just outside the far post": Vector3(0, 0, -8.5),
		"just inside the near post": Vector3(0, 0, 0.3), "just outside the near post": Vector3(0, 0, 0.5),
		"just inside the side": Vector3(1.8, 0, -4.0), "just outside the side": Vector3(2.0, 0, -4.0),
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

	# The first touch stuns 1.5 s, a knight that is knockback immune too; later ticks do not stun again.
	var stunned := _new_enemy(GRUNT, Vector3(0, 0, -4.0))
	var knight := _new_enemy("res://entities/enemy/knight.tscn", Vector3(1.0, 0, -6.0))
	await _settle()
	var stunner := TimedSkill.spawn(SpiritLineSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritLineSkill
	stunner.set_physics_process(false)
	_tick_to(stunner, 0.05)
	assert_true(stunned.current_state == Enums.EnemyState.STAGGER and is_equal_approx(stunned.stagger_timer, 1.5),
			"the first touch stuns a grunt for 1.5 s (%s, %.2f)" % [str(stunned.current_state), stunned.stagger_timer])
	assert_true(knight.knockback_immune and knight.current_state == Enums.EnemyState.STAGGER, "a knight that is knockback immune is stunned too")
	assert_true(is_instance_valid(stunned._stun_halo) and stunned._stun_halo.position.y > Enemy.STUN_HALO_GAP and is_instance_valid(knight._stun_halo),
			"a stun longer than 0.5 s shows stars over the head, a metre above it")
	var left_after_first := stunned.stagger_timer
	_tick_to(stunner, 0.55)
	assert_true(stunned.stagger_timer <= left_after_first, "the later ticks do not stun again")
	stunner.queue_free()
	stunned.queue_free()
	knight.queue_free()
	await _settle()

	# The commander entering Commander mode does not end the line.
	var third := _new_enemy(GRUNT, Vector3(0, 0, -4.0))
	await _settle()
	var last_line := TimedSkill.spawn(SpiritLineSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritLineSkill
	last_line.set_physics_process(false)
	_tick_to(last_line, 0.05)
	assert_true(_hp_lost(third) == tick_hit, "the line hits an enemy on it at once (%d vs %d)" % [_hp_lost(third), tick_hit])
	await get_tree().physics_frame
	EventBus.town_state_changed.emit(true)
	await get_tree().process_frame
	assert_true(not last_line.is_queued_for_deletion(), "entering Commander mode does not end the line")
	_tick_to(last_line, 0.55)
	assert_true(_hp_lost(third) == 2 * tick_hit, "and it keeps hitting after that (%d)" % _hp_lost(third))
	last_line.queue_free()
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
	assert_true(aim.shape == SkillAim.Shape.LINE and aim.follows_spot and is_equal_approx(aim.reach, 10.0) and is_equal_approx(aim.area, 1.5),
			"the preview is a lane 3 m wide that follows the cursor up to 10 m")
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
	assert_true(is_equal_approx(band.size.x, 8.0) and is_equal_approx(band.size.y, 3.0) and fx._ground.global_position.is_equal_approx(Vector3(0, fx.ground_lift, -4.0)),
			"the ground band is 8 m by 3 m between the posts")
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
	assert_true(await _goes_away(fx), "the picture frees itself after the dust")
	var cut_cast := TimedSkill.spawn(SpiritLineSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as SpiritLineSkill
	cut_cast.set_physics_process(false)
	var cut_fx := SpiritLineFx.new()
	add_child(cut_fx)
	cut_fx.setup(cut_cast, feel, RewardConfig.Tier.A, 1.0)
	cut_cast.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(await _goes_away(cut_fx), "a line cut short takes the picture away at once")
	feel.free()
	commander.free()


## The beams a flat point stands in on a Mirror Array cast at origin: 1 for each half of the legs that comes within
## half the beam width and a hurt box of it.
func _mirror_halves(point: Vector3, origin: Vector3, places: Array[Vector3], width: float) -> int:
	var halves := [false, false, false, false]
	for leg in MirrorArraySkill.LEG_COUNT:
		var ends := MirrorArraySkill.leg_ends(leg, origin, places)
		var a := Vector2(ends[0].x, ends[0].z)
		var b := Vector2(ends[1].x, ends[1].z)
		var p := Vector2(point.x, point.z)
		var along := (b - a)
		var share := clampf((p - a).dot(along) / along.length_squared(), 0.0, 1.0)
		if p.distance_to(a + along * share) <= width / 2.0 + 0.4:
			halves[mini(leg / MirrorArraySkill.PASS_LEGS, MirrorArraySkill.PASS_COUNT - 1)] = true
	return halves.count(true)


func test_mirror_array() -> void:
	print("\n[GROUP 11h] Mirror Array")
	var data := _skill("mirror_array")
	assert_true(data.get_value(&"damage", 1) == 156.0
			and data.get_value(&"shatter_damage", 1) == 208.0
			and data.get_value(&"width", 1) == 1.5 and data.get_value(&"radius", 1) == 3.0,
			"156 percent a beam pass, 208 a blast, the beam 1.5 m wide, the blast 3 m")

	# The layout: a regular pentagon 3 m from the caster with the first corner on the aim.
	var origin := Vector3(1.0, 0, 2.0)
	var places := MirrorArraySkill.mirror_places(origin, Vector3.FORWARD)
	var layout_ok := places.size() == 5 and places[0].is_equal_approx(origin + Vector3(0, 0, -3.0))
	for i in places.size():
		layout_ok = layout_ok and is_equal_approx(places[i].distance_to(origin), 3.0)
		layout_ok = layout_ok and is_equal_approx(places[i].distance_to(places[(i + 1) % 5]), places[0].distance_to(places[1]))
	assert_true(layout_ok, "five mirrors on a regular pentagon 3 m from the caster, the first one on the aim")
	var turned := MirrorArraySkill.mirror_places(Vector3.ZERO, Vector3.RIGHT)
	assert_true(turned[0].is_equal_approx(Vector3(3.0, 0, 0)), "the pentagon turns with the aim")
	assert_true(MirrorArraySkill.mirror_places(Vector3.ZERO, Vector3(0, 5, 0))[0].is_equal_approx(Vector3(0, 0, -3.0)), "an aim straight up falls back to forward")
	var facings := MirrorArraySkill.mirror_facings(origin, places)
	assert_true(facings.size() == 5 and facings.all(func(face: Vector3) -> bool: return is_equal_approx(face.length(), 1.0)) and facings[0].is_equal_approx(Vector3(0, 0, 1.0)),
			"each mirror faces in toward the middle")
	assert_true(is_equal_approx(MirrorArraySkill.leg_start(0), 0.3) and is_equal_approx(MirrorArraySkill.leg_start(11), 1.62)
			and is_equal_approx(MirrorArraySkill.shatter_time(4), 1.62) and is_equal_approx(MirrorArraySkill.shatter_time(0), 1.86),
			"the beam starts at 0.3 s, goes 11 legs of 0.12 s, then the mirrors shatter last to first, 0.06 s apart")
	assert_true(MirrorArraySkill.leg_ends(0, origin, places)[0].is_equal_approx(origin) and MirrorArraySkill.leg_ends(0, origin, places)[1].is_equal_approx(places[0])
			and MirrorArraySkill.leg_ends(1, origin, places)[1].is_equal_approx(places[2]) and MirrorArraySkill.leg_ends(5, origin, places)[0].is_equal_approx(places[3])
			and MirrorArraySkill.leg_ends(5, origin, places)[1].is_equal_approx(places[0]),
			"the beam goes from the commander to mirror 1, then 3, 5, 2, 4 and back to 1")

	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	var beam_hit_amount := DamageInfo.skill_hit(156.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var blast_hit_amount := DamageInfo.skill_hit(208.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var here := MirrorArraySkill.mirror_places(Vector3.ZERO, Vector3.FORWARD)
	var spots: Array[Vector3] = [Vector3(0, 0, -1.5), Vector3(1.2, 0, 0.5), Vector3(-2.0, 0, 1.0), Vector3(0, 0, -9.0), Vector3(2.4, 0, -2.2), Vector3(0, 0, 6.5)]
	var foes: Array[Enemy] = []
	for spot in spots:
		foes.append(_new_enemy(GRUNT, spot))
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
	var clock := 0.0
	var stepped_ok := true
	while clock < 2.0:
		clock += 0.01
		_tick_to(effect, clock)
		if clock < 0.29:
			stepped_ok = stepped_ok and _hp_lost(foes[0]) == 0
	assert_true(stepped_ok, "the beam does not hit before the mirrors have risen")
	var expected_ok := true
	for i in spots.size():
		var blasted := 0
		for place in here:
			if Vector2(spots[i].x - place.x, spots[i].z - place.z).length() <= data.get_value(&"radius", 1) + 0.3:
				blasted = 1
		var want := _mirror_halves(spots[i], Vector3.ZERO, here, data.get_value(&"width", 1)) * beam_hit_amount + blasted * blast_hit_amount
		if _hp_lost(foes[i]) != want:
			expected_ok = false
			print("  spot %s took %d, wanted %d" % [str(spots[i]), _hp_lost(foes[i]), want])
	assert_true(expected_ok, "every enemy takes one hit for each half lap that crosses it and at most one blast")
	assert_true(_hp_lost(foes[3]) == 0 and _hp_lost(foes[5]) == 0, "enemies outside the pentagon's beams and blasts take nothing")
	assert_true(bounces == [0, 2, 4, 1, 3, 0, 2, 4, 1, 3, 0], "the beam reaches the mirrors in the star order (%s)" % [bounces])
	assert_true(shatters == [4, 3, 2, 1, 0], "the mirrors shatter from the last one to the first (%s)" % [shatters])
	var gaps_ok := shatter_times.size() == 5
	for i in range(1, shatter_times.size()):
		gaps_ok = gaps_ok and absf(shatter_times[i] - shatter_times[i - 1] - 0.06) < 0.0101
	assert_true(gaps_ok and absf(shatter_times[0] - 1.62) < 0.0101, "0.06 s apart, the first at 1.62 s (%s)" % [shatter_times])
	assert_true(moments.count(&"bounce") == 11 and moments.count(&"shatter") == 5, "the bounces and shatters are announced for the sound")
	assert_true(effect.is_done(), "the skill is done after the last blast")
	for enemy in foes:
		assert_true(enemy._nudge_timer <= 0.0 and enemy.slow_timer <= 0.0 and enemy.poise_break_timer <= 0.0, "the enemy is not moved, slowed or stunned")
	EventBus.skill_moment.disconnect(moment_listener)
	await get_tree().process_frame
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the skill is freed after the last shatter")
	var steps_total: Array[int] = []
	for enemy in foes:
		steps_total.append(_hp_lost(enemy))
		enemy.queue_free()
	await _settle()

	# One long frame gives the same hits as small steps: none skipped, none doubled.
	var long_foes: Array[Enemy] = []
	for spot in spots:
		long_foes.append(_new_enemy(GRUNT, spot))
	await _settle()
	var long_effect := TimedSkill.spawn(MirrorArraySkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MirrorArraySkill
	long_effect.set_physics_process(false)
	long_effect.tick(5.0)
	var long_ok := true
	for i in long_foes.size():
		long_ok = long_ok and _hp_lost(long_foes[i]) == steps_total[i]
	assert_true(long_ok, "one 5 second frame gives the same hits as small steps")
	for enemy in long_foes:
		enemy.queue_free()
	await _settle()

	# Fixed at the cast: the commander walks on and the pentagon stays; entering Commander mode does not end it.
	var held := _new_enemy(GRUNT, Vector3(0, 0, -1.5))
	await _settle()
	var fixed := TimedSkill.spawn(MirrorArraySkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MirrorArraySkill
	fixed.set_physics_process(false)
	fixed.origin()
	commander.global_position = Vector3(30.0, 0, 30.0)
	commander.aim_dir = Vector3.RIGHT
	await get_tree().physics_frame
	EventBus.town_state_changed.emit(true)
	await get_tree().process_frame
	assert_true(not fixed.is_queued_for_deletion(), "the commander entering Commander mode does not end the array")
	fixed.tick(3.0)
	assert_true(fixed.places()[0].is_equal_approx(Vector3(0, 0, -3.0)) and _hp_lost(held) >= beam_hit_amount,
			"the places stay where the cast put them, and the beam still hits (%d vs %d)" % [_hp_lost(held), beam_hit_amount])
	held.queue_free()
	commander.global_position = Vector3.ZERO
	commander.aim_dir = Vector3.FORWARD
	await _settle()

	# The preview is the circle the five mirrors stand on.
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_slot(&"mirror_array", 0, 1)
	var aim := SkillAim.of(runner, 0)
	assert_true(aim.shape == SkillAim.Shape.POINT and is_equal_approx(aim.reach, 8.0) and is_equal_approx(aim.area, 3.0), "the preview is a 3 m circle at the cursor, at most 8 m away")
	assert_true(aim.landing(&"mirror_array", commander, Vector3(0, 0, -20.0), Vector3.FORWARD).is_equal_approx(Vector3(0, 0, -8.0)), "a far cursor is held to the cast range")

	# The picture: five mirrors turned in, six legs, a band as wide as the beam, a ring as wide as the blast.
	var feel := SkillFeelFx.new()
	add_child(feel)
	var cast := TimedSkill.spawn(MirrorArraySkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MirrorArraySkill
	cast.set_physics_process(false)
	var fx := MirrorArrayFx.new()
	add_child(fx)
	fx.setup(cast, feel, RewardConfig.Tier.A, 1.0)
	# Drawn by hand: a long frame would fade the ring of the blast before it is checked.
	fx.set_process(false)
	fx._process(0.016)
	assert_true(fx._mirrors.multimesh.instance_count == 5 and fx._ribbon.multimesh.instance_count == 11 and fx._band.multimesh.instance_count == 11
			and is_equal_approx((fx._mirrors.multimesh.mesh as QuadMesh).size.y, 1.6), "one MultiMesh of five mirrors 1.6 m tall and eleven beam legs")
	var band_transform := fx._band_transforms[0]
	assert_true(is_equal_approx(band_transform.basis.z.length(), data.get_value(&"width", 1)) and is_equal_approx(band_transform.basis.x.length(), (cast.places()[0]).length()),
			"the band on the ground is as wide as the beam and as long as the leg")
	assert_true(fx.floor_material.render_priority < (load("res://art/materials/telegraph_ring.tres") as ShaderMaterial).render_priority and fx.floor_lift < 0.05,
			"the band is drawn before and lies under the enemy markers")
	assert_true(fx._facings[1].is_equal_approx(MirrorArraySkill.mirror_facings(cast.origin(), cast.places())[1]), "a mirror in the picture faces in toward the middle")
	_tick_to(cast, 1.61)
	fx._process(0.016)
	assert_true(not fx._beat_played, "no main beat before a mirror shatters")
	_tick_to(cast, 1.9)
	fx._process(0.016)
	var shards := _live_sprites(fx._sprites, SkillSprites.KIND_FRAGMENT).size()
	assert_true(fx._beat_played and shards > 0 and shards <= 60, "the main beat plays once at the first shatter and the shards number at most 60 (%d)" % shards)
	var ring_sizes := _live_sprites(fx._sprites, SkillSprites.KIND_RING).map(func(p: Dictionary) -> float: return p.size)
	assert_true(ring_sizes.any(func(size: float) -> bool: return is_equal_approx(size, 2.0 * data.get_value(&"radius", 1) / 0.95)), "the ground ring of a blast reaches the blast's radius")
	fx.set_process(true)
	assert_true(await _goes_away(fx), "the picture frees itself after the shards fade")
	var cut_cast := TimedSkill.spawn(MirrorArraySkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MirrorArraySkill
	cut_cast.set_physics_process(false)
	var cut_fx := MirrorArrayFx.new()
	add_child(cut_fx)
	cut_fx.setup(cut_cast, feel, RewardConfig.Tier.A, 1.0)
	cut_cast.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(await _goes_away(cut_fx), "an array cut short takes the picture away at once")
	feel.free()
	commander.free()


func test_ice_lotus() -> void:
	print("\n[GROUP 11i] Ice Lotus")
	var data := _skill("ice_lotus")
	assert_true(data.get_value(&"damage", 1) == 364.0
			and data.get_value(&"radius", 1) == 5.0 and data.get_value(&"trigger_radius", 1) == 2.0 and data.get_value(&"fuse", 1) == 2.0
			and data.get_value(&"freeze", 1) == 3.0 and data.get_value(&"cast_range", 1) == 10.0,
			"364 percent, a 2 m trap ring, a 2 s fuse, a 5 m burst that freezes for 3 s, 10 m cast range")
	var probe := _new_commander()
	var clip: Dictionary = probe.CAST_SKILLS.get(&"ice_lotus", {})
	assert_true(not clip.is_empty() and is_equal_approx(float(clip.time), 0.5) and clip.clip == probe.CAST_SKILLS[&"lightning_strike"].clip,
			"it casts for 0.5 s with the same clip as Lightning Strike")
	probe.free()

	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_slot(&"ice_lotus", 0, 1)
	var aim := SkillAim.of(runner, 0)
	assert_true(aim.shape == SkillAim.Shape.POINT and is_equal_approx(aim.reach, 10.0) and is_equal_approx(aim.area, 5.0),
			"the preview is a 5 m circle at the cursor, at most 10 m away")
	assert_true(aim.landing(&"ice_lotus", commander, Vector3(30, 0, 0), Vector3.FORWARD).is_equal_approx(Vector3(10, 0, 0)), "a far cursor is clamped to the cast range")

	# The trap waits until an enemy steps within 2 m, then grows for 2 s and bursts: damage and a freeze within 5 m.
	var centre := Vector3(60, 0, 60)
	var stepper := _new_enemy(GRUNT, centre + Vector3(4.5, 0, 0))
	var inside := _new_enemy(GRUNT, centre + Vector3(0, 0, 4.2))
	var outside := _new_enemy(GRUNT, centre + Vector3(0, 0, 8.0))
	var bystander := _new_enemy(GRUNT, centre + Vector3(8.0, 0, 8.0))
	await _settle()
	var hit_amount := DamageInfo.skill_hit(364.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var effect := TimedSkill.spawn(IceLotusSkill.new(), commander, data, 1, 1.0, centre, true) as IceLotusSkill
	effect.set_physics_process(false)
	assert_true(not effect.cooldown_from_end() and effect.effect_length() == 0.0 and not effect.ends_with_commander() and not effect.stops_with_cast(),
			"the cooldown counts from the cast and the trap is left on the field")
	var moments: Array[StringName] = []
	var moment_listener := func(id: StringName, moment: StringName, _point: Vector3) -> void:
		if id == &"ice_lotus":
			moments.append(moment)
	EventBus.skill_moment.connect(moment_listener)
	var bursts: Array = []
	effect.exploded.connect(func(point: Vector3, reach: float, frozen: int) -> void: bursts.append([point, reach, frozen]))
	var feel := SkillFeelFx.new()
	add_child(feel)
	var fx := IceLotusFx.new()
	add_child(fx)
	fx.setup(effect, feel, RewardConfig.Tier.B, 1.0)
	_tick_steps(effect, 3.0)
	assert_true(not effect.is_primed() and is_equal_approx(effect.ring_radius(), 2.0) and bursts.is_empty(), "nobody on the trap: it waits, its ring is 2 m")
	var reaction := HitReactionManager.new()
	add_child(reaction)
	UnitMarkers._set_overlay(inside, UnitMarkers.OUTLINE_MATERIALS[0])
	stepper.global_position = centre + Vector3(1.5, 0, 0)
	await _settle()
	_tick_steps(effect, 3.2)
	assert_true(effect.is_primed() and moments.has(&"bloom") and effect.progress() < 0.2, "an enemy within 2 m primes the trap")
	_tick_steps(effect, 4.2)
	assert_true(is_equal_approx(effect.progress(), 0.5) or absf(effect.progress() - 0.5) < 0.1, "a second later the fuse is half burnt")
	assert_true(effect.ring_radius() > 3.0 and effect.ring_radius() < 4.0, "the ring has grown toward the 5 m of the burst (%.2f)" % effect.ring_radius())
	assert_true(_hp_lost(stepper) == 0 and bursts.is_empty(), "nothing is hurt before the fuse is out")
	await get_tree().process_frame
	fx._update()
	assert_true(fx._last_progress > 0.3, "the petals open as the fuse burns (%.2f)" % fx._last_progress)
	_tick_steps(effect, 5.4)
	assert_true(bursts.size() == 1 and (bursts[0][0] as Vector3).is_equal_approx(centre) and is_equal_approx(bursts[0][1], 5.0) and bursts[0][2] == 2,
			"the burst is at the trap, 5 m wide, and freezes the two enemies within it")
	assert_true(_hp_lost(stepper) == hit_amount and _hp_lost(inside) == hit_amount and _hp_lost(outside) == 0 and _hp_lost(bystander) == 0,
			"each enemy within 5 m takes the damage once, the ones outside none (%d, %d, %d)" % [_hp_lost(stepper), _hp_lost(inside), _hp_lost(outside)])
	for foe in [stepper, inside]:
		assert_true(foe.frozen_timer > 2.5 and foe.current_state == Enums.EnemyState.STAGGER and foe.anim_player.speed_scale == 0.0,
				"a frozen enemy is stunned and its animation is paused")
	assert_true(outside.frozen_timer == 0.0 and outside.current_state != Enums.EnemyState.STAGGER, "an enemy outside is not frozen")
	assert_true(moments.has(&"shatter") and effect.is_done(), "the burst is announced for the sound and the trap is done")
	EventBus.skill_moment.disconnect(moment_listener)
	await get_tree().create_timer(reaction.flash_time + 0.2).timeout
	for foe in [stepper, inside]:
		assert_true(foe.anim_player.speed_scale == 0.0, "the hit's own stop does not start a frozen clip again")
		var bare := HitReactionManager.body_meshes(foe).filter(func(mesh: GeometryInstance3D) -> bool: return mesh.material_overlay != Enemy.FREEZE_MATERIAL)
		assert_true(bare.is_empty(), "after the hit flash the ice is on every body mesh, outlined or not (%d bare)" % bare.size())
	# The freeze lets go after its time.
	stepper.stagger_timer = 0.05
	stepper.frozen_timer = 0.05
	for i in 6:
		stepper._physics_process(0.02)
	assert_true(stepper.frozen_timer == 0.0 and stepper.anim_player.speed_scale > 0.0, "when the freeze ends the animation runs again")
	assert_true(stepper.find_children("*", "GeometryInstance3D", true, false).all(func(node: Node) -> bool: return (node as GeometryInstance3D).material_overlay == null),
			"and the ice is gone")
	inside.frozen_timer = 0.01
	inside.stagger_timer = 0.01
	inside._physics_process(0.02)
	assert_true(HitReactionManager.body_meshes(inside).all(func(mesh: GeometryInstance3D) -> bool: return mesh.material_overlay == UnitMarkers.OUTLINE_MATERIALS[0]),
			"a thawed straggler gets its outline back")
	reaction.free()
	assert_true(not stepper.apply_freeze(2.0) and stepper.frozen_timer == 0.0, "a freeze is refused during the stun cool-down")
	stepper.stun_immunity_timer = 0.0
	assert_true(stepper.apply_freeze(2.0) and stepper.frozen_timer == 2.0, "once the cool-down is over the unit can be frozen again")
	fx.free()
	feel.free()

	# More than ten traps: the oldest that is not stepped on goes.
	var traps: Array = []
	for i in 12:
		var trap := TimedSkill.spawn(IceLotusSkill.new(), commander, data, 1, 1.0, Vector3(40 + i, 0, 40), true) as IceLotusSkill
		trap.set_physics_process(false)
		traps.append(trap)
		await get_tree().process_frame
	var alive := traps.filter(func(trap) -> bool: return is_instance_valid(trap) and not trap.is_queued_for_deletion())
	assert_true(alive.size() == IceLotusSkill.MAX_TRAPS and not is_instance_valid(traps[0]) and not is_instance_valid(traps[1]) and is_instance_valid(traps[11]),
			"at most 10 traps stand: the two oldest were taken away (%d alive)" % alive.size())
	for trap in traps:
		if is_instance_valid(trap):
			trap.free()

	# Three charges: a cast uses one, one comes back each cooldown, the HUD is told the number.
	runner.set_skill_slot(&"ice_lotus", 0, 1)
	var shown: Array = []
	var listener := func(skill_id: StringName, count: int, most: int) -> void:
		if skill_id == &"ice_lotus":
			shown.append([count, most])
	EventBus.skill_charges_changed.connect(listener)
	runner._stacks_shown.clear()
	runner._refresh_charges()
	assert_true(runner.stacks_of(&"ice_lotus") == 3 and not shown.is_empty() and shown.back() == [3, 3], "a held lotus starts with three charges and tells the HUD")
	commander.aim_point = Vector3(30, 0, 0)
	var cast_data := runner.activate(0)
	assert_true(cast_data == data and runner.stacks_of(&"ice_lotus") == 2 and runner.can_use(0), "a cast uses one charge and the skill can be used again at once")
	runner._refresh_charges()
	assert_true(shown.back() == [2, 3], "the HUD is told two are left")
	var cooldown := SkillRunner.REWARD_CONFIG.tier_cooldown(RewardConfig.Tier.B)
	assert_true(absf(runner.get_cooldown_left(0) - cooldown) < 0.2, "the next charge takes the skill's own cooldown")
	runner.activate(0)
	runner.activate(0)
	assert_true(runner.stacks_of(&"ice_lotus") == 0 and not runner.can_use(0) and runner.activate(0) == null, "with no charge left the skill cannot be used")
	assert_true(absf(runner.get_cooldown_left(0) - cooldown) < 0.2, "the cooldown kept counting the first charge back through the casts")
	runner.tick(cooldown + 0.1)
	assert_true(runner.stacks_of(&"ice_lotus") == 1 and runner.can_use(0), "a cooldown later one charge is back")
	assert_true(runner.get_cooldown_left(0) > cooldown - 0.5, "and the next one starts counting")
	for i in int((cooldown * 2.0 + 0.2) / 0.5) + 1:
		runner.tick(0.5)
	assert_true(runner.stacks_of(&"ice_lotus") == 3 and runner.get_cooldown_left(0) == 0.0, "two more cooldowns and all three are back, nothing left counting")
	# The skill lab's reset sets every cooldown to zero: the charges are filled, and with one missing and nothing counting, the count starts again.
	commander.is_dodging = false
	runner.activate(0)
	runner.reset_cooldowns()
	assert_true(runner.stacks_of(&"ice_lotus") == 3, "resetting the cooldowns gives every charge back")
	runner.activate(0)
	runner._cooldowns[&"ice_lotus"] = 0.0
	runner.tick(0.1)
	assert_true(runner.get_cooldown_left(0) > 0.0, "a missing charge with no count running starts counting again")
	EventBus.skill_charges_changed.disconnect(listener)
	for node: Node in commander.get_parent().get_children():
		if node is IceLotusSkill:
			node.free()
	for node: Node in [commander, stepper, inside, outside, bystander]:
		node.free()
	await get_tree().process_frame


func _chain_hit(data: SkillData, commander: Node3D, index: int) -> int:
	var percent := data.get_value(&"damage", 1) * pow(ChainBoltSkill.STRIKE_GROWTH, float(index))
	return DamageInfo.skill_hit(percent, 1.0, data.damage_type, commander, Vector3.FORWARD).amount


## Spawns a chain bolt for the commander, stepped by hand; its struck signals fill log with [index, kind, where].
func _chain_cast(data: SkillData, commander: Node3D, log: Array) -> ChainBoltSkill:
	var effect := TimedSkill.spawn(ChainBoltSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as ChainBoltSkill
	effect.set_physics_process(false)
	effect.struck.connect(func(index: int, _from: Vector3, to: Vector3, _value: float, kind: ChainBoltSkill.Kind) -> void: log.append([index, kind, to]))
	return effect


func test_chain_bolt() -> void:
	print("\n[GROUP 11j] Chain Bolt")
	# The bolt jumps far enough to find a unit an earlier group left behind.
	for left in get_tree().get_nodes_in_group(&"enemy"):
		left.free()
	var data := _skill("chain_bolt")
	assert_true(data.get_value(&"damage", 1) == 35.0
			and data.get_value(&"range", 1) == 8.0 and is_equal_approx(data.get_value(&"jump_range", 1), 9.1) and data.get_value(&"radius", 1) == 2.5
			and data.get_value(&"strikes", 1) == 8.0,
			"35 percent for the first strike, 8 strikes, 8 m range, 9.1 m jump, 2.5 m round the cursor")
	var strikes := roundi(data.get_value(&"strikes", 1))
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

	# As many enemies in a row as strikes: rising strikes in order, 0.08 s apart, the first at 0.1 s.
	commander.aim_dir = Vector3.FORWARD
	commander.aim_point = Vector3(0, 0, -3)
	var row: Array[Enemy] = []
	for i in strikes:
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
	var last := strikes - 1
	for n in range(1, strikes):
		_tick_to(effect, ChainBoltSkill.strike_time(n) + 0.001)
		assert_true(log.size() == n + 1 and _hp_lost(row[n]) == _chain_hit(data, commander, n) and _hp_lost(row[mini(n + 1, last)]) == (0 if n < last else _hp_lost(row[last])),
				"strike %d hits the next enemy of the row for %d (%d)" % [n, _chain_hit(data, commander, n), _hp_lost(row[n])])
	var rising := true
	for n in range(1, strikes):
		rising = rising and _chain_hit(data, commander, n) > _chain_hit(data, commander, n - 1)
	assert_true(rising and _chain_hit(data, commander, last) > 4.0 * _chain_hit(data, commander, 0), "the values rise more than four times over the strikes")
	assert_true(log.map(func(entry: Array) -> int: return entry[0]) == range(strikes) and log[0][1] == ChainBoltSkill.Kind.FIRST and log[3][1] == ChainBoltSkill.Kind.JUMP,
			"the strikes come in order, the first one as a first strike and the rest as jumps")
	assert_true(effect.is_done() and moments.count(&"strike") == strikes and moments.back() == &"final", "a strike moment for each strike and a final one are announced (%s)" % [moments])
	assert_true(row[2].global_position == Vector3(0, 0, -6.0) and row[2]._nudge_timer <= 0.0 and row[2].slow_timer <= 0.0 and row[2].poise_break_timer <= 0.0,
			"the enemy is not moved, slowed or stunned")
	EventBus.skill_moment.disconnect(moment_listener)
	for enemy in row:
		enemy.free()

	# Two enemies: the second takes every strike after the first, all of them in full.
	var first := _new_enemy(GRUNT, Vector3(0, 0, -3))
	var second := _new_enemy(GRUNT, Vector3(0, 0, -6))
	await _settle()
	log.clear()
	var pair := _chain_cast(data, commander, log)
	_tick_to(pair, ChainBoltSkill.strike_time(last) + 0.001)
	var expect := 0
	for n in range(1, strikes):
		expect += _chain_hit(data, commander, n)
	assert_true(_hp_lost(first) == _chain_hit(data, commander, 0), "the first enemy took only the first strike")
	assert_true(_hp_lost(second) == expect and log.size() == strikes, "the second enemy took the rest in full (%d vs %d)" % [_hp_lost(second), expect])
	assert_true(log[1][1] == ChainBoltSkill.Kind.JUMP and log[2][1] == ChainBoltSkill.Kind.REPEAT and log[last][1] == ChainBoltSkill.Kind.REPEAT, "the strikes after the jump are marked as repeats")

	# One long frame gives the same result as small steps.
	var first_lost := _hp_lost(first)
	var second_lost := _hp_lost(second)
	first.health.hp = first.health.max_hp
	second.health.hp = second.health.max_hp
	log.clear()
	var long_frame := _chain_cast(data, commander, log)
	long_frame.tick(5.0)
	assert_true(_hp_lost(first) == first_lost and _hp_lost(second) == second_lost and log.size() == strikes and long_frame.is_done(),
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

	# An enemy 10 m from the last one is not reached, one at 8 m is. Played away from the enemies of the other cases.
	var side := Vector3(-40, 0, 0)
	commander.global_position = side
	commander.aim_point = side + Vector3(0, 0, -3)
	var anchor_enemy := _new_enemy(GRUNT, side + Vector3(0, 0, -3))
	var far := _new_enemy(GRUNT, side + Vector3(0, 0, -13.0))
	second.health.hp = second.health.max_hp
	second.global_position = side + Vector3(12, 0, -3)
	await _settle()
	log.clear()
	var reach := _chain_cast(data, commander, log)
	_tick_to(reach, 1.0)
	assert_true(_hp_lost(far) == 0 and _hp_lost(second) == 0 and _hp_lost(anchor_enemy) > 0,
			"an enemy 10 m from the last one is out of reach, so the strikes fall again on the first (%d %d %d)" % [_hp_lost(far), _hp_lost(second), _hp_lost(anchor_enemy)])
	far.global_position = side + Vector3(0, 0, -11.0)
	await _settle()
	var near_log: Array = []
	var near := _chain_cast(data, commander, near_log)
	_tick_to(near, 1.0)
	assert_true(_hp_lost(far) > 0, "an enemy 8 m from the last one is reached")
	for node: Node in [anchor_enemy, far, second]:
		node.free()
	commander.global_position = Vector3.ZERO
	commander.aim_point = Vector3(0, 0, -3)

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
	assert_true(data.get_value(&"damage", 1) == 20.0
			and data.get_value(&"radius", 1) == 5.0 and is_equal_approx(data.get_value(&"star_radius", 1), 1.9) and data.get_value(&"cast_range", 1) == 12.0
			and not data.values.has(&"final_damage"),
			"20 percent a star landing, a 5 m ring, 1.9 m blasts, 12 m cast range, no big last star")
	var probe := _new_commander()
	var clip: Dictionary = probe.CAST_SKILLS.get(&"star_shower", {})
	assert_true(not clip.is_empty() and is_equal_approx(float(clip.time), 0.5) and is_equal_approx(float(clip.clip_time), 0.5)
			and clip.clip == probe.CAST_SKILLS[&"ice_lotus"].clip, "it raises the hand and the cast takes 0.5 s")
	assert_true(not probe.DODGE_TAKES_EFFECT.has(&"star_shower"), "a dodge does not tell it the cast was cut")
	probe.free()
	assert_true(SkillRunner.keep_after(&"star_shower", true) == 0.0, "a cut cast keeps its stars from the first second")

	var commander := _new_commander()
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_slot(&"star_shower", 0, 1)
	var aim := SkillAim.of(runner, 0)
	assert_true(aim.shape == SkillAim.Shape.POINT and is_equal_approx(aim.reach, 12.0) and is_equal_approx(aim.area, 5.0),
			"the preview is a 5 m circle at the cursor, at most 12 m away")
	assert_true(aim.landing(&"star_shower", commander, Vector3(30, 0, 0), Vector3.FORWARD).is_equal_approx(Vector3(12, 0, 0)), "a far cursor is clamped to the cast range")

	var star_hit := DamageInfo.skill_hit(20.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var centre := Vector3(80, 0, 80)
	var crowd: Array[Enemy] = []
	for i in 12:
		var angle := TAU * float(i) / 12.0
		var ring_enemy := _new_enemy(GRUNT, centre + Vector3(sin(angle), 0, cos(angle)) * (1.0 + float(i % 3)))
		ring_enemy.health.max_hp = 100000
		ring_enemy.health.hp = 100000
		crowd.append(ring_enemy)
	var crowd_in_ring := crowd.size()
	var outsider := _new_enemy(GRUNT, centre + Vector3(9.0, 0, 0))
	await _settle()
	var marks: Array = []
	var lands: Array = []
	var effect := _shower_cast(data, commander, centre, marks, lands)
	assert_true(not effect.cooldown_from_end() and effect.effect_length() == 0.0 and not effect.ends_with_commander() and effect.stops_with_cast(),
			"the cooldown counts from the cast and the stars are left on the field")
	effect.rng.seed = 7
	var feel := SkillFeelFx.new()
	add_child(feel)
	var fx := StarShowerFx.new()
	add_child(fx)
	fx.setup(effect, feel, RewardConfig.Tier.A, 1.0)
	fx.set_process(false)
	_tick_to(effect, 0.0)
	assert_true(marks.size() == 1 and marks[0][3] == false, "the first spot is chosen at the moment of the cast")
	_tick_to(effect, 0.09)
	assert_true(marks.size() == 1, "the next one waits 0.1 s")
	_tick_to(effect, 3.0)
	assert_true(marks.size() == 30, "thirty spots in 2.9 s")
	var inside_ring := marks.all(func(entry: Array) -> bool:
		return Vector2((entry[1] as Vector3).x - centre.x, (entry[1] as Vector3).z - centre.z).length() <= 5.0001)
	assert_true(inside_ring and marks.all(func(entry: Array) -> bool: return is_equal_approx(entry[2], 1.9)),
			"every spot lies inside the 5 m ring and every star blasts 1.9 m")
	var spread := false
	for i in range(1, marks.size()):
		spread = spread or not (marks[i][1] as Vector3).is_equal_approx(marks[0][1])
	assert_true(spread, "the spots differ")
	_tick_to(effect, 3.6)
	assert_true(lands.size() == 30 and lands.all(func(entry: Array) -> bool: return entry[3] == (entry[0] == 29)), "all thirty stars land, the last one marked as the last")
	var total_taken := 0
	for foe in crowd:
		total_taken += foe.health.max_hp - foe.health.hp
	assert_true(total_taken > 0 and total_taken == 30 * crowd_in_ring * star_hit, "every enemy in the ring takes every landing (%d vs %d x 30 x %d)" % [total_taken, crowd_in_ring, star_hit])
	assert_true(outsider.health.hp == outsider.health.max_hp, "an enemy past the ring and the blast takes nothing")
	assert_true(crowd.all(func(foe: Enemy) -> bool: return foe._nudge_timer <= 0.0 and foe.slow_timer <= 0.0 and foe.poise_break_timer <= 0.0),
			"nobody is moved, slowed or stunned")
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the skill is over after the last star")

	# The picture: one ring as wide as the ring of the skill, a star for every mark, an explosion for every landing.
	fx._update()
	assert_true(fx._stars.size() == 30 and fx._marks.multimesh.instance_count == 30, "the picture has a star for each spot")
	assert_true(is_equal_approx(fx._ring_radius, 5.0), "the one ring on the ground is the 5 m ring of the skill (%f)" % fx._ring_radius)
	var bursts := _live_sprites(fx._sprites, SkillSprites.KIND_BURST).size()
	assert_true(bursts > 0, "the stars explode when they land (%d bursts)" % bursts)
	fx.free()
	feel.free()

	# One long frame still marks and lands every star once.
	for foe in crowd:
		foe.health.hp = foe.health.max_hp
	var long_marks: Array = []
	var long_lands: Array = []
	var long_effect := _shower_cast(data, commander, centre, long_marks, long_lands)
	long_effect.tick(5.0)
	assert_true(long_marks.size() == 30 and long_lands.size() == 30, "one 5 s frame makes and lands all thirty stars, once each (%d marks, %d lands)" % [long_marks.size(), long_lands.size()])

	# A dodge out of the cast leaves every star to fall.
	var dodged_marks: Array = []
	var dodged_lands: Array = []
	var dodged_effect := _shower_cast(data, commander, centre, dodged_marks, dodged_lands)
	_tick_to(dodged_effect, 0.25)
	commander._cast_clip = commander.ANIM_CAST_RAISE
	commander._cast_skill = &"star_shower"
	commander._interrupt_skill(true)
	assert_true(commander._cast_clip == &"" and not dodged_effect._stopped, "a dodge frees the commander and does not stop the stars")
	dodged_effect.tick(5.0)
	assert_true(dodged_marks.size() == 30 and dodged_lands.size() == 30, "all thirty still land")

	# A cut cast stops new spots: the ones already chosen still fall.
	var cut_marks: Array = []
	var cut_lands: Array = []
	var cut_effect := _shower_cast(data, commander, centre, cut_marks, cut_lands)
	_tick_to(cut_effect, 0.25)
	EventBus.skill_cast_interrupted.emit(&"star_shower")
	assert_true(cut_effect._stopped and not cut_effect.is_queued_for_deletion(), "a cut cast stops choosing spots and keeps the stars")
	cut_effect.tick(3.0)
	assert_true(cut_marks.size() == 3 and cut_lands.size() == 3, "the three spots chosen by 0.25 s land and nothing else (%d marks, %d lands)" % [cut_marks.size(), cut_lands.size()])
	for foe in crowd:
		foe.free()
	outsider.free()
	commander.free()
	await get_tree().process_frame


func test_after_image() -> void:
	print("\n[GROUP 11l] After Image")
	var data := _skill("after_image")
	assert_true(data.get_value(&"damage", 1) == 121.0
			and is_equal_approx(data.get_value(&"radius", 1), 5.2) and not data.values.has(&"duration") and data.damage_type == 3,
			"121 percent an image, a 5.2 m burst, magic damage, no duration")

	var commander := _new_commander()
	commander.aim_dir = Vector3.FORWARD
	commander.face_toward(Vector3.FORWARD)
	var hit_amount := DamageInfo.skill_hit(121.0, 1.0, data.damage_type, commander, Vector3.FORWARD).amount
	var near := _new_enemy(GRUNT, Vector3(0, 0, -3.5))
	var far := _new_enemy(GRUNT, Vector3(0, 0, -6.0))
	near.health.max_hp = 100000
	near.health.hp = 100000
	far.health.max_hp = 100000
	far.health.hp = 100000
	await _settle()
	var effect := TimedSkill.spawn(AfterImageSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as AfterImageSkill
	effect.set_physics_process(false)
	assert_true(not effect.cooldown_from_end() and effect.effect_length() == 0.0 and not effect.is_active(), "the cast is a press, it leaves no effect time")
	var lefts: Array[Vector3] = []
	var bursts: Array[Vector3] = []
	effect.image_left.connect(func(_index: int, point: Vector3) -> void: lefts.append(point))
	effect.burst.connect(func(_index: int, point: Vector3, _beat: bool) -> void: bursts.append(point))
	var feel := SkillFeelFx.new()
	add_child(feel)
	var fx := AfterImageFx.new()
	add_child(fx)
	fx.setup(effect, feel, RewardConfig.Tier.B, 1.0)
	_tick_to(effect, 0.0)
	_tick_steps(effect, 0.02)
	assert_true(lefts.size() == 1 and lefts[0].is_equal_approx(Vector3.ZERO) and effect.image_states().size() == 1, "the image is left where the dash began")
	assert_true(commander.is_dodging, "the commander dashes at once")
	assert_true(commander.get(&"_dodge_dir").is_equal_approx(Vector3.FORWARD), "forward along the aim")
	assert_true(bursts.is_empty() and _hp_lost(near) == 0, "nothing bursts before 0.5 s")
	_tick_steps(effect, 0.52)
	assert_true(bursts.size() == 1 and bursts[0].is_equal_approx(Vector3.ZERO), "the image bursts 0.5 s after the dash at the place it was left")
	assert_true(_hp_lost(near) == hit_amount and _hp_lost(far) == 0, "enemies within 4 m take the damage once, farther ones none (%d vs %d)" % [_hp_lost(near), hit_amount])
	assert_true(not is_instance_valid(effect) or effect.is_queued_for_deletion(), "the skill ends with the burst")
	fx.free()
	feel.free()

	# The image bursts even when the commander goes to town.
	var lone := TimedSkill.spawn(AfterImageSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as AfterImageSkill
	lone.set_physics_process(false)
	_tick_steps(lone, 0.02)
	EventBus.town_state_changed.emit(true)
	_tick_steps(lone, 0.6)
	assert_true(not is_instance_valid(lone) or lone.is_queued_for_deletion(), "the image bursts after the commander is cut away")
	commander.is_dodging = false
	near.free()
	far.free()

	# Through the runner: three charges, a third of the cooldown each, a short gap after every dash.
	var runner: SkillRunner = commander.skill_runner
	runner.set_skill_slot(&"after_image", 0, 1)
	var cooldown := SkillRunner.REWARD_CONFIG.tier_cooldown(RewardConfig.Tier.B)
	assert_true(runner.stacks_of(&"after_image") == 3 and is_equal_approx(runner.recharge_of(&"after_image"), cooldown / 3.0), "three charges, one back every third of the cooldown")
	var cast := runner.activate(0)
	assert_true(cast == data and runner.stacks_of(&"after_image") == 2, "a press uses one charge")
	assert_true(not runner.can_use(0), "the next press waits for the dash and its recovery")
	runner.tick(commander.skill_dash_time() + AfterImageSkill.DASH_RECOVERY * 0.5)
	assert_true(not runner.can_use(0), "still inside the recovery")
	runner.tick(0.1)
	assert_true(runner.can_use(0), "then the next dash is ready")
	assert_true(absf(runner.get_cooldown_left(0) - cooldown / 3.0) < 0.5, "the cooldown ring counts the next charge")
	commander.is_dodging = false
	runner.activate(0)
	runner.tick(1.0)
	runner.activate(0)
	assert_true(runner.stacks_of(&"after_image") == 0, "three presses use all three charges")
	runner.tick(cooldown / 3.0 + 0.1)
	assert_true(runner.stacks_of(&"after_image") == 1, "a third of the cooldown later one charge is back")
	for node: Node in commander.get_parent().get_children():
		if node is AfterImageSkill:
			node.free()
	commander.free()
	await get_tree().process_frame


## A Moon Beat cast on its own clock, with an enemy at 2 m, 5 m and 7.5 m. presses are the seconds of the cast
## at which the key is pressed again; the clock runs to until. Returns the effect, the enemies, the waves seen
## (clock, radius, on_beat, main_beat) and the sound moments.
func _beat_run(data: SkillData, commander: CharacterBody3D, presses: Array[float], until: float) -> Dictionary:
	var near := _new_enemy(GRUNT, Vector3(2.0, 0, 0))
	var middle := _new_enemy(GRUNT, Vector3(5.0, 0, 0))
	var far := _new_enemy(GRUNT, Vector3(7.5, 0, 0))
	await _settle()
	var effect := TimedSkill.spawn(MoonBeatSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MoonBeatSkill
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
	assert_true(data.get_value(&"damage", 1) == 195.0
			and data.get_value(&"radius", 1) == 6.0 and data.damage_type == Enums.DamageType.MAGIC and data.get_value(&"perfect_mult", 1) == 2.0,
			"195 percent a wave on the beat, 6 m, magic damage, the perfect third wave twice as hard")
	assert_true(is_equal_approx(MoonBeatSkill.ring_radius_at(0.0), 4.0) and is_equal_approx(MoonBeatSkill.ring_radius_at(0.4), 2.5)
			and absf(MoonBeatSkill.ring_radius_at(0.7999) - 1.0) < 0.001 and is_equal_approx(MoonBeatSkill.ring_radius_at(0.8), 4.0)
			and absf(MoonBeatSkill.ring_radius_at(2.3999) - 1.0) < 0.001 and is_equal_approx(MoonBeatSkill.ring_radius_at(2.4), 1.0)
			and is_equal_approx(MoonBeatSkill.ring_radius_at(2.5), 1.0), "the ring is 4 m at each beat's start and on the 1 m line at its end")
	assert_true(is_equal_approx(MoonBeatSkill.ring_radius_at(0.2) - MoonBeatSkill.ring_radius_at(0.4), MoonBeatSkill.ring_radius_at(0.4) - MoonBeatSkill.ring_radius_at(0.6))
			and is_equal_approx(MoonBeatSkill.ring_radius_at(1.0) - MoonBeatSkill.ring_radius_at(1.2), MoonBeatSkill.ring_radius_at(0.2) - MoonBeatSkill.ring_radius_at(0.4)),
			"it closes at a constant speed, the same in every beat")
	assert_true(is_equal_approx(MoonBeatSkill.beat_end(0), 0.8) and is_equal_approx(MoonBeatSkill.beat_end(1), 1.6)
			and is_equal_approx(MoonBeatSkill.beat_end(2), 2.4) and absf(MoonBeatSkill.total_time() - 2.65) < 0.001, "the beats end at 0.8, 1.6 and 2.4 s and the effect at 2.65 s")

	var commander := _new_commander()
	commander.aim_dir = Vector3.RIGHT
	var full := DamageInfo.skill_hit(195.0, 1.0, data.damage_type, commander, Vector3.RIGHT).amount
	var half := DamageInfo.skill_hit(97.5, 1.0, data.damage_type, commander, Vector3.RIGHT).amount
	var perfect := DamageInfo.skill_hit(195.0 * data.get_value(&"perfect_mult", 1), 1.0, data.damage_type, commander, Vector3.RIGHT).amount
	var big := MoonBeatSkill.beat_end(0)

	# The window round a beat: 0.25 s either side counts, 0.26 s does not.
	for case: Array in [[-0.26, false], [-0.25, true], [0.0, true], [0.25, true], [0.26, false]]:
		var at: float = big + float(case[0])
		var run := await _beat_run(data, commander, [at], 1.2)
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
	# Checked at once: a frame later the effect may be freed already.
	assert_true(none.effect.is_queued_for_deletion(), "the effect is over after the last window")
	_beat_free(none)
	await _settle()

	# All three on time: three big waves, only the third is the main beat.
	var all := await _beat_run(data, commander, [MoonBeatSkill.beat_end(0), MoonBeatSkill.beat_end(1), MoonBeatSkill.beat_end(2)], 3.0)
	assert_true(all.waves.size() == 3 and all.waves.all(func(w: Array) -> bool: return bool(w[2]) and is_equal_approx(float(w[1]), 6.0))
			and not bool(all.waves[0][3]) and not bool(all.waves[1][3]) and bool(all.waves[2][3]), "three waves of 6 m, the main beat on the third only")
	assert_true(_hp_lost(all.near) == 2 * full + perfect and _hp_lost(all.middle) == 2 * full + perfect and _hp_lost(all.far) == 0,
			"each wave hits each enemy once, the third twice as hard with every beat on time, none beyond 6 m (%d %d)" % [_hp_lost(all.near), _hp_lost(all.middle)])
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
	var wrong := await _beat_run(data, commander, [0.3, big], 1.2)
	assert_true(wrong.effect.result_of(0) == MoonBeatSkill.Result.MISS and wrong.waves.size() == 1 and not bool(wrong.waves[0][2])
			and _hp_lost(wrong.near) == half, "an early press and then one on the beat stays a miss, with the small wave")
	_beat_free(wrong)
	await _settle()
	# The first 0.25 s of the next beat belong to the beat that just ended when it has no press; not otherwise.
	var spill := await _beat_run(data, commander, [big + 0.1], 1.0)
	assert_true(spill.effect.result_of(0) == MoonBeatSkill.Result.HIT and spill.effect.result_of(1) == MoonBeatSkill.Result.PENDING,
			"a press 0.1 s into the next beat counts for the beat before")
	_beat_free(spill)
	await _settle()
	var late := await _beat_run(data, commander, [MoonBeatSkill.beat_end(2) + 0.1], 3.0)
	assert_true(late.effect.result_of(2) == MoonBeatSkill.Result.HIT and late.waves.size() == 3 and _hp_lost(late.near) == full + 2 * half,
			"the last window runs on to 2.65 s: a press at 2.5 s is on the beat (%d)" % _hp_lost(late.near))
	_beat_free(late)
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
				"x%d: a press 0.25 s early on the real clock is on the beat" % int(scale))
		timed.free()
		timed = TimedSkill.spawn(MoonBeatSkill.new(), commander, data, 1, 1.0, commander.global_position, true) as MoonBeatSkill
		timed.set_physics_process(false)
		origin = TimeManager.pausable_real_time
		TimeManager.pausable_real_time = origin + big + 0.26
		timed.repress()
		timed.tick(0.0)
		assert_true(timed.result_of(0) == MoonBeatSkill.Result.MISS and timed.result_of(1) == MoonBeatSkill.Result.MISS,
				"x%d: a press 0.26 s late is a miss, and it is an early press of the next beat" % int(scale))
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
	await _settle_drawn()
	assert_true(is_equal_approx(float(ShaderParams.get_param(fx._ground, &"ring")), MoonBeatSkill.ring_radius_at(0.3))
			and is_equal_approx(float(ShaderParams.get_param(fx._ground, &"target")), 1.0), "the ring is at the skill's distance and the line at 1 m (%s %s)" % [ShaderParams.get_param(fx._ground, &"ring"), ShaderParams.get_param(fx._ground, &"target")])
	assert_true(float(ShaderParams.get_param(fx._ground, &"counting")) == 0.0, "the line is thin outside the window")
	drawn.set_clock(big - 0.11)
	await _settle_drawn()
	assert_true(float(ShaderParams.get_param(fx._ground, &"counting")) == 1.0, "the line is thick while a press counts")
	drawn.set_clock(big - 0.03)
	drawn.repress()
	drawn.set_clock(big - 0.03)
	await _settle_drawn()
	var pips: Vector3 = ShaderParams.get_param(fx._ground, &"pips")
	assert_true(float(ShaderParams.get_param(fx._ground, &"counting")) == 0.0 and pips == Vector3(1, 0, 0), "after the beat took its press the line is thin again and the first pip shows a hit")
	assert_true(fx._waves.size() == 1 and fx._waves[0].on_beat and is_equal_approx(float(fx._waves[0].radius), 6.0), "a wave on the beat ends on the 6 m radius")
	drawn.set_clock(MoonBeatSkill.window_end(1) + 0.01)
	await _settle_drawn()
	pips = ShaderParams.get_param(fx._ground, &"pips")
	var missed: Dictionary = fx._waves.back()
	assert_true(pips == Vector3(1, 2, 0) and not missed.on_beat and is_equal_approx(float(missed.radius), small_radius), "a miss shows its pip and its wave ends on 3.5 m")
	drawn.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(await _goes_away(fx), "a cut cast takes the picture away and it frees itself")
	feel.free()
	commander.free()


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
	assert_true(data.get_value(&"damage", 1) == 600.0
			and data.get_value(&"star_damage", 1) == 104.0
			and data.get_value(&"radius", 1) == 3.0 and data.get_value(&"stun", 1) == 3.0 and data.damage_type == Enums.DamageType.MAGIC,
			"600 percent and 104 for each star, a 3 m circle, a 3 s stun, magic damage")
	assert_true(StarChartRecorder.MAX_STARS == 4 and StarChartRecorder.STAR_TIME == 30.0 and StarChartRecorder.REACH == 15.0
			and StarChartSkill.BURST_DELAY == 0.6 and StarChartSkill.GROW == 1.0 and StarChartSkill.BAND_WIDTH == 3.0,
			"4 stars, 30 s, 15 m, a burst after 0.6 s, grown by 1 m, a band 3 m wide")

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
	assert_true(recorder.count() == 0, "a cast of a skill leaves no star")
	EventBus.commander_dodged.emit(Vector3(1.0, 0.0, 0.0), Vector3.FORWARD)
	EventBus.commander_dodged.emit(Vector3(5.0, 0.0, 2.0), Vector3.FORWARD)
	assert_true(recorder.count() == 2 and recorder.points()[1] == Vector3(5.0, 0.0, 2.0), "every dash leaves a star where it began")
	recorder.tick(29.9)
	assert_true(recorder.count() == 2, "a star waits 30 s")
	recorder.tick(0.2)
	assert_true(recorder.count() == 0, "and is gone after that")
	var changes := [0]
	recorder.stars_changed.connect(func() -> void: changes[0] += 1)
	for i in 5:
		EventBus.commander_dodged.emit(Vector3(float(i), 0.0, 0.0), Vector3.FORWARD)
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
	EventBus.commander_dodged.emit(Vector3.ZERO, Vector3.FORWARD)


func test_star_chart_runner() -> void:
	print("  -- runner")
	var commander := _chart_commander()
	var runner: SkillRunner = commander.skill_runner
	assert_true(runner._recorder != null and runner.get_tree().get_nodes_in_group(&"star_chart_recorder").size() >= 1, "the recorder exists while the skill sits in a slot")
	var charges: Array = []
	var on_charges := func(skill_id: StringName, count: int, most: int) -> void:
		charges.append([skill_id, count, most])
	EventBus.skill_charges_changed.connect(on_charges)

	# What leaves a star, and where: a dash, at the place it begins.
	var casts: Array = []
	var on_cast := func(skill_id: StringName, _slot: int, _level: int, origin: Vector3, _radius: float) -> void:
		casts.append([skill_id, origin])
	EventBus.skill_cast.connect(on_cast)
	assert_true(runner.activate(1) != null and runner._recorder.count() == 0, "casting a skill leaves no star")
	EventBus.commander_dodged.emit(CHART_FIELD, Vector3.FORWARD)
	runner.tick(0.0)
	assert_true(runner._recorder.count() == 1 and runner._recorder.points()[0] == CHART_FIELD, "a dodge leaves a star at its start")
	assert_true(charges.size() > 0 and charges[-1] == [&"star_chart", 1, 4], "the HUD is told how many stars are in reach (%s)" % [charges])
	EventBus.commander_dodged.emit(CHART_FIELD + Vector3(5.0, 0.0, 0.0), Vector3.FORWARD)
	assert_true(runner._recorder.count() == 2 and runner._recorder.points()[1].is_equal_approx(CHART_FIELD + Vector3(5.0, 0.0, 0.0)), "the second dash leaves its own star")
	var before: int = runner._recorder.count()
	runner.reset_cooldowns()
	assert_true(runner.activate(0) != null, "Star Chart is cast")
	assert_true(runner._recorder.count() == 0 and casts[-1][0] == &"star_chart", "it uses the stars up and leaves none of its own")
	var cooling := runner.get_cooldown_left(0)
	assert_true(cooling > 0.0 and is_equal_approx(cooling, runner.cooldown_of(&"star_chart")), "the cooldown counts from the cast")
	EventBus.commander_dodged.emit(CHART_FIELD + Vector3(2.0, 0.0, 0.0), Vector3.FORWARD)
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
	runner.tick(29.9)
	assert_true(runner._recorder.count() == 1, "the runner ages the stars on game time")
	runner.tick(0.2)
	assert_true(runner._recorder.count() == 0, "a star is gone after 30 s")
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
	assert_true(inside.global_position == base + Vector3(2.0, 0, 0) and inside._nudge_timer <= 0.0 and inside.slow_timer <= 0.0,
			"the enemy is not moved or slowed")
	assert_true(is_instance_valid(inside._stun_halo) and not is_instance_valid(outside._stun_halo), "the stunned enemies show stars over their heads")
	assert_true(inside.current_state == Enums.EnemyState.STAGGER and rim_in.current_state == Enums.EnemyState.STAGGER and inside.stagger_timer > 2.5
			and outside.current_state != Enums.EnemyState.STAGGER, "the enemies it hit are stunned for 3 s, the one outside is not")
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

	# Star time: a star that waited out its 30 s is not used.
	recorder.add_star(base + Vector3(4.0, 0.0, 0.0))
	runner.tick(30.1)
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

	# The commander goes to town before the burst: the skill is left on the field and bursts.
	var survivor := _new_enemy(GRUNT, base + Vector3(1.0, 0, 0))
	await _settle()
	effect = _chart_press(commander, [])
	EventBus.town_state_changed.emit(true)
	effect.tick(0.3)
	assert_true(is_instance_valid(effect) and not effect.is_queued_for_deletion(), "the skill plays on when the commander goes to town")
	effect.tick(0.31)
	assert_true(_hp_lost(survivor) == plain, "and bursts all the same")
	survivor.queue_free()
	await _settle()

	# One long frame still bursts once.
	var frame_foe := _new_enemy(GRUNT, base + Vector3(2.0, 0, 0))
	await _settle()
	effect = _chart_press(commander, [Vector3(5.0, 0.0, 0.0)])
	effect.tick(3.0)
	assert_true(_hp_lost(frame_foe) == _chart_hit(commander, data, 1, 1), "one long frame hits once (%d vs %d)" % [
			_hp_lost(frame_foe), _chart_hit(commander, data, 1, 1)])
	frame_foe.queue_free()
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
	assert_true(rider2.is_queued_for_deletion() and placed.is_queued_for_deletion(), "the commander's death ends the carried effect and the placed one")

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


func test_stun_rules() -> void:
	print("\n[GROUP 12] Stun and freeze rules")
	var grunt := _new_enemy(GRUNT, Vector3(60, 0, 0))
	assert_true(grunt.apply_stun(5.0) and is_equal_approx(grunt.stagger_timer, GameConfig.enemy_stun_max_time)
			and is_equal_approx(GameConfig.enemy_stun_max_time, 3.0), "a stun is held to enemy_stun_max_time, 3 s")
	assert_true(is_equal_approx(grunt.stun_immunity_timer, GameConfig.enemy_stun_max_time + GameConfig.enemy_stun_immunity_time),
			"then the unit cannot be stunned for enemy_stun_immunity_time after it ends")
	assert_true(not grunt.apply_stun(3.0) and not grunt.apply_freeze(3.0) and grunt.frozen_timer == 0.0,
			"a stun or a freeze is refused during the cool-down")
	assert_true(grunt.is_long_stunned() and is_instance_valid(grunt._stun_halo), "a 3 s stun shows the stars and reads as long")
	assert_true(grunt._head_height > 0.0 and is_equal_approx(grunt._stun_halo.position.y, grunt._head_height + Enemy.STUN_HALO_GAP),
			"the head height is measured once and the stars stand a metre above it")
	grunt._hide_stun_halo()
	grunt.stun_immunity_timer = 0.0
	grunt._head_height = 4.0
	grunt.apply_stun(1.0)
	assert_true(is_equal_approx(grunt._stun_halo.position.y, 4.0 + Enemy.STUN_HALO_GAP), "a later stun reuses the measured height")
	grunt._hide_stun_halo()
	grunt.stun_immunity_timer = 0.0
	grunt.apply_stun(0.4)
	assert_true(not grunt.is_long_stunned() and not is_instance_valid(grunt._stun_halo), "a short stun has no stars and is not long")
	var knight := _new_enemy("res://entities/enemy/knight.tscn", Vector3(62, 0, 0))
	knight._invuln_timer = 2.0
	assert_true(knight.is_invulnerable() and knight.apply_stun(2.0) and knight.current_state == Enums.EnemyState.STAGGER,
			"a knight in its invulnerable window, which takes no damage, is still stunned")
	var boss_like := _new_enemy(GRUNT, Vector3(64, 0, 0))
	boss_like.add_to_group(&"boss")
	assert_true(not boss_like.apply_stun(2.0) and not boss_like.apply_freeze(2.0), "a boss is never stunned or frozen")
	for node: Node in [grunt, knight, boss_like]:
		node.free()


## The ice of a freeze over the Frost tint of a slowed unit, with and without a hit flash in between: the ice
## always shows while frozen and the tint comes back after the thaw while the slow lasts.
func test_ice_over_frost_tint() -> void:
	print("\n[GROUP 13] Ice over the Frost tint")
	var weapon_fx := WeaponFxManager.new()
	add_child(weapon_fx)
	var reaction := HitReactionManager.new()
	add_child(reaction)
	var iced := func(enemy: Enemy) -> bool:
		return HitReactionManager.body_meshes(enemy).all(func(mesh: GeometryInstance3D) -> bool: return mesh.material_overlay == Enemy.FREEZE_MATERIAL)
	var bare := func(enemy: Enemy) -> bool:
		return HitReactionManager.body_meshes(enemy).all(func(mesh: GeometryInstance3D) -> bool: return mesh.material_overlay == null)
	var thaw := func(enemy: Enemy) -> void:
		enemy.frozen_timer = 0.01
		enemy.stagger_timer = 0.01
		enemy._physics_process(0.02)
	var wait_flash := func() -> void:
		await get_tree().create_timer(reaction.flash_time + 0.15).timeout

	# Freeze a tinted unit with no hit.
	var plain := _new_enemy(GRUNT, Vector3(70, 0, 0))
	plain.apply_slow(0.2, 30.0, -1, &"frost_sword")
	await _frames(3)
	assert_true(weapon_fx.has_tint(plain), "a unit slowed by ice wears the Frost tint")
	plain.apply_freeze(3.0)
	await _frames(2)
	assert_true(iced.call(plain) and not weapon_fx.has_tint(plain), "the ice takes the slot from the tint on every body mesh")
	thaw.call(plain)
	await _frames(2)
	assert_true(weapon_fx.has_tint(plain) and not iced.call(plain), "after the thaw the tint is back while the slow lasts")

	# The order of an Ice Lotus burst: the hit (its flash keeps the tint) and then the freeze.
	var struck := _new_enemy(GRUNT, Vector3(72, 0, 0))
	struck.apply_slow(0.2, 30.0, -1, &"frost_sword")
	await _frames(3)
	struck.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL))
	struck.apply_freeze(3.0)
	await wait_flash.call()
	assert_true(iced.call(struck), "a tinted unit hit and frozen in the same frame shows the ice once the flash ends")
	struck.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL))
	await wait_flash.call()
	assert_true(iced.call(struck), "a hit on a frozen unit hands the ice back after its flash")
	thaw.call(struck)
	await _frames(2)
	assert_true(weapon_fx.has_tint(struck), "after the thaw the tint is back")
	struck.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL))
	await wait_flash.call()
	await _frames(2)
	assert_true(weapon_fx.has_tint(struck), "a hit after the thaw still ends on the tint")

	# The slow runs out during the freeze: nothing is left on the body after the thaw.
	var ended := _new_enemy(GRUNT, Vector3(74, 0, 0))
	ended.apply_slow(0.2, 30.0, -1, &"frost_sword")
	await _frames(3)
	ended.apply_freeze(3.0)
	await _frames(1)
	ended._slows.clear()
	await _frames(2)
	assert_true(iced.call(ended), "the ice stays when the slow ends during the freeze")
	thaw.call(ended)
	await _frames(2)
	assert_true(bare.call(ended) and not weapon_fx.has_tint(ended), "and after the thaw neither ice nor tint is left")

	# A straggler keeps its outline: no tint over it (as before the freeze), the ice while frozen, the outline after.
	var straggler := _new_enemy(GRUNT, Vector3(76, 0, 0))
	UnitMarkers._set_overlay(straggler, UnitMarkers.OUTLINE_MATERIALS[0])
	straggler.apply_slow(0.2, 30.0, -1, &"frost_sword")
	await _frames(3)
	var outlined := func(enemy: Enemy) -> bool:
		return HitReactionManager.body_meshes(enemy).all(func(mesh: GeometryInstance3D) -> bool: return mesh.material_overlay == UnitMarkers.OUTLINE_MATERIALS[0])
	assert_true(outlined.call(straggler) and not weapon_fx.has_tint(straggler), "a slowed straggler keeps its outline, the tint does not cover it")
	straggler.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL))
	straggler.apply_freeze(3.0)
	await wait_flash.call()
	assert_true(iced.call(straggler), "frozen, it shows the ice")
	thaw.call(straggler)
	await _frames(2)
	assert_true(outlined.call(straggler), "thawed, its outline is back")

	for node: Node in [plain, struck, ended, straggler, weapon_fx, reaction]:
		node.free()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func test_sprite_room() -> void:
	print("\n[GROUP 14] Sprite pool room")
	var sprites := SkillSprites.new()
	add_child(sprites)
	assert_true(sprites._room == 0 and sprites._buffer.is_empty() and sprites._mm.instance_count == 0, "an unused pool holds no room")
	sprites.spawn(SkillSprites.KIND_SPARK, Vector3.ZERO, Vector3.UP, 0.2, 5.0, Color.WHITE)
	assert_true(sprites._room == SkillSprites.FIRST_ROOM and sprites._mm.instance_count == SkillSprites.FIRST_ROOM
			and sprites._buffer.size() == SkillSprites.FIRST_ROOM * SkillSprites.STRIDE, "the first spawn makes room for 32 sprites")
	for i in 39:
		sprites.spawn(SkillSprites.KIND_SPARK, Vector3(i, 0, 0), Vector3.UP, 0.2, 5.0, Color.WHITE)
	sprites.advance(0.02)
	assert_true(sprites.active_particles() == 40 and sprites._room == 64 and sprites._mm.instance_count == 64 and sprites._mm.visible_instance_count == 40,
			"the room doubles when it is full and every sprite still shows")
	var pos := Vector3(sprites._buffer[3], sprites._buffer[7], sprites._buffer[11])
	assert_true(pos.distance_to(Vector3(0, 0.02, 0)) < 0.001, "the sprites from before the growth keep their place (%s)" % pos)
	var before := sprites.active_particles()
	for i in SkillSprites.POOL:
		sprites.spawn(SkillSprites.KIND_SPARK, Vector3.ZERO, Vector3.ZERO, 0.2, 5.0, Color.WHITE)
	assert_true(sprites._room <= SkillSprites.POOL and sprites.active_particles() <= SkillSprites.POOL and sprites.active_particles() > before,
			"the room never goes past the pool's limit (%d)" % sprites._room)
	sprites.free()
