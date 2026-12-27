extends Node3D

## Automated runner for the Necromancer's body and spells (a floor, a stand-in commander and Fortress):
## - stage 1 ends in a fall into a black hole, a drop from a portal, a pillar and a column rain that
##   keeps hitting the commander's spot; no damage until it lands; stage 2's death is final
## - no Enrage, no structure targets, no core; a step back covers at most 2 m
## - every move has a windup and starts its cooldown; rising cancels every move
## - the staff laser hits only where it locked and a dodge beats it; the big laser waits 60 s alive and
##   10 s without a hit, then takes 25% of the Fortress as true damage
## - meteors hit inside their warning ring; the star rain throws its stars over its cast
## - the black hole lands in the band and its blast pushes by its radius; the vortex pulls after its
##   windup and calls the wide slam on a commander still in its ring; the bubble cuts every hit
## - the last shield in stage 2 at 50%: once, 90% less damage, then shock waves that each hit once

const NECRO_SCENE: PackedScene = preload("res://entities/enemy/necromancer/necromancer.tscn")
const STEP: float = 1.0 / 60.0


## Stands in for the commander: health, dodge, run speed, a pull it records.
class FakeCommander extends CharacterBody3D:
	var health: HealthComponent
	var is_dodging := false
	var is_dead := false
	var in_town := false
	var last_info: DamageInfo = null
	var pull_calls: Array = []
	var slows: int = 0

	func _init() -> void:
		add_to_group(&"commander")
		health = HealthComponent.new()
		health.max_hp = 1000
		add_child(health)
		var shape := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.8
		shape.shape = cap
		shape.position = Vector3(0, 0.9, 0)
		add_child(shape)
		collision_layer = 2
		collision_mask = 0

	func take_damage(info: Variant) -> void:
		if is_dodging or is_dead:
			return
		last_info = info
		health.take_damage(info)

	var strong_pulls: Array = []

	func apply_pull(toward: Vector3, speed: float, duration: float) -> void:
		pull_calls.append([toward, speed, duration])

	func apply_strong_pull(toward: Vector3, speed: float, duration: float, stop_distance: float = 0.0) -> void:
		strong_pulls.append([toward, speed, duration, stop_distance])

	func apply_slow_status() -> bool:
		slows += 1
		return true

	func get_move_speed() -> float:
		return 6.0

	func is_untouchable() -> bool:
		return in_town

	func is_in_town() -> bool:
		return in_town


## Stands in for the Fortress: health and a record of the last hit.
class FakeFortress extends StaticBody3D:
	var health: HealthComponent
	var last_info: DamageInfo = null

	func _init() -> void:
		add_to_group(&"fortress")
		health = HealthComponent.new()
		health.max_hp = 1000
		add_child(health)
		collision_layer = 0

	func take_damage(info: Variant) -> int:
		last_info = info
		return health.take_damage(info)


## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var failed_names: PackedStringArray = []
var _commander: FakeCommander
var _fortress: FakeFortress
var _spawn_marker: Marker3D
var _rings: Array = []
var _shapes: Array = []


func _ready() -> void:
	print("\n=======================================================")
	print("         AUTOMATED NECROMANCER BOSS RUNNER TEST        ")
	print("=======================================================")
	_build_floor()
	_listen_telegraphs()
	await get_tree().physics_frame

	await test_n1_phase1_death_starts_stage_change()
	await test_n2_no_damage_until_landing()
	await test_n3_stage2_death_is_final()
	await test_n4_no_enrage_no_structures_no_core()
	await test_n5_step_back_into_band()
	await test_n6_revive_cancels_moves()
	await test_n7_staff_laser_after_windup()
	await test_n8_staff_laser_misses_after_sidestep()
	await test_n9_dodging_commander_not_hurt()
	await test_n10_big_laser_gate()
	await test_n11_big_laser_true_quarter()
	await test_n14_meteor_portal_and_ring()
	await test_n15_star_rain_cast()
	await test_n17_teleport_windup_and_band()
	await test_n17c_teleport_only_where_the_commander_can_go()
	await test_n18_teleport_blast_pushes_by_radius()
	await test_n19_vortex_pulls_after_windup()
	await test_n20_bubble_blocks_every_side()
	await test_n20b_poison_cloud()
	await test_n21_last_stand_once_in_stage_2()
	await test_n22_last_stand_cuts_and_holds()
	await test_n23_blast_rings()
	await test_n25_stage_change_sequence()
	await test_n25b_no_columns_while_in_town()
	await test_n26_every_move_has_windup_and_cooldown()
	await test_n31_cut_move_takes_its_warning_away()
	await test_n32_stage_1_end_is_no_kill_and_no_target()
	await test_n33_later_beams_leave_on_the_commander_side()
	await test_n34_poison_lasts_its_lifetime_after_the_last_drip()
	await test_n35_spells_go_with_a_removed_boss()
	await test_n36_pull_on_the_real_commander()
	await test_n30_meteors_on_the_fortress_when_hiding()
	await test_n28_stage_2_variants()
	await test_n29_wanders_between_moves()
	await test_n29b_drifts_forward_and_gives_little_ground()
	await test_n29c_chases_a_far_commander()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		failed_names.append(test_name)
		printerr("  [FAIL] %s" % test_name)


func assert_eq(got: Variant, want: Variant, test_name: String) -> void:
	assert_true(got == want, "%s (got %s, want %s)" % [test_name, str(got), str(want)])


#region Stages and body
func test_n1_phase1_death_starts_stage_change() -> void:
	var boss := await _spawn_boss()
	boss.take_damage(DamageInfo.new(boss.health.max_hp * 2, Enums.DamageType.PHYSICAL))
	assert_true(not boss.is_dead and boss.stage == 2, "N1 stage 1 death goes on to stage 2")
	assert_eq(boss.revive_step, Necromancer.ReviveStep.FALL, "N1 it starts by sinking into a black hole")
	assert_eq(boss.health.hp, boss.health.max_hp, "N1 with full HP for stage 2")
	_clear(boss)


func test_n2_no_damage_until_landing() -> void:
	var boss := await _killed_once()
	_place_commander(Vector3(0, 0, 300))
	var hurt_in_air := false
	for i in 3000:
		if boss.revive_step == Necromancer.ReviveStep.NONE:
			break
		if boss.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL)) > 0:
			hurt_in_air = true
		boss._physics_process(STEP)
	assert_true(not hurt_in_air, "N2 no damage from the fall until it lands")
	assert_true(boss.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL)) > 0, "N2 hurt again once it landed")
	_clear(boss)


func test_n3_stage2_death_is_final() -> void:
	var boss := await _stage2_boss()
	var defeated := [false]
	var on_defeat := func(): defeated[0] = true
	EventBus.boss_defeated.connect(on_defeat)
	boss.take_damage(DamageInfo.new(boss.health.max_hp * 2, Enums.DamageType.PHYSICAL))
	EventBus.boss_defeated.disconnect(on_defeat)
	assert_true(boss.is_dead and defeated[0], "N3 stage 2 death defeats the boss")
	_clear(boss)


func test_n4_no_enrage_no_structures_no_core() -> void:
	var boss := await _spawn_boss()
	EventBus.boss_enraged.emit()
	assert_true(not boss.is_enraged, "N4 ignores Enrage")
	assert_eq(boss._find_structure_target(), null, "N4 never targets a structure")
	assert_true(not boss.data.target_rules.has(&"FORTRESS"), "N4 targets only the commander")
	assert_true(not boss.wants_core_fx(), "N4 has no glowing core")
	_clear(boss)


