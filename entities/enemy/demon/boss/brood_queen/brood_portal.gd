class_name BroodPortal
extends Node3D
## The portal the Brood Queen calls her whelps through: it opens, stands and closes. Only a picture; the whelps are
## raised by her.

const CLOSE_TIME := 0.35
## Game seconds it shrinks and opens again for, and by what share, as something comes out.
const PULSE_TIME := 0.3
const PULSE_DEPTH := 0.3

var _rate := 0.0
var _share := 0.0
var _pulse_left := 0.0


## Grows to its full size in that many game seconds.
func open(seconds: float) -> void:
	_rate = 1.0 / maxf(seconds, 0.05)
	_show()


## Shrinks and opens again: something came out.
func pulse() -> void:
	_pulse_left = PULSE_TIME


## Shrinks and is gone.
func close() -> void:
	_rate = -1.0 / CLOSE_TIME


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_share = clampf(_share + _rate * delta, 0.0, 1.0)
	_pulse_left = maxf(0.0, _pulse_left - delta)
	_show()
	if _rate < 0.0 and _share <= 0.0:
		queue_free()


func _show() -> void:
	var pinch := PULSE_DEPTH * sin(PI * _pulse_left / PULSE_TIME)
	scale = Vector3.ONE * maxf(_share * (1.0 - pinch), 0.02)
