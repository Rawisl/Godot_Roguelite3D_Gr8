class_name SkillPickBubble
extends Control
## The speech bubble of a held skill that may be given up for a new one (SkillSwapScreen): a white box with a thick dark
## line and round corners, its point at the bottom left. Two draw calls: the box and the words.

@export var words: StringName = &"swap.pick_me"
@export var font: Font
@export var font_size := 30
@export var words_color := Color("1a1412")
@export var fill_color := Color("ffffff")
@export var line_color := Color("1a1412")
@export var line_width := 5.0
@export var corner := 14.0
## Room round the words.
@export var padding := Vector2(20, 12)
## Height of the point, its width where it leaves the box, and how far from the left edge it does.
@export var point_height := 26.0
@export var point_width := 24.0
@export var point_from := 26.0
## Kept free to the edges of the screen.
@export var margin := 8.0

var _box := Vector2.ZERO


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_fit()


## Puts the tip of the point here, in the coordinates of the parent. The bubble stays on the screen, its point with it.
func point_at(tip: Vector2) -> void:
	var room := get_parent_area_size()
	position = Vector2(clampf(tip.x - point_from, margin, maxf(margin, room.x - _box.x - margin)), tip.y - _box.y - point_height)


func _fit() -> void:
	var text := font.get_string_size(tr(words), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	_box = (text + padding * 2.0).ceil()
	size = _box + Vector2(0.0, point_height)
	queue_redraw()


func _draw() -> void:
	var mesh := WoodMesh.new(get_canvas_item())
	var inset := line_width * 0.5
	var box := Rect2(Vector2.ZERO, _box).grow(-inset)
	var tip := Vector2(point_from, _box.y + point_height - inset)
	var rounded := _rounded(box)
	mesh.fill(rounded, fill_color)
	mesh.fill(PackedVector2Array([Vector2(point_from, box.end.y), Vector2(point_from + point_width, box.end.y), tip]), fill_color)
	# The line goes round the box and out along the point, which leaves the bottom edge open.
	var line := PackedVector2Array([Vector2(point_from, box.end.y)])
	line.append_array(rounded)
	line.append_array(PackedVector2Array([Vector2(point_from + point_width, box.end.y), tip]))
	mesh.path(line, line_width, line_color, true)
	mesh.flush()
	var at := Vector2(padding.x, padding.y + font.get_ascent(font_size))
	draw_string(font, at, tr(words), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, words_color)


## The box with round corners, from the bottom left one clockwise to the bottom right one.
func _rounded(box: Rect2) -> PackedVector2Array:
	var points := PackedVector2Array()
	var inner := box.grow(-corner)
	var middles := [Vector2(inner.position.x, inner.end.y), inner.position, Vector2(inner.end.x, inner.position.y), inner.end]
	for i in 4:
		for j in 7:
			points.append(middles[i] + Vector2.from_angle(PI * 0.5 + (i + j / 6.0) * PI * 0.5) * corner)
	return points
