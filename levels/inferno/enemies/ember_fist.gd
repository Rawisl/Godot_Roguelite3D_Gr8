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
## An elite's: seconds it is stuck in the floor, then the blast.
const PLANTED := 1.0
const BLAST := 2.2
const BLAST_MULT := 1.3

var thrower: Node3D
var start := Vector3.ZERO
var way := Vector3.FORWARD
var side := Vector3.RIGHT
var reach := 9.0
var plants := false

var _time := 0.0
var _hit_leg := -1
var _spin: Node3D
var _dropped := false
var _marked := false
var _blown := false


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
	var hang := PLANTED if plants else HANG
	var leg := 0
	var place: Vector3
	if _time < OUT:
		var u := _time / OUT
		place = start + way * reach * sin(u * PI * 0.5) + side * SWING * sin(u * PI)
	elif _time < OUT + hang:
		place = start + way * reach
		if plants:
			_dig_in(place)
			return
	else:
		if plants and not _blown:
			_blow()
		leg = 1
		var u := clampf((_time - OUT - hang) / BACK, 0.0, 1.0)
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


func _floor_under() -> Vector3:
	var far := start + way * reach
	return Vector3(far.x, start.y - 1.1, far.z)


func _dig_in(from: Vector3) -> void:
	var at := _floor_under()
	global_position = from.lerp(at + Vector3.UP * 0.35, clampf((_time - OUT) / 0.15, 0.0, 1.0))
	if _marked:
		return
	_marked = true
	thrower.send_area_warning(&"inf_fist_blast", at, BLAST, PLANTED)
	thrower.sfx(&"inf_slam", at)
	Fx.dust(get_parent(), at, 1.0, 8)
	Fx.cracks(get_parent(), at, BLAST, PLANTED + 0.4)


func _blow() -> void:
	_blown = true
	var at := _floor_under()
	Fx.blast(get_parent(), at, BLAST)
	thrower.sfx(&"inf_blast", at)
	EventBus.screen_shake_requested.emit(0.25, &"inferno_fist")
	# The two blasts overlap: one of them hurts.
	if not thrower.blast_struck and thrower.strike_hero(at, BLAST, BLAST_MULT, 1.5):
		thrower.blast_struck = true


## Its golem is gone or stopped: the stone falls where it is.
func drop() -> void:
	if _dropped:
		return
	_dropped = true
	if _marked and not _blown:
		EventBus.telegraph_cancelled.emit(&"inf_fist_blast", _floor_under())
	var floor_at := start.y - 1.1
	Fx.rocks(get_parent(), global_position, 6, 1.0, 0.3, floor_at)
	Fx.dust(get_parent(), Vector3(global_position.x, floor_at, global_position.z), 0.8, 6)
	queue_free()
