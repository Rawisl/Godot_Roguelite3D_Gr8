class_name CoopScenery
extends Node
## What units leave in the world besides themselves, shown on the clients too: thrown bombs, rains of arrows,
## guards, bursts over the ground. The server's own objects do the harm; the copies only play.
## On the server the objects are ticked from here with the relay muted, because a copy makes its own
## warnings and sounds.

## Objects that run by themselves once set up: all their plain fields travel.
const PROPS: Array[String] = ["res://entities/enemy/skills/arrow_rain.gd", "res://entities/enemy/skills/thrown_bomb.gd",
	"res://entities/enemy/skills/fire_pool.gd", "res://entities/enemy/skills/rider_phantom.gd",
	"res://entities/enemy/skills/scythe_boomerang.gd", "res://entities/enemy/skills/shot_tracer.gd"]
## Things a unit wears while it uses a skill, made with build(size).
const WORN: Array[String] = ["res://entities/enemy/skills/guard_shield.gd", "res://entities/enemy/skills/holy_ground.gd"]
const MOVE_FX := preload("res://art/vfx/enemy_move_fx.gd")
const MOVES: Array[StringName] = [&"slash", &"thrust", &"ring", &"slabs", &"cut", &"scar", &"star", &"dust", &"gather"]
## The Inferno's effects, called with "inferno_" before their name; the script is loaded with its map only.
const INFERNO_FX := "res://levels/inferno/enemies/inferno_fx.gd"
const INFERNO_MOVES: Array[StringName] = [&"ring", &"arc", &"puff", &"blast", &"fire_floor", &"cracks"]
const POOL := preload("res://entities/enemy/poison_pool.tscn")
## Metres a second a crack runs on a client, as BossData.split_speed.
const SPLIT_SPEED := 42.0
const WardBubble := preload("res://entities/enemy/skills/ward_bubble.gd")

## Server: something to show, as plain values for CoopProtocol.show.
signal shown(what: Array)

var relay: CoopRelay
var id_of: Callable
var unit_of: Callable
## Client: where the copies go.
var holder: Node3D
var _running: Array[Node] = []


#region Server
func watch() -> void:
	get_tree().node_added.connect(_on_node_added)


## A boss's own: a pool of poison and a crack running over the ground.
func _show_pool(node: Variant) -> void:
	if not is_instance_valid(node):
		return
	var pool := node as PoisonPool
	shown.emit(["pool", id_of.call(pool._source) if is_instance_valid(pool._source) else 0, pool.global_position, pool.rotation.y,
			pool._data.pool_radius, pool._life_left, pool.trail])


func _show_split(node: Variant) -> void:
	if not is_instance_valid(node):
		return
	var split := node as GroundSplit
	shown.emit(["split", split.global_position, split.rotation.y, split.size])


## Effects of enemy_move_fx, called there on the server only (CoopMode.echo).
func echo(method: StringName, args: Array) -> void:
	if not relay.muted:
		shown.emit(["fx", method, args.map(_pack)])


func _on_node_added(node: Node) -> void:
	var script := node.get_script() as Script
	if script == null:
		return
	if node is PoisonPool:
		_show_pool.call_deferred(node)
		return
	if node is GroundSplit:
		_show_split.call_deferred(node)
		return
	if script.resource_path in PROPS:
		# One made by another (the seeds and the fire of a bomb) is made by its copy as well.
		var on_its_own := not relay.muted
		var was_muted := relay.muted
		relay.muted = true
		node.ready.connect(func() -> void: relay.muted = was_muted, CONNECT_ONE_SHOT)
		_running.append(node)
		_start.call_deferred(node, on_its_own)
	elif script.resource_path in WORN and node.get_parent() is Enemy:
		_wear.call_deferred(node)


func _start(node: Variant, on_its_own: bool) -> void:
	if not is_instance_valid(node):
		return
	(node as Node).set_physics_process(false)
	if on_its_own:
		shown.emit(["prop", PROPS.find((node.get_script() as Script).resource_path), _fields_of(node), (node as Node3D).global_position])


func _wear(node: Variant) -> void:
	if not is_instance_valid(node) or not (node as Node).is_inside_tree():
		return
	var which := WORN.find((node.get_script() as Script).resource_path)
	var id: int = id_of.call((node as Node).get_parent())
	shown.emit(["wear", which, id, node.get(&"size")])
	(node as Node).tree_exiting.connect(func() -> void: shown.emit(["shed", which, id]), CONNECT_ONE_SHOT)


func _physics_process(delta: float) -> void:
	for i in range(_running.size() - 1, -1, -1):
		var node: Variant = _running[i]
		if not is_instance_valid(node):
			_running.remove_at(i)
			continue
		if (node as Node).is_physics_processing():
			continue
		relay.muted = true
		(node as Node).call(&"tick", delta)
		relay.muted = false


