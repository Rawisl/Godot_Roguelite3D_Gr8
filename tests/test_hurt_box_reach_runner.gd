extends Node3D

## Automated test runner for measuring to the hurt box (branch week12/hot-fix-v08):
## - Enemy.get_hit_point: nearest point of capsule, sphere, cylinder and box hurt shapes,
##   the point itself from inside, the origin for a disabled shape
## - the Bulwark hurt boxes come from its BossData, not from the scene
## - boss hurt parts: at most three, nearest point over all of them, bone following, death
## - the commander's sword reaches a wide body at its edge and a Grunt at the capsule surface
## - towers pick and range-check by the hurt box edge, min_range included
## - cannon blast radius and falloff are measured to the hurt box
## - a projectile impact is measured to the hurt box
## - a PC skill snaps to an enemy whose hurt box edge is within the snap radius of the cursor, not past it

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const BULWARK_SCENE: PackedScene = preload("res://entities/enemy/bulwark.tscn")
const BULWARK_DATA: BossData = preload("res://data/bosses/bulwark_boss.tres")
const CENTIPEDE_SCENE: PackedScene = preload("res://entities/enemy/skeletal_centipede.tscn")
const CENTIPEDE_DATA: BossData = preload("res://data/bosses/skeletal_centipede_boss.tres")
const ARROW_SCENE: PackedScene = preload("res://entities/tower/arrow.tscn")
const CANNON_SCENE: PackedScene = preload("res://entities/tower/cannon.tscn")
const ARROW: TowerData = preload("res://data/towers/arrow.tres")
const CANNON: TowerData = preload("res://data/towers/cannon.tres")
const COMMANDER_SCENE: PackedScene = preload("res://entities/commander/commander.tscn")

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var failed_names: PackedStringArray = []
var done := false


func _ready() -> void:
	print("\n=======================================================")
	print("       AUTOMATED HURT BOX REACH RUNNER TEST            ")
	print("=======================================================")

	await test_hit_point_per_shape()
	await test_bulwark_hurt_box_from_data()
	await test_sword_reach()
	await test_tower_range_and_min_range()
	await test_cannon_blast()
	await test_projectile_impact()
	await test_skill_snap_radius()
	await test_tc1_parts_match_data()
	await test_tc2_part_cap()
	await test_tc3_nearest_over_parts()
	await test_tc4_reach_beside_parts()
	await test_tc5_parts_follow_bones()
	await test_tc6_death_disables_all_shapes()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	done = true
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


#region Helpers
## A unit that stays where it is put: no AI, no grace, no spawn zone.
func _grunt(pos: Vector3) -> Enemy:
	var g := GRUNT_SCENE.instantiate() as Enemy
	g.position = pos
	add_child(g)
	g.set_physics_process(false)
	g.spawn_grace = false
	g.is_in_spawn_zone = false
	return g


## Half the depth of the Bulwark chest box (the part at sword height), measured from the boss origin.
func _bulwark_half_depth() -> float:
	var chest: HurtPart = BULWARK_DATA.hurt_parts[0]
	return absf(chest.center.z) + chest.size.z * 0.5


## Bulwark turned a quarter turn, so its arms point along z and the chest faces the x axis: the chest
## box is the nearest part to something on the x axis and its near x edge sits at edge_x. The
## chest lies on z = lane_z. The parts come from the boss data.
func _bulwark_with_edge(edge_x: float, lane_z: float) -> Bulwark:
	var b := BULWARK_SCENE.instantiate() as Bulwark
	b.data = BULWARK_DATA
	b.rotation.y = PI * 0.5
	b.position = Vector3(edge_x + _bulwark_half_depth(), 0.0, lane_z)
	add_child(b)
	b.set_physics_process(false)
	b.spawn_grace = false
	b.is_in_spawn_zone = false
	# Exposed so every damage type lands.
	b.current_phase = Enums.BossPhase.EXPOSED
	return b


func _tower(scene: PackedScene, pos: Vector3) -> Tower:
	var t := scene.instantiate() as Tower
	t.position = pos
	add_child(t)
	t.set_physics_process(false)
	return t


