extends Node3D
## Test for NearObstacles and Enemy._rest_avoidance: a unit in the open walks with avoidance off, turns it on in good
## time before a tower or rubble, and walks round it just as one that never turns it off.
## Not shipped. Run with F6 or headless, prints OK/FAIL per case then quits.

const GRUNT := preload("res://entities/enemy/grunt.tscn")
const BULWARK := preload("res://entities/enemy/bulwark.tscn")
const START := Vector3(20.0, 0.05, 0.1)
const GOAL := Vector3(-20.0, 0.0, 0.1)

var _pass := 0
var _fail := 0


func _ready() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	shape.shape = box
	ground.add_child(shape)
	ground.position.y = -0.5
	add_child(ground)
	await _test_open_field()
	await _test_obstacle()
	await _test_left_alone()
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _check(what: String, ok: bool) -> void:
	_pass += int(ok)
	_fail += int(not ok)
	print("%s %s" % ["OK  " if ok else "FAIL", what])


func _wait(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _spawn(scene: PackedScene, at := START) -> Enemy:
	var unit := scene.instantiate() as Enemy
	unit.position = at
	add_child(unit)
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.set_target_position(GOAL)
	unit.change_state(Enums.EnemyState.ADVANCE)
	return unit


func _obstacle(at: Vector3) -> NavigationObstacle3D:
	var obstacle := NavigationObstacle3D.new()
	obstacle.vertices = PackedVector3Array([Vector3(-0.33, 0, -0.8), Vector3(0.33, 0, -0.8), Vector3(0.8, 0, -0.33), Vector3(0.8, 0, 0.33),
			Vector3(0.33, 0, 0.8), Vector3(-0.33, 0, 0.8), Vector3(-0.8, 0, 0.33), Vector3(-0.8, 0, -0.33)])
	obstacle.position = at
	add_child(obstacle)
	return obstacle


func _test_open_field() -> void:
	var unit := _spawn(GRUNT)
	_check("a unit starts with avoidance on", unit.nav.avoidance_enabled)
	await _wait(30)
	var from := unit.global_position.x
	await _wait(30)
	_check("nothing near: avoidance goes off and it walks on", not unit.nav.avoidance_enabled and unit.global_position.x < from - 0.5)
	var rubble := _obstacle(unit.global_position + Vector3(-3.0, 0.0, 0.0))
	await _wait(40)
	_check("rubble falls near it: avoidance comes on", unit.nav.avoidance_enabled)
	rubble.avoidance_enabled = false
	await _wait(40)
	_check("the rubble is cleared: off again", not unit.nav.avoidance_enabled)
	unit.free()
	rubble.free()


## Both walk the same way, one after the other, with a tower partly in it. (Head on, without a navmesh to pick a side
## by, a unit gets stuck there with avoidance always on as well.)
func _test_obstacle() -> void:
	var tower := _obstacle(Vector3(4.0, 0.0, -0.6))
	await _wait(NearObstacles.KEEP_TICKS + 2)
	var paths: Array[PackedVector3Array] = []
	var on_at := INF
	for always: bool in [true, false]:
		var unit := _spawn(GRUNT)
		if always:
			unit._avoidance_look = INF
		var path := PackedVector3Array()
		for i in 500:
			await get_tree().physics_frame
			path.append(unit.global_position)
			if not always and unit.nav.avoidance_enabled and i > 30 and on_at == INF:
				on_at = unit.global_position.x - tower.position.x
		paths.append(path)
		unit.free()
	_check("it comes on before the tower (%.1f m)" % on_at, on_at > 2.0 and on_at < 12.0)
	var closest := [INF, INF]
	for k in 2:
		for at in paths[k]:
			closest[k] = minf(closest[k], Vector2(at.x - tower.position.x, at.z - tower.position.z).length())
	_check("neither walks through the tower (%.2f and %.2f m)" % closest, closest[1] > 0.8 and absf(closest[0] - closest[1]) < 0.35)
	var ends := [paths[0][-1].x, paths[1][-1].x]
	_check("both are past it after the same time (%.1f and %.1f)" % ends, ends[1] < tower.position.x - 2.0 and absf(ends[0] - ends[1]) < 1.5)
	tower.free()


func _test_left_alone() -> void:
	var unit := _spawn(GRUNT)
	unit.nav.avoidance_enabled = false
	var tower := _obstacle(START + Vector3(-3.0, 0.0, 2.5))
	await _wait(40)
	_check("avoidance turned off by someone else stays off", not unit.nav.avoidance_enabled)
	unit.free()
	tower.free()
	var boss := _spawn(BULWARK)
	await _wait(40)
	_check("a boss keeps its avoidance", boss.nav.avoidance_enabled)
	boss.free()