static func _fields_of(node: Node) -> Dictionary:
	var fields := {}
	for property in node.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var value: Variant = node.get(property["name"])
		if value is Object or value is Callable or value is Signal or value == null or value is Dictionary:
			continue
		fields[property["name"]] = value
	return fields


func _pack(value: Variant) -> Variant:
	if value is Resource:
		return ["@res", (value as Resource).resource_path]
	if value is Node:
		return ["@here"]
	return value
#endregion


#region Client
## unit: the copy of the unit named in what, when it names one.
func show(what: Array) -> void:
	match what[0]:
		"fx":
			var args: Array = (what[2] as Array).map(_unpack)
			var fx: Object = MOVE_FX
			var move := String(what[1])
			if move.begins_with("inferno_"):
				fx = load(INFERNO_FX)
				move = move.trim_prefix("inferno_")
			if not args.has(null) and StringName(move) in (INFERNO_MOVES if fx != MOVE_FX else MOVES):
				fx.callv(move, args)
		"prop":
			_make_prop(what[1], what[2], what[3])
		"wear":
			_put_on(what[1], what[2], what[3])
		"pool":
			_make_pool(what[1], what[2], what[3], what[4], what[5], what[6])
		"split":
			_make_split(what[1], what[2], what[3])
		"burst":
			_make_burst(what[1], what[2], what[3])
		"demon_pool":
			_make_demon_pool(what[1], what[2], what[3])
		"act":
			var actor: Node = unit_of.call(what[1])
			if actor is Enemy and (actor as Enemy).net_link != null:
				(actor as Enemy).net_link.act(what[2], what[3], what[4])
		"state":
			var unit_of_state: Node = unit_of.call(what[1])
			if unit_of_state is Enemy and (unit_of_state as Enemy).net_link != null:
				(unit_of_state as Enemy).net_link.follow(what[2])
		"thrower", "lamp":
			CoopField.show(get_tree(), what)
		"shed":
			var unit: Node = unit_of.call(what[2])
			var worn := unit.get_node_or_null(NodePath("CoopWorn%d" % what[1])) if unit != null else null
			if worn != null:
				worn.queue_free()


func _make_pool(id: int, at: Vector3, yaw: float, radius: float, seconds: float, trail: bool) -> void:
	var boss := unit_of.call(id) as SkeletalCentipede
	if boss == null:
		return
	var pool := POOL.instantiate() as PoisonPool
	pool.trail = trail
	pool.setup(boss, 0, boss._small_pool(radius, seconds))
	pool.position = holder.to_local(at)
	pool.rotation.y = yaw
	holder.add_child(pool)


func _make_split(at: Vector3, yaw: float, size: Vector2) -> void:
	var split := GroundSplit.new()
	holder.add_child(split)
	split.global_position = at
	split.rotation.y = yaw
	split.setup(size.x, size.y)
	var tween := split.create_tween()
	tween.tween_method(split.reach, 0.0, size.x, size.x / SPLIT_SPEED)
	tween.tween_callback(split.finish)


static func _look_at(path: String) -> Material:
	return load(path) as Material if path.begins_with("res://") and ResourceLoader.exists(path) else null


func _make_burst(area: Array, look: String, strength: float) -> void:
	var material := _look_at(look)
	if material == null:
		return
	var spikes := DemonBoss.BURST.instantiate() as DemonBurst
	holder.add_child(spikes)
	spikes.burst(DemonArea.unpack(area), material, null, strength)


func _make_demon_pool(area: Array, seconds: float, look: String) -> void:
	var pool := DemonPool.create()
	holder.add_child(pool)
	pool.show_ground(DemonArea.unpack(area), seconds, _look_at(look))


func _unpack(value: Variant) -> Variant:
	if value is Array and not value.is_empty() and value[0] is String:
		if value[0] == "@here":
			return holder
		if value[0] == "@res":
			var path: String = value[1]
			return load(path) if path.begins_with("res://art/") and ResourceLoader.exists(path) else null
	return value


func _make_prop(which: int, fields: Dictionary, at: Vector3) -> void:
	if which < 0 or which >= PROPS.size():
		return
	var node: Node3D = (load(PROPS[which]) as GDScript).new()
	for field: String in fields:
		# The server's object hurts; this one must not.
		if not "damage" in field or field == "damage_type":
			node.set(field, fields[field])
		elif fields[field] is int or fields[field] is float:
			node.set(field, 0)
	holder.add_child(node)
	node.global_position = at


func _put_on(which: int, id: int, size: float) -> void:
	var unit: Node = unit_of.call(id)
	if unit == null or which < 0 or which >= WORN.size():
		return
	var node: Node = (load(WORN[which]) as GDScript).new()
	node.name = "CoopWorn%d" % which
	unit.add_child(node)
	node.call(&"build", size)
#endregion
