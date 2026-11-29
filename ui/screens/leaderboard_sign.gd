extends Control

const OAK := preload("res://ui/icons/wood/settings_oak.png")

func _draw() -> void:
	var plank := Rect2(Vector2.ZERO, size)
	draw_texture_rect(OAK, plank, false)
	draw_rect(plank.grow(-2), Color("#39281d"), false, 4)
	draw_rect(plank.grow(-6), Color("#ab8353"), false, 2)
	for x: float in [34.0, size.x - 34.0]:
		draw_line(Vector2(x,-30), Vector2(x,12), Color("#2e2928"), 8, true)
		for y in [-26,-16,-6,4]:
			draw_arc(Vector2(x,y), 5, 0, TAU, 14, Color("#aca191"), 2, true)
		draw_circle(Vector2(x,13),6,Color("#47382b"))
		draw_circle(Vector2(x,12),3,Color("#c4a374"))
