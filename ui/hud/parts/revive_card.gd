class_name ReviveCard
extends Button
## One revive buff card: its key on top, an icon, the size of the buff and what it raises. The pick
## lights the chosen card and fades the others.

## Card look while it waits, once picked, and when another card was picked.
@export var faded_alpha := 0.45

@onready var _key: Label = %Key
@onready var _icon: TextureRect = %Icon
@onready var _value: Label = %Value
@onready var _what: Label = %What
@onready var _picked_badge: Control = %PickedBadge
@onready var _picked_text: Label = %PickedText


func show_buff(key: String, icon: Texture2D, value: String, what: String) -> void:
	_key.text = key
	_icon.texture = icon
	_value.text = value
	_what.text = what
	_picked_text.text = tr(&"hud.revive.picked")


## picked lights this card; faded dims it because another card was picked.
func show_state(picked: bool, faded: bool) -> void:
	set_pressed_no_signal(picked)
	disabled = faded
	_picked_badge.visible = picked
	modulate.a = faded_alpha if faded else 1.0