## Boss HP in the exposed phase lives in current_core_hp; health.hp is only synced on a hit.
func _hp(e: Enemy) -> int:
	var boss := e as BossEnemy
	return boss.current_core_hp if boss != null else e.health.hp


## Area overlaps are only refreshed on a physics step.
func _physics_frames(n := 2) -> void:
	for i in n:
		await get_tree().physics_frame


func _clear(nodes: Array) -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()
#endregion


func test_hit_point_per_shape() -> void:
	print("\n[GROUP 1] Hit point per hurt shape")
	var g := _grunt(Vector3(10, 0, 20))
	var shape_node: CollisionShape3D = g.get_node(^"HurtBox/CollisionShape3D")
	var capsule := shape_node.shape as CapsuleShape3D
	var centre_y := shape_node.global_position.y
	var from := Vector3(15, centre_y, 20)
	var hit := g.get_hit_point(from)
	assert_true(is_equal_approx(hit.x, 10.0 + capsule.radius) and is_equal_approx(hit.z, 20.0),
			"capsule: a point far away lands on the surface, one radius from the axis (x = %.3f)" % hit.x)
	var inside := Vector3(10.1, centre_y, 20.1)
	assert_true(g.get_hit_point(inside).is_equal_approx(inside), "capsule: a point inside returns itself")
	var above := g.get_hit_point(Vector3(10, centre_y + 5.0, 20))
	assert_true(is_equal_approx(above.y, centre_y + capsule.height * 0.5),
			"capsule: a point straight above lands on the top of the dome (y = %.3f)" % above.y)
	var flat := g.flat_hit_distance_sq(Vector3(15, 0, 20))
	assert_true(is_equal_approx(flat, pow(5.0 - capsule.radius, 2.0)),
			"flat distance ignores the height difference (%.3f)" % flat)

	var sphere := SphereShape3D.new()
	sphere.radius = 1.5
	shape_node.shape = sphere
	hit = g.get_hit_point(Vector3(20, centre_y, 20))
	assert_true(is_equal_approx(hit.x, 11.5), "sphere: surface point at its radius (x = %.3f)" % hit.x)

	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.5
	cylinder.height = 2.0
	shape_node.shape = cylinder
	hit = g.get_hit_point(Vector3(15, centre_y, 20))
	assert_true(is_equal_approx(hit.x, 10.5) and is_equal_approx(hit.y, centre_y), "cylinder: side surface at its radius")
	hit = g.get_hit_point(Vector3(10, centre_y + 5.0, 20))
	assert_true(is_equal_approx(hit.y, centre_y + 1.0), "cylinder: a point above lands on the top face")

	var box := BoxShape3D.new()
	box.size = Vector3(2, 2, 4)
	shape_node.shape = box
	hit = g.get_hit_point(Vector3(15, centre_y, 25))
	assert_true(hit.is_equal_approx(Vector3(11.0, centre_y, 22.0)), "box: clamps each axis to the half size (%s)" % hit)

	shape_node.disabled = true
	assert_true(g.get_hit_point(from).is_equal_approx(g.global_position), "disabled hurt shape: the unit origin")
	_clear([g])


func test_bulwark_hurt_box_from_data() -> void:
	print("\n[GROUP 2] Bulwark hurt boxes come from its data")
	var b := _bulwark_with_edge(30.0, 40.0)
	var parts := BULWARK_DATA.hurt_parts
	var matches := b._hurt_shapes.size() == parts.size()
	for i in b._hurt_shapes.size():
		if i >= parts.size():
			break
		var box := b._hurt_shapes[i].shape as BoxShape3D
		matches = matches and box != null and box.size.is_equal_approx(parts[i].size) and b._hurt_shapes[i].position.is_equal_approx(parts[i].center)
	assert_true(matches, "every hurt box matches its BossData part")
	var scene_text := FileAccess.get_file_as_string("res://entities/enemy/bulwark.tscn")
	assert_true(not scene_text.contains("BoxShape3D"), "bulwark scene holds no hurt box numbers")
	var hit := b.get_hit_point(Vector3(0, 2.0, 40.0))
	assert_true(is_equal_approx(hit.x, 30.0) and is_equal_approx(hit.z, 40.0), "nearest point is on the near arm edge (%s)" % hit)
	_clear([b])


