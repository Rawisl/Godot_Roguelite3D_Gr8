class_name CoopPlayerCard
extends PanelContainer
## One place in the waiting room: the colour of that player's fox, the name, how much of the map is loaded there, and
## a key in front of it for the owner of the room; or an empty place.

## Fur of each slot, as CoopAlly paints it.
const FUR: Array[Color] = [Color("e8772e"), Color("4f94f0"), Color("54c95f"), Color("b863e8"), Color("f2ece0")]

@export var empty_color := Color(0.25, 0.23, 0.22)

@onready var _dot: Panel = %Dot
@onready var _name: Label = %PlayerName
@onready var _key: TextureRect = %Key
@onready var _load: CoopLoadBar = %Load


static func fur_of(slot: int) -> Color:
	return FUR[slot % FUR.size()]


## player_name is empty for a free place.
func show_player(slot: int, player_name: String, is_owner: bool) -> void:
	var is_here := player_name != ""
	_dot.self_modulate = fur_of(slot) if is_here else empty_color
	_name.text = player_name if is_here else tr(&"coop.free_place")
	_key.visible = is_owner and is_here
	_load.visible = is_here
	modulate.a = 1.0 if is_here else 0.6


## share: 0 to 1.
func show_load(share: float) -> void:
	_load.show_share(share)
