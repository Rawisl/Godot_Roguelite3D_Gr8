extends Node3D
## A patch of spores left hanging where a spore fiend burst: whoever stays in it is hurt and slowed.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const TICK := 0.5
const MULT := 0.3
const COLOUR := Color(0.92, 0.64, 0.1, 0.85)

var _radius := 2.0
var _left := 3.0
var _tick := TICK
var _damage := 0
var _type: Enums.DamageType = Enums.DamageType.PHYSICAL
var _thrower: Node


static func hang(holder: Node, at: Vector3, radius: float, seconds: float, thrower: Enemy) -> Node3D:
	var cloud: Node3D = new()
	cloud._radius = radius
	cloud._left = seconds
	cloud._thrower = thrower
	cloud._damage = maxi(1, roundi(thrower.hit_damage() * MULT))
	cloud._type = thrower.data.damage_type
	holder.add_child(cloud)
	cloud.global_position = at
	cloud._puff()
	return cloud


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	_puff()
	var prey := get_tree().get_first_node_in_group(&"commander") as Node3D
	if prey == null or not prey.has_method(&"take_damage"):
		return
	if Vector2(prey.global_position.x - global_position.x, prey.global_position.z - global_position.z).length() > _radius:
		return
	var source: Node = _thrower if is_instance_valid(_thrower) else null
	prey.take_damage(DamageInfo.new(_damage, _type, source))
	if prey.has_method(&"apply_slow_status"):
		prey.apply_slow_status()


func _puff() -> void:
	Fx.Cave.cloud(get_parent(), global_position + Vector3.UP * 0.5, _radius * 0.7, 8, 0.8, COLOUR)
