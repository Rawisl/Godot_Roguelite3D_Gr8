class_name BreachInvaders
extends Node3D
## The enemy pouring through the broken gate, for the defeat outro. Stand-ins with no gameplay: they
## run the battle's unit models from where the frozen enemies stand, through the gateway, into the
## quarter, and set about wrecking it. Points are in the fortress model's space, +X toward the enemy.

const MODELS := "res://contents/assets/characters/enemy and boss/%s_model.tscn"
## Who comes when fewer enemies stood near the gate than COUNT.
const RESERVES: Array[String] = ["grunt", "brute", "grunt", "captain", "assassin"]
const COUNT := 16
## Enemies farther than this from the gate stay where they are.
const REACH := 30.0
## Enemies this close to the gate and not taken over are hidden, out of the runners' way.
const DOORSTEP := 7.0
const SPEED := 7.0
## Seconds between one runner setting off and the next.
const GAP := 0.14
const RUN := "move/Running_A"
const WRECK: Array[String] = ["melee/Melee_1H_Attack_Chop", "melee/Melee_2H_Attack_Chop",
		"melee/Melee_1H_Attack_Slice_Diagonal"]
## The gateway, outside and in.
const GATE_OUT := Vector3(2.5, 0.0, 0.0)
const GATE_IN := Vector3(-5.2, 0.0, 0.0)
## Where each runner ends up in the quarter, clear of the stalls.
const TARGETS: Array[Vector3] = [
	Vector3(-19.0, 0.0, 2.2), Vector3(-15.0, 0.0, -2.2), Vector3(-10.0, 0.0, -5.0), Vector3(-11.0, 0.0, 5.0),
	Vector3(-16.0, 0.0, 6.0), Vector3(-9.0, 0.0, -6.5), Vector3(-18.0, 0.0, -6.0), Vector3(-9.0, 0.0, 3.6),
	Vector3(-12.0, 0.0, -0.8), Vector3(-21.0, 0.0, 4.0), Vector3(-12.0, 0.0, 7.0), Vector3(-20.0, 0.0, -1.0),
	Vector3(-14.0, 0.0, 2.0), Vector3(-14.5, 0.0, -6.8), Vector3(-8.0, 0.0, 1.4), Vector3(-17.0, 0.0, -1.2),
]
## Half width of the way through the gate.
const LANE := 1.1
## How far the runners keep from the commander kneeling on the field: they go round it.
const CLEAR := 1.0
## How far from the middle of the gateway a bend round the commander may go, so it stays inside.
const GATEWAY := 1.5

## Each: {node, player, path (global points), next, wait}.
var runners: Array[Dictionary] = []
## Where the commander kneels, and whether it does.
var _avoid := Vector3.ZERO
var _avoids := false
## World to the fortress model's space.
var _to_model := Transform3D.IDENTITY


## model: the fortress model. enemies: the frozen battle's units. kneeling: the commander kneeling on
## the field (CommanderDefeatKneel), which the runners go round; null for none.
func setup(model: Node3D, enemies: Array[Node], kneeling: Node3D = null) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_avoids = kneeling != null and is_instance_valid(kneeling)
	_to_model = model.global_transform.affine_inverse()
	if _avoids:
		_avoid = kneeling.global_position
	var to_world := model.global_transform
	var gate := to_world * GATE_OUT
	var near: Array[Node3D] = []
	for node in enemies:
		var enemy := node as Node3D
		if enemy == null or not enemy.is_visible_in_tree() or (enemy.has_method(&"is_boss") and enemy.is_boss()):
			continue
		if enemy.global_position.distance_to(gate) <= REACH:
			near.append(enemy)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(gate) < b.global_position.distance_squared_to(gate))
	var random := RandomNumberGenerator.new()
	random.seed = 312
	for i in COUNT:
		var scene_path := MODELS % RESERVES[i % RESERVES.size()]
		var start := to_world * Vector3(12.0 + i * 0.6, 0.0, random.randf_range(-3.5, 3.5))
		if i < near.size():
			var enemy := near[i]
			start = Vector3(enemy.global_position.x, to_world.origin.y, enemy.global_position.z)
			scene_path = _model_of(enemy, scene_path)
		var lane := Vector3(0.0, 0.0, random.randf_range(-LANE, LANE))
		# Lined up in front of the gate first, so nobody cuts through its towers.
		var path: Array[Vector3] = [start, to_world * (GATE_OUT + lane), to_world * (GATE_IN + lane),
				to_world * TARGETS[i % TARGETS.size()]]
		_add_runner(load(scene_path) as PackedScene, _around(path), i * GAP)
	for i in near.size():
		if i < COUNT or near[i].global_position.distance_to(gate) <= DOORSTEP:
			near[i].visible = false


