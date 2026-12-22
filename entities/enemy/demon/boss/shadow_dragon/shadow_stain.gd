class_name ShadowStain
extends MeshInstance3D
## A flat patch of shadow on the ground: it spreads, lies for its time and draws in again. Only a picture; what lies
## in it is up to whoever extends it.

const SPREAD_TIME := 0.3
const HEIGHT := 0.06

## Whom it goes along with, null for a patch that stays. It goes when that one is gone.
var follows: Node3D:
	set(value):
		follows = value
		_is_led = value != null

var _radius := 1.0
var _left := 0.0
var _age := 0.0
var _is_led := false


## Starts it. Call it once it is in the tree.
func spread(radius: float, seconds: float) -> void:
	_radius = radius
	_left = seconds
	_resize()


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	_age += delta
	if _left <= 0.0 or (_is_led and not is_instance_valid(follows)):
		queue_free()
		return
	if _is_led:
		global_position = follows.global_position * Vector3(1.0, 0.0, 1.0)
	_resize()
	_tick(delta)


## What else it does while it lies. Override.
func _tick(_delta: float) -> void:
	pass


func _resize() -> void:
	var width := _radius * 2.0 * clampf(minf(_age, _left) / SPREAD_TIME, 0.05, 1.0)
	scale = Vector3(width, 1.0, width)
	global_position.y = HEIGHT
