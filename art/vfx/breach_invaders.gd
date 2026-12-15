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

## Each: {node, player, path (global points), next, wait}.
var runners: Array[Dictionary] = []


## model: the fortress model. enemies: the frozen battle's units.
func setup(model: Node3D, enemies: Array[Node]) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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
		_add_runner(load(scene_path) as PackedScene, path, i * GAP)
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
		runner["next"] = next
		if next >= path.size():
			_wreck(player)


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
