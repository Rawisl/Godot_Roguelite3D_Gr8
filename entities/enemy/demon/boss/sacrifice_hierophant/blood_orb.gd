class_name BloodOrb
extends Node3D
## An orb of blood that goes after its prey over the ground, slower than a commander runs and slow to turn. It bursts
## on the first body it was sent after, on the barrier, on a rock, or when its time is up; only the first two hurt.

const BURST := preload("res://entities/enemy/demon/demon_burst.tscn")
## Metres above the ground it flies at, and how fast it comes down to that.
const HEIGHT := 1.1
const SINK_SPEED := 3.0

@export var burst_material: Material
## Turns a second of the whirl round it, and the game seconds its tail takes to draw out.
@export var whirl_speed: float = 0.9
@export var tail_time: float = 0.35

## 1 or -1: which way round its whirl turns.
var whirl_way := 1.0

var _prey: Node3D
var _strike: DemonStrike
var _way := Vector3.FORWARD
var _radius := 0.5
var _speed := 0.0
var _turn := 0.0
var _left := 0.0
var _age := 0.0
var _gather := 0.01
var _look: DemonFxLook
var _heaviness := 1.0
var _hunted := 0.0

@onready var _whirl := %Whirl as MeshInstance3D
@onready var _tail := %Tail as MeshInstance3D


## Hangs there and grows for so many seconds, until it is told to hunt.
func gather(at: Vector3, seconds: float) -> void:
	global_position = at
	_gather = maxf(seconds, 0.01)
	scale = Vector3.ONE * 0.05


func hunt(prey: Node3D, priest: SacrificeHierophant, radius: float, strike: DemonStrike) -> void:
	_prey = prey
	_strike = strike
	_look = priest.look_of_fx()
	_heaviness = priest.move.strength if priest.move != null else 1.0
	_radius = radius
	_speed = priest.own().orb_speed
	_turn = priest.own().orb_turn
	_left = priest.own().orb_life
	var to := _flat_way(prey.global_position)
	_way = to.normalized() if to.length_squared() > 0.01 else Vector3.FORWARD


func is_hunting() -> bool:
	return _strike != null


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	scale = Vector3.ONE * clampf(_age / _gather, 0.05, 1.0)
	_show_whirl(delta)
	if not is_hunting() or is_queued_for_deletion():
		return
	_left -= delta
	if _left <= 0.0:
		_burst()
		return
	_steer(delta)
	var next := global_position + _way * _speed * delta
	next.y = move_toward(next.y, HEIGHT, SINK_SPEED * delta)
	if _meets_rock(next):
		_burst()
		return
	global_position = next
	if _touches_prey() or _touches_barrier():
		_strike.land(get_tree(), global_position * Vector3(1.0, 0.0, 1.0), _radius)
		_burst()


func _show_whirl(delta: float) -> void:
	# From 0 up or down, never 0 itself: the sign is the way it turns.
	ShaderParams.set_param(_whirl, &"turn", (_age * whirl_speed + 0.01) * whirl_way)
	_tail.visible = is_hunting()
	if not _tail.visible:
		return
	_hunted += delta
	_tail.rotation.y = atan2(_way.x, _way.z)
	_tail.scale.z = clampf(_hunted / maxf(tail_time, 0.01), 0.05, 1.0)
	ShaderParams.set_param(_tail, &"turn", _age * whirl_speed)


func _steer(delta: float) -> void:
	if not is_instance_valid(_prey):
		return
	var to := _flat_way(_prey.global_position)
	if to.length_squared() < 0.01:
		return
	var off := _way.signed_angle_to(to, Vector3.UP)
	_way = _way.rotated(Vector3.UP, clampf(off, -_turn * delta, _turn * delta)).normalized()


func _touches_prey() -> bool:
	return is_instance_valid(_prey) and _prey.is_in_group(&"commander") \
			and _flat_way(_prey.global_position).length() <= _radius + Enemy.HERO_HIT_RADIUS


func _touches_barrier() -> bool:
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	return fortress != null and Enemy._ring_radius(fortress) > 0.0 \
			and _flat_way(fortress.global_position).length() <= Enemy._ring_radius(fortress) + _radius


func _meets_rock(next: Vector3) -> bool:
	var from := Vector3(global_position.x, 1.0, global_position.z)
	var to := Vector3(next.x, 1.0, next.z) + _way * _radius * 0.5
	var ray := PhysicsRayQueryParameters3D.create(from, to, Tower.SHOT_BLOCKER_LAYER)
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _flat_way(to: Vector3) -> Vector3:
	return (to - global_position) * Vector3(1.0, 0.0, 1.0)


func _burst() -> void:
	var spikes := BURST.instantiate() as DemonBurst
	get_parent().add_child(spikes)
	spikes.burst(DemonArea.circle(global_position * Vector3(1.0, 0.0, 1.0), _radius), burst_material, _look, _heaviness)
	queue_free()
