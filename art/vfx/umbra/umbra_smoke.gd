class_name UmbraSmoke
extends MultiMeshInstance3D
## Smoke made of shadow: soft torn puffs that give the hard shapes of the dragon's effects a body and hide where they begin
## and end. They burst out of a place, roll out over the ground, follow a line, run into a point, or keep coming off a part of
## a body. One mesh drawn many times. Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/umbra_smoke.tres")
const TINY := 0.001

var _spots: Array[Vector3] = []
var _pushes: Array[Vector3] = []
var _sizes: Array[float] = []
var _seeds: Array[float] = []
## Seconds after the start a puff is born.
var _births: Array[float] = []
var _life := 1.0
var _heat := 0.0
var _thick := 1.0
## How much larger a puff is by the end.
var _swells := 1.7
## How soon it stops, as a share of its speed lost in a second.
var _drag := 3.0
var _rise := 0.4
var _age := 0.0
## A stream: where its puffs come from, how they are thrown, and whether more are to come.
var _sources: Array[Node3D] = []
var _throw := Vector3.ZERO
var _loose := 0.4
var _runs := false
## Puffs that run into a point: where that is.
var _goal := Vector3.INF

static var _quad: QuadMesh


## A puff of count round a point, thrown by push and up to spray metres a second any other way.
static func puff(parent: Node, at: Vector3, count: int, radius: float, size: float, look: DemonFxLook, push := Vector3.UP * 1.4,
		life: float = 0.9, spray: float = 1.2, heat: float = 0.0) -> UmbraSmoke:
	CoopMode.echo(&"umbra_smoke", &"puff", [parent, at, count, radius, size, look, push, life, spray, heat])
	var smoke := _make(parent, count, size, life, look)
	smoke._heat = heat
	for i in count:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + randf()) / count)
		smoke._spots.append(at + out * radius * sqrt(randf()) + Vector3.UP * randf() * size * 0.3)
		smoke._pushes.append(push * randf_range(0.6, 1.2) + out * spray * randf_range(0.4, 1.0))
		smoke._births.append(randf() * life * 0.12)
	var made := smoke._begin(look)
	CoopMode.track(made)
	return made


## A roll of smoke that runs out over the ground to reach metres in seconds.
static func roll(parent: Node, at: Vector3, reach: float, look: DemonFxLook, seconds: float = 0.5, size: float = 1.5, count: int = 0, heat: float = 0.0) -> UmbraSmoke:
	CoopMode.echo(&"umbra_smoke", &"roll", [parent, at, reach, look, seconds, size, count, heat])
	var many := count if count > 0 else clampi(roundi(reach * 3.2), 9, 26)
	var smoke := _make(parent, many, size, seconds * 1.7, look)
	smoke._heat = heat
	smoke._drag = 2.2 / maxf(seconds, 0.05)
	smoke._rise = 0.25
	for i in many:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + randf() * 0.7) / many)
		smoke._spots.append(at * Vector3(1.0, 0.0, 1.0) + out * reach * 0.12 + Vector3.UP * size * randf_range(0.22, 0.4))
		smoke._pushes.append(out * reach * 0.88 * smoke._drag * randf_range(0.85, 1.05))
		smoke._births.append(randf() * 0.05)
	return smoke._begin(look)


## Left along a line one after the other as something runs down it in seconds.
static func along(parent: Node, from: Vector3, way: Vector3, length: float, width: float, count: int, size: float, look: DemonFxLook,
		seconds: float, life: float = 0.9, push := Vector3.UP * 0.7, heat: float = 0.0) -> UmbraSmoke:
	CoopMode.echo(&"umbra_smoke", &"along", [parent, from, way, length, width, count, size, look, seconds, life, push, heat])
	var smoke := _make(parent, count, size, life, look)
	smoke._heat = heat
	var side := way.cross(Vector3.UP)
	for i in count:
		var share := (i + randf() * 0.8) / count
		smoke._spots.append(from + way * length * share + side * randf_range(-0.5, 0.5) * width + Vector3.UP * size * randf_range(0.1, 0.35))
		smoke._pushes.append(push * randf_range(0.5, 1.2) + side * randf_range(-0.8, 0.8))
		smoke._births.append(seconds * share)
	var made := smoke._begin(look)
	CoopMode.track(made)
	return made


