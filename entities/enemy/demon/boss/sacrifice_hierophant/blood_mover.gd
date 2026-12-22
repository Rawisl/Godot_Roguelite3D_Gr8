class_name BloodMover
extends Node3D
## Something of the Sacrifice Hierophant that moves from one point to another and is gone: a drop of blood on its way
## down, a hand of shadow coming up. Only a picture; what it does on the ground is a beat of the priest's move.

## Game seconds it stays where it got to.
var linger := 0.0

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _wait := 0.0
var _seconds := 0.0
var _age := 0.0


## It waits at from, then is on its way for seconds.
func go(from: Vector3, to: Vector3, wait: float, seconds: float) -> void:
	_from = from
	_to = to
	_wait = maxf(wait, 0.0)
	_seconds = maxf(seconds, 0.05)
	global_position = from
	visible = _wait <= 0.0


func _physics_process(delta: float) -> void:
	if _seconds <= 0.0:
		return
	_age += delta * TimeManager.arena_scale_for(self)
	var share := (_age - _wait) / _seconds
	visible = share >= 0.0
	global_position = _from.lerp(_to, clampf(share, 0.0, 1.0))
	if _age >= _wait + _seconds + linger:
		queue_free()
