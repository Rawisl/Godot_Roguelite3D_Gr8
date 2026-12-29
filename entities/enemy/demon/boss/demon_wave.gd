class_name DemonWave
extends Node3D
## A blade of force that runs over the ground: it hits each body it passes once and is gone at the end of its way.
## Where it hits and where it ends it breaks up in a small impact.

## Metres before the end it starts to thin out.
const THIN_OUT := 1.5
const HIT_STRENGTH := 0.6
const END_STRENGTH := 0.4
## Its picture grows this slowly along its way once it is wider than this.
const SHALLOWEST := 0.8
## Widest radius it breaks up over, where it hit.
const WIDEST_BREAK := 1.8

var _way := Vector3.FORWARD
var _speed := 0.0
var _left := 0.0
var _radius := 1.0
var _strike: DemonStrike
var _look: DemonFxLook
var _run := 0.0
var _depth := 0.0

@onready var _crescent := %Crescent as MeshInstance3D


## Sent from a point along way, length metres far; radius is half its width and depth the ground it covers along its
## way, twice the radius when 0. fx colours it, drawn from look when
## there is none.
func send(from: Vector3, way: Vector3, speed: float, length: float, radius: float, strike: DemonStrike, look: Material,
		fx: DemonFxLook = null, depth: float = 0.0) -> void:
	CoopMode.repeat(self, &"send", [from, way, speed, length, radius, strike, look, fx, depth])
	global_position = Vector3(from.x, 0.0, from.z)
	rotation.y = atan2(way.x, way.z)
	_way = way
	_speed = speed
	_left = length
	_radius = radius
	_depth = depth
	_strike = strike
	_strike.is_ranged = true
	# A wide blade is no deeper for it: its picture stays a crescent.
	scale = Vector3(radius, 1.0, minf(radius, SHALLOWEST + radius * 0.35))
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
	var struck := _strike.land_in(get_tree(), _ground())
	_strike.spared.append_array(struck)
	if not struck.is_empty():
		_break_up(struck[0].global_position, HIT_STRENGTH)
	if _left <= 0.0:
		if struck.is_empty():
			_break_up(global_position, END_STRENGTH)
		queue_free()


## What it covers now: a slab across its way, or a circle for one with no depth of its own.
func _ground() -> DemonArea:
	if _depth <= 0.0:
		return DemonArea.circle(global_position, _radius)
	return DemonArea.line(global_position - _way * _depth * 0.5, _way, _depth, _radius * 2.0)


func _break_up(at: Vector3, strength: float) -> void:
	DemonImpact.play(get_parent(), DemonArea.circle(at * Vector3(1.0, 0.0, 1.0), minf(_radius, WIDEST_BREAK)), _look, strength)
