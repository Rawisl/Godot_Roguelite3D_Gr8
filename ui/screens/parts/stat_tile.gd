class_name StatTile
extends VBoxContainer
## One stat of the victory and run end panels: the value in large type and its name under it.
## Centred in a row of stats, or left aligned with a longer name for a highlighted line.

## Left aligned, for a stat that stands on its own line.
@export var left_aligned := false
@export var value_color := Color("#F2EFE6")
## Value font size; 0 keeps the scene's.
@export var value_size := 0

@onready var _value: Label = %Value
@onready var _name: Label = %Name


func _ready() -> void:
	var align := HORIZONTAL_ALIGNMENT_LEFT if left_aligned else HORIZONTAL_ALIGNMENT_CENTER
	_value.horizontal_alignment = align
	_name.horizontal_alignment = align
	_value.add_theme_color_override(&"font_color", value_color)
	if PhoneInput.enabled:
		_name.add_theme_font_size_override(&"font_size", 30)
		_value.add_theme_font_size_override(&"font_size", 40 if value_size > 0 else 52)
	elif value_size > 0:
		_value.add_theme_font_size_override(&"font_size", value_size)


func set_tile(value: String, name_text: String) -> void:
	_value.text = value
	_name.text = name_text


func get_value() -> String:
	return _value.text
