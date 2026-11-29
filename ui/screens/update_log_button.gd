extends Button

const FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
var unread := 0:
	set(value):
		unread = value
		queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	var gold := Color("#ffe1a3") if is_hovered() or has_focus() else Color("#dfbd7f")
	draw_set_transform(center, 0, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-16),Vector2(5,-11),Vector2(2,4),Vector2(0,7),Vector2(-2,4),Vector2(-5,-11)]), gold)
	draw_colored_polygon(PackedVector2Array([Vector2(0,9),Vector2(4,13),Vector2(0,17),Vector2(-4,13)]), gold)
	if unread > 0:
		var badge := Vector2(size.x * 0.5 - 4, -size.y * 0.5 + 4)
		draw_circle(badge, 14, Color("#6b201c"), true, -1, true)
		draw_circle(badge, 12, Color("#c63335"), true, -1, true)
		draw_string(FONT, badge + Vector2(-14, 5), str(unread), HORIZONTAL_ALIGNMENT_CENTER, 28, 14, Color.WHITE)
