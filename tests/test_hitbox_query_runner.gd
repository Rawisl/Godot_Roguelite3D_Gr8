extends Node3D

## Automated test runner for the shared hit query (branch week12/hot-fix-v08):
## - a box query returns the enemy that owns the touched hurt box, never its body
## - several hurt parts of one boss are returned as one owner
## - the boss mask returns the commander through its hurt box (layer 128) and towers through
##   their body, but not the commander body or an enemy
## - a moved hurt shape is seen by a query at the same frame or the next one (recorded)
## - a 240 degree sector prism takes in a point 100 degrees off and leaves out one at 150
## - the enemy hurt box no longer listens, yet a tower projectile still hits through it

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const COMMANDER_SCENE: PackedScene = preload("res://entities/commander/commander.tscn")
const ARROW: TowerData = preload("res://data/towers/arrow.tres")

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var failed_names: PackedStringArray = []
var done := false


func _ready() -> void:
	print("\n=======================================================")
	print("          AUTOMATED HIT QUERY RUNNER TEST              ")
	print("=======================================================")

	await test_tc1_box_returns_enemy_owner()
	await test_tc2_boss_parts_one_owner()
	await test_tc3_boss_mask_commander_and_tower()
	await test_tc4_moved_hurt_shape_seen()
	await test_tc5_sector_prism_wide_arc()
	await test_tc6_projectile_hits_after_mask_change()
	await test_tc7_scene_layers()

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
func _space() -> PhysicsDirectSpaceState3D:
	return get_world_3d().direct_space_state


## Area overlaps and moved shapes are only refreshed on a physics step.
func _physics_frames(n := 2) -> void:
	for i in n:
		await get_tree().physics_frame


func _clear(nodes: Array) -> void:
	for n in nodes:
		if is_instance_valid(n):
			n.free()


func _grunt(pos: Vector3) -> Enemy:
	var g := GRUNT_SCENE.instantiate() as Enemy
	g.position = pos
	add_child(g)
	g.set_physics_process(false)
	g.spawn_grace = false
	g.is_in_spawn_zone = false
	return g


## A stand-in enemy: a node with a HurtBox area on the enemy layer holding the given shapes.
func _dummy_enemy(pos: Vector3, shapes: Array) -> Node3D:
	var body := Node3D.new()
	body.position = pos
	var hurt := Area3D.new()
	hurt.name = &"HurtBox"
	hurt.collision_layer = HitboxQuery.ENEMY_HURT_LAYER
	hurt.collision_mask = 0
	body.add_child(hurt)
	for s in shapes:
		var cs := CollisionShape3D.new()
		cs.shape = s
		hurt.add_child(cs)
	add_child(body)
	return body


func _sphere(radius: float) -> SphereShape3D:
	var s := SphereShape3D.new()
	s.radius = radius
	return s


