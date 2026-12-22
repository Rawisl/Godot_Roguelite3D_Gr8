class_name BroodPortal
extends Node3D
## The portal the Brood Queen calls her whelps through: it opens, stands and closes. Only a picture; the whelps are
## raised by her.

const CLOSE_TIME := 0.35

var _rate := 0.0
var _share := 0.0


## Grows to its full size in that many game seconds.
func open(seconds: float) -> void:
	_rate = 1.0 / maxf(seconds, 0.05)
	_show()


## Shrinks and is gone.
func close() -> void:
	_rate = -1.0 / CLOSE_TIME


func _process(delta: float) -> void:
	_share = clampf(_share + _rate * delta * TimeManager.arena_scale_for(self), 0.0, 1.0)
	_show()
	if _rate < 0.0 and _share <= 0.0:
		queue_free()


func _show() -> void:
	scale = Vector3.ONE * maxf(_share, 0.02)
