class_name SoulLamp
extends Node3D
## A lamp of the dark point between two lanes. While it has fire it lights the ground far round it, and that light burns
## the dark shells off (LightZone.burns_shells). SoulLamps feeds it and burns it down; its flame shows how much is left.

## Metres a second its light spreads at once it catches.
const SPREAD_SPEED := 40.0
const FIRST_LIGHT := 0.5

## Names of the lane curves whose units burn it down.
@export var lanes: Array[StringName] = []
## Size of the flame with next to no fire and with all it holds.
@export var flame_least: float = 0.55
@export var flame_most: float = 1.25

## Game seconds of fire left.
var fuel := 0.0
var _data: DarknessData
var _zone: LightZone

@onready var _flame: MeshInstance3D = %Flame


func _ready() -> void:
	# Each flame has a height and a falter of its own.
	_flame.material_override = _flame.material_override.duplicate()
	_show_flame()


func setup(data: DarknessData) -> void:
	_data = data


func is_burning() -> bool:
	return fuel > 0.0


## True when one more spot goes in without any of it going to waste.
func has_room() -> bool:
	return fuel + _data.spot_burn <= _data.lamp_most + 0.001


func add_fire(seconds: float) -> void:
	if seconds <= 0.0:
		return
	if not is_burning():
		_catch_fire()
	fuel = minf(fuel + seconds, _data.lamp_most)
	_show_flame()


func take_fire(seconds: float) -> void:
	if not is_burning():
		return
	fuel = maxf(fuel - seconds, 0.0)
	if not is_burning():
		_go_out()
	_show_flame()


func _catch_fire() -> void:
	var rule := DarknessRule.find(get_tree())
	_zone = rule.light_lamp(self) if rule != null else null
	if _zone != null:
		_zone.resize(FIRST_LIGHT)
	EventBus.sfx_requested.emit(&"fire_burst", global_position, -1)


func _go_out() -> void:
	if is_instance_valid(_zone):
		_zone.put_out()
		_zone.queue_free()
	_zone = null


func _process(delta: float) -> void:
	if is_instance_valid(_zone) and _zone.radius < _data.lamp_light:
		_zone.resize(move_toward(_zone.radius, _data.lamp_light, SPREAD_SPEED * delta))


func _show_flame() -> void:
	_flame.visible = is_burning()
	if not is_burning():
		return
	_flame.scale = Vector3.ONE * lerpf(flame_least, flame_most, fuel / _data.lamp_most)
	var falters: bool = fuel < _data.lamp_low and GameState.get_setting(&"reduced_motion", false) != true
	(_flame.material_override as ShaderMaterial).set_shader_parameter(&"falter", 1.0 if falters else 0.0)
