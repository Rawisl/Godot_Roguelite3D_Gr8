@tool
class_name EndIcon
extends Control
## Round badge with a simple drawn icon, for the stat tiles of the victory and run end panels.
## Drawn rather than imported so it scales cleanly and follows the panel tone.

enum Kind { CLOCK, MEDAL, KILLS, LEVEL, FLAG, TIP, TROPHY }

@export var kind: Kind = Kind.CLOCK:
	set(value):
		kind = value
		queue_redraw()
## Disc behind the icon; fully transparent draws the icon alone.
@export var disc_colour := Color("#2f8a45"):
	set(value):
		disc_colour = value
		queue_redraw()
@export var ink := Color("#f2efe6"):
	set(value):
		ink = value
		queue_redraw()


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	var c := size * 0.5
	if disc_colour.a > 0.0:
		draw_circle(c, r, disc_colour, true, -1.0, true)
	var line := maxf(2.0, r * 0.12)
	match kind:
		Kind.CLOCK:
			draw_arc(c, r * 0.52, 0.0, TAU, 40, ink, line, true)
			draw_line(c, c + Vector2(0, -r * 0.34), ink, line, true)
			draw_line(c, c + Vector2(r * 0.24, r * 0.08), ink, line, true)
		Kind.MEDAL:
			draw_colored_polygon(_pts(c, r, [Vector2(-0.38, -0.62), Vector2(-0.14, -0.62), Vector2(0.08, -0.1), Vector2(-0.16, -0.1)]), ink)
			draw_colored_polygon(_pts(c, r, [Vector2(0.38, -0.62), Vector2(0.14, -0.62), Vector2(-0.08, -0.1), Vector2(0.16, -0.1)]), ink)
			draw_circle(c + Vector2(0, r * 0.2), r * 0.34, ink, true, -1.0, true)
			draw_circle(c + Vector2(0, r * 0.2), r * 0.18, disc_colour if disc_colour.a > 0.0 else Color(0, 0, 0, 0.5), true, -1.0, true)
		Kind.KILLS:
			# Skull with a sword driven down through it.
			draw_circle(c + Vector2(0, -r * 0.06), r * 0.34, ink, true, -1.0, true)
			draw_rect(Rect2(c + Vector2(-r * 0.2, r * 0.12), Vector2(r * 0.4, r * 0.26)), ink)
			var hole := disc_colour if disc_colour.a > 0.0 else Color.BLACK
			draw_circle(c + Vector2(-r * 0.13, -r * 0.06), r * 0.09, hole, true, -1.0, true)
			draw_circle(c + Vector2(r * 0.13, -r * 0.06), r * 0.09, hole, true, -1.0, true)
			draw_line(c + Vector2(r * 0.62, -r * 0.62), c + Vector2(-r * 0.5, r * 0.5), ink, line * 0.9, true)
			draw_line(c + Vector2(r * 0.28, -r * 0.6), c + Vector2(r * 0.6, -r * 0.28), ink, line, true)
		Kind.LEVEL:
			draw_colored_polygon(_pts(c, r, [Vector2(0, -0.6), Vector2(0.46, -0.08), Vector2(0.18, -0.08),
				Vector2(0.18, 0.52), Vector2(-0.18, 0.52), Vector2(-0.18, -0.08), Vector2(-0.46, -0.08)]), ink)
		Kind.FLAG:
			draw_line(c + Vector2(-r * 0.36, -r * 0.6), c + Vector2(-r * 0.36, r * 0.6), ink, line, true)
			draw_colored_polygon(_pts(c, r, [Vector2(-0.32, -0.58), Vector2(0.48, -0.36), Vector2(-0.32, -0.08)]), ink)
		Kind.TIP:
			draw_circle(c + Vector2(0, -r * 0.14), r * 0.36, ink, true, -1.0, true)
			draw_rect(Rect2(c + Vector2(-r * 0.18, r * 0.12), Vector2(r * 0.36, r * 0.24)), ink)
			draw_line(c + Vector2(-r * 0.14, r * 0.48), c + Vector2(r * 0.14, r * 0.48), ink, line, true)
		Kind.TROPHY:
			draw_colored_polygon(_pts(c, r, [Vector2(-0.38, -0.56), Vector2(0.38, -0.56), Vector2(0.3, -0.1),
				Vector2(0.1, 0.1), Vector2(-0.1, 0.1), Vector2(-0.3, -0.1)]), ink)
			draw_arc(c + Vector2(-r * 0.38, -r * 0.34), r * 0.18, PI * 0.5, PI * 1.5, 12, ink, line * 0.8, true)
			draw_arc(c + Vector2(r * 0.38, -r * 0.34), r * 0.18, -PI * 0.5, PI * 0.5, 12, ink, line * 0.8, true)
			draw_rect(Rect2(c + Vector2(-r * 0.07, r * 0.08), Vector2(r * 0.14, r * 0.26)), ink)
			draw_rect(Rect2(c + Vector2(-r * 0.3, r * 0.34), Vector2(r * 0.6, r * 0.16)), ink)


func _pts(c: Vector2, r: float, unit: Array[Vector2]) -> PackedVector2Array:
	var points := PackedVector2Array()
	for p in unit:
		points.append(c + p * r)
	return points
