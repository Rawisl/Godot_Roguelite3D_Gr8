extends Node3D

## Automated runner for the Necromancer's body and spells (a floor, a stand-in commander and Fortress):
## - stage 1 ends in a fall into a black hole, 2 s gone, a descent at the map centre and a column rain;
##   no damage until it lands; stage 2's death is final
## - no Enrage, no structure targets, no core; a step back stays within 6 m and waits 20 s
## - every move has a windup and starts its cooldown; rising cancels every move
## - the staff laser starts in front of the boss and ends at its target, hits only where it locked,
##   a dodge beats it; the big laser waits 60 s alive and 10 s without a hit, takes 25% of the
##   Fortress as true damage, then waits 60 s
## - meteors fly from upright portals after the windup and hit inside their warning ring
## - the star rain throws 15 stars over its cast at 1.1 times the commander's speed; they home until
##   5 m, then fly straight, then fade out
## - the black hole waits 1.2 s, lands in the band clear of walls, its blast pushes by its radius; the
##   vortex pulls after its windup; the bubble blocks every side for 2 s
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

	func apply_pull(toward: Vector3, speed: float, duration: float) -> void:
		pull_calls.append([toward, speed, duration])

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
	await test_n8_staff_laser_misses_after_sidestep()
	await test_n9_dodging_commander_not_hurt()
	await test_n10_big_laser_gate()
	await test_n11_big_laser_true_quarter()
	await test_n12_big_laser_cooldown()
	await test_n13_no_hit_clock_runs_while_down()
	await test_n14_meteor_portal_and_ring()
	await test_n15_star_rain_cast()
	await test_n16_star_homes_straight_fades()
	await test_n17_teleport_windup_and_band()
	await test_n17b_teleport_clear_of_walls()
	await test_n18_teleport_blast_pushes_by_radius()
	await test_n19_vortex_pulls_after_windup()
	await test_n20_bubble_blocks_every_side()
	await test_n21_last_stand_once_in_stage_2()
	await test_n22_last_stand_cuts_and_holds()
	await test_n23_blast_rings()
	await test_n24_dodge_beats_blast()
	await test_n25_stage_change_sequence()
	await test_n26_every_move_has_windup_and_cooldown()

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
	var d := boss._nd()
	assert_eq(boss.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL)), 0, "N2 no damage while it sinks")
	_step(boss, d.revive_fall_time + d.revive_hidden_time + d.revive_descent_time - 0.1)
	assert_eq(boss.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL)), 0, "N2 none until it lands")
	_step(boss, 0.2)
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
	_step(boss, 0.15)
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
	assert_true(beam != null and absf(beam.beam_length() - (to_target + NecroBeam.OVERSHOOT)) < 0.2,
			"N7 and ends at the target (%.1f m, not the full range)" % (beam.beam_length() if beam != null else -1.0))
	assert_true(_shapes.size() == 1 and is_equal_approx(_shapes[0][4], d.staff_laser_width), "N7 its warning box shows at the lock")
	_clear(boss)


func test_n8_staff_laser_misses_after_sidestep() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	boss.start_action(NecromancerBrain.STAFF_LASER)
	_step(boss, d.staff_laser_aim_time + 0.05)
	_place_commander(Vector3(3.0, 0, 10))
	_step(boss, d.staff_laser_lock_time + 0.1)
	assert_eq(_commander.health.hp, _commander.health.max_hp, "N8 a sidestep after the lock dodges the laser")
	_clear(boss)


