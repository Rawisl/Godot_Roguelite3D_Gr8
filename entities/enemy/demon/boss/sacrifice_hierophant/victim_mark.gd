class_name VictimMark
extends Node3D
## The circle under a demon the Sacrifice Hierophant has picked: as wide as what will be hit, filled from the middle
## out until it is, while blood runs into it from the rim ever faster. It goes with the demon, and is gone when the demon is slain first.

var _unit: Node3D
var _seconds := 1.0
var _age := 0.0

@onready var _circle := %Circle as MeshInstance3D


func follow(unit: Node3D, metres: float, seconds: float) -> void:
	CoopMode.repeat(self, &"follow", [unit, metres, seconds])
	_unit = unit
	_seconds = maxf(seconds, 0.05)
	_circle.scale = Vector3(metres * 2.0, 1.0, metres * 2.0)
	_stay_under()


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds or not is_instance_valid(_unit) or _unit.get(&"is_dead") == true:
		queue_free()
		return
	_stay_under()


func _stay_under() -> void:
	global_position = Vector3(_unit.global_position.x, 0.07, _unit.global_position.z)
	var share := clampf(_age / _seconds, 0.0, 1.0)
	ShaderParams.set_param(_circle, &"filled", share)
	ShaderParams.set_param(_circle, &"flow", _age * lerpf(0.5, 1.2, share))
	ShaderParams.set_param(_circle, &"glow", share)
