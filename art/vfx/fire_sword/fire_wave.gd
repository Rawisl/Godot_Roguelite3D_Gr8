class_name FireWave
extends SwordSlam
## The great cuts the last blow of the fire sword sends out where the blade hits the ground: tall edges of
## fire stand on their tips and race ahead, fanned out from that one spot, throwing a dense spray of sparks. The
## ground they pass burns on behind them (FireGround, laid by BurningGround, which deals the damage).
## They fly on after the commander has stopped, thin and go out at the far end. A MultiMesh draws them all in one go.

## Seconds it flies at the plain attack speed.
@export var fly_time := 0.7
## The edge's height, how far it leans back and how far its strands reach behind it, in metres.
@export var height := 5.2
@export var lean := 2.7
@export var body_length := 3.2
## Metres across the light on the ground at its tip.
@export var pool_size := 2.0
## Turns of the sheets the edge is made of round its tip, in degrees, the middle one first.
@export var sheets: PackedFloat32Array = [0.0, 9.0, -9.0, 22.0, -22.0]
## Metres behind the edge that throw sparks.
@export var spark_length := 3.0
## The edge grows to its size over this share of the flight.
@export var grow_share := 0.14

const GROUND_LIFT := 0.07
## Metres the edge's sheets reach past it, for the glow at its tip.
const MARGIN := 1.1

var _age := -1.0
var _rate := 1.0
var _distance := 9.0
## Metres the edges have come.
var _come := 0.0
## The ways they go, in radians round the one straight ahead.
var _turns := PackedFloat32Array([0.0])

@onready var _edge := $Edge as MultiMeshInstance3D
@onready var _bits := $Bits as GPUParticles3D


func _ready() -> void:
	super()
	top_level = true
	_edge.multimesh = SwordFxPart.many(_edge_mesh())
	ShaderParams.set_param(_edge, &"arc_height", height)
	ShaderParams.set_param(_edge, &"arc_length", lean)
	ShaderParams.set_param(_edge, &"body_length", body_length)
	ShaderParams.set_param(_edge, &"pool_size", pool_size)
	hide()


func is_playing() -> bool:
	return _age >= 0.0


## The ways the next cuts go, in radians round the one straight ahead.
func set_turns(turns: PackedFloat32Array) -> void:
	_turns = turns


## Leaves from the point on the ground the blade hit and flies distance metres along way. rate is the attack
## speed against the plain one.
func launch(from: Vector3, way: Vector3, distance: float, rate: float) -> void:
	var flat := Vector3(way.x, 0.0, way.z).normalized()
	if flat.is_zero_approx():
		return
	global_transform = Transform3D(Basis(Vector3.UP.cross(flat), Vector3.UP, flat), from)
	_age = 0.0
	_rate = maxf(rate, 0.1)
	_distance = distance
	_edge.multimesh.instance_count = _turns.size()
	SwordFxPart.fan_out(_bits, _turns)
	ShaderParams.set_param(_edge, &"seed", randf())
	show()
	_thin_out()
	_bits.restart()
	_bits.emitting = ParticleBudget.has_room(get_tree(), roundi(_bits.amount * _bits.amount_ratio), true)
	_show_age(0.0)


## Where the tip of the middle edge is, in the world.
func front() -> Vector3:
	return global_transform * Vector3(0.0, 0.0, _come)


func _process(delta: float) -> void:
	super(delta)
	if _age < 0.0:
		return
	_age += delta * _rate
	if _age >= fly_time + _bits.lifetime:
		_age = -1.0
		hide()
		return
	_show_age(delta)


func _show_age(delta: float) -> void:
	var t := clampf(_age / fly_time, 0.0, 1.0)
	var before := _come
	_come = _distance * BurningGround.spread(t)
	_edge.visible = t < 1.0
	var grown := lerpf(0.5, 1.0, smoothstep(0.0, grow_share, t))
	for i in _turns.size():
		var turn := Basis(Vector3.UP, _turns[i])
		_edge.multimesh.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * grown), turn * Vector3(0.0, 0.0, _come)))
	ShaderParams.set_param(_edge, &"age", t)
	if t >= 1.0:
		_bits.emitting = false
	elif delta > 0.0:
		_set_motion(_bits, &"from_point", Vector3(0.0, 0.06, maxf(_come - spark_length, 0.0)))
		_set_motion(_bits, &"to_point", Vector3(0.0, 0.1, _come))
		_set_motion(_bits, &"push", global_basis.z * (_come - before) / delta * 0.22)


func _edge_mesh() -> ArrayMesh:
	var sheet := MeshRows.new()
	for i in sheets.size():
		var back := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(sheets[i]))
		var far := lean + body_length
		sheet.quad([back * -MARGIN, back * far, back * -MARGIN + Vector3.UP * height, back * far + Vector3.UP * height],
				[Vector2(-MARGIN, 0.0), Vector2(far, 0.0), Vector2(-MARGIN, height), Vector2(far, height)], Vector2(0.0, i))
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
	corners.assign(corners.map(func(c: Vector2) -> Vector2: return c * pool_size))
	sheet.quad(corners.map(func(c: Vector2) -> Vector3: return Vector3(c.x, GROUND_LIFT, c.y)), corners, Vector2(1.0, 0.0))
	return sheet.done()