func test_n5_step_back_into_band() -> void:
	var boss := await _spawn_boss()
	_place_commander(Vector3(0, 0, 5))
	_block_all_but(boss, [NecromancerBrain.REPOSITION])
	assert_eq(boss.choose_action(), NecromancerBrain.REPOSITION, "N5 a commander at 5 m makes it step back")
	boss.start_action(NecromancerBrain.REPOSITION)
	assert_eq(boss.cooldowns[NecromancerBrain.REPOSITION], 30.0, "N5 the step waits 30 s for the next")
	for i in 180:
		if boss.current_action == &"":
			break
		boss._physics_process(STEP)
	var d := _flat(boss.global_position, _commander.global_position)
	assert_true(d > 6.5 and d <= 7.05, "N5 it backs off 2 m (%.2f m away)" % d)
	assert_eq(boss.current_action, &"", "N5 then picks another move")
	_clear(boss)


func test_n6_revive_cancels_moves() -> void:
	var boss := await _spawn_boss()
	var zone := Node3D.new()
	zone.add_to_group(&"necro_hitzone")
	add_child(zone)
	boss.start_action(NecromancerBrain.SHIELD)
	_step(boss, boss._nd().shield_windup + 0.05)
	boss.shield_left = 0.0
	boss.take_damage(DamageInfo.new(boss.health.max_hp * 2, Enums.DamageType.PHYSICAL))
	assert_eq(boss.current_action, &"", "N6 the move in progress stops")
	assert_true(zone.is_queued_for_deletion(), "N6 live hit zones are cleared")
	_clear(boss)
#endregion


#region Lasers
func test_n7_staff_laser_after_windup() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	boss.start_action(NecromancerBrain.STAFF_LASER)
	_step(boss, d.staff_laser_aim_time + d.staff_laser_lock_time - 0.05)
	assert_eq(_commander.health.hp, _commander.health.max_hp, "N7 nothing before the windup and the lock are over")
	_step(boss, 0.1 + d.staff_laser_extend_time)
	assert_eq(_commander.health.max_hp - _commander.health.hp, boss._scale_attack_damage(d.staff_laser_damage), "N7 then the laser hurts")
	_clear(boss)


func test_n8_staff_laser_misses_after_sidestep() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	boss.start_action(NecromancerBrain.STAFF_LASER)
	_step(boss, d.staff_laser_aim_time + 0.05)
	_place_commander(Vector3(3.0, 0, 10))
	_step(boss, d.staff_laser_lock_time + d.staff_laser_extend_time + 0.1)
	assert_eq(_commander.health.hp, _commander.health.max_hp, "N8 a sidestep after the lock dodges the laser")
	_clear(boss)


func test_n9_dodging_commander_not_hurt() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_commander.is_dodging = true
	boss.start_action(NecromancerBrain.STAFF_LASER)
	_step(boss, d.staff_laser_aim_time + d.staff_laser_lock_time + d.staff_laser_extend_time + 0.1)
	assert_eq(_commander.health.hp, _commander.health.max_hp, "N9 a dodging commander is not hurt")
	_clear(boss)


func test_n10_big_laser_gate() -> void:
	var boss := await _spawn_boss()
	boss.stage = 2
	_block_all_but(boss, [NecromancerBrain.BIG_LASER])
	boss.time_alive = 59.0
	boss.no_hit_time = 30.0
	assert_true(boss.choose_action() != NecromancerBrain.BIG_LASER, "N10 no big laser before 60 s")
	boss.time_alive = 60.0
	assert_eq(boss.choose_action(), NecromancerBrain.BIG_LASER, "N10 big laser at 60 s after 10 s without a hit")
	boss.deal_commander_damage(_commander, DamageInfo.new(5, Enums.DamageType.MAGIC, boss))
	assert_eq(boss.no_hit_time, 0.0, "N10 a hit on the commander resets the no-hit clock")
	assert_true(boss.choose_action() != NecromancerBrain.BIG_LASER, "N10 no big laser right after a hit")
	_clear(boss)


func test_n11_big_laser_true_quarter() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	boss.start_action(NecromancerBrain.BIG_LASER)
	_step(boss, d.big_laser_charge_time + d.staff_laser_lock_time - 0.05)
	assert_eq(_fortress.health.hp, _fortress.health.max_hp, "N11 nothing before the charge is over")
	_step(boss, 0.15 + d.big_laser_extend_time)
	assert_eq(_fortress.health.max_hp - _fortress.health.hp, ceili(_fortress.health.max_hp * d.big_laser_fortress_share), "N11 the big laser takes its share of the Fortress")
	assert_true(_fortress.last_info != null and _fortress.last_info.is_true, "N11 as true damage")
	assert_eq(_commander.health.hp, _commander.health.max_hp, "N11 a commander out of its path is not hurt")
	boss.cancel_all_moves()
	_place_commander(Vector3(0, 0, -15))
	boss.start_action(NecromancerBrain.BIG_LASER)
	_step(boss, d.big_laser_charge_time + d.staff_laser_lock_time + d.big_laser_extend_time + 0.1)
	assert_eq(_commander.health.max_hp - _commander.health.hp, boss._scale_attack_damage(d.big_laser_commander_damage),
			"N11 a commander in its path is hit too")
	var w := 0.0
	for s in boss._spells:
		if s is NecroBeam:
			w = (s as NecroBeam).width
	assert_true(is_equal_approx(w, 10.0), "N11 the big laser is 10 m wide (%.1f)" % w)
	for spot in [Vector3(0, 0, 3), Vector3(3, 0, 1)]:
		boss.cancel_all_moves()
		_place_commander(spot)
		_commander.health.hp = _commander.health.max_hp
		boss.start_action(NecromancerBrain.BIG_LASER)
		_step(boss, d.big_laser_charge_time + d.staff_laser_lock_time + d.big_laser_extend_time + 0.1)
		assert_eq(_commander.health.hp, _commander.health.max_hp, "N11 nothing behind the boss, only the box toward the Fortress (%s)" % str(spot))
	_clear(boss)
#endregion


#region Meteors and stars
func test_n14_meteor_portal_and_ring() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	d.meteor_count = 1
	_rings.clear()
	boss.start_action(NecromancerBrain.METEOR)
	var meteor: NecroMeteor = null
	for s in boss._spells:
		if s is NecroMeteor:
			meteor = s
	assert_true(meteor != null and meteor.global_position.y >= d.meteor_portal_height - 0.01, "N14 the portal opens in the air")
	_step(boss, 0.05)
	assert_true(meteor != null and absf(meteor._portal.global_basis.y.normalized().y) < 0.5, "N14 standing upright, facing the commander")
	assert_eq(_rings.size(), 0, "N14 no warning ring while the portal opens")
	_step(boss, d.meteor_windup - 0.3)
	# The commander moves during the windup: the rock goes where it stands at the launch.
	_place_commander(Vector3(4, 0, 9))
	_step(boss, 0.3)
	assert_true(_rings.size() == 1 and _flat(_rings[0][0], _commander.global_position) < 0.01 and is_equal_approx(_rings[0][1], d.meteor_radius),
			"N14 the ring shows as the rock leaves, on the commander's spot then")
	var travel: float = _rings[0][2] if _rings.size() == 1 else 1.0
	_step(boss, travel - 0.1)
	assert_eq(_commander.health.hp, _commander.health.max_hp, "N14 nothing before the rock arrives")
	_step(boss, 0.25)
	assert_eq(_commander.health.max_hp - _commander.health.hp, boss._scale_attack_damage(d.meteor_damage), "N14 the rock hurts inside its ring")
	boss.cancel_all_moves()
	boss.start_action(NecromancerBrain.METEOR)
	_step(boss, d.meteor_windup + 0.05)
	_place_commander(Vector3(4, 0, 9 + d.meteor_radius + 1.5))
	var before := _commander.health.hp
	_step(boss, 1.5)
	assert_eq(_commander.health.hp, before, "N14 stepping out of the ring after the launch avoids the rock")
	d.meteor_count = 3
	_clear(boss)


