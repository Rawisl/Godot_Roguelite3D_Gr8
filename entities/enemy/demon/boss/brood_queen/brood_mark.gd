class_name BroodMark
extends MeshInstance3D
## A ring on the ground under a unit the Brood Queen has picked, closing in on it until she acts. Only a picture.

## Times its last size it starts at.
const WIDE := 2.2

var _unit: Node3D
var _metres := 1.0
var _seconds := 1.0
var _age := 0.0


func follow(unit: Node3D, metres: float, look: Material, seconds: float) -> void:
	CoopMode.repeat(self, &"follow", [unit, metres, look, seconds])
	_unit = unit
	_metres = metres
	_seconds = maxf(seconds, 0.05)
	material_override = look
	_stay_under()


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if not is_instance_valid(_unit) or _unit.get(&"is_dead") == true:
		visible = false
		return
	_stay_under()


func _stay_under() -> void:
	global_position = Vector3(_unit.global_position.x, 0.07, _unit.global_position.z)
	var width := _metres * 2.0 * lerpf(WIDE, 1.0, minf(_age / _seconds, 1.0))
	scale = Vector3(width, 1.0, width)