func _box(size: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = size
	return b


func _dummy_tower(pos: Vector3) -> StaticBody3D:
	var t := StaticBody3D.new()
	t.collision_layer = 9
	t.add_to_group(&"tower")
	var cs := CollisionShape3D.new()
	cs.shape = _box(Vector3(1, 2, 1))
	t.add_child(cs)
	t.position = pos
	add_child(t)
	return t


func _raw_params(mask: int, shape: Shape3D, pos: Vector3) -> PhysicsShapeQueryParameters3D:
	var p := PhysicsShapeQueryParameters3D.new()
	p.shape = shape
	p.collision_mask = mask
	p.collide_with_areas = true
	p.transform = Transform3D(Basis.IDENTITY, pos)
	return p
#endregion


func test_tc1_box_returns_enemy_owner() -> void:
	print("\n[TC1] Box query returns the enemy, not its body")
	var g := _grunt(Vector3(500, 0, 500))
	await _physics_frames()
	var q := HitboxQuery.new(HitboxQuery.ENEMY_HURT_LAYER)
	q.set_shape(_box(Vector3(2, 2, 2)))
	var xf := Transform3D(Basis.IDENTITY, Vector3(500, 0.9, 500))
	var res := q.hit(_space(), xf)
	assert_true(res.size() == 1 and res[0] == g, "areas only: the grunt itself, once")

	var q2 := HitboxQuery.new(HitboxQuery.ENEMY_HURT_LAYER | HitboxQuery.STRUCTURE_LAYER)
	q2.set_shape(_box(Vector3(2, 2, 2)))
	res = q2.hit(_space(), xf)
	assert_true(res.size() == 1 and res[0] == g, "bodies on: the enemy body adds no second entry")

	res = q.hit(_space(), Transform3D(Basis.IDENTITY, Vector3(520, 0.9, 500)))
	assert_true(res.is_empty(), "a box beside the grunt returns nothing")
	await _physics_frames(2)
	_clear([g])


func test_tc2_boss_parts_one_owner() -> void:
	print("\n[TC2] Several hurt parts of one boss give one owner")
	var boss := _dummy_enemy(Vector3(600, 0, 600), [_box(Vector3(2, 2, 2)), _box(Vector3(2, 2, 2)), _box(Vector3(2, 2, 2))])
	var hurt := boss.get_node("HurtBox")
	(hurt.get_child(1) as CollisionShape3D).position = Vector3(0.5, 1, 0)
	(hurt.get_child(2) as CollisionShape3D).position = Vector3(-0.5, 1, 0)
	await _physics_frames()
	var q := HitboxQuery.new(HitboxQuery.ENEMY_HURT_LAYER)
	q.set_shape(_sphere(3.0))
	var res := q.hit(_space(), Transform3D(Basis.IDENTITY, Vector3(600, 1, 600)))
	assert_true(res.size() == 1 and res[0] == boss, "three overlapping parts: one result")
	var raw := _space().intersect_shape(_raw_params(HitboxQuery.ENEMY_HURT_LAYER, _sphere(3.0), Vector3(600, 1, 600)), 32)
	assert_true(raw.size() >= 3, "the physics query itself reports every part (%d)" % raw.size())
	_clear([boss])


func test_tc3_boss_mask_commander_and_tower() -> void:
	print("\n[TC3] Boss mask: commander by hurt box, tower by body")
	var c := COMMANDER_SCENE.instantiate() as Node3D
	c.position = Vector3(700, 0, 700)
	add_child(c)
	c.set_physics_process(false)
	var tower := _dummy_tower(Vector3(702, 1, 700))
	var enemy := _dummy_enemy(Vector3(701, 0, 700), [_sphere(0.5)])
	await _physics_frames()

	var mask := HitboxQuery.STRUCTURE_LAYER | HitboxQuery.COMMANDER_HURT_LAYER
	var q := HitboxQuery.new(mask)
	q.set_shape(_box(Vector3(8, 4, 4)))
	var res := q.hit(_space(), Transform3D(Basis.IDENTITY, Vector3(701, 1, 700)))
	assert_true(res.has(c) and res.has(tower) and res.size() == 2, "commander and tower, nothing else (%d)" % res.size())

	var q2 := HitboxQuery.new(mask | 2)
	q2.set_shape(_box(Vector3(8, 4, 4)))
	res = q2.hit(_space(), Transform3D(Basis.IDENTITY, Vector3(701, 1, 700)))
	assert_true(res.count(c) == 1 and res.size() == 2, "layer 2 in the mask: the commander body adds no entry")
	assert_true(not res.has(enemy), "the enemy hurt box (layer 4) is not returned")
	_clear([c, tower, enemy])


func test_tc4_moved_hurt_shape_seen() -> void:
	print("\n[TC4] A moved hurt shape is seen by the next query")
	var e := _dummy_enemy(Vector3(800, 0, 800), [_sphere(0.5)])
	await _physics_frames()
	var q := HitboxQuery.new(HitboxQuery.ENEMY_HURT_LAYER)
	q.set_shape(_sphere(0.3))
	var shape_node := e.get_node("HurtBox").get_child(0) as CollisionShape3D
	shape_node.position = Vector3(20, 0, 0)
	var probe := Transform3D(Basis.IDENTITY, Vector3(820, 0, 800))
	var same_frame := q.hit(_space(), probe).has(e)
	await get_tree().physics_frame
	var next_frame := q.hit(_space(), probe).has(e)
	await get_tree().physics_frame
	var two_frames := q.hit(_space(), probe).has(e)
	print("  [INFO] Jolt moved hurt shape: same frame=%s, next physics frame=%s, one frame later=%s" % [same_frame, next_frame, two_frames])
	assert_true(same_frame or next_frame, "moved shape seen at the same or the next physics frame")
	assert_true(two_frames, "moved shape seen two frames later")
	var old_spot := q.hit(_space(), Transform3D(Basis.IDENTITY, Vector3(800, 0, 800)))
	assert_true(not old_spot.has(e), "the old position no longer hits")
	_clear([e])


func test_tc5_sector_prism_wide_arc() -> void:
	print("\n[TC5] 240 degree sector prism")
	var shapes := HitboxQuery.make_sector_prism(5.0, 240.0, 2.0)
	assert_true(shapes.size() == 2, "a reflex arc is split in two")
	assert_true(HitboxQuery.make_sector_prism(5.0, 120.0, 2.0).size() == 1, "a narrow arc is one shape")
	var origin := Vector3(900, 0, 900)
	var a100 := deg_to_rad(100.0)
	var a150 := deg_to_rad(150.0)
	var near := _dummy_enemy(origin + Vector3(sin(a100) * 3.0, 0.5, -cos(a100) * 3.0), [_sphere(0.2)])
	var far := _dummy_enemy(origin + Vector3(sin(a150) * 3.0, 0.5, -cos(a150) * 3.0), [_sphere(0.2)])
	var ahead := _dummy_enemy(origin + Vector3(0, 0.5, -3), [_sphere(0.2)])
	await _physics_frames()
	var q := HitboxQuery.new(HitboxQuery.ENEMY_HURT_LAYER)
	q.set_shapes(shapes)
	var res := q.hit(_space(), Transform3D(Basis.IDENTITY, origin))
	assert_true(res.has(near), "point 100 degrees off is inside")
	assert_true(not res.has(far), "point 150 degrees off is outside")
	assert_true(res.has(ahead) and res.size() == 2, "point straight ahead is inside, once")

	var narrow := HitboxQuery.make_sector_prism(5.0, 90.0, 2.0)
	q.set_shapes(narrow)
	res = q.hit(_space(), Transform3D(Basis.IDENTITY, origin))
	assert_true(res.has(ahead) and not res.has(near), "a 90 degree prism leaves the 100 degree point out")
	HitboxQuery.update_sector_prism(narrow, 2.0, 90.0, 2.0)
	res = q.hit(_space(), Transform3D(Basis.IDENTITY, origin))
	assert_true(res.is_empty(), "update_sector_prism shortens the reach")
	_clear([near, far, ahead])


func test_tc6_projectile_hits_after_mask_change() -> void:
	print("\n[TC6] Tower projectile still hits an enemy whose hurt box has mask 0")
	var g := _grunt(Vector3(1000, 0, 1000))
	await _physics_frames()
	var hurt := g.get_node("HurtBox") as Area3D
	assert_true(hurt.collision_mask == 0 and not hurt.monitoring, "grunt hurt box does not listen")
	var proj := ARROW.projectile_scene.instantiate() as Projectile
	add_child(proj)
	var hp := g.health.hp
	proj.in_use = true
	proj.fire(Vector3(1003, 0.9, 1000), g, 100, Enums.DamageType.PHYSICAL, 20.0, null)
	await _physics_frames(30)
	assert_true(g.health.hp < hp, "the tower arrow still damages the grunt")
	_clear([proj, g])


func test_tc7_scene_layers() -> void:
	print("\n[TC7] Hurt box settings in the scenes")
	var c := COMMANDER_SCENE.instantiate() as Node3D
	add_child(c)
	var ch := c.get_node("HurtBox") as Area3D
	assert_true(ch.collision_layer == HitboxQuery.COMMANDER_HURT_LAYER and ch.collision_mask == 0 and not ch.monitoring, "commander hurt box: layer 128, mask 0, not monitoring")
	assert_true(ch.monitorable, "commander hurt box stays detectable")
	var g := _grunt(Vector3(1100, 0, 1100))
	var gh := g.get_node("HurtBox") as Area3D
	assert_true(gh.collision_layer == HitboxQuery.ENEMY_HURT_LAYER and gh.monitorable, "enemy hurt box keeps layer 4 and stays detectable")
	await _physics_frames()
	await _physics_frames(2)
	_clear([c, g])
