class_name StatTile
extends PanelContainer
## One rounded stat cell of the victory and run end panels: a round icon, the value in large type
## and its name under it.

@onready var icon: EndIcon = %Icon
@onready var _value: Label = %Value
@onready var _name: Label = %Name


func set_tile(value: String, name_text: String) -> void:
	_value.text = value
	_name.text = name_text


func get_value() -> String:
	return _value.text


## Panel tone: chip fill, icon disc and the colour of the small name line.
func set_tone(chip: Color, disc: Color, name_colour: Color) -> void:
	var box := get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
	box.bg_color = chip
	add_theme_stylebox_override(&"panel", box)
	icon.disc_colour = disc
	_name.add_theme_color_override(&"font_color", name_colour)
