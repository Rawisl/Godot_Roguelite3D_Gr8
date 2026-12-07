@tool
extends Node2D

const RED := Color("ff2139")
var shift := 0.0

func _process(delta: float) -> void:
	if not Engine.is_editor_hint():
		shift = fposmod(shift + delta * 115.0, 372.0)
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0, -60, 2172, 120), Color("160711"))
	for side in [-1, 1]:
		var y: int = side * 44
		draw_rect(Rect2(0, y - 8, 2172, 16), RED)
		for x in range(0, 2172, 31):
			draw_line(Vector2(x, y + 8), Vector2(x + 12, y - 8), Color("300815"), 12)
		draw_line(Vector2(0, side * 57), Vector2(2172, side * 57), RED, 4)
	var font := ThemeDB.fallback_font
	for i in range(-2, 8):
		var x := i * 372.0 + (shift if position.y > 360 else -shift)
		draw_set_transform(Vector2(x, 0))
		draw_polyline(PackedVector2Array([Vector2(-27,22), Vector2(0,-23), Vector2(27,22), Vector2(-27,22)]), RED, 5, true)
		draw_line(Vector2(0,-6), Vector2(0,8), RED, 5)
		draw_circle(Vector2(0,15), 3, RED)
		draw_string(font, Vector2(48,17), "WARNING", HORIZONTAL_ALIGNMENT_LEFT, -1, 47, RED)
		for j in 3:
			draw_line(Vector2(289+j*13,16), Vector2(300+j*13,-16), RED, 6)
	draw_set_transform(Vector2.ZERO)
	for y in range(-55,56,5):
		draw_line(Vector2(0,y), Vector2(2172,y), Color("09000a55"), 1.5)
