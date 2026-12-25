class_name SealCounter
extends PanelContainer
## The Dark Seals of the dark point, just under the HUD's status plate: a rune and how many sacrifices there were. The
## ring round the rune fills toward the next surge. Swells once on each new seal. Built in code; the
## colours are exports.

## Place on the plate, in its own pixels: below its edge, right of the status effects.
@export var plate_offset := Vector2(400.0, 244.0)
@export var pop_time := 0.28
@export var pop_scale := 1.35
@export var icon_size := 42.0
@export var rune_color := Color(0.86, 0.25, 0.42, 1.0)
@export var ring_color := Color(0.35, 0.2, 0.4, 1.0)

var _value := Label.new()
var _icon := _SealIcon.new()
var _tween: Tween


## A diamond with an eye in it, and the ring that fills round it.
class _SealIcon extends Control:
	var rune := Color.WHITE
	var ring := Color.WHITE
	var share := 0.0

	func _draw() -> void:
		var middle := size * 0.5
		var r := size.x * 0.42
		draw_arc(middle, r, 0.0, TAU, 32, ring, 3.0, true)
		if share > 0.0:
			draw_arc(middle, r, -PI * 0.5, -PI * 0.5 + TAU * share, 32, rune, 4.0, true)
		var d := r * 0.62
		draw_colored_polygon([middle + Vector2(0, -d), middle + Vector2(d * 0.7, 0), middle + Vector2(0, d), middle + Vector2(-d * 0.7, 0)], rune)
		draw_circle(middle, d * 0.26, ring)


func _ready() -> void:
	name = "SealCounter"
	position = plate_offset
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 4)
	add_child(row)
	_icon.custom_minimum_size = Vector2(icon_size, icon_size)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.rune = rune_color
	_icon.ring = ring_color
	row.add_child(_icon)
	_value.theme_type_variation = &"HudLabel"
	_value.custom_minimum_size = Vector2(52, 0)
	_value.add_theme_constant_override(&"outline_size", 4)
	_value.add_theme_font_size_override(&"font_size", 28)
	_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_value)
	EventBus.dark_seals_changed.connect(_on_seals_changed)
	var rules := DemonRules.find(get_tree())
	_show(rules.seals if rules != null else 0, rules.data.seals_per_surge if rules != null else 1)


## The number shown.
func get_count() -> int:
	return int(_value.text)


func _show(count: int, per_surge: int) -> void:
	per_surge = maxi(1, per_surge)
	_value.text = str(count)
	_icon.share = float(count % per_surge) / per_surge
	_icon.queue_redraw()
	tooltip_text = tr(&"hud.dark_seals.tip").format({"per": per_surge})


func _on_seals_changed(count: int, per_surge: int) -> void:
	var grew := count > get_count()
	_show(count, per_surge)
	if not grew:
		return
	pivot_offset = size * 0.5
	if _tween != null:
		_tween.kill()
	scale = Vector2.ONE
	_tween = create_tween().set_ignore_time_scale()
	_tween.tween_property(self, ^"scale", Vector2.ONE * pop_scale, pop_time * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"scale", Vector2.ONE, pop_time * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
