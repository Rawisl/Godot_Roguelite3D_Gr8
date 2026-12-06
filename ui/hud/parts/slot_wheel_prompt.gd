class_name SlotWheelPrompt
extends Control
## Key marker over the slot the slot_wheel key would open: the key and what pressing it does.
## Hidden once the wheel or the dock panel is open.

const ACTION := &"slot_wheel"

## Height above the slot where the marker sits, in metres. Lower than the heal station marker so
## the two do not overlap.
@export var marker_height := 1.4
@export var outline_colour := Color(0.08, 0.09, 0.11, 1)

var _slot: Slot = null

@onready var _key: Label = %KeyLabel
@onready var _hint: Label = %Hint


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_key.text = _key_text()
	_hint.text = tr(&"wheel.prompt_hint")
	_hint.add_theme_color_override(&"font_outline_color", outline_colour)


func _process(_delta: float) -> void:
	var wheel := get_tree().get_first_node_in_group(&"slot_wheel") as SlotWheel
	var selection := get_tree().get_first_node_in_group(&"selection_controller") as SelectionController
	var busy := selection != null and selection.selected_slot != &""
	_slot = wheel.focus_slot() if wheel != null and not wheel.is_open() and not busy else null
	visible = _slot != null and not PhoneInput.enabled
	if _slot == null:
		return
	_place()


## The slot the marker stands over, null while hidden.
func get_slot() -> Slot:
	return _slot


func _place() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var point := _slot.anchor.global_position + Vector3.UP * marker_height
	if cam.is_position_behind(point):
		position = Vector2(-size.x * 2.0, -size.y * 2.0)
		return
	# Whole pixels, so the key border and the text stay smooth while the camera moves.
	position = (cam.unproject_position(point) - Vector2(size.x * 0.5, size.y)).round()


func _key_text() -> String:
	if not InputMap.has_action(ACTION):
		return ""
	for event in InputMap.action_get_events(ACTION):
		var key := event as InputEventKey
		if key != null:
			return OS.get_keycode_string(key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
	return ""