func test_n15_star_rain_cast() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	boss.start_action(NecromancerBrain.STAR_RAIN)
	_step(boss, d.star_windup - 0.05)
	assert_eq(boss.stars_thrown(), 0, "N15 no star before the windup is over")
	_step(boss, 0.15)
	var first: NecroStar = null
	for s in boss._spells:
		if s is NecroStar:
			first = s
	assert_true(first != null and is_equal_approx(first.speed, 6.0 * d.star_speed_mult), "N15 stars fly at 1.4 times the commander's speed")
	_place_commander(Vector3(0, 0, 400))
	_step(boss, d.star_channel_time)
	assert_eq(boss.stars_thrown(), d.star_count, "N15 15 stars over the cast")
	assert_eq(boss.current_action, &"", "N15 the cast lasts its 3 s, then it is over")
	_clear(boss)
#endregion


#region Black hole, vortex, shield
func test_n17c_teleport_only_where_the_commander_can_go() -> void:
	var boss := await _spawn_boss()
	_place_commander(Vector3.ZERO)
	_commander.collision_mask = 13
	# A barrier only the commander bumps into (not the boss's world layer).
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(30, 4, 0.5)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	wall.collision_layer = 8
	add_child(wall)
	wall.global_position = Vector3(0, 1, 5)
	var zone := Area3D.new()
	zone.add_to_group(&"spawn_zone")
	var zone_shape := CollisionShape3D.new()
	zone_shape.name = "CollisionShape3D"
	var zone_box := BoxShape3D.new()
	zone_box.size = Vector3(6, 4, 6)
	zone_shape.shape = zone_box
	zone.add_child(zone_shape)
	add_child(zone)
	zone.global_position = Vector3(-10, 0, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(boss.commander_can_reach(Vector3(10, 0, 0)), "N17c an open spot the commander can walk to")
	assert_true(not boss.commander_can_reach(Vector3(0, 0, 10)), "N17c not behind a barrier that blocks the commander")
	assert_true(not boss.commander_can_reach(Vector3(150, 0, 0)), "N17c not where there is no ground")
	assert_true(not boss.commander_can_reach(Vector3(-10, 0, 0)), "N17c not inside a spawn zone")
	zone.set_meta(&"commander_may_enter", true)
	assert_true(boss.commander_can_reach(Vector3(-10, 0, 0)), "N17c inside one that is open to the commander")
	zone.remove_meta(&"commander_may_enter")
	var all_ok := true
	for i in 8:
		boss._teleport_from = boss.global_position
		var spot := boss.teleport_destination()
		all_ok = all_ok and boss.commander_can_reach(spot) and spot.z < 5.0
	assert_true(all_ok, "N17c the black hole only takes it where the commander can go")
	wall.queue_free()
	zone.queue_free()
	_commander.collision_mask = 0
	_clear(boss)


func test_n17_teleport_windup_and_band() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 3))
	var from := boss.global_position
	_rings.clear()
	boss.start_action(NecromancerBrain.TELEPORT)
	assert_eq(_rings.size(), 0, "N17 no warning ring")
	_step(boss, d.teleport_windup - 0.1)
	assert_true(_flat(boss.global_position, from) < 0.01, "N17 it stays for the 1.2 s windup")
	var model := boss.get_node("Model") as Node3D
	assert_true(model.position.y < -1.0, "N17 sinking into the hole")
	_step(boss, 0.15)
	assert_true(model.position.y < -1.0 and boss.anim_player.get_playing_speed() > 0.0, "N17 then rises out of a hole at its new spot")
	_step(boss, d.teleport_rise_time)
	assert_true(absf(model.position.y) < 0.01, "N17 standing on the ground")
	var dist := _flat(boss.global_position, _commander.global_position)
	assert_true(dist >= d.keep_range_min - 0.1 and dist <= d.keep_range_max + 0.1, "N17 it comes out 8-12 m from the commander (%.1f)" % dist)
	assert_true(_flat(boss.global_position, from) >= d.teleport_min_distance, "N17 away from where it left")
	_clear(boss)


func test_n18_teleport_blast_pushes_by_radius() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 4))
	var slams := [0]
	var count_slam := func(_p: Vector3, _r: float) -> void: slams[0] += 1
	EventBus.boss_slam_impacted.connect(count_slam)
	boss.start_action(NecromancerBrain.TELEPORT)
	_step(boss, d.teleport_windup + 0.05)
	assert_eq(_commander.health.hp, _commander.health.max_hp, "N18 the wave has not reached 4 m yet")
	assert_true(boss.teleport_wave_speed() > 6.0 * GameConfig.dodge_recovery_speed_mult, "N18 the wave outruns the commander after a dodge")
	_step(boss, 4.0 / boss.teleport_wave_speed())
	EventBus.boss_slam_impacted.disconnect(count_slam)
	assert_eq(slams[0], 0, "N18 no ground cracks or dust")
	assert_true(_commander.health.hp < _commander.health.max_hp, "N18 the wave from where it left hurts the commander")
	var info := _commander.last_info
	assert_true(info != null and info.knockback_force == 0.0, "N18 with no push")
	_clear(boss)


func test_n19_vortex_pulls_after_windup() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 9))
	boss.start_action(NecromancerBrain.VORTEX)
	_step(boss, d.vortex_windup + 0.05)
	_place_commander(Vector3(0, 0, d.vortex_stop_distance))
	_step(boss, 1.5)
	assert_true(_commander.strong_pulls.size() == 1 and boss.current_action != NecromancerBrain.PHANTOM_SLAM, "N19 in stage 1 the vortex only pulls")
	_clear(boss)
	_commander.strong_pulls.clear()
	_commander.pull_calls.clear()
	boss = await _spawn_boss()
	boss.stage = 2
	_place_commander(Vector3(0, 0, 9))
	_rings.clear()
	boss.start_action(NecromancerBrain.VORTEX)
	assert_true(_rings.size() == 1 and is_equal_approx(_rings[0][1], d.vortex_radius) and is_equal_approx(_rings[0][2], d.vortex_windup),
			"N19 the pull's reach shows as a warning ring for the windup")
	assert_true(not boss._spells.any(func(sp): return sp is NecroRing), "N19 no small ring under the boss")
	_step(boss, d.vortex_windup - 0.05)
	assert_eq(_commander.strong_pulls.size(), 0, "N19 no strong pull during the windup")
	assert_true(_commander.pull_calls.size() > 10 and _commander.pull_calls.all(func(c): return is_equal_approx(c[1], 6.0 * d.vortex_windup_pull_share)),
			"N19 a pull at 90% of its base speed all through the windup")
	assert_eq(_commander.slows, 0, "N19 but no slow")
	_step(boss, 0.1)
	assert_eq(_commander.strong_pulls.size(), 1, "N19 then one strong pull, which a dodge cannot escape")
	if _commander.strong_pulls.size() == 1:
		var call: Array = _commander.strong_pulls[0]
		var travel: float = call[1] * call[2] * 0.5
		assert_true(is_equal_approx(call[1], d.vortex_pull_speed) and absf(travel - (9.0 - d.vortex_stop_distance)) < 0.05,
				"N19 fast, bringing it to 2 m from the boss (%.1f m)" % travel)
	# The fake commander does not move: put it where the pull would.
	_place_commander(Vector3(0, 0, d.vortex_stop_distance))
	_rings.clear()
	_step(boss, (_commander.strong_pulls[0][2] if _commander.strong_pulls.size() == 1 else 0.5) + d.vortex_slam_delay + 0.05)
	assert_eq(boss.current_action, NecromancerBrain.PHANTOM_SLAM, "N19 a caught commander gets the slam 0.25 s later")
	assert_true(_rings.size() == 1 and is_equal_approx(_rings[0][1], d.slam_large_radius), "N19 the wide one, though it stands close")
	_clear(boss)
	boss = await _spawn_boss()
	boss.stage = 2
	boss.cooldowns[NecromancerBrain.PHANTOM_SLAM] = 99.0
	_place_commander(Vector3(0, 0, 9))
	boss.start_action(NecromancerBrain.VORTEX)
	_step(boss, d.vortex_windup + 0.05)
	_place_commander(Vector3(0, 0, d.vortex_stop_distance))
	_step(boss, 1.5)
	assert_eq(boss.current_action, NecromancerBrain.PHANTOM_SLAM, "N19 whatever the slam's cooldown")
	_clear(boss)
	for c in [[d.vortex_radius - 0.5, true], [d.vortex_radius + 1.0, false]]:
		boss = await _spawn_boss()
		boss.stage = 2
		_place_commander(Vector3(0, 0, 9))
		boss.start_action(NecromancerBrain.VORTEX)
		_step(boss, d.vortex_windup + 0.05)
		_place_commander(Vector3(0, 0, c[0]))
		_step(boss, 1.5)
		assert_eq(boss.current_action == NecromancerBrain.PHANTOM_SLAM, c[1],
				"N19 after the pull, standing %.1f m away (%s the ring) %s the slam" % [c[0], "inside" if c[1] else "outside", "gets" if c[1] else "escapes"])
		_clear(boss)
	boss = await _spawn_boss()
	_place_commander(Vector3(0, 0, 9))
	boss.start_action(NecromancerBrain.VORTEX)
	_place_commander(Vector3(0, 0, d.vortex_radius + 2.0))
	var calls_before := _commander.pull_calls.size()
	_step(boss, d.vortex_windup + 1.5)
	assert_true(_commander.strong_pulls.is_empty() and _commander.pull_calls.size() == calls_before, "N19 a commander outside the ring is not pulled")
	assert_true(boss.current_action != NecromancerBrain.PHANTOM_SLAM, "N19 and gets no slam")
	_clear(boss)


