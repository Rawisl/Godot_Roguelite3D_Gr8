class_name PassiveSpring
extends RefCounted
## A point drawn by a spring to where it belongs, which gives a thing its weight: it trails behind, runs a little past and
## settles. The things of the passive cards hang on these instead of being nailed to the commander.

const STEP := 1.0 / 120.0
## Further off than this it is put where it belongs: the commander was moved, not walking.
const LOST := 9.0

var at := Vector3.ZERO
var speed := Vector3.ZERO


func _init(from := Vector3.ZERO) -> void:
	at = from


## Draws it on towards goal. tight: swings a second, times TAU. slack: 1 settles straight, less runs past and back.
## carried: the speed it is taken along at, which it does not trail behind.
func pull(goal: Vector3, tight: float, slack: float, delta: float, carried := Vector3.ZERO) -> Vector3:
	if at.distance_squared_to(goal) > LOST * LOST:
		at = goal
		speed = carried
		return at
	var steps := clampi(ceili(delta / STEP), 1, 12)
	var part := delta / steps
	for i in steps:
		speed += ((goal - at) * tight * tight - (speed - carried) * 2.0 * tight * slack) * part
		at += speed * part
	return at
