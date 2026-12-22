class_name LordGhost
extends Node3D
## Something that flies from one point to another and is gone: the dragon's shade, a falling egg, a soul on its way to
## the lord. Only a picture; what it does on the ground is a beat of the lord's move.

## Laid over every mesh under it, null for its own.
@export var look: Material

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _wait := 0.0
var _seconds := 0.0
var _age := 0.0


## Unseen for wait seconds, then on its way for seconds.
func fly(from: Vector3, to: Vector3, wait: float, seconds: float) -> void:
	_from = from
	_to = to
	_wait = maxf(wait, 0.0)
	_seconds = maxf(seconds, 0.05)
	global_position = from
	visible = _wait <= 0.0
	var way := (to - from) * Vector3(1.0, 0.0, 1.0)
	if way.length_squared() > 0.01:
		rotation.y = atan2(way.x, way.z)
	if look == null:
		return
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = look


func _physics_process(delta: float) -> void:
	if _seconds <= 0.0:
		return
	_age += delta * TimeManager.arena_scale_for(self)
	var share := (_age - _wait) / _seconds
	visible = share >= 0.0
	global_position = _from.lerp(_to, clampf(share, 0.0, 1.0))
	if share >= 1.0:
		queue_free()
