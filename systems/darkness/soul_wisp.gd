class_name SoulWisp
extends Node3D
## One soul on its way from the commander to a lamp or to the rubble of a tower: a little flame that flies over in an arc,
## two smaller ones after it. Only a picture: the fire is given as it sets out. What it flies to flares as it lands.

const FLAME := preload("res://art/materials/dark_point_lamp_flame.tres")
const FLAME_SIZE := Vector2(1.2, 1.44)
## Sizes of the flame and of the two behind it, and how far behind they are, in seconds.
const SIZES: Array[float] = [0.62, 0.42, 0.26]
const BEHIND := 0.045
## Seconds of a flight: the least, and more for every metre.
const LEAST_SECONDS := 0.24
const METRE_SECONDS := 0.018
## Metres the arc rises, for every metre of the way.
const RISE := 0.16

static var _quad: QuadMesh

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _side := Vector3.ZERO
var _age := 0.0
var _seconds := 1.0
var _look: DemonFxLook
var _landed := Callable()
var _flames: Array[MeshInstance3D] = []


## landed is called as it arrives.
static func fly(level: Node, from: Vector3, to: Vector3, look: DemonFxLook, landed: Callable) -> SoulWisp:
	CoopMode.echo(&"soul_wisp", &"fly", [level, from, to, look, landed])
	var wisp := SoulWisp.new()
	wisp._from = from
	wisp._to = to
	wisp._look = look
	wisp._landed = landed
	var way := to - from
	wisp._seconds = LEAST_SECONDS + way.length() * METRE_SECONDS
	# No two take quite the same way.
	wisp._side = way.cross(Vector3.UP).normalized() * randf_range(-0.12, 0.12) * way.length()
	level.add_child(wisp)
	return wisp


func _ready() -> void:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = FLAME_SIZE
	for size in SIZES:
		var flame := MeshInstance3D.new()
		flame.mesh = _quad
		flame.material_override = FLAME
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.scale = Vector3.ONE * size
		add_child(flame)
		_flames.append(flame)
	_place()


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age < _seconds:
		_place()
		return
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.MOTE, _to, Vector3.UP, 4, _look, 2.5, 70.0, 0.2)
	if _landed.is_valid():
		_landed.call()
	queue_free()


func _place() -> void:
	for i in _flames.size():
		var share := clampf((_age - BEHIND * i) / _seconds, 0.0, 1.0)
		share = share * share * (3.0 - 2.0 * share)
		var arc := 4.0 * share * (1.0 - share)
		_flames[i].global_position = _from.lerp(_to, share) + (Vector3.UP * RISE * _from.distance_to(_to) + _side) * arc
