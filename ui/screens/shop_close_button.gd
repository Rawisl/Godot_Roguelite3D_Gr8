extends Button

func _ready() -> void:
	for changed in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		changed.connect(queue_redraw)

func _draw() -> void:
	var center := size * 0.5
	var active := is_hovered() or has_focus()
	var radius := minf(size.x, size.y) * 0.39
	draw_circle(center + Vector2(1, 3), radius + 2, Color("#211711"), true, -1, true)
	draw_circle(center, radius, Color("#c7a06a") if active else Color("#92714d"), true, -1, true)
	draw_circle(center, radius - 3, Color("#735243") if active else Color("#483b33"), true, -1, true)
	var d := radius * (0.34 if button_pressed else 0.4)
	for side in [-1, 1]:
		var arm := Vector2(d, d * side)
		draw_line(center - arm, center + arm, Color("#ffebbc"), 4, true)
