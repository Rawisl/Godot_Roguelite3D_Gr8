extends MeshInstance3D
## A stone pillar on its way down: it tips over its foot faster and faster, strikes the ground with dust and stones, lies
## for a moment and sinks. Only a picture. Runs on arena time.

const FALL_TIME := 0.85
const LIES_FOR := 1.6
const SINK_TIME := 0.7
const SINK_DEPTH := 2.2
## Degrees it tips by: it comes to lie on its own side.
const TIPS_TO := 86.0
## Metres from its foot the ground is struck along.
const LENGTH := 4.6
## Metres up it breaks, over its stump.
const BREAK_AT := 0.5

var _place := Transform3D.IDENTITY
var _way := Vector3.FORWARD
var _look: DemonFxLook
var _age := 0.0
var _is_down := false


func start(model: Mesh, stone: Material, place: Transform3D, way: Vector3, look: DemonFxLook) -> void:
	name = "PillarFall"
	mesh = model
	material_override = stone
	_place = place
	_look = look
	way = (way * Vector3(1.0, 0.0, 1.0))
	_way = way.normalized() if way.length_squared() > 0.01 else Vector3.FORWARD
	global_transform = place
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, place.origin + Vector3.UP * 1.2, _way + Vector3.UP * 0.4, 14, look, 8.0, 50.0, 0.6)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, place.origin + Vector3.UP * 0.8, Vector3.UP, 8, look, 3.0, 80.0, 0.8)


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	var share := clampf(_age / FALL_TIME, 0.0, 1.0)
	var foot := _place.origin + Vector3.UP * BREAK_AT + _way * 0.6
	var turn := Basis(Vector3.UP.cross(_way).normalized(), deg_to_rad(TIPS_TO) * pow(share, 2.4))
	var sunk := smoothstep(0.0, 1.0, (_age - FALL_TIME - LIES_FOR) / SINK_TIME) * SINK_DEPTH
	global_transform = Transform3D(turn * _place.basis, foot + turn * (_place.origin - foot) + Vector3.DOWN * sunk)
	if share >= 1.0 and not _is_down:
		_is_down = true
		_strike_ground()
	if _age >= FALL_TIME + LIES_FOR + SINK_TIME:
		queue_free()


func _strike_ground() -> void:
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	var side := _way.cross(Vector3.UP)
	for i in 10:
		points.append(_place.origin + _way * (1.0 + LENGTH * i / 9.0) + Vector3.UP * 0.2)
		ways.append(side * (1.0 if i % 2 == 0 else -1.0) + Vector3.UP * 0.4)
	AbyssSparks.throw_from(get_parent(), AbyssSparks.Kind.SMOKE, points, ways, 16, _look, 4.0, 40.0)
	AbyssSparks.throw_from(get_parent(), AbyssSparks.Kind.CHIP, points, ways, 16, _look, 7.0, 45.0)