## Drawn in from radius metres round a point, thicker and faster toward the end of seconds.
static func pull_in(parent: Node, at: Vector3, radius: float, seconds: float, count: int, size: float, look: DemonFxLook, heat: float = 0.0) -> UmbraSmoke:
	CoopMode.echo(&"umbra_smoke", &"pull_in", [parent, at, radius, seconds, count, size, look, heat])
	var smoke := _make(parent, count, size, maxf(seconds * 0.55, 0.2), look)
	smoke._heat = heat
	smoke._goal = at
	smoke._swells = 0.45
	for i in count:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * randf()) * radius * randf_range(0.7, 1.0)
		smoke._spots.append(at + out + Vector3.UP * randf_range(-0.2, 0.5) * radius * 0.5)
		smoke._pushes.append(Vector3.ZERO)
		smoke._births.append(seconds * 0.45 * i / count)
	var made := smoke._begin(look)
	CoopMode.track(made)
	return made


## Keeps coming off parts of a body, left behind where it was born; stop() ends it. throw is in the world.
static func stream(parent: Node, sources: Array[Node3D], count: int, size: float, look: DemonFxLook, throw: Vector3, life: float = 1.1,
		loose: float = 0.4, thick: float = 1.0, heat: float = 0.0) -> UmbraSmoke:
	CoopMode.echo(&"umbra_smoke", &"stream", [parent, sources, count, size, look, throw, life, loose, thick, heat])
	var smoke := _make(parent, count, size, life, look)
	smoke._sources = sources
	smoke._throw = throw
	smoke._loose = loose
	smoke._thick = thick
	smoke._heat = heat
	smoke._runs = true
	for i in count:
		smoke._spots.append(Vector3.ZERO)
		smoke._pushes.append(Vector3.ZERO)
		smoke._births.append(life * i / count)
	smoke._begin(look)
	CoopMode.track(smoke)
	return smoke


static func _make(parent: Node, count: int, size: float, life: float, look: DemonFxLook) -> UmbraSmoke:
	var smoke := UmbraSmoke.new()
	smoke.name = "Smoke"
	smoke._life = life
	for i in count:
		smoke._sizes.append(size * randf_range(0.7, 1.3))
		smoke._seeds.append(randf())
	parent.add_child(smoke)
	smoke.material_override = LOOK
	look.paint(smoke)
	return smoke


func _begin(_look: DemonFxLook) -> UmbraSmoke:
	if _quad == null:
		_quad = QuadMesh.new()
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _quad
	multimesh.instance_count = _spots.size()
	custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	_show()
	return self


## A stream turns to another way, from now on.
func aim(throw: Vector3) -> void:
	CoopMode.refine(self, &"aim", [throw])
	_throw = throw


## Nothing new comes; what is in the air goes out.
func stop() -> void:
	CoopMode.refine(self, &"stop", [])
	_runs = false


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	var alive := _runs
	for i in _spots.size():
		if _runs and _age - _births[i] >= _life:
			_births[i] += _life * maxf(1.0, floorf((_age - _births[i]) / _life))
			_bear(i)
		elif not _sources.is_empty() and _pushes[i] == Vector3.ZERO and _age >= _births[i]:
			_bear(i)
		alive = alive or _age - _births[i] < _life
	if not alive:
		queue_free()
		return
	_show()


func _bear(i: int) -> void:
	var source := _sources[i % _sources.size()] if not _sources.is_empty() else null
	if not is_instance_valid(source) or not source.is_inside_tree():
		_runs = false
		return
	var off := Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 1.0), randf_range(-1.0, 1.0)) * _loose
	_spots[i] = source.global_position + off
	_pushes[i] = _throw * randf_range(0.6, 1.3) + off * 0.6 + Vector3.UP * 0.01


func _show() -> void:
	for i in _spots.size():
		var age := _age - _births[i]
		if age < 0.0 or age >= _life or (not _sources.is_empty() and _pushes[i] == Vector3.ZERO):
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * TINY), Vector3.DOWN * 50.0))
			continue
		var share := age / _life
		var at := _spots[i]
		if _goal.is_finite():
			at = _goal + (_spots[i] - _goal).rotated(Vector3.UP, share * share * 2.4) * (1.0 - share * share)
		else:
			at += _pushes[i] * (1.0 - exp(-_drag * age)) / _drag + Vector3.UP * _rise * age * age
		var size := _sizes[i] * lerpf(0.6, _swells, sqrt(share))
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), at))
		multimesh.set_instance_custom_data(i, Color(share if not _goal.is_finite() else share * 0.55, _seeds[i], _heat, _thick))
