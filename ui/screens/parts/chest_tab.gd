class_name ChestTab
extends Button
## One tab of the chest screen: the icon of a chest type, the name of its map and how many are held. The full name is the
## tooltip.

@onready var _line: Control = %Line
@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %Name
@onready var _left: Label = %Left


func show_chest(chest: ChestData) -> void:
	_icon.texture = chest.icon
	_name.text = tr(chest.tab_key)
	tooltip_text = tr(chest.name_key)


## dim is the colour over the words and the icon while another tab is chosen.
func refresh(held: int, chosen: bool, dim: Color) -> void:
	set_pressed_no_signal(chosen)
	_line.modulate = Color.WHITE if chosen else dim
	_left.text = UiFormat.tr_fmt(&"chest.left", {"n": held}) if held > 0 else tr(&"chest.none")


func get_left_text() -> String:
	return _left.text
