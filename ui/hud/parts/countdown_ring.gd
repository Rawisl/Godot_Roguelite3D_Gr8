class_name CountdownRing
extends Control
## A round countdown: a dark disc, a faint track and a gold arc that shrinks as share goes to 0.

@export var disc_color := Color(0.051, 0.059, 0.075, 0.75)
@export var track_color := Color(0.969, 0.894, 0.749, 0.25)
@export var arc_color := Color("#E8C25A")
@export var width := 9.0

var share := 1.0:
	set(value):
		share = clampf(value, 0.0, 1.0)
		queue_redraw()


func _draw() -> void:
	var centre := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - width * 0.5
	draw_circle(centre, radius, disc_color)
	draw_arc(centre, radius, 0.0, TAU, 96, track_color, width, true)
	if share > 0.0:
		draw_arc(centre, radius, -PI * 0.5, -PI * 0.5 + TAU * share, 96, arc_color, width, true)
