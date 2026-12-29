class_name SparkCounter
extends PanelContainer
## The black spots the commander carries for the soul lamps of the dark point, beside the Dark Seals: a small flame and
## how many of how many. The flame is dim while there are none. Gone once the whole map lights up, when the lamps rest.
## Built in code; the colours are exports.

## Place on the plate, in its own pixels: right of the SealCounter.
@export var plate_offset := Vector2(506.0, 244.0)
@export var icon_size := 42.0
@export var flame_color := Color(0.25, 0.81, 1.0, 1.0)
@export var core_color := Color(0.93, 1.0, 1.0, 1.0)
@export var empty_color := Color(0.3, 0.33, 0.4, 1.0)

var _value := Label.new()
var _icon := _FlameIcon.new()


## A drop of flame with a light heart.
class _FlameIcon extends Control:
	var outer := Color.WHITE
	var heart := Color.WHITE

	func _draw() -> void:
		_drop(size * Vector2(0.5, 0.62), size.x * 0.27, outer)
		_drop(size * Vector2(0.5, 0.68), size.x * 0.13, heart)

	func _drop(middle: Vector2, radius: float, color: Color) -> void:
		var outline := PackedVector2Array([middle + Vector2(0.0, -radius * 2.1)])
		for i in 17:
			outline.append(middle + Vector2.from_angle(lerpf(-0.45, PI + 0.45, i / 16.0)) * radius)
		draw_colored_polygon(outline, color)


func _ready() -> void:
	name = "SparkCounter"
	position = plate_offset
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	tooltip_text = tr(&"hud.soul_sparks.tip")
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 2)
	add_child(row)
	_icon.custom_minimum_size = Vector2(icon_size, icon_size)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_icon)
	_value.theme_type_variation = &"HudLabel"
	_value.add_theme_constant_override(&"outline_size", 4)
	_value.add_theme_font_size_override(&"font_size", 28)
	_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_value)
	EventBus.soul_sparks_changed.connect(show_count)
	EventBus.hidden_wave_started.connect(hide.unbind(1))
	EventBus.run_started.connect(show)
	var lamps := SoulLamps.find(get_tree())
	if lamps != null:
		show_count(lamps.carried, lamps.data.carry_most)


func show_count(carried: int, most: int) -> void:
	_value.text = "%d/%d" % [carried, most]
	_icon.outer = flame_color if carried > 0 else empty_color
	_icon.heart = core_color if carried > 0 else empty_color
	_icon.queue_redraw()
