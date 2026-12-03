@tool
class_name InkRank
extends Control
## A rank letter (C to A, or A+ to SSS) inside a hand-drawn red ink circle. The ring wobbles by a
## fixed seed so every rank looks the same each time it is shown.

const LETTER_FONT := preload("res://ui/theme/fonts/CormorantSC-Bold.ttf")

@export var rank := "A":
	set(value):
		rank = value
		queue_redraw()
@export var ring_colour := Color("#b3261e"):
	set(value):
		ring_colour = value
		queue_redraw()
@export var letter_colour := Color("#f2e6c8"):
	set(value):
		letter_colour = value
		queue_redraw()


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	var c := size * 0.5
	# Three loose strokes, slightly offset, read as one brushed ink ring.
	for stroke in 3:
		var points := PackedVector2Array()
		var steps := 72
		var start := 0.35 + stroke * 0.9
		for k in steps + 4:
			var a := start + TAU * float(k) / steps
			var wobble := sin(a * 3.0 + stroke) * 0.035 + sin(a * 7.0 + stroke * 2.0) * 0.02
			points.append(c + Vector2.from_angle(a) * r * (0.8 + wobble - stroke * 0.03))
		draw_polyline(points, Color(ring_colour, 0.9 - stroke * 0.2), r * (0.1 - stroke * 0.025), true)
	for drop: Vector2 in [Vector2(0.86, -0.42), Vector2(-0.8, 0.5), Vector2(0.62, 0.74)]:
		draw_circle(c + drop * r, r * 0.035, ring_colour, true, -1.0, true)
	if rank == "":
		return
	var font_size := int(r * (1.2 if rank.length() == 1 else 0.9 if rank.length() == 2 else 0.68))
	var width := r * 1.6
	var ascent := LETTER_FONT.get_ascent(font_size)
	var baseline := Vector2(c.x - width * 0.5, c.y + ascent * 0.36)
	draw_string_outline(LETTER_FONT, baseline, rank, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, maxi(4, int(r * 0.08)), Color(0, 0, 0, 0.85))
	draw_string(LETTER_FONT, baseline, rank, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, letter_colour)
