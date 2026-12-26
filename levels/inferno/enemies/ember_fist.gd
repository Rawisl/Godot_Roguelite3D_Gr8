extends Node3D
## One flying fist of the ember golem: out along a curve and back to it, hitting the commander once
## on each leg.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const MODEL := preload("res://contents/assets/characters/inferno_monsters/ember_fist.glb")
const OUT := 0.75
const HANG := 0.12
const BACK := 0.85
## How far the two swing apart at the middle of the flight.
const SWING := 1.5
const HIT := 1.0
const MULT := 1.0

var thrower: Node3D
var start := Vector3.ZERO
var way := Vector3.FORWARD
var side := Vector3.RIGHT
var reach := 9.0

var _time := 0.0
var _hit_leg := -1
var _spin: Node3D
var _dropped := false


func _ready() -> void:
	_spin = MODEL.instantiate() as Node3D
	_spin.scale = Vector3.ONE * 1.15
	add_child(_spin)
	var tail := Fx.rising(0.3, 16, Fx.FIRE, 0.45, 0.22)
	tail.local_coords = false
	add_child(tail)
	global_position = start


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	if _dropped:
		return
	if not is_instance_valid(thrower) or thrower.is_dead:
		drop()
		return
	_time += delta
	_spin.rotate_object_local(Vector3.RIGHT, delta * 14.0)
	var leg := 0
	var place: Vector3
	if _time < OUT:
		var u := _time / OUT
		place = start + way * reach * sin(u * PI * 0.5) + side * SWING * sin(u * PI)
	elif _time < OUT + HANG:
		place = start + way * reach
	else:
		leg = 1
		var u := clampf((_time - OUT - HANG) / BACK, 0.0, 1.0)
		var home: Vector3 = thrower.global_position + Vector3.UP * 1.1 + side * 0.9
		place = (start + way * reach).lerp(home, u * u) - side * SWING * 0.6 * sin(u * PI)
		if u >= 1.0:
			queue_free()
			return
	global_position = place
	if _hit_leg != leg and thrower.strike_hero(Vector3(place.x, thrower.global_position.y, place.z), HIT, MULT, 2.0):
		_hit_leg = leg
		thrower.sfx(&"inf_fist_hit", place)
		Fx.flash(get_parent(), place, Fx.GOLD, 1.6)
		Fx.embers(get_parent(), place, 10, 4.0)


## Its golem is gone or stopped: the stone falls where it is.
func drop() -> void:
	if _dropped:
		return
	_dropped = true
	var floor_at := start.y - 1.1
	Fx.rocks(get_parent(), global_position, 6, 1.0, 0.3, floor_at)
	Fx.dust(get_parent(), Vector3(global_position.x, floor_at, global_position.z), 0.8, 6)
	queue_free()
