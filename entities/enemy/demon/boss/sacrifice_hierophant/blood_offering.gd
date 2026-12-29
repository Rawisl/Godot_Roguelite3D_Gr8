class_name BloodOffering
extends Node3D
## What happens to a demon while it is being given: veins light up all over it, brighter and brighter, and near the end it
## shakes and is pressed together. It puts the demon right again when the rite is cut short. Only a picture.

const PRESSED := Vector3(0.72, 0.84, 0.72)
## The share of the rite it begins to be pressed at.
const PRESSED_FROM := 0.55

var _unit: Enemy
var _model: Node3D
var _whole := Vector3.ONE
var _at := Vector3.ZERO
var _seconds := 1.0
var _age := 0.0
var _veins: BloodVeins


func take(unit: Enemy, seconds: float, look: DemonFxLook) -> void:
	CoopMode.repeat(self, &"take", [unit, seconds, look])
	_unit = unit
	_seconds = maxf(seconds, 0.05)
	_model = unit.get_node_or_null(^"Model") as Node3D
	if _model == null:
		queue_free()
		return
	_whole = _model.scale
	_at = _model.position
	_veins = BloodVeins.new(_model, [], look)


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if not is_instance_valid(_model) or not is_instance_valid(_unit) or _unit.is_dead or _age > _seconds + 0.1:
		queue_free()
		return
	var share := clampf(_age / _seconds, 0.0, 1.0)
	_veins.show_power(share * 2.2, _age * (1.0 + share * 2.0), _model.global_position + Vector3.UP)
	var pressed := smoothstep(PRESSED_FROM, 1.0, share)
	_model.scale = _whole * Vector3.ONE.lerp(PRESSED, pressed)
	_model.position = _at + Vector3(sin(_age * 61.0), 0.0, sin(_age * 47.0)) * 0.07 * pressed + Vector3.UP * pressed * 0.25


func _exit_tree() -> void:
	if _veins != null:
		_veins.strip()
	if is_instance_valid(_model):
		_model.scale = _whole
		_model.position = _at