func test_n20_bubble_blocks_every_side() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	boss.start_action(NecromancerBrain.SHIELD)
	_step(boss, d.shield_windup + 0.05)
	var front := Node3D.new()
	add_child(front)
	front.global_position = Vector3(0, 0, 5)
	var back := Node3D.new()
	add_child(back)
	back.global_position = Vector3(0, 0, -5)
	assert_eq(boss.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL, front)), 20, "N20 the bubble halves a hit from the front")
	assert_eq(boss.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL, back)), 20, "N20 and from behind")
	assert_eq(boss.take_damage(DamageInfo.new(40, Enums.DamageType.MAGIC)), 20, "N20 and a hit with no source")
	_step(boss, d.shield_duration - 0.3)
	assert_eq(boss.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL, back)), 20, "N20 still up near 6 s")
	_step(boss, 0.4)
	assert_eq(boss.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL, back)), 40, "N20 gone after 6 s")
	front.queue_free()
	back.queue_free()
	_clear(boss)


func test_n20b_poison_cloud() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_rings.clear()
	boss.start_action(NecromancerBrain.POISON_CLOUD)
	assert_eq(boss.cooldowns[NecromancerBrain.POISON_CLOUD], d.cloud_cooldown, "N20 the cloud starts its cooldown")
	assert_true(_rings.size() == 1 and is_equal_approx(_rings[0][2], d.cloud_windup) and _flat(_rings[0][0], _commander.global_position) < 0.01,
			"N20 a ring shows on the commander's spot for the windup")
	var clouds: Array = boss._spells.filter(func(s): return s is NecroCloud)
	assert_eq(clouds.size(), 1, "N20 the cloud shows with the ring")
	var cloud: NecroCloud = clouds[0] if clouds.size() == 1 else null
	_step(boss, d.cloud_windup * 0.5)
	assert_true(cloud != null and cloud.is_gathering() and cloud._sheets[0].scale.x < 0.8 and _flat(cloud.global_position, Vector3(0, 0, 10)) < 0.01,
			"N20 growing in place over the windup")
	_step(boss, d.cloud_windup * 0.5 + 0.05)
	assert_true(cloud != null and is_equal_approx(cloud.speed, 6.0 * d.cloud_speed_mult), "N20 it drifts at 95% of the commander's base speed")
	assert_true(cloud != null and cloud._sheets.size() >= 2 and cloud._sheets[0].position.y >= d.cloud_height - 0.2, "N20 layered sheets 8 m up")
	assert_true(_flat(cloud.global_position, Vector3(0, 0, 10)) < 0.2, "N20 the cloud starts over where the commander stood")
	var start := cloud.global_position
	_place_commander(Vector3(8, 0, 10))
	var rings_before := _rings.size()
	_step(boss, 1.0)
	assert_true(_flat(cloud.global_position, _commander.global_position) < _flat(start, _commander.global_position) - 2.0, "N20 toward the commander")
	assert_true(cloud.ring().visible and _flat(cloud.ring().global_position, cloud.global_position) < 0.01, "N20 its warning ring follows under it")
	assert_eq(_rings.size(), rings_before, "N20 no warning rings pop up along the way")
	var trails: Array = boss._spells.filter(func(s): return s is NecroPoisonTrail)
	assert_eq(trails.size(), 1, "N20 the poison is one trail")
	var trail: NecroPoisonTrail = trails[0] if trails.size() == 1 else null
	assert_true(trail != null and trail.spot_count() >= 2 and trail.find_children("*", "MeshInstance3D", false, false).size() == 1,
			"N20 every drip widens the same single mesh")
	assert_true(trail != null and trail.find_children("*", "CPUParticles3D", false, false).size() == trail.spot_count(), "N20 purple smoke rises from it")
	# A commander standing where many discs overlap takes one tick per interval, like a burn.
	_place_commander(start + (cloud.global_position - start) * 0.5)
	_commander.health.hp = _commander.health.max_hp
	_step(boss, d.cloud_tick_interval * 4.0 + 0.01)
	var lost := _commander.health.max_hp - _commander.health.hp
	var tick := boss._scale_attack_damage(d.cloud_tick_damage)
	assert_true(lost >= tick * 3 and lost <= tick * 5, "N20 one tick every 0.7 s however many discs overlap (%d)" % lost)
	assert_true(_commander.slows >= 3, "N20 each tick slows the commander (%d)" % _commander.slows)
	_step(boss, d.cloud_duration + d.cloud_drip_time)
	assert_true(not is_instance_valid(cloud) or cloud.is_queued_for_deletion(), "N20 the cloud is gone after 3 s and its last drip")
	_clear(boss)


#region Last stand
func test_n21_last_stand_once_in_stage_2() -> void:
	var boss := await _spawn_boss()
	boss.take_damage(DamageInfo.new(int(boss.health.max_hp * 0.6), Enums.DamageType.PHYSICAL))
	assert_true(not boss.last_stand_used, "N21 no last shield in stage 1")
	_clear(boss)
	boss = await _stage2_boss()
	boss.take_damage(DamageInfo.new(int(boss.health.max_hp * 0.55), Enums.DamageType.PHYSICAL))
	assert_true(boss.last_stand_used and boss.last_stand_left > 0.0, "N21 the last shield rises at 50% in stage 2")
	_step(boss, boss._nd().last_stand_duration + 0.1)
	boss.health.hp = boss.health.max_hp
	boss.current_core_hp = boss.health.max_hp
	boss.take_damage(DamageInfo.new(int(boss.health.max_hp * 0.55), Enums.DamageType.PHYSICAL))
	assert_eq(boss.last_stand_left, 0.0, "N21 only once a fight")
	_clear(boss)


