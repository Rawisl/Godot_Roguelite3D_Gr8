class_name CoopLoadBar
extends ProgressBar
## How much of the map somebody in the waiting room has loaded. The bar glides from one report to the next.

## Seconds to the share that was told last.
@export var glide := 0.25
@export var ready_color := Color(0.62, 0.85, 0.45)
@export var busy_color := Color(0.9647, 0.9176, 0.8157)

@onready var _text: Label = %LoadText

var _share := -1.0
var _way: Tween


## share: 0 to 1. idle_key is what stands on the bar as long as nothing is loaded; without it that is 0%.
func show_share(share: float, idle_key := &"") -> void:
	if share == _share:
		return
	_share = share
	if share >= 1.0:
		_text.text = tr(&"coop.loaded")
	else:
		_text.text = tr(idle_key) if share <= 0.0 and idle_key != &"" else "%d%%" % floori(share * 100.0)
	_text.add_theme_color_override(&"font_color", ready_color if share >= 1.0 else busy_color)
	if _way != null:
		_way.kill()
	if share < value or not is_visible_in_tree():
		value = share
		return
	_way = create_tween()
	_way.tween_property(self, ^"value", share, glide)
