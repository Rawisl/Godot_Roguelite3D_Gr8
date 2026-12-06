class_name SuppliesBar
extends Label
## Placeholder look: the carried shop items with their keys, or the scroll cast while it runs.
## Hidden while there is nothing to show. Draws only from EventBus signals.

var _potions := 0
var _scrolls := 0
var _cast_left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	EventBus.supplies_changed.connect(_on_supplies_changed)
	EventBus.scroll_cast_changed.connect(_on_cast_changed)
	_draw_text()


func _on_supplies_changed(potions: int, scrolls: int) -> void:
	_potions = potions
	_scrolls = scrolls
	_draw_text()


func _on_cast_changed(seconds_left: float) -> void:
	_cast_left = seconds_left
	_draw_text()


func _draw_text() -> void:
	visible = _potions > 0 or _scrolls > 0 or _cast_left > 0.0
	if _cast_left > 0.0:
		text = UiFormat.tr_fmt(&"hud.supplies.casting", {"seconds": "%.1f" % _cast_left})
		return
	text = UiFormat.tr_fmt(&"hud.supplies.items", {
		"potion_key": TownStallPanel.key_text(TownSupplies.ACTION_POTION), "potions": _potions,
		"scroll_key": TownStallPanel.key_text(TownSupplies.ACTION_SCROLL), "scrolls": _scrolls})
