extends Node3D

## Automated runner for the Necromancer's body and spells (a floor, a stand-in commander and Fortress):
## - stage 1 ends in a fall into a black hole, 0.5 s gone, a drop from a portal to half height in a
##   T-pose, a pillar after 2 s, a 24-column rain, and the last stretch down at 70% of the columns;
##   no damage until it lands; stage 2's death is final
## - no Enrage, no structure targets, no core; a step back stays within 6 m and waits 20 s
## - every move has a windup and starts its cooldown; rising cancels every move
## - the staff laser starts in front of the boss and ends at its target, hits only where it locked,
##   a dodge beats it; the big laser waits 60 s alive and 10 s without a hit, takes 25% of the
##   Fortress as true damage, then waits 60 s
## - meteors fly from upright portals after the windup and hit inside their warning ring
## - the star rain throws 15 stars over its cast at 1.4 times the commander's speed; they fly straight
##   only inside 2 m of the commander and heading at it, then fade out
## - the black hole waits 1.2 s, lands in the band clear of walls, its blast pushes by its radius; the
##   vortex pulls after its windup; the bubble halves every hit for 6 s
## - the last shield in stage 2 at 50%: once, 90% less damage, nothing else meanwhile, then the 100/70/30 blast

const NECRO_SCENE: PackedScene = preload("res://entities/enemy/necromancer/necromancer.tscn")
const STEP: float = 1.0 / 60.0


## Stands in for the commander: health, dodge, run speed, a pull it records.
class FakeCommander extends CharacterBody3D:
	var health: HealthComponent
	var is_dodging := false
	var is_dead := false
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

	func apply_strong_pull(toward: Vector3, speed: float, duration: float) -> void:
		strong_pulls.append([toward, speed, duration])

	func apply_slow_status() -> bool:
		slows += 1
		return true

	func get_move_speed() -> float:
		return 6.0

	func is_untouchable() -> bool:
		return false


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
	await test_n5b_step_back_at_most_6m()
	await test_n6_revive_cancels_moves()
	await test_n7_staff_laser_after_windup()
	await test_n7b_laser_from_front_to_target()
	await test_n7c_laser_length_and_reach()
	await test_n7d_laser_level_and_growing()
	await test_n8_staff_laser_misses_after_sidestep()
	await test_n9_dodging_commander_not_hurt()
	await test_n10_big_laser_gate()
	await test_n11_big_laser_true_quarter()
	await test_n12_big_laser_cooldown()
	await test_n13_no_hit_clock_runs_while_down()
	await test_n14_meteor_portal_and_ring()
	await test_n14b_meteors_one_after_another()
	await test_n15_star_rain_cast()
	await test_n16_star_homes_straight_fades()
	await test_n17_teleport_windup_and_band()
	await test_n17b_teleport_clear_of_walls()
	await test_n18_teleport_blast_pushes_by_radius()
	await test_n19_vortex_pulls_after_windup()
	await test_n20_bubble_blocks_every_side()
	await test_n20b_poison_cloud()
	await test_n21_last_stand_once_in_stage_2()
	await test_n22_last_stand_cuts_and_holds()
	await test_n23_blast_rings()
	await test_n24_dodge_beats_blast()
	await test_n25_stage_change_sequence()
	await test_n26_every_move_has_windup_and_cooldown()
	await test_n27_gap_between_moves()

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
	assert_eq(boss.cooldowns[NecromancerBrain.REPOSITION], boss._nd().reposition_cooldown, "N5 the step waits 20 s for the next")
	_step(boss, 3.0)
	var d := _flat(boss.global_position, _commander.global_position)
	assert_true(d >= 8.0 and d <= 12.0, "N5 it settles 8-12 m away (%.2f m)" % d)
	_clear(boss)


