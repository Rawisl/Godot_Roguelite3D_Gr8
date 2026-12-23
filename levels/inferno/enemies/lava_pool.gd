extends Node3D
## A splash of lava left on the floor: it burns whoever stands in it until it cools.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const TICK := 0.5
const BURN_MULT := 0.3

var _radius := 1.2
var _left := 2.5
var _tick := TICK
var _damage := 0
var _type: Enums.DamageType = Enums.DamageType.PHYSICAL
var _thrower: Node


static func pour(holder: Node, at: Vector3, radius: float, seconds: float, thrower: Enemy) -> Node3D:
	var pool: Node3D = new()
	pool._radius = radius
	pool._left = seconds
	pool._thrower = thrower
	pool._damage = roundi(thrower.hit_damage() * BURN_MULT)
	pool._type = thrower.data.damage_type
	holder.add_child(pool)
	pool.global_position = at
	Fx.fire_floor(holder, at, radius, seconds)
	return pool


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	_tick -= delta
	if _left <= 0.0:
		queue_free()
		return
	if _tick > 0.0:
		return
	_tick = TICK
	var prey := get_tree().get_first_node_in_group(&"commander") as Node3D
	if prey == null or not prey.has_method(&"take_damage"):
		return
	if Vector2(prey.global_position.x - global_position.x, prey.global_position.z - global_position.z).length() <= _radius:
		var source: Node = _thrower if is_instance_valid(_thrower) else null
		prey.take_damage(DamageInfo.new(_damage, _type, source))
