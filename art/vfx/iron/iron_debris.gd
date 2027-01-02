class_name IronDebris
extends Node3D
## Iron that flies: links of a chain that broke and splinters off it. Each goes its own way, spins, trails sparks while it
## is hot, strikes the ground, bounces off it and lies there until it sinks. No bodies. Runs on arena time.

## A piece struck the ground, that fast.
signal clattered(at: Vector3, speed: float)

const LINK_LOOK := preload("res://art/materials/chained_dragon_links.tres")
const TRAIL_LOOK := preload("res://art/materials/iron_streak.tres")
const MOST := 40
const PULL := 17.0
const FLOOR := 0.1
const BOUNCE := Vector2(0.55, 0.38)
const SINK := 0.35

var _worn: Material
var _pieces: MultiMeshInstance3D
var _trails: MultiMeshInstance3D
var _at := PackedVector3Array()
var _speed := PackedVector3Array()
var _axis := PackedVector3Array()
var _spin := PackedFloat32Array()
var _turned := PackedFloat32Array()
var _size := PackedFloat32Array()
var _wait := PackedFloat32Array()
var _hits := PackedInt32Array()
var _age := 0.0
var _life := 1.6
var _hot := 1.0
var _hot_time := 0.8


## Pieces of mesh from each spot, thrown with push and up to spray metres a second each its own way. In clusters they come
## off one cluster after the other, lag seconds apart.
static func fling(parent: Node, spots: Array[Vector3], piece: Mesh, look: Material, push: Vector3, spray: float, size: float = 1.0,
		clusters: int = 1, lag: float = 0.06, heat: float = 1.0) -> IronDebris:
	CoopMode.echo(&"iron_debris", &"fling", [parent, spots, piece, look, push, spray, size, clusters, lag, heat])
	var debris := AbyssPool.take(parent, IronDebris) as IronDebris
	debris._build()
	debris._start(spots, push, spray, size, clusters, lag)
	debris._pieces.multimesh.mesh = piece
	if debris._worn != look:
		debris._worn = look
		debris._pieces.remove_meta(ShaderParams.OWNED_META)
		debris._pieces.material_override = look
	debris._hot = heat
	debris._show()
	return debris


func _build() -> void:
	if _pieces != null:
		return
	name = "Debris"
	top_level = true
	_pieces = _many(IronShapes.link(), LINK_LOOK)
	_trails = _many(IronShapes.shard(), TRAIL_LOOK)
	(preload("res://art/vfx/demon/looks/chain.tres") as DemonFxLook).paint(_trails)


func _many(piece: Mesh, look: Material) -> MultiMeshInstance3D:
	var many := MultiMeshInstance3D.new()
	many.multimesh = MultiMesh.new()
	many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	many.multimesh.mesh = piece
	many.multimesh.instance_count = MOST
	many.material_override = look
	many.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	many.extra_cull_margin = 16.0
	add_child(many)
	return many


func _start(spots: Array[Vector3], push: Vector3, spray: float, size: float, clusters: int, lag: float) -> void:
	_age = 0.0
	for list: Variant in [_at, _speed, _axis, _spin, _turned, _size, _wait, _hits]:
		list.clear()
	var count := mini(spots.size(), MOST)
	var middle := Vector3.ZERO
	for spot in spots:
		middle += spot / maxf(spots.size(), 1.0)
	for i in count:
		var cluster := i % clusters
		# Each cluster has a way of its own, and each piece its own round that.
		var out := (spots[i] - middle) * Vector3(1.0, 0.0, 1.0)
		var way := out.normalized() if out.length_squared() > 0.04 else Vector3.BACK.rotated(Vector3.UP, TAU * (cluster + randf()) / clusters)
		way = way.rotated(Vector3.UP, randf_range(-0.9, 0.9))
		_at.append(spots[i])
		_speed.append(push * randf_range(0.6, 1.25) + (way * randf_range(0.35, 1.0) + Vector3.UP * randf() * 0.7) * spray)
		_axis.append(Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4), randf_range(-1.0, 1.0)).normalized())
		_spin.append(randf_range(9.0, 22.0))
		_turned.append(randf() * TAU)
		_size.append(size * randf_range(0.8, 1.35))
		_wait.append(cluster * lag + randf() * 0.02)
		_hits.append(0)
	_life = 1.5 + clusters * lag
	_pieces.multimesh.visible_instance_count = count
	_trails.multimesh.visible_instance_count = count


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _age >= _life:
		for connection in clattered.get_connections():
			clattered.disconnect(connection.callable)
		AbyssPool.give_back(self)
		return
	for i in _at.size():
		_fly(i, delta)
	_show()


func _fly(i: int, delta: float) -> void:
	if _age < _wait[i] or _hits[i] > 2:
		return
	var speed := _speed[i] + Vector3.DOWN * PULL * delta
	var at := _at[i] + speed * delta
	_turned[i] += _spin[i] * delta
	if at.y < FLOOR and speed.y < 0.0:
		at.y = FLOOR
		_hits[i] += 1
		if _hits[i] == 1:
			clattered.emit(at, -speed.y)
		speed = Vector3(speed.x * BOUNCE.x, -speed.y * BOUNCE.y, speed.z * BOUNCE.x)
		_spin[i] *= -0.6
		if _hits[i] > 2:
			speed = Vector3.ZERO
	_at[i] = at
	_speed[i] = speed


func _show() -> void:
	global_transform = Transform3D.IDENTITY
	var heat := _hot * clampf(1.0 - _age / _hot_time, 0.0, 1.0)
	ShaderParams.set_param(_pieces, &"heat", heat)
	var sunk := clampf((_age - _life + SINK) / SINK, 0.0, 1.0)
	for i in _at.size():
		var off := _age < _wait[i]
		var size := 0.001 if off else _size[i]
		# At rest it lies flat.
		var turn := Basis(_axis[i], _turned[i]) if _hits[i] <= 2 else Basis(Vector3.UP, _turned[i])
		_pieces.multimesh.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * size), _at[i] + Vector3.DOWN * sunk * 0.4))
		var fast := _speed[i].length()
		var trail := 0.0 if off or _hits[i] > 0 else heat * clampf(fast / 9.0, 0.0, 1.0)
		if trail < 0.05:
			_trails.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), _at[i] + Vector3.DOWN * 2.0))
			continue
		var along := _speed[i] / fast
		var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
		var long := 1.5 * trail * _size[i]
		_trails.multimesh.set_instance_transform(i, Transform3D(Basis(side * 0.5 * _size[i], along.cross(side) * 0.5 * _size[i], along * long), _at[i] - along * long * 0.55))
