class_name CoopPlayerCard
extends PanelContainer
## What hangs over a player in the waiting room: the name in the colour of that fox, a key in front of it for the owner
## of the room, the ping, and how much of the map is loaded there.

## Fur of each slot, as CoopAlly paints it.
const FUR: Array[Color] = [Color("e8772e"), Color("4f94f0"), Color("b863e8"), Color("f2ece0"), Color("54c95f")]

@export var good_ping := Color(0.62, 0.85, 0.45)
@export var slow_ping := Color(1.0, 0.75, 0.3)
## Milliseconds from which a ping counts as slow.
@export var slow_from := 100
## The fur is dark for a text.
@export_range(0.0, 1.0) var name_lightened := 0.25
## A longer name is cut.
@export var name_width_max := 260.0

@onready var _name: Label = %PlayerName
@onready var _key: TextureRect = %Key
@onready var _ping: Label = %Ping
@onready var _load: CoopLoadBar = %Load


static func fur_of(slot: int) -> Color:
	return FUR[slot % FUR.size()]


## player_name is empty for a free place, which shows nothing.
func show_player(slot: int, player_name: String, is_owner: bool) -> void:
	visible = player_name != ""
	_key.visible = is_owner and visible
	if _name.text == player_name:
		return
	_name.text = player_name
	_name.add_theme_color_override(&"font_color", fur_of(slot).lightened(name_lightened))
	var wide := _name.get_theme_font(&"font").get_string_size(player_name, HORIZONTAL_ALIGNMENT_LEFT, -1, _name.get_theme_font_size(&"font_size")).x
	_name.custom_minimum_size.x = minf(ceilf(wide) + 2.0, name_width_max)


## share: 0 to 1.
func show_load(share: float) -> void:
	_load.show_share(share)


## In milliseconds; nothing is shown before the first one is known.
func show_ping(milliseconds: int) -> void:
	_ping.visible = milliseconds > 0
	_ping.text = UiFormat.tr_fmt(&"coop.ping_ms", {"ping": milliseconds})
	_ping.add_theme_color_override(&"font_color", slow_ping if milliseconds >= slow_from else good_ping)


## Hangs with the middle of its lower edge there, inside the screen.
func hang_at(spot: Vector2) -> void:
	reset_size()
	var least := Vector2.ZERO
	var most := (get_viewport_rect().size - size).max(least)
	position = (spot - Vector2(size.x * 0.5, size.y)).clamp(least, most)