func test_n9_dodging_commander_not_hurt() -> void:
	var boss := await _spawn_boss()
	var d := boss._nd()
	_commander.is_dodging = true
	boss.start_action(NecromancerBrain.STAFF_LASER)
	_step(boss, d.staff_laser_aim_time + d.staff_laser_lock_time + 0.1)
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
	_step(boss, 0.15)
	assert_eq(_fortress.health.max_hp - _fortress.health.hp, 250, "N11 the big laser takes 25% of the Fortress")
	assert_true(_fortress.last_info != null and _fortress.last_info.is_true, "N11 as true damage")
	assert_eq(_commander.health.hp, _commander.health.max_hp, "N11 it does not hurt the commander")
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
	assert_true(meteor != null and absf(meteor._portal.global_basis.y.normalized().y) < 0.3, "N14 standing upright, facing its ring")
	assert_true(_rings.size() == 1 and _flat(_rings[0][0], _commander.global_position) < 0.01 and is_equal_approx(_rings[0][1], d.meteor_radius),
			"N14 the warning ring shows where it lands")
	var travel := meteor.global_position.distance_to(meteor.target) / d.meteor_speed if meteor != null else 1.0
	_step(boss, d.meteor_windup + travel - 0.1)
	assert_eq(_commander.health.hp, _commander.health.max_hp, "N14 nothing before the rock arrives")
	_step(boss, 0.25)
	assert_eq(_commander.health.max_hp - _commander.health.hp, boss._scale_attack_damage(d.meteor_damage), "N14 the rock hurts inside its ring")
	boss.cancel_all_moves()
	boss.start_action(NecromancerBrain.METEOR)
	_place_commander(Vector3(0, 0, 10 + d.meteor_radius + 1.0))
	var before := _commander.health.hp
	_step(boss, d.meteor_windup + 1.5)
	assert_eq(_commander.health.hp, before, "N14 a commander outside the ring is not hurt")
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
	assert_true(first != null and is_equal_approx(first.speed, 6.0 * d.star_speed_mult), "N15 stars fly at 1.1 times the commander's speed")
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
	assert_true(not star.is_homing(), "N16 a star 4.5 m away flies straight")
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
	_place_commander(Vector3(0, 0, 20))
	boss.start_action(NecromancerBrain.VORTEX)
	_step(boss, d.vortex_windup - 0.05)
	assert_eq(_commander.pull_calls.size(), 0, "N19 no pull during the windup")
	_step(boss, 0.1)
	assert_eq(_commander.pull_calls.size(), 1, "N19 then the vortex pulls once")
	if _commander.pull_calls.size() == 1:
		var call: Array = _commander.pull_calls[0]
		assert_true(_flat(call[0], boss.global_position) < 0.01 and call[1] == d.vortex_pull_speed and call[2] == d.vortex_duration,
				"N19 toward the boss at the vortex speed for its duration")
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
	assert_eq(boss.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL, front)), 0, "N20 the bubble blocks a hit from the front")
	assert_eq(boss.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL, back)), 0, "N20 and from behind")
	assert_eq(boss.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL)), 0, "N20 and a hit through the body")
	_step(boss, d.shield_duration)
	assert_true(boss.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL, back)) > 0, "N20 it lasts 2 s")
	front.queue_free()
	back.queue_free()
	_clear(boss)
#endregion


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
	_step(boss, d.revive_hidden_time)
	assert_eq(boss.revive_step, Necromancer.ReviveStep.DESCENT, "N25 2 s later it comes down")
	var centre := (_fortress.global_position + _spawn_marker.global_position) * 0.5
	assert_true(_flat(boss.global_position, centre) < 0.1, "N25 at the map centre")
	assert_true(boss.get_node("Model").position.y > d.revive_descent_height * 0.9, "N25 from high above")
	_place_commander(boss.global_position + Vector3(3, 0, 0))
	_step(boss, d.revive_descent_time + 0.05)
	assert_eq(boss.revive_step, Necromancer.ReviveStep.STRIKE, "N25 it lands and raises its staff")
	assert_true(_rings.any(func(r): return is_equal_approx(r[1], d.revive_strike_radius)), "N25 the 10 m ring shows as a warning")
	var hp := _commander.health.hp
	_step(boss, d.revive_strike_windup - 0.05)
	assert_eq(_commander.health.hp, hp, "N25 nothing during the windup")
	var most_at_once := 0
	for i in 600:
		boss._physics_process(STEP)
		var in_air := 0
		for s in boss._spells:
			if is_instance_valid(s) and s is NecroColumn and not (s as NecroColumn).is_landed():
				in_air += 1
		most_at_once = maxi(most_at_once, in_air)
		if boss.revive_step == Necromancer.ReviveStep.NONE:
			break
	var columns := _rings.filter(func(r): return is_equal_approx(r[1], d.revive_column_splash_radius)).size()
	assert_eq(columns, d.revive_column_count, "N25 16 columns, each with its warning")
	assert_true(most_at_once >= 2 and most_at_once <= 3, "N25 two or three in the air at once (%d)" % most_at_once)
	assert_eq(boss.revive_step, Necromancer.ReviveStep.NONE, "N25 then the fight goes on")
	_clear(boss)


func test_n26_every_move_has_windup_and_cooldown() -> void:
	var actions := [NecromancerBrain.STAFF_LASER, NecromancerBrain.BIG_LASER, NecromancerBrain.SHIELD, NecromancerBrain.METEOR,
		NecromancerBrain.STAR_RAIN, NecromancerBrain.SUMMON, NecromancerBrain.PHANTOM_COMBO, NecromancerBrain.PHANTOM_SPIT,
		NecromancerBrain.PHANTOM_SLAM, NecromancerBrain.TELEPORT, NecromancerBrain.VORTEX]
	for action in actions:
		var boss := await _spawn_boss()
		boss.start_action(action)
		_step(boss, 0.2)
		assert_true(not boss.is_cast_released(), "N26 %s has a windup" % action)
		assert_true(float(boss.cooldowns[action]) > 0.0, "N26 %s starts its cooldown" % action)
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
	if allowed.any(func(a): return a in [NecromancerBrain.PHANTOM_COMBO, NecromancerBrain.PHANTOM_SPIT, NecromancerBrain.PHANTOM_SLAM]):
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
