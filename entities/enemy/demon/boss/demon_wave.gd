class_name DemonWave
extends Node3D
## A blade of force that runs over the ground: it hits each body it passes once and is gone at the end of its way.
## Where it hits and where it ends it breaks up in a small impact.

## Metres before the end it starts to thin out.
const THIN_OUT := 1.5
const HIT_STRENGTH := 0.6
const END_STRENGTH := 0.4

var _way := Vector3.FORWARD
var _speed := 0.0
var _left := 0.0
var _radius := 1.0
var _strike: DemonStrike
var _look: DemonFxLook
var _run := 0.0

@onready var _crescent := %Crescent as MeshInstance3D


## Sent from a point along way, length metres far; radius is half its width. fx colours it, drawn from look when
## there is none.
func send(from: Vector3, way: Vector3, speed: float, length: float, radius: float, strike: DemonStrike, look: Material,
		fx: DemonFxLook = null) -> void:
	global_position = Vector3(from.x, 0.0, from.z)
	rotation.y = atan2(way.x, way.z)
	_way = way
	_speed = speed
	_left = length
	_radius = radius
	_strike = strike
	scale = Vector3.ONE * radius
	_look = fx if fx != null else DemonFxLook.of_material(look)
	_look.paint(_crescent)


func _physics_process(delta: float) -> void:
	if _strike == null:
		return
	delta *= TimeManager.arena_scale_for(self)
	var step := minf(_speed * delta, _left)
	global_position += _way * step
	_left -= step
	_run += step
	ShaderParams.set_param(_crescent, &"run", _run)
	ShaderParams.set_param(_crescent, &"fade", clampf(_left / THIN_OUT, 0.2, 1.0))
	var struck := _strike.land_in(get_tree(), DemonArea.circle(global_position, _radius))
	_strike.spared.append_array(struck)
	if not struck.is_empty():
		_break_up(HIT_STRENGTH)
	if _left <= 0.0:
		if struck.is_empty():
			_break_up(END_STRENGTH)
		queue_free()


func _break_up(strength: float) -> void:
	DemonImpact.play(get_parent(), DemonArea.circle(global_position, _radius), _look, strength)
