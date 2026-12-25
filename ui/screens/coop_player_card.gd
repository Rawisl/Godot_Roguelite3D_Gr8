class_name CoopPlayerCard
extends PanelContainer
## One place in the waiting room: the colour of that player's fox, the name, and whose room it is; or an empty place.

## Fur of each slot, as CoopAlly paints it.
const FUR: Array[Color] = [Color("e8772e"), Color("4f94f0"), Color("54c95f"), Color("b863e8"), Color("f2ece0")]

@export var empty_color := Color(0.25, 0.23, 0.22)

@onready var _dot: Panel = %Dot
@onready var _name: Label = %PlayerName
@onready var _tag: Label = %Tag


static func fur_of(slot: int) -> Color:
	return FUR[slot % FUR.size()]


## player_name is empty for a free place.
func show_player(slot: int, player_name: String, is_owner: bool, is_me: bool) -> void:
	var is_here := player_name != ""
	_dot.self_modulate = fur_of(slot) if is_here else empty_color
	_name.text = player_name if is_here else tr(&"coop.free_place")
	_tag.text = " · ".join([tr(&"coop.tag_owner") if is_owner and is_here else "", tr(&"coop.tag_me") if is_me and is_here else ""] \
			.filter(func(part: String) -> bool: return part != ""))
	modulate.a = 1.0 if is_here else 0.6