func test_n5b_step_back_at_most_6m() -> void:
	var boss := await _spawn_boss()
	_place_commander(Vector3(0, 0, 40))
	boss.start_action(NecromancerBrain.REPOSITION)
	_step(boss, 4.0)
	var moved := _flat(boss.global_position, Vector3.ZERO)
	assert_true(moved <= 6.05 and moved >= 5.0, "N5 one step covers at most 6 m (%.2f m)" % moved)
	assert_eq(boss.current_action, &"", "N5 then it stops")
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


func test_n7b_laser_from_front_to_target() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_shapes.clear()
	boss.start_action(NecromancerBrain.STAFF_LASER)
	_step(boss, d.staff_laser_aim_time + 0.05)
	var beam: NecroBeam = null
	for s in boss._spells:
		if s is NecroBeam:
			beam = s
	var origin := boss._cast_point()
	assert_true((origin - boss.global_position).dot(boss._facing()) > 0.5, "N7 the beam starts in front of the boss")
	var to_target := origin.distance_to(_commander.global_position + Vector3.UP)
	var flat_to_target := Vector2(_commander.global_position.x - origin.x, _commander.global_position.z - origin.z).length()
	var want := clampf(flat_to_target + d.staff_laser_overshoot, d.staff_laser_min_length, d.staff_laser_range)
	assert_true(beam != null and absf(beam.beam_length() - want) < 0.2,
			"N7 and runs 5 m past the target (%.1f m)" % (beam.beam_length() if beam != null else -1.0))
	assert_true(beam != null and is_equal_approx(beam.width, 4.0), "N7 the beam is 4 m wide (2 m radius)")
	assert_true(_shapes.size() == 1 and is_equal_approx(_shapes[0][4], d.staff_laser_width), "N7 its warning box shows at the lock")
	_clear(boss)


func test_n7c_laser_length_and_reach() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_block_all_but(boss, [NecromancerBrain.STAFF_LASER])
	_place_commander(Vector3(0, 0, 13))
	assert_true(boss.choose_action() != NecromancerBrain.STAFF_LASER, "N7 no staff laser at a commander beyond 12 m")
	_place_commander(Vector3(0, 0, 11.5))
	assert_eq(boss.choose_action(), NecromancerBrain.STAFF_LASER, "N7 a staff laser inside 12 m")
	var lengths := []
	for z in [3.0, 30.0]:
		_place_commander(Vector3(0, 0, z))
		boss.cancel_all_moves()
		boss.start_action(NecromancerBrain.STAFF_LASER)
		_step(boss, 0.1)
		for s in boss._spells:
			if s is NecroBeam:
				lengths.append((s as NecroBeam).beam_length())
	assert_true(lengths.size() == 2 and is_equal_approx(lengths[0], d.staff_laser_min_length), "N7 at least 10 m long on a close commander")
	assert_true(lengths.size() == 2 and is_equal_approx(lengths[1], d.staff_laser_range), "N7 at most 17 m long (12 m reach + 5 m)")
	_clear(boss)


func test_n7d_laser_level_and_growing() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 14))
	boss.start_action(NecromancerBrain.STAFF_LASER)
	_step(boss, d.staff_laser_aim_time + d.staff_laser_lock_time + 0.02)
	var beam: NecroBeam = null
	for s in boss._spells:
		if s is NecroBeam:
			beam = s
	assert_true(beam != null and absf(beam._dir.y) < 0.001, "N7 the beam shoots level, not down into the ground")
	var early := beam.current_length() if beam != null else -1.0
	assert_true(early > 0.0 and early < beam.beam_length() * 0.5, "N7 it starts short (%.1f m)" % early)
	assert_eq(_commander.health.hp, _commander.health.max_hp, "N7 the far commander is not hit before the tip reaches it")
	_step(boss, d.staff_laser_extend_time)
	assert_true(beam != null and is_equal_approx(beam.current_length(), beam.beam_length()), "N7 it grows to its full length")
	assert_true(_commander.health.hp < _commander.health.max_hp, "N7 the tip hits the commander when it gets there")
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
	assert_eq(_fortress.health.max_hp - _fortress.health.hp, 250, "N11 the big laser takes 25% of the Fortress")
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
	_clear(boss)