func test_n22_last_stand_cuts_and_holds() -> void:
	var boss := await _last_stand_boss()
	var before := boss.health.hp
	boss.take_damage(DamageInfo.new(100, Enums.DamageType.PHYSICAL))
	assert_eq(before - boss.health.hp, 10, "N22 a hit of 100 takes 10 under the last shield")
	for action in boss.cooldowns:
		boss.cooldowns[action] = 0.0
	assert_eq(boss.choose_action(), &"", "N22 it casts nothing meanwhile")
	var pos := boss.global_position
	_step(boss, 1.0)
	assert_true(_flat(boss.global_position, pos) < 0.01 and boss.current_action == &"", "N22 and does not move")
	assert_true(boss.anim_player.current_animation in [String(Necromancer.CLIP_COLLAPSE), String(Necromancer.CLIP_COLLAPSED)],
			"N22 it collapses under the shield")
	var slams := [0]
	var count_slam := func(_p: Vector3, _r: float) -> void: slams[0] += 1
	EventBus.boss_slam_impacted.connect(count_slam)
	_step(boss, boss._nd().last_stand_duration - 1.0 + 0.05)
	assert_true(boss.waves_left == boss._nd().last_stand_wave_count - 1 and boss.anim_player.current_animation == String(Necromancer.CLIP_COLLAPSE)
			and boss.anim_player.get_playing_speed() < 0.0, "N22 the first wave goes out as it gets up")
	_step(boss, 2.0)
	EventBus.boss_slam_impacted.disconnect(count_slam)
	assert_eq(slams[0], 0, "N22 no ground cracks or dust with the waves")
	_clear(boss)


func test_n23_blast_rings() -> void:
	for dist in [3.0, 7.0, 12.0, 16.0]:
		var boss := await _last_stand_boss()
		var d := boss._nd()
		_rings.clear()
		_place_commander(Vector3(0, 0, dist))
		_commander.health.hp = _commander.health.max_hp
		_step(boss, d.last_stand_duration + float(d.last_stand_wave_count - 1) * d.last_stand_wave_interval
				+ d.last_stand_blast_radius / d.last_stand_wave_speed + 0.2)
		var waves := d.last_stand_wave_count if dist <= d.last_stand_blast_radius else 0
		var want := boss._scale_attack_damage(d.last_stand_blast_damage) * waves
		assert_eq(_commander.health.max_hp - _commander.health.hp, want, "N23 at %.0f m every wave hits once (%d)" % [dist, waves])
		if waves > 0:
			assert_true(_commander.last_info != null and is_equal_approx(_commander.last_info.knockback_force, d.last_stand_wave_knockback),
					"N23 each wave pushes the commander a little")
		assert_eq(boss.waves_left, 0, "N23 all the waves went out")
		assert_eq(_rings.size(), 0, "N23 no warning ring for the waves")
		_clear(boss)
#endregion


#region Stage change and windups
func test_n25_stage_change_sequence() -> void:
	var boss := await _killed_once()
	var d := boss._nd()
	_rings.clear()
	_step(boss, d.revive_fall_time + 0.05)
	assert_eq(boss.revive_step, Necromancer.ReviveStep.HIDDEN, "N25 after the fall it is gone")
	assert_true(not boss.get_node("Model").visible and not boss.can_be_targeted(), "N25 unseen and not a target")
	var died_at := boss.global_position
	_step(boss, d.revive_hidden_time)
	assert_eq(boss.revive_step, Necromancer.ReviveStep.DESCENT, "N25 0.5 s later it comes back")
	var glow_node: Node = boss.get_node("Model").get_child(0)
	assert_true(glow_node.has_method(&"is_invulnerable") and glow_node.is_invulnerable(), "N25 glowing like an undying Knight while it comes back")
	assert_true(_flat(boss.global_position, died_at) < 0.01, "N25 where it fell")
	assert_eq(boss.anim_player.current_animation, String(boss._clip(Necromancer.CLIP_CAST_LONG)), "N25 casting as it comes down")
	var portals := boss._spells.filter(func(s): return s is NecroRing and (s as Node3D).global_position.y > d.revive_descent_height)
	assert_eq(portals.size(), 1, "N25 out of a portal in the sky")
	assert_true(_rings.any(func(r): return is_equal_approx(r[1], d.revive_beam_radius) and is_equal_approx(r[2], d.revive_beam_windup)),
			"N25 the pillar's warning ring shows for its 2 s windup")
	_place_commander(boss.global_position + Vector3(3, 0, 0))
	_step(boss, d.revive_descent_time + 0.05)
	var model := boss.get_node("Model") as Node3D
	assert_eq(boss.revive_step, Necromancer.ReviveStep.HOVER, "N25 it slows down halfway")
	assert_true(absf(model.position.y - d.revive_descent_height * 0.5) < 0.1, "N25 at about half the height")
	_step(boss, d.revive_beam_windup - d.revive_descent_time - 0.1)
	assert_eq(_commander.health.hp, _commander.health.max_hp, "N25 nothing during the pillar's windup")
	_step(boss, d.revive_beam_extend_time + 0.15)
	var pillar_spells := boss._spells.filter(func(s): return s is NecroPillar)
	var tube: MeshInstance3D = (pillar_spells[0] as NecroPillar)._tube if pillar_spells.size() == 1 else null
	assert_true(tube != null and absf(tube.global_position.y - tube.scale.y * 0.5 - boss.global_position.y) < 0.05,
			"N25 the pillar stands on the ground, risen from below")
	assert_eq(_commander.health.max_hp - _commander.health.hp, boss._scale_attack_damage(d.revive_beam_damage), "N25 the pillar hits a commander inside its ring")
	var after_hit := _commander.health.hp
	var stand_at := _commander.global_position
	_step(boss, d.revive_beam_hold_time * 0.8)
	assert_true(boss._spells.any(func(s): return s is NecroPillar), "N25 it stays lit for a while")
	assert_eq(_commander.health.hp, after_hit, "N25 but hurts only once")
	var run_to := died_at + Vector3(15, 0, 0)
	_place_commander(run_to)
	var most_at_once := 0
	var landing_at := -1
	var last_y := model.position.y
	var rose := false
	for i in 1200:
		boss._physics_process(STEP)
		if model.position.y > last_y + 0.0001:
			rose = true
		last_y = model.position.y
		var in_air := 0
		for s in boss._spells:
			if is_instance_valid(s) and s is NecroColumn and not (s as NecroColumn).is_landed():
				in_air += 1
		most_at_once = maxi(most_at_once, in_air)
		if landing_at < 0 and boss.revive_step == Necromancer.ReviveStep.LANDING:
			landing_at = boss.columns_started()
		if boss.revive_step == Necromancer.ReviveStep.NONE:
			break
	var columns := _rings.filter(func(r): return is_equal_approx(r[1], d.revive_column_splash_radius))
	assert_eq(columns.size(), d.revive_column_count, "N25 every column has its own 3 m warning")
	assert_true(not _rings.any(func(r): return is_equal_approx(r[1], d.revive_strike_radius)), "N25 no ring drawn for the whole rain")
	assert_true(columns.all(func(r): return _flat(r[0], stand_at) <= d.revive_strike_radius + 0.01 or _flat(r[0], run_to) <= d.revive_strike_radius + 0.01),
			"N25 all inside 12 m around the commander, following it")
	assert_true(columns.slice(6).all(func(r): return _flat(r[0], run_to) <= d.revive_strike_radius + 0.01), "N25 once it ran off, around its new spot")
	assert_true(columns.size() > 0 and _flat(columns[0][0], stand_at) < 0.01, "N25 the first column falls where the commander stood")
	var aim_step := roundi(d.revive_aimed_column_every / d.revive_column_interval)
	var aimed_ok := columns.size() == d.revive_column_count
	for i in range(aim_step, columns.size(), aim_step):
		aimed_ok = aimed_ok and _flat(columns[i][0], run_to) < 0.01
	assert_true(aimed_ok, "N25 and one every 1.5 s after that, wherever it went")
	assert_true(most_at_once >= 2 and most_at_once <= 3, "N25 two or three in the air at once (%d)" % most_at_once)
	assert_eq(landing_at, ceili(d.revive_column_count * d.revive_land_share), "N25 it sinks to the ground once 70% of the columns are out")
	assert_true(not rose, "N25 it keeps coming down, never rising")
	assert_eq(boss.revive_step, Necromancer.ReviveStep.NONE, "N25 then the fight goes on")
	assert_true(not glow_node.is_invulnerable(), "N25 the glow ends as it lands")
	assert_true(absf(model.position.y) < 0.01, "N25 standing on the ground")
	_clear(boss)


