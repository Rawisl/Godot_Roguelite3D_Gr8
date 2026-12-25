class_name BlindVeil
extends CanvasLayer
## Smears the picture under the HUD while the commander is blinded (EventBus.commander_blinded). Runs on game time and
## clears at the end of the run.

const LOOK := preload("res://art/materials/blind_veil.tres")

@export var fade_in := 0.25
@export var fade_out := 0.6

var _left := 0.0
var _amount := 0.0
var _screen := ColorRect.new()


func _ready() -> void:
	name = "BlindVeil"
	# Over the field, under the HUD.
	layer = 0
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_screen.material = LOOK.duplicate()
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.visible = false
	add_child(_screen)
	EventBus.commander_blinded.connect(func(seconds: float) -> void: _left = maxf(_left, seconds))
	EventBus.run_ended.connect(clear.unbind(2))
	EventBus.run_started.connect(clear)


func clear() -> void:
	_left = 0.0


func is_blind() -> bool:
	return _left > 0.0


func _process(delta: float) -> void:
	_left = maxf(0.0, _left - delta)
	_amount = move_toward(_amount, 1.0 if _left > 0.0 else 0.0, delta / (fade_in if _left > 0.0 else fade_out))
	_screen.visible = _amount > 0.0
	if _screen.visible:
		(_screen.material as ShaderMaterial).set_shader_parameter(&"amount", _amount)