func test_n12_big_laser_cooldown() -> void:
	var boss := await _spawn_boss()
	_block_all_but(boss, [NecromancerBrain.BIG_LASER])
	boss.time_alive = 200.0
	boss.no_hit_time = 30.0
	boss.start_action(NecromancerBrain.BIG_LASER)
	assert_eq(boss.cooldowns[NecromancerBrain.BIG_LASER], boss._nd().big_laser_cooldown, "N12 the big laser waits 60 s")
	boss.cancel_all_moves()
	boss.cooldowns[NecromancerBrain.BIG_LASER] = 0.5
	assert_true(boss.choose_action() != NecromancerBrain.BIG_LASER, "N12 not before its cooldown is over")
	boss.cooldowns[NecromancerBrain.BIG_LASER] = 0.0
	assert_eq(boss.choose_action(), NecromancerBrain.BIG_LASER, "N12 ready again after it")
	_clear(boss)


func test_n13_no_hit_clock_runs_while_down() -> void:
	var boss := await _spawn_boss()
	_commander.health.hp = 0
	_step(boss, 10.1)
	assert_true(boss.no_hit_time >= 10.0, "N13 the no-hit clock runs while the commander is down (%.1f)" % boss.no_hit_time)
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


func test_n14b_meteors_one_after_another() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	boss.start_action(NecromancerBrain.METEOR)
	var meteors: Array = boss._spells.filter(func(s): return s is NecroMeteor)
	assert_eq(meteors.size(), d.meteor_count, "N14 three portals open together")
	var launched := {}
	var t := 0.0
	for i in 300:
		boss._physics_process(STEP)
		t += STEP
		for m in meteors:
			if is_instance_valid(m) and (m as NecroMeteor).is_flying() and not launched.has(m):
				launched[m] = t
	var times: Array = launched.values()
	times.sort()
	assert_true(times.size() == d.meteor_count and absf(times[0] - d.meteor_windup) < 0.05, "N14 the first rock flies after the 1.5 s windup")
	var spaced := times.size() == d.meteor_count
	for i in range(1, times.size()):
		spaced = spaced and absf(times[i] - times[i - 1] - d.meteor_interval) < 0.05
	assert_true(spaced, "N14 the rocks fly one after another, 0.7 s apart (%s)" % str(times))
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


func test_n16_star_homes_straight_fades() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	var star := NecroStar.new()
	star.setup(_commander, d, Vector3(0, 0, 1), 6.6, boss.star_material)
	add_child(star)
	star.global_position = Vector3(0, 1.0, 10.0 - 4.5)
	star.tick(STEP)
	assert_true(star.is_homing(), "N16 a star 4.5 m away still homes")
	var side := NecroStar.new()
	side.setup(_commander, d, Vector3(1, 0, 0), 6.6, boss.star_material)
	add_child(side)
	side.global_position = Vector3(0, 1.0, 10.0 - 1.5)
	side.tick(STEP)
	assert_true(side.is_homing(), "N16 a star 1.5 m away but flying past still homes")
	side.queue_free()
	star.global_position = Vector3(0, 1.0, 10.0 - 1.8)
	star.velocity = Vector3(0, 0, 1) * star.speed
	star.tick(STEP)
	assert_true(not star.is_homing(), "N16 a star inside 2 m heading at the commander flies straight")
	var heading := star.velocity.normalized()
	_place_commander(Vector3(4.0, 0, 10))
	star.tick(STEP)
	assert_true(star.velocity.normalized().is_equal_approx(heading), "N16 it keeps its heading after the commander moves")
	var far := NecroStar.new()
	far.setup(_commander, d, Vector3(0, 1, 0), 6.6, boss.star_material)
	add_child(far)
	far.global_position = Vector3(0, 50, 0)
	_place_commander(Vector3(0, 0, 400))
	var alive := true
	var faded := false
	var t := 0.0
	while alive and t < d.star_lifetime + 0.2:
		alive = far.tick(STEP)
		t += STEP
		if alive and far.fade() < 0.5:
			faded = true
	assert_true(faded and not alive and t <= d.star_lifetime + 0.05, "N16 it fades out and is gone after 4 s")
	star.queue_free()
	far.queue_free()
	_clear(boss)
