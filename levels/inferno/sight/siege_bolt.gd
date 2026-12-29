extends Node3D
## A stone in the air after a shot by hand: it flies the same path the beads showed and ends on the
## first part of its target it meets, or on the ground. What that does is the thrower's to say.

const Ballistics := preload("res://levels/inferno/sight/siege_ballistics.gd")

## It met a part of the target.
signal struck(at: Vector3, head: bool)
## It came down on the ground.
signal landed(at: Vector3)

const GROUP := &"siege_bolt"
## One that has found nothing by now is gone: it left the field.
const LIFE := 6.0

## A node with is_sight_target() and hit_spheres(), or null.
var target: Node
var velocity := Vector3.ZERO
var gravity := 0.0
var hit_scale := 1.0

var _from := Vector3.ZERO
var _time := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	_from = global_position
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_time += delta * TimeManager.arena_scale
	var next := Ballistics.point(_from, velocity, gravity, _time)
	if is_instance_valid(target) and target.is_sight_target():
		for part: Dictionary in target.hit_spheres():
			if Ballistics.meets(global_position, next, part.at, part.radius * hit_scale):
				struck.emit(part.at, part.head)
				_end()
				return
	if next.y <= 0.0 or _time >= LIFE:
		landed.emit(Vector3(next.x, 0.0, next.z))
		_end()
		return
	global_position = next
	rotate_x(12.0 * delta)


## Out of the group at once: whoever waits for no stone in the air sees it this same tick.
func _end() -> void:
	remove_from_group(GROUP)
	set_physics_process(false)
	queue_free()
