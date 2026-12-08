class_name BuildOption
extends Button
## One tower the Build panel offers: its icon in a crest, the name, its numbers, the gold price and,
## when it cannot be built, the reason with a lock. The panel connects pressed and the hover preview.

@onready var _content: Control = %Content
@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %NameLabel
@onready var _stats: Label = %StatsLabel
@onready var _warning: Label = %WarningLabel
@onready var _lock: TextureRect = %Lock
@onready var _price_box: Control = %PriceBox
@onready var _price: Label = %Price


func _ready() -> void:
	_content.minimum_size_changed.connect(_fit_height)


## An empty warning means the tower can be built now. A negative cost hides the price.
func show_option(icon: Texture2D, title: String, stats: String, warning: String, cost: int = -1) -> void:
	disabled = warning != ""
	_icon.texture = icon
	_name.text = title
	_stats.text = stats
	_warning.text = warning
	_warning.visible = disabled
	_lock.visible = disabled
	_price_box.visible = cost >= 0
	_price.text = str(cost)
	modulate.a = 0.7 if disabled else 1.0
	tooltip_text = warning if disabled else stats


## Wrapped labels know their height only once they have their width.
func _fit_height() -> void:
	custom_minimum_size.y = maxf(76.0, _content.get_combined_minimum_size().y + _content.offset_top - _content.offset_bottom)
