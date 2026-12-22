class_name BloodThread
extends MeshInstance3D
## A thread of blood between two bodies. It goes with them, and is gone after its time or with either of them.

## Metres above the feet of a body it is tied at.
const HEIGHT := 1.5

@export var width: float = 0.1

var _from: Node3D
var _to: Node3D
var _left := 0.0


func tie(from: Node3D, to: Node3D, seconds: float) -> void:
	_from = from
	_to = to
	_left = seconds
	_draw()


func _process(delta: float) -> void:
	_left -= delta * TimeManager.arena_scale_for(self)
	if _left <= 0.0 or not _is_there(_from) or not _is_there(_to):
		queue_free()
		return
	_draw()


func _is_there(body: Variant) -> bool:
	return is_instance_valid(body) and (body as Node3D).is_inside_tree() and (body as Node3D).get(&"is_dead") != true


func _draw() -> void:
	span(_from.global_position + Vector3.UP * HEIGHT, _to.global_position + Vector3.UP * HEIGHT, width)


func span(from: Vector3, to: Vector3, wide: float) -> void:
	var way := to - from
	visible = way.length() > 0.05
	if not visible:
		return
	var up := Vector3.UP if absf(way.normalized().y) < 0.99 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(way, up).scaled_local(Vector3(wide, wide, way.length())), (from + to) * 0.5)
