class_name ShadowStain
extends MeshInstance3D
## A flat patch of shadow on the ground: it spreads, lies for its time and draws in again. Only a picture; what lies
## in it is up to whoever extends it.

const SPREAD_TIME := 0.3
const HEIGHT := 0.06
## Sheets its picture is laid in, one over the other.
const SHEETS := 5
## How much longer than wide a patch is while it runs.
const RUN_STRETCH := 1.8
## Game seconds the rim of a ring that has closed flares for, and how many times its width.
const FLARE_TIME := 0.25
const FLARE := 2.5

## Whom it goes along with, null for a patch that stays. It goes when that one is gone.
var follows: Node3D:
	set(value):
		follows = value
		_is_led = value != null

var _radius := 1.0
var _left := 0.0
var _age := 0.0
var _is_led := false
## Where a running patch comes from and goes, and the game seconds that takes; 0 for one that lies still.
var _run_from := Vector3.ZERO
var _run_to := Vector3.ZERO
var _run_time := 0.0
## Radius a closing ring starts from, and the game seconds it closes in; 0 for a patch that does not close.
var _open_radius := 0.0
var _close_time := 0.0
var _rim := 0.0
## How much longer than wide it lies, and the room its picture has past its reach.
var _stretch := 1.0
var _room := 1.0


func _enter_tree() -> void:
	# The flat mesh of the scene only holds the material.
	if material_override == null and mesh != null:
		material_override = mesh.surface_get_material(0)
		mesh = UmbraShapes.shell(SHEETS)


## Starts it. Call it once it is in the tree.
func spread(radius: float, seconds: float) -> void:
	CoopMode.repeat(self, &"spread", [radius, seconds])
	_radius = radius
	_left = seconds
	var room: Variant = ShaderParams.get_param(self, &"room")
	_room = room if room != null else 1.0
	_resize()


## Lies drawn out along a way: under a long body, or a spot that is not quite round.
func lie_along(way: Vector3, stretch: float) -> void:
	CoopMode.repeat(self, &"lie_along", [way, stretch])
	_stretch = stretch
	rotation.y = atan2(way.x, way.z)
	_resize()


## Slides over the ground to a point, drawn out along its way.
func run_to(goal: Vector3, seconds: float) -> void:
	CoopMode.repeat(self, &"run_to", [goal, seconds])
	_run_from = global_position
	_run_to = goal
	_run_time = maxf(seconds, 0.01)
	var way := goal - global_position
	rotation.y = atan2(way.x, way.z)


## Starts this wide and closes to its own radius, faster toward the end, where its rim flares once.
func close_from(radius: float, seconds: float) -> void:
	CoopMode.repeat(self, &"close_from", [radius, seconds])
	_open_radius = radius
	_close_time = maxf(seconds, 0.01)
	_rim = ShaderParams.get_param(self, &"rim_width")


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	_age += delta
	if _left <= 0.0 or (_is_led and not is_instance_valid(follows)):
		queue_free()
		return
	if _is_led:
		global_position = follows.global_position * Vector3(1.0, 0.0, 1.0)
	if _run_time > 0.0:
		global_position = _run_from.lerp(_run_to, minf(_age / _run_time, 1.0))
	if _close_time > 0.0:
		var flare := clampf(1.0 - absf(_age - _close_time) / FLARE_TIME, 0.0, 1.0)
		ShaderParams.set_param(self, &"rim_width", _rim * lerpf(1.0, FLARE, flare))
		# A ring made of pieces is whole a little before it has closed.
		ShaderParams.set_param(self, &"built", minf(_age / (_close_time * 0.9), 1.0))
	_resize()
	_tick(delta)


## What else it does while it lies. Override.
func _tick(_delta: float) -> void:
	pass


func _resize() -> void:
	var width := _radius_now() * 2.0 * clampf(minf(_age, _left) / SPREAD_TIME, 0.05, 1.0)
	scale = Vector3(width * _room, 1.0, width * _room * (RUN_STRETCH if _run_time > 0.0 else _stretch))
	global_position.y = HEIGHT
	ShaderParams.set_param(self, &"metres", _radius_now())


func _radius_now() -> float:
	if _close_time <= 0.0:
		return _radius
	var share := minf(_age / _close_time, 1.0)
	return lerpf(_open_radius, _radius, share * share)
