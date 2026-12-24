class_name GuardRing
extends MeshInstance3D
## Ring on the ground at the commander's feet. Blue while the Fortress is left alone; when the Fortress loses HP it
## turns red for a while and an arrow head grows out of it on the side the Fortress lies. No arrow inside the quarter
## (the commander is in the Fortress) nor in the Hazard room (the Fortress is not in that place).

@export var calm_color := Color(0.2, 0.6, 1.0)
@export var alarm_color := Color(1.0, 0.24, 0.2)
## Game seconds the ring stays red after the last hit on the Fortress.
@export var alarm_time := 2.5
## Seconds from one colour to the other, and for the arrow to grow or go.
@export var change_time := 0.18

var _alarm_left := 0.0
## 0 blue, 1 red.
var _red := 0.0
var _arrow := 0.0

@onready var _commander: Node3D = get_parent()
@onready var _material: ShaderMaterial = material_override


func _ready() -> void:
	# The white hit flash would paint the whole square under the ring.
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	EventBus.fortress_hp_changed.connect(_on_fortress_hp_changed)
	EventBus.run_started.connect(_calm_down)
	EventBus.run_ended.connect(_calm_down.unbind(2))
	_paint()


func _process(delta: float) -> void:
	visible = _commander.get(&"is_dead") != true
	_alarm_left = maxf(0.0, _alarm_left - delta)
	var fortress := _way_to_fortress()
	var step := delta / maxf(change_time, 0.01)
	var red := move_toward(_red, 1.0 if is_alarmed() else 0.0, step)
	var arrow := move_toward(_arrow, 1.0 if is_alarmed() and not fortress.is_zero_approx() else 0.0, step)
	if arrow > 0.0 and not fortress.is_zero_approx():
		global_rotation = Vector3(0.0, atan2(-fortress.x, -fortress.z), 0.0)
	if red != _red or arrow != _arrow:
		_red = red
		_arrow = arrow
		_paint()


## True while the ring warns that the Fortress is taking damage.
func is_alarmed() -> bool:
	return _alarm_left > 0.0


## True once the arrow to the Fortress is out.
func is_pointing() -> bool:
	return _arrow > 0.0


func _on_fortress_hp_changed(_hp: int, _max_hp: int, delta: int) -> void:
	if delta < 0:
		_alarm_left = alarm_time


func _calm_down() -> void:
	_alarm_left = 0.0


## The flat way from the commander to the Fortress, zero when there is none to point at.
func _way_to_fortress() -> Vector3:
	for away: StringName in [&"is_in_town", &"is_in_hazard_room"]:
		if _commander.has_method(away) and _commander.call(away):
			return Vector3.ZERO
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	if fortress == null:
		return Vector3.ZERO
	return (fortress.global_position - global_position) * Vector3(1, 0, 1)


func _paint() -> void:
	_material.set_shader_parameter(&"ring_color", calm_color.lerp(alarm_color, _red))
	_material.set_shader_parameter(&"arrow", _arrow)
