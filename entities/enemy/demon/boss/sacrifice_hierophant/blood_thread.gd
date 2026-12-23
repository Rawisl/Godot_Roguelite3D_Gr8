class_name BloodThread
extends Node3D
## A thread of blood between two bodies, the light on it running to the one that drinks. It goes with them, and breaks
## off after its time or with either of them.

## Metres above the feet of a body it is tied at, and of the priest, who is twice as tall.
const HEIGHT := 1.5
const PRIEST_HEIGHT := 2.9

@export var width: float = 0.28

var _from: Node3D
var _to: Node3D
var _left := 0.0
var _beam: DemonBeam


func tie(from: Node3D, to: Node3D, seconds: float, look: DemonFxLook) -> void:
	_from = from
	_to = to
	_left = seconds
	# Beside this node, not under it: it fades after the thread is gone.
	_beam = DemonBeam.link(get_parent(), from, to, look, INF, width)
	_beam.set_lifts(_lift_of(from), _lift_of(to))


func _process(delta: float) -> void:
	_left -= delta * TimeManager.arena_scale_for(self)
	if _left <= 0.0 or not _is_there(_from) or not _is_there(_to):
		queue_free()


func _exit_tree() -> void:
	if is_instance_valid(_beam):
		_beam.snap_off()


func _is_there(body: Variant) -> bool:
	return is_instance_valid(body) and (body as Node3D).is_inside_tree() and (body as Node3D).get(&"is_dead") != true


static func _lift_of(body: Node3D) -> Vector3:
	return Vector3.UP * (PRIEST_HEIGHT if body is SacrificeHierophant else HEIGHT)
