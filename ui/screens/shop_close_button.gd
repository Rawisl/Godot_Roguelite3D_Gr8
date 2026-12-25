extends Button

@export_group("Colours")
## Drop shadow under the button.
@export var drop_shadow := Color("#211711")
## Outer ring when hovered or focused.
@export var rim_active := Color("#c7a06a")
## Outer ring when idle.
@export var rim_idle := Color("#92714d")
## Inner disc when hovered or focused.
@export var face_active := Color("#735243")
## Inner disc when idle.
@export var face_idle := Color("#483b33")
## The X mark.
@export var cross_mark := Color("#ffebbc")
@export_group("")

func _ready() -> void:
	for changed in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		changed.connect(queue_redraw)

func _draw() -> void:
	var center := size * 0.5
	var active := is_hovered() or has_focus(true)
	var radius := minf(size.x, size.y) * 0.39
	draw_circle(center + Vector2(1, 3), radius + 2, drop_shadow, true, -1, true)
	draw_circle(center, radius, rim_active if active else rim_idle, true, -1, true)
	draw_circle(center, radius - 3, face_active if active else face_idle, true, -1, true)
	var d := radius * (0.34 if button_pressed else 0.4)
	for side in [-1, 1]:
		var arm := Vector2(d, d * side)
		draw_line(center - arm, center + arm, cross_mark, 4, true)
