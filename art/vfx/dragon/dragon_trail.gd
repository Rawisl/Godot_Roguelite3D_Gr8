class_name DragonTrail
extends MeshInstance3D
## One unbroken burning trail on the ground, laid as the Black Dragon breathes its way along: red where the fire is about
## to come, alight behind it, burning out from its oldest end. Its flames stand all along it. The hurt is done by the
## unseen pools under it. A telegraph as much as a picture, so it is never left out. Runs on arena time.

const LOOK := preload("res://art/materials/dragon_trail.tres")
const BLAZE := preload("res://art/materials/dragon_blaze.tres")
const LIFT := 0.06
## Metres from one bend of it to the next, and the most of them.
const STEP := 0.4
const MOST := 160
const FLAMES := 60

## [where, side to its left, second the fire gets there, metres along].
var _bends: Array[Array] = []
var _warned := 0.4
var _lies := 3.0
var _wide := 3.0
var _clock := 0.0
var _closed := false
var _next_flame := 0
var _ends_of_flames := PackedFloat32Array()
var _look: DemonFxLook
var _flames := MultiMeshInstance3D.new()
var _sheet := ArrayMesh.new()


## wide in metres; warned is how long it is red before it burns, lies how long it burns.
static func start(parent: Node, wide: float, warned: float, lies: float, look: DemonFxLook) -> DragonTrail:
	CoopMode.echo(&"dragon_trail", &"start", [parent, wide, warned, lies, look])
	var trail := DragonTrail.new()
	trail.name = "Trail"
	trail._wide = wide
	trail._warned = warned
	trail._lies = lies
	trail._look = look
	parent.add_child(trail)
	trail.global_transform = Transform3D(Basis.IDENTITY, Vector3.UP * LIFT)
	CoopMode.track(trail)
	return trail


func _ready() -> void:
	mesh = _sheet
	material_override = LOOK
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 30.0
	add_to_group(DarkVeil.SHOWN_GROUP)
	add_child(_flames)
	DragonFlame.fill(_flames, FLAMES, BLAZE)
	_flames.extra_cull_margin = 60.0
	_look.paint(_flames)
	_ends_of_flames.resize(FLAMES)
	for i in FLAMES:
		_flames.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.DOWN * 5.0))
	for pair: Array in [[&"warned", _warned], [&"lies", _lies], [&"wide", _wide]]:
		ShaderParams.set_param(self, pair[0], pair[1])


## The fire will be at this point when the red has run out.
func lead_to(at: Vector3) -> void:
	CoopMode.refine(self, &"lead_to", [at])
	var spot := at * Vector3(1.0, 0.0, 1.0)
	if _bends.is_empty():
		_bends.append([spot, Vector3.RIGHT, _clock + _warned, 0.0])
		return
	var last: Array = _bends[-1]
	var way := spot - (last[0] as Vector3)
	if way.length() < STEP:
		return
	var side := way.normalized().cross(Vector3.UP)
	# A corner is turned over a few bends, so the two sides never cross.
	side = side if _bends.size() == 1 else (last[1] as Vector3).slerp(side, 0.45).normalized()
	if _bends.size() == 1:
		last[1] = side
	_bends.append([spot, side, _clock + _warned, (last[3] as float) + way.length()])
	if _bends.size() > MOST:
		_bends.pop_front()
	_light(spot, side)


## Where the fire is this moment.
func fire_at() -> Vector3:
	for i in range(_bends.size() - 1, -1, -1):
		if _bends[i][2] <= _clock:
			if i == _bends.size() - 1:
				return _bends[i][0]
			var share := inverse_lerp(_bends[i][2], _bends[i + 1][2], _clock)
			return (_bends[i][0] as Vector3).lerp(_bends[i + 1][0], share)
	return _bends[0][0] if not _bends.is_empty() else Vector3.INF


## Nothing more is added; it burns out and is gone.
func close() -> void:
	CoopMode.refine(self, &"close", [])
	_closed = true
	# What was still red never burns.
	_bends = _bends.filter(func(bend: Array) -> bool: return bend[2] <= _clock)


## Put out before its time.
func put_out() -> void:
	CoopMode.refine(self, &"put_out", [])
	close()
	_lies = 0.0
	queue_free()


func _light(spot: Vector3, side: Vector3) -> void:
	for i in 2:
		var tall := randf_range(1.1, 2.4)
		DragonFlame.put(_flames, _next_flame, spot + side * randf_range(-0.42, 0.42) * _wide, (Vector3.UP + side * randf_range(-0.2, 0.2)).normalized(), tall,
				tall * randf_range(0.55, 0.85), 1.0 if _next_flame % 6 == 0 else 0.0, randf(), randf_range(0.7, 1.15))
		_ends_of_flames[_next_flame] = _clock + _warned
		_next_flame = (_next_flame + 1) % FLAMES


func _process(delta: float) -> void:
	_clock += delta * TimeManager.arena_scale_for(self)
	while not _bends.is_empty() and _bends[0][2] + _lies < _clock:
		_bends.pop_front()
	if _bends.is_empty() and _closed:
		queue_free()
		return
	ShaderParams.set_param(self, &"clock", _clock)
	ShaderParams.set_param(_flames, &"clock", _clock)
	_flicker()
	_draw_sheet()


## Flames come up with the fire and go down before the ground is cold.
func _flicker() -> void:
	for i in FLAMES:
		var age := _clock - _ends_of_flames[i]
		var now := _flames.multimesh.get_instance_custom_data(i)
		var burns := age > 0.0 and age < _lies - 0.5 and _ends_of_flames[i] > 0.0
		var pace := absf(now.a)
		# Out of its time a flame stands at the end of its round, where nothing of it is seen.
		var wanted := Color(now.r, now.g, now.b, pace if burns else 0.0)
		if (now.a > 0.0) != burns:
			if burns:
				wanted.a = randf_range(0.7, 1.15)
				wanted.b = fposmod(-_clock * wanted.a, 1.0)
			else:
				wanted.b = 0.999
			_flames.multimesh.set_instance_custom_data(i, wanted)


func _draw_sheet() -> void:
	_sheet.clear_surfaces()
	if _bends.size() < 2:
		return
	var points := PackedVector3Array()
	var places := PackedVector2Array()
	var times := PackedVector2Array()
	var last := _bends.size() - 1
	for i in last + 1:
		var bend := _bends[i]
		# It runs out to a round end in front and behind.
		var end := minf(minf(i, last - i) * STEP / (_wide * 0.5), 1.0)
		var half: float = _wide * 0.5 * maxf(sqrt(1.0 - (1.0 - end) * (1.0 - end)), 0.08)
		for edge: float in [1.0, -1.0]:
			points.append((bend[0] as Vector3) + (bend[1] as Vector3) * half * edge)
			places.append(Vector2(bend[3], 0.5 - 0.5 * edge))
			times.append(Vector2(bend[2], 0.0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = places
	arrays[Mesh.ARRAY_TEX_UV2] = times
	_sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