#endregion


#region Black hole, vortex, shield
func test_n17_teleport_windup_and_band() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 3))
	var from := boss.global_position
	boss.start_action(NecromancerBrain.TELEPORT)
	_step(boss, d.teleport_windup - 0.1)
	assert_true(_flat(boss.global_position, from) < 0.01, "N17 it stays for the 1.2 s windup")
	_step(boss, 0.6)
	var dist := _flat(boss.global_position, _commander.global_position)
	assert_true(dist >= d.keep_range_min - 0.1 and dist <= d.keep_range_max + 0.1, "N17 it comes out 8-12 m from the commander (%.1f)" % dist)
	assert_true(_flat(boss.global_position, from) >= d.teleport_min_distance, "N17 away from where it left")
	_clear(boss)


func test_n17b_teleport_clear_of_walls() -> void:
	var boss := await _spawn_boss()
	_place_commander(Vector3(0, 0, 3))
	# A thick wall that fills the whole ring on the +X side of the commander.
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 4, 30)
	shape.shape = box
	wall.add_child(shape)
	wall.collision_layer = 1
	add_child(wall)
	wall.global_position = Vector3(10, 2, 3)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var inside := 0
	for i in 24:
		boss.set_ai_seed(i)
		boss._teleport_from = boss.global_position
		var spot := boss.teleport_destination()
		if spot.x > 5.0 - 0.6:
			inside += 1
	assert_eq(inside, 0, "N17 the exit is never inside or against the wall")
	wall.free()
	_clear(boss)


func test_n18_teleport_blast_pushes_by_radius() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 2))
	boss.start_action(NecromancerBrain.TELEPORT)
	_step(boss, d.teleport_windup + 0.05)
	assert_true(_commander.health.hp < _commander.health.max_hp, "N18 the blast where it left hurts the commander")
	var info := _commander.last_info
	assert_true(info != null and is_equal_approx(info.knockback_force, d.teleport_blast_radius) and info.hit_direction.z > 0.5,
			"N18 and pushes it away by the blast's radius")
	_clear(boss)


func test_n19_vortex_pulls_after_windup() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_place_commander(Vector3(0, 0, 9))
	_rings.clear()
	boss.start_action(NecromancerBrain.VORTEX)
	assert_true(_rings.size() == 1 and is_equal_approx(_rings[0][1], d.vortex_radius) and is_equal_approx(_rings[0][2], d.vortex_windup),
			"N19 the pull's reach shows as a warning ring for the windup")
	_step(boss, d.vortex_windup - 0.05)
	assert_eq(_commander.strong_pulls.size(), 0, "N19 no strong pull during the windup")
	assert_true(_commander.pull_calls.size() > 10 and _commander.pull_calls.all(func(c): return is_equal_approx(c[1], d.vortex_windup_pull_speed)),
			"N19 a gentle pull all through the windup")
	assert_true(_commander.slows >= 2, "N19 and a slow")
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
	assert_eq(boss.current_action, NecromancerBrain.PHANTOM_SLAM, "N19 a caught commander gets the slam 0.5 s later")
	assert_true(_rings.size() == 1 and is_equal_approx(_rings[0][1], d.slam_large_radius), "N19 the wide one, though it stands close")
	_clear(boss)
	boss = await _spawn_boss()
	boss.cooldowns[NecromancerBrain.PHANTOM_SLAM] = 99.0
	_place_commander(Vector3(0, 0, 9))
	boss.start_action(NecromancerBrain.VORTEX)
	_step(boss, d.vortex_windup + 0.05)
	_place_commander(Vector3(0, 0, d.vortex_stop_distance))
	_step(boss, 1.5)
	assert_eq(boss.current_action, NecromancerBrain.PHANTOM_SLAM, "N19 whatever the slam's cooldown")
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
	_step(boss, d.cloud_windup - 0.05)
	assert_true(boss._spells.filter(func(s): return s is NecroCloud).is_empty(), "N20 no cloud during the windup")
	_step(boss, 0.1)
	var clouds: Array = boss._spells.filter(func(s): return s is NecroCloud)
	assert_eq(clouds.size(), 1, "N20 then the cloud comes out")
	var cloud: NecroCloud = clouds[0] if clouds.size() == 1 else null
	assert_true(cloud != null and is_equal_approx(cloud.speed, 6.0 * d.cloud_speed_mult), "N20 it drifts at 70% of the commander's base speed")
	assert_true(cloud != null and cloud._sheets.size() >= 2 and cloud._sheets[0].position.y >= d.cloud_height - 0.2, "N20 layered sheets 4 m up")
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
	_clear(boss)


