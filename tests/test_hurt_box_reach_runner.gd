extends Node3D

## Automated test runner for measuring to the hurt box (branch week12/hot-fix-v08):
## - Enemy.get_hit_point: nearest point of capsule, sphere, cylinder and box hurt shapes,
##   the point itself from inside, the origin for a disabled shape
## - the Bulwark hurt box comes from its BossData, not from the scene
## - the commander's sword reaches a wide body at its edge and a Grunt at the capsule surface
## - towers pick and range-check by the hurt box edge, min_range included
## - cannon blast radius and falloff are measured to the hurt box
## - a projectile impact is measured to the hurt box

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const BULWARK_SCENE: PackedScene = preload("res://entities/enemy/bulwark.tscn")
const BULWARK_DATA: BossData = preload("res://data/bosses/bulwark_boss.tres")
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


## Bulwark placed so the middle of its hurt box sits at z = lane_z and its near x edge at edge_x.
## The hurt box (4 wide in x, 2.6 deep in z, centre offset 0.65 in z) comes from the boss data.
func _bulwark_with_edge(edge_x: float, lane_z: float) -> Bulwark:
	var b := BULWARK_SCENE.instantiate() as Bulwark
	b.data = BULWARK_DATA
	b.position = Vector3(edge_x + BULWARK_DATA.hurt_box_size.x * 0.5, 0.0, lane_z - BULWARK_DATA.hurt_box_center.z)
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
	print("\n[GROUP 2] Bulwark hurt box comes from its data")
	var b := _bulwark_with_edge(30.0, 40.0)
	var shape_node := b.get_node(^"HurtBox/CollisionShape3D") as CollisionShape3D
	var box := shape_node.shape as BoxShape3D
	assert_true(box != null and box.size.is_equal_approx(Vector3(4, 3, 2.6)), "hurt box is a 4 x 3 x 2.6 box")
	assert_true(shape_node.position.is_equal_approx(Vector3(0, 1.5, 0.65)), "hurt box centre is (0, 1.5, 0.65)")
	assert_true(box != null and box.size.is_equal_approx(BULWARK_DATA.hurt_box_size)
			and shape_node.position.is_equal_approx(BULWARK_DATA.hurt_box_center), "hurt box matches the BossData fields")
	var scene_text := FileAccess.get_file_as_string("res://entities/enemy/bulwark.tscn")
	assert_true(not scene_text.contains("BoxShape3D"), "bulwark scene holds no hurt box numbers")
	var hit := b.get_hit_point(Vector3(0, 1.5, 40.0))
	assert_true(is_equal_approx(hit.x, 30.0) and is_equal_approx(hit.z, 40.0), "nearest point is on the near x edge (%s)" % hit)
	_clear([b])


## One sword strike along +x from (0, 0, lane_z) at a target; true when it lost HP.
## The commander moves first and the sword area needs a physics step to see the target.
func _strike_hits(cmd: CharacterBody3D, lane_z: float, target: Enemy) -> bool:
	cmd.position = Vector3(0, 0, lane_z)
	await _physics_frames()
	cmd._attack_strike_dir = Vector3.RIGHT
	var hp := _hp(target)
	cmd._execute_sword_strike(1)
	return _hp(target) < hp


func test_sword_reach() -> void:
	print("\n[GROUP 3] Sword reaches the hurt box edge")
	var cmd := COMMANDER_SCENE.instantiate() as CharacterBody3D
	add_child(cmd)
	cmd.set_physics_process(false)
	var reach: float = cmd.get_stat(&"sword_range", 2.2)

	var inside := _bulwark_with_edge(reach - 0.2, 100.0)
	await _physics_frames()
	assert_true(inside.global_position.x > reach, "Bulwark centre is outside the sword range")
	assert_true(await _strike_hits(cmd, 100.0, inside), "Bulwark edge inside the range is hit")
	_clear([inside])

	var outside := _bulwark_with_edge(reach + 0.1, 200.0)
	await _physics_frames()
	assert_true(not await _strike_hits(cmd, 200.0, outside), "Bulwark edge 0.1 m outside the range is not hit")
	_clear([outside])

	var radius: float = (_grunt_radius())
	var grunt_in := _grunt(Vector3(reach + radius - 0.01, 0, 300.0))
	await _physics_frames()
	assert_true(await _strike_hits(cmd, 300.0, grunt_in), "Grunt centre at range + radius - 0.01 is hit")
	_clear([grunt_in])

	var grunt_out := _grunt(Vector3(reach + radius + 0.01, 0, 400.0))
	await _physics_frames()
	assert_true(not await _strike_hits(cmd, 400.0, grunt_out), "Grunt centre at range + radius + 0.01 is not hit")
	_clear([grunt_out, cmd])


func _grunt_radius() -> float:
	var g := GRUNT_SCENE.instantiate() as Enemy
	var r := ((g.get_node(^"HurtBox/CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D).radius
	g.free()
	return r


func test_tower_range_and_min_range() -> void:
	print("\n[GROUP 4] Tower range and min_range measured to the hurt box edge")
	var arrow := _tower(ARROW_SCENE, Vector3(0, 0, 500))
	var arrow_range: float = arrow.data.levels[0].attack_range
	var wide_in := _bulwark_with_edge(arrow_range - 1.0, 500.0)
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
	var min_range: float = cannon.data.min_range
	var too_close := _bulwark_with_edge(min_range - 1.0, 800.0)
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
