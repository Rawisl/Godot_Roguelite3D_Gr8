extends Node3D
## One flying fist of the ember golem: out along a curve to where it meets the other and back again, hitting the
## commander once on each leg. Where the two meet they clap, and the ground round them takes it.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const MODEL := preload("res://contents/assets/characters/inferno_monsters/ember_fist.glb")
const OUT := 0.4
const HANG := 0.12
const BACK := 0.85
## How far the two swing apart at the middle of the flight.
const SWING := 1.5
const HIT := 1.0
const MULT := 1.0
## The clap: wider than the commander can walk out of in the time it is warned.
const CLAP := 2.8
const CLAP_MULT := 1.2
## An elite's: seconds it is stuck in the floor, then the blast.
const PLANTED := 1.0
const BLAST := 2.2
const BLAST_MULT := 1.3

var thrower: Node3D
var start := Vector3.ZERO
## Where it goes, at the height it flies.
var spot := Vector3.ZERO
var side := Vector3.RIGHT
## One of the two sounds and hurts for the clap and the blast.
var claps := false
var plants := false

var _time := 0.0
var _hit_leg := -1
var _spin: Node3D
var _dropped := false
var _marked := false
var _blown := false
var _clapped := false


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
		place = start.lerp(spot, sin(u * PI * 0.5)) + side * SWING * sin(u * PI)
	elif _time < OUT + hang:
		_clap()
		place = spot
		if plants:
			_dig_in(place)
			return
	else:
		if plants and not _blown:
			_blow()
		leg = 1
		var u := clampf((_time - OUT - hang) / BACK, 0.0, 1.0)
		var home: Vector3 = thrower.global_position + Vector3.UP * 1.1 + side * 0.9
		place = spot.lerp(home, u * u) - side * SWING * 0.6 * sin(u * PI)
		if u >= 1.0:
			queue_free()
			return
	global_position = place
	# The two meet on the commander: each way, one of them hurts, or on the way out the clap.
	if _hit_leg != leg and not thrower.struck[leg] and thrower.strike_hero(Vector3(place.x, thrower.global_position.y, place.z), HIT, MULT, 2.0):
		_hit_leg = leg
		thrower.struck[leg] = true
		thrower.sfx(&"inf_fist_hit", place)
		Fx.flash(get_parent(), place, Fx.GOLD, 1.6)
		Fx.embers(get_parent(), place, 10, 4.0)


func _floor_under() -> Vector3:
	return Vector3(spot.x, start.y - 1.1, spot.z)


func _clap() -> void:
	if _clapped or not claps:
		return
	_clapped = true
	var at := _floor_under()
	Fx.ring(get_parent(), at, CLAP, Fx.FIRE, 0.3, 0.4)
	Fx.cracks(get_parent(), at, CLAP)
	Fx.dust(get_parent(), at, 1.6, 12)
	thrower.sfx(&"inf_slam", at)
	EventBus.screen_shake_requested.emit(0.25, &"inferno_fist")
	if not thrower.struck[0] and thrower.strike_hero(at, CLAP, CLAP_MULT, 2.5):
		thrower.struck[0] = true


func _dig_in(from: Vector3) -> void:
	var at := _floor_under()
	global_position = from.lerp(at + Vector3.UP * 0.35, clampf((_time - OUT) / 0.15, 0.0, 1.0))
	if _marked:
		return
	_marked = true
	if not claps:
		return
	thrower.send_area_warning(&"inf_fist_blast", at, BLAST, PLANTED)
	Fx.dust(get_parent(), at, 1.0, 8)
	Fx.cracks(get_parent(), at, BLAST, PLANTED + 0.4)


func _blow() -> void:
	_blown = true
	if not claps:
		return
	var at := _floor_under()
	Fx.blast(get_parent(), at, BLAST)
	thrower.sfx(&"inf_blast", at)
	EventBus.screen_shake_requested.emit(0.25, &"inferno_fist")
	if not thrower.blast_struck and thrower.strike_hero(at, BLAST, BLAST_MULT, 1.5):
		thrower.blast_struck = true


## Its golem is gone or stopped: the stone falls where it is.
func drop() -> void:
	if _dropped:
		return
	_dropped = true
	if claps and _marked and not _blown:
		EventBus.telegraph_cancelled.emit(&"inf_fist_blast", _floor_under())
	var floor_at := start.y - 1.1
	Fx.rocks(get_parent(), global_position, 6, 1.0, 0.3, floor_at)
	Fx.dust(get_parent(), Vector3(global_position.x, floor_at, global_position.z), 0.8, 6)
	queue_free()