## One sword strike along +x from (0, 0, lane_z) at a target; true when it lost HP.
## The commander moves first and the hurt boxes need a physics step to be seen by the query.
func _strike_hits(cmd: CharacterBody3D, lane_z: float, target: Enemy) -> bool:
	cmd.position = Vector3(0, 0, lane_z)
	await _physics_frames()
	cmd._attack_strike_dir = Vector3.RIGHT
	var hp := _hp(target)
	cmd._execute_sword_strike(1)
	return _hp(target) < hp


func test_sword_reach() -> void:
	print("\n[GROUP 3] Sword reaches the hurt box edge")
	var shakes: Array[float] = []
	# A plain swing moves its own cuts, never the camera.
	var record_shake := func(intensity: float, _source: StringName) -> void:
		shakes.append(intensity)
	var record_kick := func(push: Vector3) -> void:
		shakes.append(push.length())
	EventBus.screen_shake_requested.connect(record_shake)
	EventBus.camera_kick_requested.connect(record_kick)
	var cmd := COMMANDER_SCENE.instantiate() as CharacterBody3D
	add_child(cmd)
	cmd.set_physics_process(false)
	var reach: float = cmd.get_stat(&"sword_range", 2.2)

	var inside := _bulwark_with_edge(reach - 0.2, 100.0)
	await _physics_frames()
	assert_true(inside.global_position.x > reach, "Bulwark centre is outside the sword range")
	TimeManager.reset()
	assert_true(await _strike_hits(cmd, 100.0, inside), "Bulwark edge inside the range is hit")
	assert_true(not TimeManager.is_hit_stopped(), "Hit 1 leaves time running")
	assert_true(shakes.is_empty(), "Hit 1 leaves the camera steady")
	var targets: Array[Node] = [inside]
	for step in [2, 3, 5, 6]:
		cmd._announce_sword_hit(step, targets)
		assert_true(not TimeManager.is_hit_stopped(), "Hit %d leaves time running" % step)
		assert_true(shakes.is_empty(), "Hit %d leaves the camera steady" % step)
	var cuts: EffectJolt = cmd._combo_trail._jolt
	cuts._strength = 0.0
	cmd._announce_sword_hit(4, targets)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(TimeManager.is_hit_stopped(), "Hit 4 stops the game for a moment")
	assert_true(cuts.is_moving() and cmd._combo_trail.global_position.length() > 0.001, "Hit 4 shakes its own cut")
	assert_true(shakes.is_empty(), "Hit 4 leaves the camera steady")
	await TimeManager.wait_real(0.4)
	assert_true(not TimeManager.is_hit_stopped(), "Sword hit stop releases automatically")
	assert_true(cmd._combo_trail.global_position == Vector3.ZERO, "The cut lies still again")
	cmd._announce_sword_hit(7, targets)
	await get_tree().process_frame
	assert_true(cuts.is_moving() and shakes.is_empty(), "Nor does the last blow shake the camera")
	await TimeManager.wait_real(0.5)
	TimeManager.reset()
	# The settings that calm the skills' and the screen's effects calm the sword too.
	for setting: Array in [[&"reduce_flash", true], [&"reduced_motion", true], [&"combat_effects", QualitySettings.LOW]]:
		var before: Variant = GameState.get_setting(setting[0])
		GameState._settings[setting[0]] = setting[1]
		cmd._announce_sword_hit(4, targets)
		await get_tree().process_frame
		await get_tree().process_frame
		assert_true(not TimeManager.is_hit_stopped(), "No sword hit stop with %s = %s" % setting)
		assert_true(cuts.is_moving() == (setting[0] != &"reduced_motion"), "The cut %s with %s" % ["lies still" if setting[0] == &"reduced_motion" else "shakes", setting[0]])
		if before == null:
			GameState._settings.erase(setting[0])
		else:
			GameState._settings[setting[0]] = before
		await TimeManager.wait_real(0.4)
		TimeManager.reset()
	_clear([inside])

	var outside := _bulwark_with_edge(reach + 0.1, 200.0)
	await _physics_frames()
	assert_true(not await _strike_hits(cmd, 200.0, outside), "Bulwark edge 0.1 m outside the range is not hit")
	assert_true(not TimeManager.is_hit_stopped(), "A missed swing leaves time running")
	assert_true(shakes.is_empty() and not cuts.is_moving(), "Nor does it shake anything")
	_clear([outside])

	var radius: float = (_grunt_radius())
	var grunt_in := _grunt(Vector3(reach + radius - 0.01, 0, 300.0))
	await _physics_frames()
	assert_true(await _strike_hits(cmd, 300.0, grunt_in), "Grunt centre at range + radius - 0.01 is hit")
	_clear([grunt_in])

	var grunt_out := _grunt(Vector3(reach + radius + 0.01, 0, 400.0))
	await _physics_frames()
	assert_true(not await _strike_hits(cmd, 400.0, grunt_out), "Grunt centre at range + radius + 0.01 is not hit")
	_clear([grunt_out])

	# Behind the strike direction and outside the arc: no hit. The finisher also excludes targets 100 degrees off axis.
	var behind := _grunt(Vector3(-1.5, 0, 500.0))
	var side := _grunt(Vector3(1.5 * cos(deg_to_rad(100.0)), 0, 600.0 + 1.5 * sin(deg_to_rad(100.0))))
	await _physics_frames()
	assert_true(not await _strike_hits(cmd, 500.0, behind), "Grunt behind the commander is not hit")
	assert_true(not await _strike_hits(cmd, 600.0, side), "Grunt 100 degrees off is outside the normal arc")
	cmd.position = Vector3(0, 0, 600.0)
	cmd._attack_strike_dir = Vector3.RIGHT
	var side_hp := _hp(side)
	TimeManager.reset()
	cmd._execute_sword_strike(7)
	var miss_shake := cuts._strength
	assert_true(shakes.is_empty() and miss_shake > 0.0, "A missed finisher shakes its cut, not the camera")
	assert_true(not TimeManager.is_hit_stopped(), "A missed finisher leaves time running")
	assert_true(_hp(side) == side_hp, "Grunt 100 degrees off is outside the 90 degree finisher")
	_clear([behind, side])

	var left := _grunt(Vector3(1.5, 0, 649.5))
	var right := _grunt(Vector3(1.5, 0, 650.5))
	cmd.position = Vector3(0, 0, 650.0)
	await _physics_frames()
	var left_hp := _hp(left)
	var right_hp := _hp(right)
	await TimeManager.wait_real(0.5)
	TimeManager.reset()
	cmd._execute_sword_strike(7)
	EventBus.screen_shake_requested.disconnect(record_shake)
	EventBus.camera_kick_requested.disconnect(record_kick)
	assert_true(shakes.is_empty() and cuts._strength > miss_shake, "A two-target finisher shakes it harder, and the camera still not")
	assert_true(_hp(left) < left_hp and _hp(right) < right_hp, "Finisher hits both grunts")
	# The stop comes with the next frame.
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(TimeManager.is_hit_stopped(), "Hit 7 triggers hit stop")
	var stop_left := TimeManager._stop_until - TimeManager.real_time
	assert_true(stop_left > 0.0 and stop_left < 0.141, "Two targets share one finisher stop (%.3f s left)" % stop_left)
	TimeManager.reset()
	_clear([left, right])

	# A boss with several hurt parts is returned once.
	var boss := _bulwark_with_edge(reach - 0.2, 700.0)
	await _physics_frames()
	cmd.position = Vector3(0, 0, 700.0)
	cmd._attack_strike_dir = Vector3.RIGHT
	var boss_hits: Array[Node3D] = cmd._query_sword_hits(reach, 120.0, 0)
	assert_true(boss_hits.size() == 1 and boss_hits[0] == boss, "a boss with several hurt parts is one target")
	_clear([boss, cmd])