func test_n25b_no_columns_while_in_town() -> void:
	var boss := await _killed_once()
	var d := boss._nd()
	_commander.in_town = true
	_rings.clear()
	for i in 1500:
		boss._physics_process(STEP)
		if boss.revive_step == Necromancer.ReviveStep.NONE:
			break
	assert_eq(boss.revive_step, Necromancer.ReviveStep.NONE, "N25b the stage change still ends")
	assert_true(not _rings.any(func(r): return is_equal_approx(r[1], d.revive_column_splash_radius)), "N25b no column falls while the commander is in town")
	_commander.in_town = false
	_clear(boss)


func test_n28_stage_2_variants() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	boss.start_action(NecromancerBrain.STAFF_LASER)
	assert_eq(boss._spells.filter(func(sp): return sp is NecroBeam).size(), 1, "N28 one staff beam in stage 1")
	_clear(boss)
	boss = await _spawn_boss()
	boss.stage = 2
	_commander.health.hp = _commander.health.max_hp
	boss.start_action(NecromancerBrain.STAFF_LASER)
	var beams := boss._spells.filter(func(sp): return sp is NecroBeam)
	var spaced := beams.size() == d.staff_laser_phase2_beams
	for i in beams.size():
		spaced = spaced and is_equal_approx(beams[i].aim_time, d.staff_laser_aim_time + float(i) * d.staff_laser_phase2_gap)
	assert_true(spaced, "N28 three staff beams in stage 2, firing 1 s apart")
	_step(boss, d.staff_laser_aim_time + 2.0 * d.staff_laser_phase2_gap + d.staff_laser_lock_time + d.staff_laser_extend_time + 0.1)
	assert_eq(_commander.health.max_hp - _commander.health.hp, boss._scale_attack_damage(d.staff_laser_damage) * 3, "N28 each beam hits a commander standing still")
	boss.brain_enabled = false
	_step(boss, 1.0)
	assert_eq(boss.current_action, &"", "N28 then the cast is over")
	_clear(boss)
	boss = await _spawn_boss()
	boss.stage = 2
	boss.start_action(NecromancerBrain.METEOR)
	var rocks := boss._spells.filter(func(sp): return sp is NecroMeteor)
	assert_true(rocks.size() == d.meteor_count_phase2 and rocks.size() >= 2 and is_equal_approx(rocks[1].windup - rocks[0].windup, d.meteor_interval_phase2),
			"N28 six meteors, half the gap between them")
	var spread := true
	for r in rocks:
		spread = spread and _flat(r.global_position, boss.global_position) <= d.meteor_portal_spread + 0.01 \
				and absf(r.global_position.y - boss.global_position.y - d.meteor_portal_height) < 0.01
	assert_true(spread, "N28 the portals open at random within 2 m over the boss's head")
	var first: NecroMeteor = rocks[0] if rocks.size() > 0 else null
	_step(boss, d.meteor_windup + 0.05)
	assert_true(first != null and first.is_flying() and first._rock.scale.x < 0.9, "N28 a rock leaves its portal small")
	_step(boss, d.meteor_grow_distance / d.meteor_speed + 0.05)
	assert_true(first != null and (not is_instance_valid(first) or is_equal_approx(first._rock.scale.x, 1.0)), "N28 and grows to full size")
	_clear(boss)
	boss = await _spawn_boss()
	boss.stage = 2
	assert_eq(boss.star_count(), ceili(d.star_count * d.star_phase2_duration_mult), "N28 the star rain throws 1.5 times the stars")
	boss.start_action(NecromancerBrain.TELEPORT)
	assert_eq(boss.cooldowns[NecromancerBrain.TELEPORT], d.teleport_cooldown * 0.5, "N28 half the black hole cooldown")
	_clear(boss)
	boss = await _spawn_boss()
	boss.stage = 2
	_rings.clear()
	boss.start_action(NecromancerBrain.POISON_CLOUD)
	assert_true(_rings.size() == 1 and is_equal_approx(_rings[0][1], d.cloud_pool_radius), "N28 the cloud keeps its stage 1 size")
	_step(boss, d.cloud_windup + 0.05)
	var clouds := boss._spells.filter(func(sp): return sp is NecroCloud)
	assert_true(clouds.size() == 1 and is_equal_approx(clouds[0].speed, 6.0 * d.cloud_speed_mult_phase2), "N28 at 115% of the commander's base speed")
	_clear(boss)


func test_n29_wanders_between_moves() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 10))
	_block_all_but(boss, [])
	boss._finish_action()
	assert_true(boss._think_timer >= d.action_gap_min and boss._think_timer <= d.action_gap_max, "N29 a 1-1.5 s gap after a move")
	boss.stage = 2
	boss._finish_action()
	assert_true(boss._think_timer >= d.action_gap_min_phase2 and boss._think_timer <= d.action_gap_max_phase2, "N29 0.6-1 s in stage 2")
	boss.stage = 1
	boss._finish_action()
	for i in 6:
		boss._physics_process(STEP)
	var v := Vector3(boss.velocity.x, 0, boss.velocity.z)
	var to_cmd := (_commander.global_position - boss.global_position).normalized()
	assert_true(v.length() > 0.1 and absf(v.normalized().dot(to_cmd)) < 0.75, "N29 it circles the commander meanwhile")
	assert_eq(boss.anim_player.current_animation, String(boss._clip(Necromancer.CLIP_WALK)), "N29 walking")
	boss.ai_moves = false
	boss._physics_process(STEP)
	assert_true(Vector2(boss.velocity.x, boss.velocity.z).length() < 0.01, "N29 not with moves off")
	_clear(boss)


func test_n29b_drifts_forward_and_gives_little_ground() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_block_all_but(boss, [])
	var in_range := true
	for i in 20:
		boss._finish_action()
		in_range = in_range and boss._wander_range >= d.wander_range_min and boss._wander_range <= d.wander_range_max
	assert_true(in_range, "N29b each move rolls a distance to drift toward")
	_place_commander(Vector3(0, 0, 11))
	boss._think_timer = 1.0
	boss._physics_process(STEP)
	var forward := boss.velocity.z
	assert_true(forward > 0.3, "N29b it comes forward from 11 m (%.2f m/s)" % forward)
	_place_commander(boss.global_position + Vector3(0, 0, 3))
	boss._think_timer = 1.0
	boss._physics_process(STEP)
	assert_true(boss.velocity.z < 0.0 and absf(boss.velocity.z) < absf(boss.velocity.x) * 0.5, "N29b a close commander makes it circle more than back off")
	_clear(boss)


