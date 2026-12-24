extends BaseButton

@export var points_left := false

@export_group("Colours")
## Dark outline of the arrow.
@export var edge_color := Color("#463021")
## Arrow body when idle.
@export var brass_idle := Color("#c9934d")
## Arrow bevel highlight when idle.
@export var bevel_idle := Color("#ffe2a1")
## Arrow body when disabled.
@export var brass_disabled := Color("#88684a")
## Arrow bevel when disabled.
@export var bevel_disabled := Color("#a68a67")
## Arrow body when hovered or focused.
@export var brass_hover := Color("#e4ac59")
## Arrow bevel when hovered or focused.
@export var bevel_hover := Color("#fff1c8")
@export_group("")

func _draw() -> void:
	var highlighted := is_hovered() or has_focus(true)
	var edge := edge_color
	var brass := brass_idle
	var bevel := bevel_idle
	if disabled:
		brass = brass_disabled
		bevel = bevel_disabled
	elif highlighted:
		brass = brass_hover
		bevel = bevel_hover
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
