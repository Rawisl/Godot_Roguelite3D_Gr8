class_name StallButton
extends Button
## A stall row's button: a word, a price chip, or both. Its labels are children, which do not take
## the button's font colours, so show_offer() paints them for each state.

## Word colour while it can be pressed, while it cannot, and when only the money is short.
@export var ready_color := Color("#2A1A06")
@export var off_color := Color("#7D7F86")
@export var short_color := Color("#F2EFE6")
## Price colour when the money is short.
@export var short_price_color := Color("#E5484D")

## Narrowest the button gets, and the room kept on each side of its words.
@export var min_width := 225.0
@export var side_room := 18.0

@onready var _content: Control = %Content
@onready var _word: Label = %Word
@onready var _chip: Control = %Chip
@onready var _price_icon: TextureRect = %PriceIcon
@onready var _price: Label = %Price


## word may be empty; a negative price hides the chip. affordable false paints the price red on a
## dark button, so a player sees it is the money that is short.
func show_offer(word: String, icon: Texture2D, price: int, usable: bool, affordable: bool = true) -> void:
	disabled = not usable
	_word.text = word
	_word.visible = word != ""
	_chip.visible = price >= 0
	# A price alone needs no chip behind it; next to a word the chip keeps the two apart.
	_chip.self_modulate.a = 0.0 if word == "" else 1.0
	_price_icon.texture = icon
	_price.text = str(price)
	var colour := ready_color if usable else (short_color if not affordable else off_color)
	_word.add_theme_color_override(&"font_color", colour)
	_price.add_theme_color_override(&"font_color", short_price_color if not affordable else colour)
	_price_icon.modulate.a = 1.0 if usable or not affordable else 0.45
	# The words sit on top of the button rather than in it, so its width follows them by hand.
	custom_minimum_size.x = maxf(min_width, _content.get_combined_minimum_size().x + side_room * 2.0)
