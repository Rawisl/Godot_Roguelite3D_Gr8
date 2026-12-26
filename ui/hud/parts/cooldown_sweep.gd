class_name CooldownSweep
extends Control
## A ring that empties clockwise from the top as a cooldown runs out, or in wedge mode a dark
## wedge over a round cell that shrinks the same way. Drawn, so it needs no texture.

@export var ring_color := Color(0.9098, 0.7608, 0.3529)
@export var track_color := Color(0.1647, 0.1843, 0.2275)
@export var ring_width := 4.0
@export var point_count := 48
@export var wedge := false
## The dark fill of wedge mode.
@export var wedge_color := Color(0.0510, 0.0588, 0.0745, 0.72)
## The colour of the ring or wedge while the skill can still be used (a charge is ready and the next one counts back).
@export var faint_color := Color(1.0, 1.0, 1.0, 0.28)

## Draws the sweep in faint_color.
var faint := false:
	set(value):
		if value == faint:
			return
		faint = value
		queue_redraw()

## Share of the cooldown still left, 0..1.
var ratio := 0.0:
	set(value):
		value = clampf(value, 0.0, 1.0)
		if is_equal_approx(value, ratio):
			return
		ratio = value
		queue_redraw()

func _draw() -> void:
	if wedge:
		_draw_wedge()
		return
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - ring_width * 0.5
	var mesh := WoodMesh.new(get_canvas_item())
	mesh.arc(center, radius, 0.0, TAU, ring_width, track_color, point_count)
	if ratio > 0.0:
		var start := -PI * 0.5
		mesh.arc(center, radius, start, start + TAU * ratio, ring_width, faint_color if faint else ring_color, point_count)
	mesh.flush()

## The part already cooled down grows clockwise from the top, the rest stays dark.
func _draw_wedge() -> void:
	if ratio <= 0.0:
		return
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	var start := -PI * 0.5 + TAU * (1.0 - ratio)
	var steps := maxi(ceili(point_count * ratio), 2)
	# A full wedge is a plain circle, so the polygon never closes on itself.
	if ratio >= 0.999:
		draw_circle(center, radius, faint_color if faint else wedge_color)
		return
	var points := PackedVector2Array([center])
	for i in steps + 1:
		points.append(center + Vector2.from_angle(start + TAU * ratio * i / steps) * radius)
	draw_colored_polygon(points, faint_color if faint else wedge_color)
