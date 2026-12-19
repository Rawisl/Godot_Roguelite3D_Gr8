class_name ChestPortal
extends Node3D
## The portal the chest of the chest screen falls out of: a swirling disc that faces the camera and
## opens in the air above the spot of the chest (chest_portal.gdshader), with a small light of its own.
## open() grows it and says opened when it is wide; close() shrinks it and says closed. Numbers and
## colours are in the exports.

signal opened
signal closed

const SHADER := preload("res://ui/screens/chest_portal.gdshader")

## Half the width of the open portal in metres, and the seconds it takes to open and to shut.
@export var radius := 0.75
@export var open_time := 0.5
@export var close_time := 0.4
@export var core_color := Color(0.2, 0.07, 0.55, 1.0)
@export var rim_color := Color(0.85, 0.7, 1.0, 1.0)
@export var spin_speed := 1.6
@export var brightness := 1.2
@export var light_energy := 2.2
@export var light_range := 4.5

## 0 closed, 1 open: moves the edge of the disc and the light.
var amount := 0.0:
	set(value):
		amount = value
		_apply()

var _disc := MeshInstance3D.new()
var _material := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _tween: Tween


func _init() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	_disc.mesh = quad
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shader = SHADER
	_disc.material_override = _material
	add_child(_disc)
	_light.light_color = core_color.lerp(rim_color, 0.5)
	_light.omni_range = light_range
	_light.shadow_enabled = false
	add_child(_light)
	visible = false
	_apply()


func _ready() -> void:
	_material.set_shader_parameter(&"core_color", core_color)
	_material.set_shader_parameter(&"rim_color", rim_color)
	_material.set_shader_parameter(&"spin_speed", spin_speed)
	_material.set_shader_parameter(&"brightness", brightness)
	(_disc.mesh as QuadMesh).size = Vector2.ONE * radius * 2.0
	_light.omni_range = light_range


## Opens the portal; opened comes when it is wide.
func open() -> void:
	_stop()
	visible = true
	_tween = create_tween()
	_tween.tween_property(self, ^"amount", 1.0, open_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(opened.emit)


## Shuts the portal; closed comes when it is gone.
func close() -> void:
	_stop()
	_tween = create_tween()
	_tween.tween_property(self, ^"amount", 0.0, close_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_hide_and_say)


## Gone at once, with no signal.
func shut_now() -> void:
	_stop()
	amount = 0.0
	visible = false


func _hide_and_say() -> void:
	visible = false
	closed.emit()


func _apply() -> void:
	_material.set_shader_parameter(&"open", amount)
	_light.light_energy = light_energy * amount


func _stop() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