func test_n23_blast_rings() -> void:
	var cases := [[3.0, 1.0], [7.0, 0.7], [12.0, 0.3], [16.0, 0.0]]
	for c in cases:
		var boss := await _last_stand_boss()
		var d := boss._nd()
		_place_commander(Vector3(0, 0, c[0]))
		_commander.health.hp = _commander.health.max_hp
		_step(boss, d.last_stand_duration + 0.05)
		var want := ceili(boss._scale_attack_damage(d.last_stand_blast_damage) * c[1]) if c[1] > 0.0 else 0
		assert_eq(_commander.health.max_hp - _commander.health.hp, want, "N23 the blast at %.0f m takes %d%%" % [c[0], int(c[1] * 100)])
		_clear(boss)


func test_n24_dodge_beats_blast() -> void:
	var boss := await _last_stand_boss()
	_place_commander(Vector3(0, 0, 3))
	_commander.is_dodging = true
	_step(boss, boss._nd().last_stand_duration + 0.05)
	assert_eq(_commander.health.hp, _commander.health.max_hp, "N24 a dodge beats the blast")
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
	assert_true(_flat(boss.global_position, died_at) < 0.01, "N25 where it fell")
	assert_eq(boss.anim_player.current_animation, String(Necromancer.CLIP_CAST_LONG), "N25 casting as it comes down")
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
	_step(boss, d.revive_beam_hold_time * 0.8)
	assert_true(boss._spells.any(func(s): return s is NecroPillar), "N25 it stays lit for a while")
	assert_eq(_commander.health.hp, after_hit, "N25 but hurts only once")
	_place_commander(Vector3(0, 0, 300))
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
	assert_eq(columns.size(), d.revive_column_count, "N25 24 columns, each with its own 3 m warning")
	assert_true(not _rings.any(func(r): return is_equal_approx(r[1], d.revive_strike_radius)), "N25 no ring drawn for the whole rain")
	assert_true(columns.all(func(r): return _flat(r[0], died_at) <= d.revive_strike_radius + 0.01), "N25 all inside 12 m")
	assert_true(most_at_once >= 2 and most_at_once <= 3, "N25 two or three in the air at once (%d)" % most_at_once)
	assert_eq(landing_at, ceili(d.revive_column_count * d.revive_land_share), "N25 it sinks to the ground once 70% of the columns are out")
	assert_true(not rose, "N25 it keeps coming down, never rising")
	assert_eq(boss.revive_step, Necromancer.ReviveStep.NONE, "N25 then the fight goes on")
	assert_true(absf(model.position.y) < 0.01, "N25 standing on the ground")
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


func test_n27_gap_between_moves() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	var gaps: Array = []
	for i in 8:
		boss.set_ai_seed(i)
		boss.start_action(NecromancerBrain.STAFF_LASER)
		boss._finish_action()
		gaps.append(boss._think_timer)
	assert_true(gaps.all(func(g): return g >= d.action_gap_min and g <= d.action_gap_max), "N27 1.5-2.5 s after every move (%s)" % str(gaps))
	assert_true(gaps.max() - gaps.min() > 0.2, "N27 the gap varies")
	_clear(boss)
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