extends BaseButton

@export var points_left := false

func _draw() -> void:
	var highlighted := is_hovered() or has_focus()
	var edge := Color("#463021")
	var brass := Color("#c9934d")
	var bevel := Color("#ffe2a1")
	if disabled:
		brass = Color("#88684a")
		bevel = Color("#a68a67")
	elif highlighted:
		brass = Color("#e4ac59")
		bevel = Color("#fff1c8")
	var origin := size * 0.5
	if is_pressed() and not disabled:
		origin.y += 2
	draw_set_transform(origin, 0.0, Vector2(-1 if points_left else 1, 1))
	var shape := PackedVector2Array([Vector2(-19,-7),Vector2(0,-7),Vector2(-2,-21),
		Vector2(22,0),Vector2(-2,21),Vector2(0,7),Vector2(-19,7),Vector2(-15,0)])
	draw_colored_polygon(shape, brass)
	draw_colored_polygon(PackedVector2Array([shape[2],shape[3],Vector2(4,0)]), bevel)
	shape.append(shape[0])
	draw_polyline(shape, edge, 3, true)
	draw_line(Vector2(-15,-4),Vector2(1,-4),bevel,2,true)