func test_n29c_chases_a_far_commander() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 24))
	_block_all_but(boss, [NecromancerBrain.CHASE, NecromancerBrain.METEOR])
	boss._think_timer = 0.0
	boss._physics_process(STEP)
	assert_eq(boss.current_action, NecromancerBrain.CHASE, "N29c a commander at 24 m is chased, not shelled")
	_step(boss, 1.0)
	assert_true(boss.velocity.z > d.move_speed * 1.4, "N29c faster than its walk")
	_step(boss, d.chase_max_time)
	assert_true(boss.current_action != NecromancerBrain.CHASE, "N29c a chase ends in time")
	var gap := _flat(boss.global_position, _commander.global_position)
	assert_true(gap < 10.0, "N29c it closed the distance (%.1f m)" % gap)
	boss.cancel_all_moves()
	boss.global_position = Vector3.ZERO
	_block_all_but(boss, [])
	boss._finish_action()
	boss._physics_process(STEP)
	assert_true(boss.velocity.z > d.move_speed * 1.4, "N29c it walks after a far commander between moves too")
	_place_commander(Vector3(0, 0, 8))
	_block_all_but(boss, [NecromancerBrain.CHASE])
	boss.start_action(NecromancerBrain.CHASE)
	boss._physics_process(STEP)
	assert_eq(boss.current_action, &"", "N29c a chase stops once it is near")
	_clear(boss)


func test_n30_meteors_on_the_fortress_when_hiding() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_block_all_but(boss, [NecromancerBrain.METEOR])
	_fortress.health.hp = _fortress.health.max_hp
	_commander.in_town = true
	_step(boss, d.meteor_town_delay - 0.5)
	assert_eq(boss.current_action, &"", "N30 nothing while the commander has been in town under 10 s")
	_step(boss, 1.0)
	assert_eq(boss.current_action, NecromancerBrain.METEOR, "N30 past 10 s in town, meteors")
	var rocks := boss._spells.filter(func(sp): return sp is NecroMeteor)
	var far := 0.0
	_step(boss, d.meteor_windup + 0.05)
	for r in rocks:
		if is_instance_valid(r) and r.is_flying():
			far = _flat(r.target, _fortress.global_position)
	assert_true(rocks.size() > 0 and far <= d.meteor_scatter + 0.01, "N30 aimed at the Fortress")
	boss.brain_enabled = false
	_step(boss, 6.0)
	assert_true(_fortress.health.hp < _fortress.health.max_hp, "N30 and they hurt it")
	_commander.in_town = false
	boss._tick_clocks(STEP)
	assert_eq(boss.town_time, 0.0, "N30 the clock resets once the commander comes out")
	_clear(boss)


func test_n26_every_move_has_windup_and_cooldown() -> void:
	var actions := [NecromancerBrain.STAFF_LASER, NecromancerBrain.BIG_LASER, NecromancerBrain.SHIELD, NecromancerBrain.METEOR,
		NecromancerBrain.STAR_RAIN, NecromancerBrain.SUMMON, NecromancerBrain.PHANTOM_COMBO, NecromancerBrain.POISON_CLOUD,
		NecromancerBrain.PHANTOM_SLAM, NecromancerBrain.TELEPORT, NecromancerBrain.VORTEX]
	for action in actions:
		var boss := await _spawn_boss()
		boss.start_action(action)
		_step(boss, 0.2)
		assert_true(not boss.is_cast_released(), "N26 %s has a windup" % action)
		assert_true(float(boss.cooldowns[action]) > 0.0, "N26 %s starts its cooldown" % action)
		_clear(boss)
#endregion


#region Moves cut short, aim and pull
func test_n31_cut_move_takes_its_warning_away() -> void:
	var fx := TelegraphFxManager.new()
	add_child(fx)
	var boss := await _spawn_boss()
	boss.start_action(NecromancerBrain.PHANTOM_SLAM)
	EventBus.telegraph_started.emit(&"explode", Vector3(5, 0, 5), 2.0, 5.0)
	_step(boss, 0.1)
	assert_eq(fx.get_active_count(), 2, "N31 the slam's ring and a bomb's ring show")
	boss.take_damage(DamageInfo.new(boss.health.max_hp * 2, Enums.DamageType.PHYSICAL))
	assert_eq(fx.get_active_count(), 1, "N31 the end of stage 1 takes the slam's ring away, not the bomb's")
	_clear(boss)
	fx.clear()
	boss = await _stage2_boss()
	fx.clear()
	boss.start_action(NecromancerBrain.VORTEX)
	assert_eq(fx.get_active_count(), 1, "N31 the vortex ring shows")
	boss.take_damage(DamageInfo.new(int(boss.health.max_hp * 0.55), Enums.DamageType.PHYSICAL))
	assert_true(boss.last_stand_used and fx.get_active_count() == 0, "N31 the last shield takes it away")
	_clear(boss)
	fx.free()


func test_n32_stage_1_end_is_no_kill_and_no_target() -> void:
	var kills := [0]
	var count_kill := func(_c: Node, _by_sword: bool) -> void: kills[0] += 1
	EventBus.commander_enemy_killed.connect(count_kill)
	var boss := await _spawn_boss()
	boss.take_damage(DamageInfo.new(boss.health.max_hp * 2, Enums.DamageType.PHYSICAL, _commander))
	assert_true(boss.stage == 2 and kills[0] == 0, "N32 emptying stage 1 is not a kill")
	var aimed := false
	var seen := {}
	for i in 3000:
		if boss.revive_step == Necromancer.ReviveStep.NONE:
			break
		seen[boss.revive_step] = true
		aimed = aimed or boss.can_be_targeted() or not boss.is_hidden_from_towers()
		boss._physics_process(STEP)
	assert_true(seen.size() == 5 and not aimed, "N32 nothing aims at it in any step of the stage change")
	assert_true(boss.can_be_targeted() and not boss.is_hidden_from_towers(), "N32 once it landed it is a target again")
	boss.last_stand_used = true
	boss.take_damage(DamageInfo.new(boss.health.max_hp * 2, Enums.DamageType.PHYSICAL, _commander))
	assert_true(boss.is_dead and kills[0] == 1, "N32 its death in stage 2 is the one kill")
	EventBus.commander_enemy_killed.disconnect(count_kill)
	_clear(boss)


func test_n33_later_beams_leave_on_the_commander_side() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	boss.stage = 2
	_place_commander(Vector3(0, 0, 8))
	_shapes.clear()
	boss.start_action(NecromancerBrain.STAFF_LASER)
	_step(boss, d.staff_laser_aim_time + 0.05)
	_place_commander(Vector3(0, 0, -8))
	var facing := boss._facing()
	_step(boss, d.staff_laser_phase2_gap)
	assert_eq(_shapes.size(), 2, "N33 the second beam locks on its own")
	if _shapes.size() == 2:
		assert_true((_shapes[1][1] as Vector3).z < -0.99 and (_shapes[1][0] as Vector3).z < 0.0,
				"N33 at a commander that ran behind, from that side of the boss")
	assert_true(boss._facing().dot(facing) < 0.9, "N33 the boss goes on turning between the beams")
	_clear(boss)
	boss = await _spawn_boss()
	_place_commander(Vector3(0, 0, 0.8))
	_shapes.clear()
	boss.start_action(NecromancerBrain.STAFF_LASER)
	_step(boss, d.staff_laser_aim_time + 0.05)
	assert_true(_shapes.size() == 1 and (_shapes[0][1] as Vector3).z > 0.99, "N33 a commander right at its feet is not shot through the boss")
	_clear(boss)


