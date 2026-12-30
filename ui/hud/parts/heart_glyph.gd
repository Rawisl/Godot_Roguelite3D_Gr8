class_name HeartGlyph
extends Control
## A heart, for the lives on an ally's card. It fills its control.

@export var color := Color("#ff5a5a")
@export var edge_color := Color("#2a0a0c")


func _draw() -> void:
	var mesh := WoodMesh.new(get_canvas_item())
	paint(mesh, size * 0.5, minf(size.x, size.y) * 0.5, color, edge_color)
	mesh.flush()


## Lays a heart round middle into a mesh that is drawn elsewhere.
static func paint(mesh: WoodMesh, middle: Vector2, half: float, fill: Color, edge: Color) -> void:
	mesh.fill(_points(middle, half), edge)
	mesh.fill(_points(middle, half * 0.8), fill)


static func _points(middle: Vector2, half: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 32:
		var t := TAU * i / 32.0
		var at := Vector2(pow(sin(t), 3.0) * 16.0, -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)))
		points.append(middle + (at + Vector2(0.0, -2.5)) * half / 16.0)
	return points