func _grunt_radius() -> float:
	var g := GRUNT_SCENE.instantiate() as Enemy
	var r := ((g.get_node(^"HurtBox/CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D).radius
	g.free()
	return r


func test_tower_range_and_min_range() -> void:
	print("\n[GROUP 4] Tower range and min_range measured to the hurt box edge")
	var arrow := _tower(ARROW_SCENE, Vector3(0, 0, 500))
	var arrow_range: float = arrow.data.levels[0].attack_range
	var wide_in := _bulwark_with_edge(arrow_range - 0.4, 500.0)
	await _physics_frames()
	assert_true(wide_in.global_position.x > arrow_range, "Bulwark centre is outside the Arrow range")
	assert_true(arrow._pick_target() == wide_in, "Bulwark centre outside the range, edge inside: the Arrow picks it")
	_clear([wide_in])

	var wide_out := _bulwark_with_edge(arrow_range + 0.5, 500.0)
	await _physics_frames()
	assert_true(arrow._pick_target() == null, "Bulwark edge outside the range: no target")
	_clear([wide_out, arrow])

	var radius := _grunt_radius()
	var grunt_arrow := _tower(ARROW_SCENE, Vector3(0, 0, 600))
	var edge_grunt := _grunt(Vector3(arrow_range + radius - 0.01, 0, 600))
	await _physics_frames()
	assert_true(grunt_arrow._pick_target() == edge_grunt, "Grunt surface just inside the range: picked")
	edge_grunt.position.x = arrow_range + radius + 0.2
	await _physics_frames()
	assert_true(grunt_arrow._pick_target() == null, "Grunt surface past the range: no target")
	_clear([edge_grunt, grunt_arrow])

	# An enemy with no hurt box is still found, through the bodies of the range area.
	var bare_tower := _tower(ARROW_SCENE, Vector3(0, 0, 700))
	var bare := GRUNT_SCENE.instantiate() as Enemy
	var bare_box := bare.get_node(^"HurtBox")
	bare.remove_child(bare_box)
	bare_box.free()
	bare.position = Vector3(5, 0, 700)
	add_child(bare)
	bare.set_physics_process(false)
	bare.spawn_grace = false
	bare.is_in_spawn_zone = false
	await _physics_frames()
	assert_true(bare_tower._pick_target() == bare, "an enemy without a hurt box is picked through the bodies pass")
	_clear([bare, bare_tower])

	var cannon := _tower(CANNON_SCENE, Vector3(0, 0, 800))
	# The shipped Cannon has no min_range; a copy with one keeps the edge rule covered.
	cannon.data = cannon.data.duplicate()
	cannon.data.min_range = 4.0
	var min_range: float = cannon.data.min_range
	var too_close := _bulwark_with_edge(min_range - 0.4, 800.0)
	await _physics_frames()
	assert_true(too_close.global_position.x > min_range, "Bulwark centre is beyond min_range")
	assert_true(cannon._pick_target() == null, "Bulwark edge inside min_range: not targeted")
	_clear([too_close])
	var far_enough := _bulwark_with_edge(min_range + 0.5, 800.0)
	await _physics_frames()
	assert_true(cannon._pick_target() == far_enough, "Bulwark edge past min_range: targeted")
	_clear([far_enough, cannon])


func test_cannon_blast() -> void:
	print("\n[GROUP 5] Cannon blast measured to the hurt box")
	var radius := 2.0
	var shell := CANNON.projectile_scene.instantiate() as CannonProjectile
	add_child(shell)
	shell.setup_blast(35, radius, CANNON.splash_falloff_edge)
	var b := _bulwark_with_edge(1000.0, 1000.0)

	var hp := _hp(b)
	var hits := shell.explode(Vector3(1000.0 - 1.5, 0, 1000.0))
	var lost_far: int = hp - _hp(b)
	assert_true(hits == 1 and lost_far > 0, "centre 1.5 m from the edge hits the Bulwark")
	assert_true(b.global_position.distance_to(Vector3(998.5, 0, 1000.0)) > radius, "the body centre is outside the blast radius")

	hp = _hp(b)
	shell.explode(Vector3(1000.0, 0, 1000.0))
	var lost_edge: int = hp - _hp(b)
	assert_true(lost_edge > lost_far, "falloff counts from the edge: a closer centre deals more (%d > %d)" % [lost_edge, lost_far])

	hp = _hp(b)
	hits = shell.explode(Vector3(1000.0 - 2.5, 0, 1000.0))
	assert_true(hits == 0 and _hp(b) == hp, "centre 2.5 m from the edge is outside the radius")
	_clear([b, shell])


func test_projectile_impact() -> void:
	print("\n[GROUP 6] Projectile impact measured to the hurt box")
	var b := _bulwark_with_edge(2000.0, 2000.0)
	var proj := ARROW.projectile_scene.instantiate() as Projectile
	add_child(proj)
	proj.intended_target = b
	proj.damage = 100
	proj.global_position = Vector3(2000.0 - 0.9, 0, 2000.0)
	var hp := _hp(b)
	proj._on_impact_at_target()
	assert_true(_hp(b) < hp, "lands 0.9 m from the edge: hit")
	_clear([proj])

	proj = ARROW.projectile_scene.instantiate() as Projectile
	add_child(proj)
	proj.intended_target = b
	proj.damage = 100
	proj.global_position = Vector3(2000.0 - 1.2, 0, 2000.0)
	hp = _hp(b)
	proj._on_impact_at_target()
	assert_true(_hp(b) == hp, "lands 1.2 m from the edge: miss")
	_clear([proj, b])


## The cursor sits past the Grunt on the x axis, so the gap to it is the one to the capsule surface.
func test_skill_snap_radius() -> void:
	print("\n[GROUP 7] PC skill aim snaps inside the cursor radius only")
	var cmd := COMMANDER_SCENE.instantiate() as CharacterBody3D
	add_child(cmd)
	cmd.set_physics_process(false)
	EventBus.reward_picked.emit(&"firebomb", &"ACTIVE", 1)
	var grunt := _grunt(Vector3(4.0, 0, 0))
	await _physics_frames()
	var spot := Vector3(4.0, 0, 0)
	var edge_x := spot.x + _grunt_radius()
	var snap: float = GameConfig.skill_snap_radius
	cmd.aim_dir = Vector3.RIGHT

	cmd.aim_point = Vector3(edge_x + snap - 0.01, 0, 0)
	assert_true(cmd.auto_skill_spot(0).is_equal_approx(spot), "hurt box edge 0.01 m inside the radius: the skill lands on the enemy")
	cmd.aim_point = Vector3(edge_x + snap + 0.01, 0, 0)
	assert_true(not cmd.auto_skill_spot(0).is_finite(), "hurt box edge 0.01 m outside the radius: no snap, the skill follows the mouse")
	# The same enemy is still in reach of the skill, so only the cursor radius refused it.
	cmd.aim_point = Vector3.INF
	assert_true(cmd.auto_skill_spot(0).is_equal_approx(spot), "without a cursor the enemy in reach is picked")
	_clear([grunt, cmd])


func _spawn_boss(scene: PackedScene, boss_data: BossData, pos: Vector3) -> BossEnemy:
	var boss := scene.instantiate() as BossEnemy
	boss.data = boss_data
	boss.position = pos
	add_child(boss)
	boss.set_physics_process(false)
	boss.set_process(false)
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	return boss


func test_tc1_parts_match_data() -> void:
	print("\n[TC1] Both bosses carry one to three parts that match the data")
	var bulwark_numbers := [
		[Vector3(1.8, 3.2, 1.4), Vector3(0, 1.6, -0.05), &"chest"],
		[Vector3(1.15, 0.7, 0.7), Vector3(1.38, 2.0, 0), &"lowerarm.l"],
		[Vector3(1.15, 0.7, 0.7), Vector3(-1.38, 2.0, 0), &"lowerarm.r"]]
	var centipede_numbers := [
		[Vector3(0.9, 1.06, 0.7), Vector3(0, 0.53, 0.6), &"Torso_Upper"],
		[Vector3(0.8, 0.48, 0.9), Vector3(0, 0.24, -0.1), &"Body_03"],
		[Vector3(0.5, 0.4, 0.45), Vector3(0, 0.2, -0.72), &"Tail_01"]]
	for entry in [["Bulwark", BULWARK_DATA, bulwark_numbers, BULWARK_SCENE], ["Centipede", CENTIPEDE_DATA, centipede_numbers, CENTIPEDE_SCENE]]:
		var boss_data: BossData = entry[1]
		var numbers: Array = entry[2]
		var count := boss_data.hurt_parts.size()
		assert_true(count >= 1 and count <= BossData.MAX_HURT_PARTS, "%s has 1 to %d parts" % [entry[0], BossData.MAX_HURT_PARTS])
		var same := count == numbers.size()
		for i in mini(count, numbers.size()):
			var part := boss_data.hurt_parts[i]
			same = same and part.size.is_equal_approx(numbers[i][0]) and part.center.is_equal_approx(numbers[i][1]) and part.bone == numbers[i][2]
		assert_true(same, "%s parts hold the agreed size, centre and bone" % entry[0])
		var boss := _spawn_boss(entry[3], boss_data, Vector3(5000, 0, 0))
		assert_true(boss._hurt_shapes.size() == count, "%s spawns one hurt shape per part (%d)" % [entry[0], boss._hurt_shapes.size()])
		_clear([boss])


func test_tc2_part_cap() -> void:
	print("\n[TC2] More than three parts: only three are built")
	var fake := BULWARK_DATA.duplicate() as BossData
	var four: Array[HurtPart] = []
	for i in 4:
		var part := HurtPart.new()
		part.size = Vector3(0.5, 0.5, 0.5)
		part.center = Vector3(float(i) * 0.6, 1.0, 0.0)
		four.append(part)
	fake.hurt_parts = four
	var boss := _spawn_boss(BULWARK_SCENE, fake, Vector3(5100, 0, 0))
	assert_true(boss._hurt_shapes.size() == BossData.MAX_HURT_PARTS, "four parts give %d hurt shapes" % boss._hurt_shapes.size())
	assert_true(boss.get_node(^"HurtBox").get_child_count() == BossData.MAX_HURT_PARTS, "the HurtBox holds no fourth shape")
	_clear([boss])


func test_tc3_nearest_over_parts() -> void:
	print("\n[TC3] The nearest point is taken over all parts")
	var origin := Vector3(5200, 0, 5200)
	var b := _spawn_boss(BULWARK_SCENE, BULWARK_DATA, origin)
	var arm: HurtPart = BULWARK_DATA.hurt_parts[1]
	var arm_reach := arm.center.x + arm.size.x * 0.5
	var chest: HurtPart = BULWARK_DATA.hurt_parts[0]
	var chest_reach := chest.center.x + chest.size.x * 0.5
	var hit := b.get_hit_point(Vector3(origin.x + 4.0, arm.center.y, origin.z))
	assert_true(is_equal_approx(hit.x, origin.x + arm_reach) and arm_reach > chest_reach + 0.1,
			"a point beside the left arm lands on the arm box, not the chest box (x = %.3f)" % hit.x)
	var flat := b.flat_hit_distance_sq(Vector3(origin.x + 4.0, 0.0, origin.z))
	assert_true(absf(flat - pow(4.0 - arm_reach, 2.0)) < 0.01, "flat distance is the minimum over the parts (%.3f)" % flat)
	var flat_point := b.get_flat_hit_point(Vector3(origin.x + 4.0, 0.0, origin.z))
	assert_true(is_equal_approx(flat_point.x, origin.x + arm_reach), "the flat hit point is on the arm box too")
	var mirrored := b.get_hit_point(Vector3(origin.x - 4.0, arm.center.y, origin.z))
	assert_true(is_equal_approx(mirrored.x, origin.x - arm_reach), "the right arm is on the other side (x = %.3f)" % mirrored.x)
	_clear([b])


func test_tc4_reach_beside_parts() -> void:
	print("\n[TC4] Reach hugs the parts; the old oversized box corner is out of reach")
	var origin := Vector3(5300, 0, 5300)
	var b := _spawn_boss(BULWARK_SCENE, BULWARK_DATA, origin)
	var arm_reach := BULWARK_DATA.hurt_parts[1].center.x + BULWARK_DATA.hurt_parts[1].size.x * 0.5
	var beside_arm := b.flat_hit_distance_sq(origin + Vector3(arm_reach + 0.5, 0.0, 0.0))
	assert_true(beside_arm < 0.5 * 0.5 + 0.001, "0.5 m beside the arm is within a 0.5 m reach (%.3f)" % beside_arm)
	var old_corner := b.flat_hit_distance_sq(origin + Vector3(1.9, 0.0, 1.9))
	assert_true(old_corner > 1.5 * 1.5, "the corner of the old 4 x 2.6 box is more than 1.5 m from the body (%.3f)" % old_corner)
	_clear([b])

	var centipede_origin := Vector3(5400, 0, 5400)
	var c := _spawn_boss(CENTIPEDE_SCENE, CENTIPEDE_DATA, centipede_origin)
	var model_scale: float = (c as SkeletalCentipede).cdata.model_scale
	var tail: HurtPart = CENTIPEDE_DATA.hurt_parts[2]
	var beside_tail := c.flat_hit_distance_sq(centipede_origin + Vector3(tail.size.x * 0.5 * model_scale + 0.5, 0.0, tail.center.z * model_scale))
	assert_true(beside_tail < 0.5 * 0.5 + 0.001, "0.5 m beside the tail is within a 0.5 m reach (%.3f)" % beside_tail)
	var old_front := c.flat_hit_distance_sq(centipede_origin + Vector3(1.6, 0.0, 2.9))
	assert_true(old_front > 0.2 * 0.2, "the front corner of the old centipede box is now off the body (%.3f)" % old_front)
	var old_rear := c.flat_hit_distance_sq(centipede_origin + Vector3(1.6, 0.0, -2.16))
	assert_true(old_rear > 0.5 * 0.5, "beside the tail at the old box width is more than 0.5 m away (%.3f)" % old_rear)
	_clear([c])


func test_tc5_parts_follow_bones() -> void:
	print("\n[TC5] An arm box follows its bone during an attack clip")
	var b := _spawn_boss(BULWARK_SCENE, BULWARK_DATA, Vector3(5500, 0, 5500))
	var arm_shape := b._hurt_shapes[1]
	var rest_pos := arm_shape.global_position
	var player: AnimationPlayer = null
	for candidate in b.find_children("*", "AnimationPlayer", true, false):
		if (candidate as AnimationPlayer).has_animation(&"melee/Melee_2H_Slam"):
			player = candidate
	assert_true(player != null, "the Bulwark model has the slam clip")
	if player == null:
		_clear([b])
		return
	player.play(&"melee/Melee_2H_Slam")
	player.seek(player.get_animation(&"melee/Melee_2H_Slam").length * 0.5, true)
	player.pause()
	b._update_hurt_parts()
	var skeleton := b._hurt_skeleton
	var bone_pos := (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"lowerarm.l"))).origin
	assert_true(arm_shape.global_position.distance_to(rest_pos) > 0.3, "the arm box moved from its rest place (%.2f m)" % arm_shape.global_position.distance_to(rest_pos))
	assert_true(arm_shape.global_position.distance_to(bone_pos) < 0.5, "and stays within 0.5 m of its bone (%.2f m)" % arm_shape.global_position.distance_to(bone_pos))
	_clear([b])


func test_tc6_death_disables_all_shapes() -> void:
	print("\n[TC6] Death turns off every hurt shape")
	var b := _spawn_boss(BULWARK_SCENE, BULWARK_DATA, Vector3(5600, 0, 5600))
	assert_true(b.has_hurt_shape(), "a live boss has a hurt shape")
	b._on_died()
	await _physics_frames()
	var all_off := not b._hurt_shapes.is_empty()
	for shape_node in b._hurt_shapes:
		all_off = all_off and shape_node.disabled
	assert_true(all_off, "every hurt shape is disabled")
	assert_true(not b.has_hurt_shape(), "has_hurt_shape is false")
	_clear([b])
