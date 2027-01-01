class_name LevelTrack
extends Control
## The levels of an ally as a row of cells, the ones it has filled, with a diamond at each level that opens a skill. The
## next level is outlined.

@export var filled_color := Color("#ffc83d")
@export var empty_color := Color("#6b5642")
@export var edge_color := Color("#120a06")
@export var next_color := Color("#8dff9e")
@export var cell_height := 9.0
@export var gap := 3.0
@export var gem := 10.0

var _level := 0
var _most := 1
var _marks := PackedInt32Array()


func show_level(level: int, most: int, marks: PackedInt32Array) -> void:
	if level == _level and most == _most and marks == _marks:
		return
	_level = level
	_most = maxi(most, 1)
	_marks = marks
	queue_redraw()


func _draw() -> void:
	var mesh := WoodMesh.new(get_canvas_item())
	var step := (size.x - gem * 2.0) / _most
	var middle := size.y * 0.5
	for i in range(1, _most + 1):
		var at := Vector2(gem + step * (i - 0.5), middle)
		var color := filled_color if i <= _level else empty_color
		var rim := next_color if i == _level + 1 else edge_color
		if _marks.has(i):
			mesh.fill(PlateLevel._gem(at, gem + 2.0), rim)
			mesh.fill(PlateLevel._gem(at, gem - 1.0), color)
			continue
		var half := Vector2(step * 0.5 - gap * 0.5, cell_height * 0.5)
		mesh.fill(_box(at, half + Vector2(1.5, 1.5)), rim)
		mesh.fill(_box(at, half - Vector2(0.5, 0.5)), color)
	mesh.flush()


static func _box(at: Vector2, half: Vector2) -> PackedVector2Array:
	return PackedVector2Array([at - half, at + Vector2(half.x, -half.y), at + half, at + Vector2(-half.x, half.y)])