## Runners still on their way.
func running() -> int:
	return runners.filter(func(runner: Dictionary) -> bool:
		return int(runner["next"]) < (runner["path"] as Array).size()).size()


func _process(delta: float) -> void:
	advance(delta / maxf(Engine.time_scale, 0.001))


func advance(delta: float) -> void:
	for runner in runners:
		var path: Array = runner["path"]
		var next: int = runner["next"]
		if next >= path.size():
			continue
		if float(runner["wait"]) > 0.0:
			runner["wait"] = float(runner["wait"]) - delta
			# Standing where the frozen enemy stood until its turn.
			continue
		var node := runner["node"] as Node3D
		var player := runner["player"] as AnimationPlayer
		if player != null and player.current_animation != RUN and player.has_animation(RUN):
			player.play(RUN)
		var left := SPEED * delta
		while left > 0.0 and next < path.size():
			var to: Vector3 = path[next] - node.global_position
			if to.length() > 0.001:
				# The models face +Z.
				node.global_rotation.y = atan2(to.x, to.z)
			var step := minf(left, to.length())
			node.global_position += to.normalized() * step
			left -= step
			if step >= to.length() - 0.001:
				next += 1
		_keep_clear(node)
		runner["next"] = next
		if next >= path.size():
			_wreck(player)


## The path with a bend round the kneeling commander wherever a leg of it passes too close, and its
## ends moved off it.
func _around(path: Array[Vector3]) -> Array[Vector3]:
	if not _avoids:
		return path
	var out: Array[Vector3] = [_off_commander(path[0])]
	for i in range(1, path.size()):
		var from: Vector3 = out[out.size() - 1]
		var to := _off_commander(path[i])
		var along := Vector3(to.x - from.x, 0.0, to.z - from.z)
		var t := 0.0
		if along.length_squared() > 0.0001:
			t = clampf(Vector3(_avoid.x - from.x, 0.0, _avoid.z - from.z).dot(along) / along.length_squared(), 0.0, 1.0)
		var near := from.lerp(to, t)
		var off := Vector3(near.x - _avoid.x, 0.0, near.z - _avoid.z)
		if off.length() < CLEAR:
			# Straight at it: round its left side.
			var side := off.normalized() if off.length() > 0.05 else Vector3(-along.z, 0.0, along.x).normalized()
			if side.is_zero_approx():
				side = Vector3.BACK
			out.append(_in_gateway(Vector3(_avoid.x, near.y, _avoid.z) + side * CLEAR * 1.4))
		out.append(to)
	return out


## A bend between the gate's towers stays inside the gateway.
func _in_gateway(point: Vector3) -> Vector3:
	var local := _to_model * point
	if local.x < GATE_IN.x - 0.5 or local.x > GATE_OUT.x + 0.5:
		return point
	local.z = clampf(local.z, -GATEWAY, GATEWAY)
	return _to_model.affine_inverse() * local


## A point no nearer the commander than CLEAR.
func _off_commander(point: Vector3) -> Vector3:
	var off := Vector3(point.x - _avoid.x, 0.0, point.z - _avoid.z)
	if off.length() >= CLEAR:
		return point
	var side := off.normalized() if off.length() > 0.05 else Vector3.BACK
	return Vector3(_avoid.x, point.y, _avoid.z) + side * CLEAR


## A runner that cuts the corner of a bend is pushed back out of the commander.
func _keep_clear(node: Node3D) -> void:
	if _avoids:
		node.global_position = _off_commander(node.global_position)


func _add_runner(scene: PackedScene, path: Array[Vector3], wait: float) -> void:
	var node := scene.instantiate() as Node3D
	add_child(node)
	node.global_position = path[0]
	var toward: Vector3 = path[1] - path[0]
	node.global_rotation.y = atan2(toward.x, toward.z)
	var player := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null:
		player.animation_finished.connect(func(clip: StringName) -> void: player.play(clip))
	runners.append({"node": node, "player": player, "path": path, "next": 1, "wait": wait})


func _wreck(player: AnimationPlayer) -> void:
	if player == null:
		return
	for clip in WRECK:
		if player.has_animation(clip):
			player.play(clip)
			return


## The unit model scene an enemy shows, so its stand-in looks the same.
static func _model_of(enemy: Node, fallback: String) -> String:
	for node in enemy.find_children("*", "Node3D", true, false):
		if node.scene_file_path.ends_with("_model.tscn"):
			return node.scene_file_path
	return fallback
