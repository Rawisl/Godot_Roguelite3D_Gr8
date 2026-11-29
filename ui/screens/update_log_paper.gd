extends Button

var unread := true:
	set(value):
		unread = value
		queue_redraw()

func _draw() -> void:
	var fold := PackedVector2Array([Vector2(size.x - 20, size.y - 1), Vector2(size.x - 1, size.y - 18), size - Vector2.ONE])
	draw_colored_polygon(fold, Color("#c9ae82"))
	draw_line(Vector2(28, size.y - 13), Vector2(size.x - 31, size.y - 13), Color("#ceb78f"), 1)
	var pin := Vector2(16, 12)
	draw_circle(pin + Vector2(1, 2), 4.5, Color("#745438"), true, -1, true)
	draw_circle(pin, 3.5, Color("#c3995c"), true, -1, true)
	if unread:
		var badge := Vector2(size.x - 22, 21)
		draw_circle(badge, 13, Color("#bf3234"), true, -1, true)
		draw_line(badge - Vector2(0,7), badge + Vector2(0,2), Color.WHITE, 3, true)
		draw_circle(badge + Vector2(0,6), 1.8, Color.WHITE, true, -1, true)
