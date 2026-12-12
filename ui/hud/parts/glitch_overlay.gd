class_name GlitchOverlay
extends CanvasLayer

## Full-screen glitch for the hidden boss's arrival (art/materials/screen_glitch.tres): strong at
## first, fading out over its duration, then the overlay removes itself. Real time, so a frozen
## battle does not hold it.

const MATERIAL: ShaderMaterial = preload("res://art/materials/screen_glitch.tres")

var duration: float = 1.5
var _left: float = 0.0
var _rect: ColorRect
var _material: ShaderMaterial


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_material = MATERIAL.duplicate() as ShaderMaterial
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _material
	add_child(_rect)
	_left = duration


func _process(delta: float) -> void:
	_left -= delta
	var k := clampf(_left / maxf(0.01, duration), 0.0, 1.0)
	_material.set_shader_parameter(&"intensity", k)
	if _left <= 0.0:
		queue_free()
