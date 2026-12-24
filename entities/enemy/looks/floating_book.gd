extends Node3D
## The spellbook that floats by the Soul Caller's free hand.

var rest := Vector3.ZERO
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	position = rest + Vector3(0, sin(_time * 1.4) * 0.06, 0)
	rotation = Vector3(-0.5, 0.35, sin(_time * 0.9) * 0.08)
