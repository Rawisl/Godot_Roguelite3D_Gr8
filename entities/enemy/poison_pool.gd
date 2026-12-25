class_name PoisonPool
extends Node3D

## Poison left on the floor by the centipede's spit: a flat disc that spreads out, hurts the commander
## and structures standing in it every tick, and fades away. It lives in the world, not under the
## boss, so it stays when the boss dies; it then fades at once and stops hurting.
## The disc's radius is in metres and does not follow the boss's model scale; the node stays at
## scale 1, so the mesh and the hit volume are one shape. Each tick asks the physics space what the
## disc touches (the commander's hurt box, structure bodies).

const HIT_MASK: int = HitboxQuery.COMMANDER_HURT_LAYER | HitboxQuery.STRUCTURE_LAYER

const GROUP := &"poison_pool"

const SIZZLE := preload("res://audio/sfx/centipede/sizzle_loop.wav")

var _data: CentipedeBossData
var _hit_query: HitboxQuery
var _hit_shape: CylinderShape3D
var _source: Node3D
var _tick_damage: int = 0
var _age: float = 0.0
var _life_left: float = 0.0
var _tick_clock: float = 0.0
var _dying: bool = false
var _sizzle := AudioStreamPlayer.new()
var _bubbles: CPUParticles3D
## One pool of the trail a roll drags out of another: silent, few bubbles, starts no trail itself.
var trail := false

@onready var _mesh: PoisonPoolMesh = $Mesh


## Call before the pool is added to the tree.
func setup(source: Node3D, tick_damage: int, data: CentipedeBossData) -> void:
	_source = source
	_tick_damage = tick_damage
	_data = data
	_life_left = data.pool_lifetime
	_hit_shape = CylinderShape3D.new()
	_hit_shape.radius = data.pool_radius
	_hit_shape.height = data.pool_hit_height
	_hit_query = HitboxQuery.new(HIT_MASK)
	_hit_query.set_shape(_hit_shape)


## The sizzle player joins in _ready; a pool freed before that has to free it itself.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_sizzle) and _sizzle.get_parent() == null:
		_sizzle.free()


func _ready() -> void:
	if _data == null:
		return
	add_to_group(GROUP)
	_mesh.disc = true
	_mesh.length = _data.pool_radius
	var flair: Variant = _source.get(&"flair") if is_instance_valid(_source) else null
	if flair is CentipedeFlair:
		_bubbles = CentipedeFlair.dress_pool(self, _mesh, _data.pool_radius, flair.variant, trail)
	if trail:
		_update_look()
		return
	var sizzle := SIZZLE.duplicate() as AudioStreamWAV
	sizzle.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sizzle.loop_end = int(sizzle.get_length() * sizzle.mix_rate)
	_sizzle.stream = sizzle
	_sizzle.bus = &"SFX"
	add_child(_sizzle)
	_update_look()
	_sizzle.play()


func _physics_process(delta: float) -> void:
	if _data == null:
		return
	# Arena time: slow while the boss fight runs in the Hazard room.
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	_life_left -= delta
	if not _dying and not _source_alive():
		_dying = true
		_life_left = minf(_life_left, _data.pool_fade_time)
		if _bubbles != null:
			_bubbles.emitting = false
	if _life_left <= 0.0:
		queue_free()
		return
	_update_look()
	if _dying:
		return
	_tick_clock += delta
	while _tick_clock >= _data.pool_tick_interval:
		_tick_clock -= _data.pool_tick_interval
		_hurt_targets()


func _source_alive() -> bool:
	if not is_instance_valid(_source):
		return false
	return _source.get(&"is_dead") != true


func _update_look() -> void:
	var spread := 1.0
	if _data.pool_spread_time > 0.0:
		spread = ease(clampf(_age / _data.pool_spread_time, 0.0, 1.0), -2.0)
	var opacity := 1.0
	if _data.pool_fade_time > 0.0:
		opacity = clampf(_life_left / _data.pool_fade_time, 0.0, 1.0)
	ShaderParams.set_param(_mesh, &"spread", spread)
	ShaderParams.set_param(_mesh, &"opacity", opacity)
	_sizzle.volume_db = -15.0 + linear_to_db(maxf(0.001, opacity * spread))


func _hurt_targets() -> void:
	# A co-op client only shows it: the server's own pool burns.
	if not is_inside_tree() or CoopMode.is_client():
		return
	var center := global_position + Vector3.UP * (_hit_shape.height * 0.5)
	var touched := _hit_query.hit(get_world_3d().direct_space_state, Transform3D(Basis.IDENTITY, center))
	for target in touched:
		if not target.has_method(&"take_damage") or target.is_in_group(&"tower_wall") or not _can_hurt(target):
			continue
		_damage(target)


func _can_hurt(target: Node3D) -> bool:
	if not target.is_in_group(&"commander"):
		return true
	if _is_nearer_pool(target.global_position):
		return false
	return target.get(&"is_dodging") != true and target.get(&"is_dead") != true


## Game seconds until it is gone.
func time_left() -> float:
	return _life_left


## True for a place in the pool (or within margin of its edge), on the floor.
func covers(at: Vector3, margin := 0.0) -> bool:
	return Vector2(at.x - global_position.x, at.z - global_position.z).length() <= _data.pool_radius + margin


## Pools of one boss that overlap hurt the commander once: the one whose middle is nearest does it.
func _is_nearer_pool(at: Vector3) -> bool:
	var own := at.distance_squared_to(global_position)
	for other: PoisonPool in get_tree().get_nodes_in_group(GROUP):
		if other != self and other._source == _source and not other._dying and other.covers(at) \
				and at.distance_squared_to(other.global_position) < own:
			return true
	return false


func _damage(target: Node3D) -> void:
	var from: Node = _source if is_instance_valid(_source) else null
	var away := target.global_position - global_position
	away.y = 0.0
	var info := DamageInfo.outgoing(float(_tick_damage), 1.0, Enums.DamageType.MAGIC, from, 0.0, away.normalized(), true)
	target.take_damage(info)
	# Only the commander has this; structures just lose HP.
	if target.has_method(&"apply_slow_status"):
		target.apply_slow_status()

