class_name SkillRound
extends SkillCell
## A round skill slot of the HUD: the whole icon, whose own rim is the outline (a red ring is added for a
## merged skill), a dark wedge with the seconds left while cooling down and the key in a small round badge
## at the top left, with the level dots on the bottom of the rim. Only the disc takes the mouse.

@export var back_color := Color(0.2471, 0.2039, 0.1725, 0.96)
## Outline of a merged skill.
@export var merged_border_color := Color(0.898, 0.282, 0.302)
@export var border_width := 2.5
## Space between the disc's edge and the dark fill behind the icon, so the fill never peeks past the rim.
@export var back_inset := 2.0
## Brightness the cell flashes to when a cooldown ends.
@export var flash_modulate := Color(2.2, 2.2, 2.2)
@export var flash_time := 0.3
## Seconds from which the countdown shows whole numbers; below it shows one decimal.
@export var whole_seconds_from := 3.0

var merged := false:
	set(value):
		merged = value
		queue_redraw()

var _tint := Color.WHITE
var _was_cooling := false
var _flash: Tween

## Whole seconds while the wait is long, tenths once it is short.
static func format_seconds(left: float, whole_from: float = 3.0) -> String:
	if left > whole_from:
		return str(ceili(left))
	return "%.1f" % (ceili(left * 10.0 - 0.001) / 10.0)

static func circle_points(area: Vector2, inset: float = 0.0, count: int = 64) -> PackedVector2Array:
	var points := PackedVector2Array()
	var radius := minf(area.x, area.y) * 0.5 - inset
	for i in count:
		points.append(area * 0.5 + Vector2.from_angle(TAU * i / count) * radius)
	return points

static func is_in_circle(point: Vector2, area: Vector2) -> bool:
	return point.distance_to(area * 0.5) <= minf(area.x, area.y) * 0.5

func clear_cooldown() -> void:
	super()
	_was_cooling = false

func _has_point(point: Vector2) -> bool:
	return is_in_circle(point, size)

func _process(delta: float) -> void:
	super(delta)
	var left := cooldown_left() if skill != null and show_cooldown else 0.0
	if left > 0.0:
		_cooldown.text = format_seconds(left, whole_seconds_from)
	elif _was_cooling and skill != null:
		_flash_cell()
	_was_cooling = left > 0.0
	_apply_tint()

func _show() -> void:
	super()
	_apply_tint()
	queue_redraw()

func _apply_tint() -> void:
	var tint := cooldown_icon_modulate if cooldown_left() > 0.0 else Color.WHITE
	if locked:
		tint *= locked_modulate
	if tint != _tint:
		_tint = tint
		queue_redraw()

func _flash_cell() -> void:
	if _flash != null:
		_flash.kill()
	modulate = flash_modulate
	_flash = create_tween().set_ignore_time_scale()
	_flash.tween_property(self, "modulate", Color.WHITE, flash_time)

func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	if skill == null:
		draw_colored_polygon(circle_points(size), empty_color)
		var dashes := maxi(roundi(TAU * radius / (dash_length * 2.0)), 1)
		var step := TAU / dashes
		for i in dashes:
			draw_arc(center, radius - dash_width * 0.5, step * i, step * (i + 0.5), 6, dash_color, dash_width, true)
		return
	draw_colored_polygon(circle_points(size, back_inset), back_color)
	if skill.icon != null:
		draw_texture_rect(skill.icon, Rect2(Vector2.ZERO, size), false, _tint)
	if merged:
		draw_arc(center, radius - border_width * 0.5, 0.0, TAU, 64, merged_border_color, border_width, true)
