class_name BloodOrb
extends Node3D
## An orb of blood that goes after its prey over the ground, slower than a commander runs and slow to turn. It bursts
## on the first body it was sent after, on the barrier, on a rock, or when its time is up; only the first two hurt.

## Metres above the ground it flies at, and how fast it comes down to that.
const HEIGHT := 1.1
const SINK_SPEED := 9.0
## Drops that break off it and are drawn back in, and how far they get, in metres.
const STRAYS := 6
const STRAY_REACH := 1.05

## Turns a second of the whirl round it, and the game seconds its tail lasts.
@export var whirl_speed: float = 0.9
@export var tail_time: float = 0.3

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
var _priest: SacrificeHierophant
var _trail: BloodTail
var _strays: MultiMeshInstance3D
var _smoke_in := 0.0

@onready var _whirl := %Whirl as MeshInstance3D
@onready var _core := %Core as MeshInstance3D
@onready var _shade := %Shade as MeshInstance3D


func _ready() -> void:
	for body: MeshInstance3D in [_whirl, _core]:
		body.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	_strays = MultiMeshInstance3D.new()
	_strays.multimesh = BloodShapes.many(BloodShapes.drop(), STRAYS)
	_strays.material_override = SacrificeHierophantModel.LIQUID
	_strays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_strays.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	add_child(_strays)


## Hangs there and grows for so many seconds, until it is told to hunt.
func gather(at: Vector3, seconds: float) -> void:
	CoopMode.repeat(self, &"gather", [at, seconds])
	global_position = at
	_gather = maxf(seconds, 0.01)
	scale = Vector3.ONE * 0.05


func hunt(prey: Node3D, priest: SacrificeHierophant, radius: float, strike: DemonStrike) -> void:
	CoopMode.repeat(self, &"hunt", [prey, priest, radius, strike])
	_prey = prey
	_strike = strike
	_strike.is_ranged = true
	_priest = priest
	_look = priest.look_of_fx()
	_trail = BloodTail.behind(self, _look, 0.62, tail_time)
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
	# A co-op player's copy only flies: the server says where it bursts.
	var is_copy := CoopMode.is_client()
	if _left <= 0.0 and not is_copy:
		burst(global_position)
		return
	_steer(delta)
	var next := global_position + _way * _speed * delta
	next.y = move_toward(next.y, HEIGHT, SINK_SPEED * delta)
	if not is_copy and _meets_rock(next):
		burst(global_position)
		return
	global_position = next
	if not is_copy and (_touches_prey() or _touches_barrier()):
		var who := _priest.hero() if is_instance_valid(_priest) else null
		var before := _priest._hero_hp(who) if who != null else 0
		_strike.land(get_tree(), global_position * Vector3(1.0, 0.0, 1.0), _radius)
		if who != null:
			_priest.feel(&"blood_orbs", _priest._hero_hp(who) < before, global_position)
		burst(global_position)


func _show_whirl(delta: float) -> void:
	# From 0 up or down, never 0 itself: the sign is the way it turns.
	ShaderParams.set_param(_whirl, &"turn", (_age * whirl_speed + 0.01) * whirl_way)
	ShaderParams.set_param(_core, &"turn", _age * whirl_speed * 0.6 * whirl_way)
	# It rolls unevenly, and is drawn out along its way.
	_core.rotation = Vector3(sin(_age * 3.1) * 0.5, _age * 2.2 * whirl_way, cos(_age * 2.3) * 0.5)
	_shade.global_position.y = 0.06
	for i in STRAYS:
		var share := fposmod(_age * 1.15 + i * 0.37, 1.0)
		var out := sin(share * PI) * STRAY_REACH
		var angle := i * 2.4 + _age * 2.6 * whirl_way
		var way := Vector3(cos(angle), sin(i * 1.7 + _age) * 0.6, sin(angle)).normalized()
		var up := (way if share < 0.5 else -way)
		var side := up.cross(Vector3(0.3, 1.0, 0.2)).normalized()
		var size := 0.34 * sin(share * PI)
		_strays.multimesh.set_instance_transform(i, Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3.ONE * maxf(size, 0.01)), way * (0.35 + out)))
	if not is_hunting():
		return
	_trail.follow(global_position, delta)
	_smoke_in -= delta
	if _smoke_in <= 0.0:
		_smoke_in = 0.16
		BloodSpray.throw(get_parent(), BloodSpray.Kind.MIST, global_position - _way * 0.5, -_way, 1, _look, 0.6, 20.0, 0.1)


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


## It comes apart as a splash, and the splash sets hard before it has fallen.
func burst(where: Vector3) -> void:
	CoopMode.repeat(self, &"burst", [where])
	global_position = where
	var world := get_parent()
	var at := global_position * Vector3(1.0, 0.0, 1.0)
	BloodSpikes.crown(world, at, _radius * 1.7, _look, 1.15, 9)
	BloodSplash.burst(world, global_position, _radius * 2.7, _look)
	BloodSplash.crown(world, at, _radius * 3.2, _look, 0.6)
	BloodWave.run(world, at, BloodWave.Kind.THORN, _radius * 2.4, 0.3, _look)
	BloodSpray.throw(world, BloodSpray.Kind.MIST, at + Vector3.UP * 0.5, Vector3.UP, 3, _look, 1.6, 80.0, 0.4)
	AbyssFlash.light(world, at + Vector3.UP * 1.2, _look, 6.0, 2.4, 0.26)
	BloodSpray.throw(world, BloodSpray.Kind.DROP, global_position, _way + Vector3.UP, 12, _look, 7.0, 65.0, 0.3)
	BloodSpray.throw(world, BloodSpray.Kind.CLOT, global_position, Vector3.UP, 8, _look, 7.5, 80.0, 0.3)
	BloodPuddle.lay(world, at, _radius * 1.5, _look, 1.5)
	if is_instance_valid(_priest):
		_priest.sound(&"orb_burst", at)
	queue_free()