func test_n34_poison_lasts_its_lifetime_after_the_last_drip() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 5))
	boss.start_action(NecromancerBrain.POISON_CLOUD)
	_place_commander(Vector3(40, 0, 5))
	_step(boss, d.cloud_windup + 1.5)
	# Standing still under the cloud, so nothing drips until its end.
	var cloud: NecroCloud = boss._spells.filter(func(s): return s is NecroCloud)[0]
	_place_commander(cloud.global_position)
	var trail: NecroPoisonTrail = boss._spells.filter(func(s): return s is NecroPoisonTrail)[0]
	_step(boss, d.cloud_duration - 1.5 + d.cloud_drip_time - 0.1)
	assert_true(trail._smokes.all(func(s): return s.emitting), "N34 the poison smokes on while its cloud still hangs there")
	var spots := trail.spot_count()
	_step(boss, 0.2)
	assert_eq(trail.spot_count(), spots + 1, "N34 the last drip lands where the cloud ends")
	_step(boss, d.cloud_trail_lifetime - 0.4)
	assert_true(boss._spells.has(trail), "N34 the poison is still there just under 4 s later")
	_step(boss, 0.5)
	assert_true(not boss._spells.has(trail), "N34 and gone just after")
	_clear(boss)


func test_n35_spells_go_with_a_removed_boss() -> void:
	var boss := await _spawn_boss()
	boss.start_action(NecromancerBrain.METEOR)
	_step(boss, 0.1)
	var spells := boss._spells.duplicate()
	boss.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(spells.size() > 0 and spells.all(func(s): return not is_instance_valid(s)), "N35 a boss removed without dying takes its spells along")


## The real commander on the floor, pulled toward the origin.
func test_n36_pull_on_the_real_commander() -> void:
	_commander.remove_from_group(&"commander")
	_place_commander(Vector3(0, 0, 300))
	var camera := Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 12, 12), Vector3.ZERO)
	camera.make_current()
	var run_state := RunState.new()
	add_child(run_state)
	var fox: Node3D = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(fox)
	await get_tree().physics_frame
	var stop := 2.0
	var start := Vector3(0, 0, 8)
	var time := 2.0 * (8.0 - stop) / 30.0
	# kind: what the commander does during the pull.
	for kind: StringName in [&"standing", &"running in", &"stunned"]:
		fox.drop_actions()
		fox.global_position = start
		fox.velocity = Vector3.ZERO
		await get_tree().physics_frame
		if kind == &"stunned":
			assert_true(fox.apply_stun(1.0), "N36 the commander is stunned")
		fox.apply_strong_pull(Vector3.ZERO, 30.0, time, stop)
		var nearest := INF
		for i in ceili(time * 60.0) + 10:
			if kind == &"running in":
				fox.global_position += Vector3(0, 0, -6.0 / 60.0) if _flat(fox.global_position, Vector3.ZERO) > stop + 0.1 else Vector3.ZERO
			await get_tree().physics_frame
			nearest = minf(nearest, _flat(fox.global_position, Vector3.ZERO))
		assert_true(nearest > stop - 0.15 and nearest < stop + 0.8, "N36 %s, the pull ends 2 m from the boss (%.2f m)" % [kind, nearest])
		assert_true(fox._pull_velocity.is_zero_approx(), "N36 %s, nothing of the pull is left over" % kind)
	fox.free()
	run_state.free()
	camera.free()
	_commander.add_to_group(&"commander")
#endregion


#region Helpers
func _listen_telegraphs() -> void:
	EventBus.telegraph_started.connect(func(_k: StringName, pos: Vector3, radius: float, duration: float):
		_rings.append([pos, radius, duration]))
	EventBus.melee_telegraph_started.connect(func(_k: StringName, origin: Vector3, forward: Vector3, reach: float,
			arc: float, width: float, duration: float):
		_shapes.append([origin, forward, reach, arc, width, duration]))


func _build_floor() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	floor_body.collision_layer = 1
	add_child(floor_body)
	_commander = FakeCommander.new()
	add_child(_commander)
	_fortress = FakeFortress.new()
	add_child(_fortress)
	_fortress.global_position = Vector3(0, 0, -40)
	_spawn_marker = Marker3D.new()
	_spawn_marker.add_to_group(&"boss_spawn_point")
	add_child(_spawn_marker)
	_spawn_marker.global_position = Vector3(30, 0, 20)


func _spawn_boss() -> Necromancer:
	var boss := NECRO_SCENE.instantiate() as Necromancer
	add_child(boss)
	boss.set_physics_process(false)
	boss.set_process(false)
	boss.apply_wave_scale(1.0, 1.0, 1.0, 30)
	boss.global_position = Vector3.ZERO
	boss.rotation.y = 0.0
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	boss.change_state(Enums.EnemyState.ADVANCE)
	# The brain stays out of the way unless a test opens moves with _block_all_but.
	_block_all_but(boss, [])
	_commander.health.hp = _commander.health.max_hp
	_commander.is_dodging = false
	_commander.is_dead = false
	_commander.last_info = null
	_commander.pull_calls.clear()
	_commander.strong_pulls.clear()
	_commander.slows = 0
	_place_commander(Vector3(0, 0, 10))
	_fortress.health.hp = _fortress.health.max_hp
	await get_tree().physics_frame
	return boss


func _killed_once() -> Necromancer:
	var boss := await _spawn_boss()
	boss.take_damage(DamageInfo.new(boss.health.max_hp * 2, Enums.DamageType.PHYSICAL))
	return boss


## A boss that went through the whole stage change and fights in stage 2.
func _stage2_boss() -> Necromancer:
	var boss := await _killed_once()
	_place_commander(Vector3(0, 0, 300))
	for i in 3000:
		if boss.revive_step == Necromancer.ReviveStep.NONE:
			break
		boss._physics_process(STEP)
	boss.global_position = Vector3.ZERO
	_place_commander(Vector3(0, 0, 10))
	_commander.health.hp = _commander.health.max_hp
	_block_all_but(boss, [])
	await get_tree().physics_frame
	return boss


## A stage 2 boss that just raised its last shield.
func _last_stand_boss() -> Necromancer:
	var boss := await _stage2_boss()
	boss.take_damage(DamageInfo.new(int(boss.health.max_hp * 0.55), Enums.DamageType.PHYSICAL))
	return boss


## Every move but these is on a long cooldown, so the brain can only pick among them.
func _block_all_but(boss: Necromancer, allowed: Array) -> void:
	for action in boss.cooldowns:
		boss.cooldowns[action] = 0.0 if allowed.has(action) else 999.0
	if allowed.any(func(a): return a in [NecromancerBrain.PHANTOM_COMBO, NecromancerBrain.POISON_CLOUD, NecromancerBrain.PHANTOM_SLAM]):
		boss.cooldowns[Necromancer.PHANTOM_GAP] = 0.0


func _place_commander(pos: Vector3) -> void:
	_commander.global_position = pos


func _step(boss: Necromancer, seconds: float) -> void:
	var n := int(ceil(seconds / STEP))
	for i in n:
		if not is_instance_valid(boss) or boss.is_dead:
			return
		boss._physics_process(STEP)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _clear(boss: Necromancer) -> void:
	if is_instance_valid(boss):
		boss.cancel_all_moves()
		boss.queue_free()
	for group: StringName in [&"necro_phantom", &"necro_hitzone", &"necro_projectile", &"necro_summon", &"necro_pool"]:
		for n in get_tree().get_nodes_in_group(group):
			n.queue_free()
	for n in get_children():
		if n is NecroSpell or n is PoisonPool:
			n.queue_free()
#endregion