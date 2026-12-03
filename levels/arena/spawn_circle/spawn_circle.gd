class_name SpawnCircle
extends Node3D
## The summoning circle under a spawn zone of the arena. It lies faint on the ground all the time;
## warn(true) wakes it (bright runes, a column of light and a purple light) to show that the next
## wave comes in through this lane, warn(false) puts it back to sleep. The wave logic calls these;
## the circle does nothing on its own.

## Radius of the circle on the ground, in metres.
@export var radius := 3.5:
	set(value):
		radius = value
		if is_node_ready():
			_fit()
## Height of the column of light.
@export var beam_height := 14.0
## Seconds to wake up or fall asleep.
@export var fade_time := 0.6
## Starts awake; for the editor and test scenes.
@export var start_awake := false

var awake := false
var _glow := 0.0
var _tween: Tween

@onready var _circle: MeshInstance3D = $Circle
@onready var _beam: MeshInstance3D = $Beam
@onready var _light: OmniLight3D = $Light


func _ready() -> void:
	add_to_group(&"spawn_circle")
	# Each circle keeps its own size and glow.
	_circle.mesh = _circle.mesh.duplicate()
	_beam.mesh = _beam.mesh.duplicate()
	_circle.material_override = _circle.material_override.duplicate()
	_beam.material_override = _beam.material_override.duplicate()
	_fit()
	_set_glow(0.0)
	if start_awake:
		warn(true)


## Wakes the circle (on = true) or puts it back to sleep.
func warn(on: bool) -> void:
	if on == awake:
		return
	awake = on
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_glow, _glow, 1.0 if on else 0.0, fade_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _fit() -> void:
	(_circle.mesh as PlaneMesh).size = Vector2.ONE * radius * 2.0
	var cylinder := _beam.mesh as CylinderMesh
	cylinder.top_radius = radius * 0.35
	cylinder.bottom_radius = radius * 0.5
	cylinder.height = beam_height
	_beam.position.y = beam_height * 0.5
	_light.omni_range = radius * 2.5


func _set_glow(value: float) -> void:
	_glow = value
	(_circle.material_override as ShaderMaterial).set_shader_parameter(&"glow", value)
	(_beam.material_override as ShaderMaterial).set_shader_parameter(&"glow", value)
	_beam.visible = value > 0.01
	_light.light_energy = value * 2.5
	_light.visible = value > 0.01
