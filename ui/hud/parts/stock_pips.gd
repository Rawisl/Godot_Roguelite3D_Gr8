class_name StockPips
extends Control
## How many of an item the commander carries, as a row of small diamonds: filled ones are carried.

@export var size_px := 18.0
@export var gap := 8.0
@export var full_color := Color("#E8C25A")
@export var rim_color := Color("#F7E4BF")

var _count := 0
var _max := 0


func show_count(count: int, max_count: int) -> void:
	if count == _count and max_count == _max:
		return
	_count = count
	_max = max_count
	custom_minimum_size = Vector2(max_count * size_px + maxi(max_count - 1, 0) * gap, size_px)
	queue_redraw()


func _draw() -> void:
	var half := size_px * 0.5
	var mesh := WoodMesh.new(get_canvas_item())
	for i in _max:
		var centre := Vector2(half + i * (size_px + gap), size.y * 0.5)
		var points := PackedVector2Array([centre + Vector2(0, -half), centre + Vector2(half, 0),
				centre + Vector2(0, half), centre + Vector2(-half, 0)])
		if i < _count:
			mesh.fill(points, full_color)
		mesh.path(points, 2.0, full_color if i < _count else rim_color, true)
	mesh.flush()
