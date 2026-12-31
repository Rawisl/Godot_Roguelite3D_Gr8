class_name StatPentagon
extends Control
## A few numbers as one shape: each has a corner, the first at the top and the rest clockwise, and the shape reaches as
## far to it as the number's share of the best. Name and number stand by each corner. Changing the numbers moves the shape.

const FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
const WORDS_FONT := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")

@export var radius := 104.0
@export var middle := Vector2(286.0, 156.0)
@export var rings := 4
@export var move_time := 0.25
@export var font_size := 22
@export_group("Colours")
@export var back_color := Color("#1c1612")
@export var line_color := Color("#6b5642")
@export var edge_color := Color("#c9b08a")
@export var fill_color := Color(0.886, 0.71, 0.416, 0.5)
@export var rim_color := Color("#ffc83d")
@export var words_color := Color("#d1bd9e")
@export var number_color := Color("#fff1cb")

## Name and number of each corner as they are written.
var entries: Array[PackedStringArray] = []
## How far the shape reaches to each corner now, 0 to 1.
var shares := PackedFloat32Array()

var _motion: Tween


## shares_now has the share of each entry, 0 to 1.
func show_stats(named: Array[PackedStringArray], shares_now: PackedFloat32Array) -> void:
	entries = named
	if _motion != null:
		_motion.kill()
	var from := shares.duplicate()
	from.resize(shares_now.size())
	_motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion.tween_method(_move.bind(from, shares_now), 0.0, 1.0, move_time)


func _move(way: float, from: PackedFloat32Array, to: PackedFloat32Array) -> void:
	shares.resize(to.size())
	for index in to.size():
		shares[index] = lerpf(from[index], to[index], way)
	queue_redraw()


func _corner(index: int, share: float) -> Vector2:
	return middle + Vector2.UP.rotated(TAU * index / entries.size()) * radius * share


func _outline(reach: Callable) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in entries.size():
		points.append(_corner(index, reach.call(index)))
	return points


func _draw() -> void:
	if entries.size() < 3 or shares.size() != entries.size():
		return
	draw_colored_polygon(_outline(func(_index: int) -> float: return 1.0), back_color)
	for ring in range(1, rings + 1):
		var line := _outline(func(_index: int) -> float: return float(ring) / rings)
		line.append(line[0])
		draw_polyline(line, edge_color if ring == rings else line_color, 3.0 if ring == rings else 1.5, true)
	for index in entries.size():
		draw_line(middle, _corner(index, 1.0), line_color, 1.5, true)
	# Never quite flat, or it could not be filled.
	var shape := _outline(func(index: int) -> float: return maxf(shares[index], 0.04))
	draw_colored_polygon(shape, fill_color)
	shape.append(shape[0])
	draw_polyline(shape, rim_color, 3.0, true)
	for index in entries.size():
		draw_circle(shape[index], 5.0, rim_color, true, -1.0, true)
		_write(index)


## Beside its corner on the left and the right, over it at the top, under it at the bottom.
func _write(index: int) -> void:
	var side := Vector2.UP.rotated(TAU * index / entries.size())
	var at := middle + side * (radius + 14.0)
	var words := entries[index]
	var wide := WORDS_FONT.get_string_size(words[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var number := FONT.get_string_size(words[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if absf(side.x) < 0.1:
		var left := at.x - (wide + 10.0 + number) * 0.5
		draw_string(WORDS_FONT, Vector2(left, at.y), words[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, words_color)
		draw_string(FONT, Vector2(left + wide + 10.0, at.y), words[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, number_color)
		return
	var drop := 18.0 if side.y > 0.0 else 0.0
	var shift := Vector2(-wide if side.x < 0.0 else 0.0, drop)
	draw_string(WORDS_FONT, at + shift, words[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, words_color)
	draw_string(FONT, at + Vector2(-number if side.x < 0.0 else 0.0, drop + font_size + 4.0), words[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, number_color)
