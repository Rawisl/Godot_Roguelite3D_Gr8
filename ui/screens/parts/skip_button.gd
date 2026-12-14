@tool
class_name SkipButton
extends BaseButton
## Round |>> button with a ring that fills as the auto close countdown runs.

## Share of the countdown already gone, 0 to 1.
@export_range(0.0, 1.0) var progress := 0.0:
	set(value):
		progress = value
		queue_redraw()
@export var fill := Color("#1f3a27")
@export var ring := Color("#e8c25a")
@export var ink := Color("#f2efe6")


func _ready() -> void:
	# GameState takes the focus away from HUD buttons during a run, and a button that loses it while
	# held drops the press.
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for signal_name in [&"mouse_entered", &"mouse_exited"]:
		connect(signal_name, queue_redraw)


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	var c := size * 0.5
	var lit := is_hovered()
	draw_circle(c, r * 0.9, fill.lightened(0.12) if lit else fill, true, -1.0, true)
	draw_arc(c, r * 0.9, 0.0, TAU, 48, Color(ring, 0.25), r * 0.1, true)
	if progress > 0.0:
		draw_arc(c, r * 0.9, -PI * 0.5, -PI * 0.5 + TAU * progress, 48, ring, r * 0.1, true)
	var s := r * 0.3
	for dx: float in [-0.9, 0.05]:
		var x := c.x + dx * s
		draw_colored_polygon(PackedVector2Array([Vector2(x, c.y - s * 0.8), Vector2(x + s * 0.85, c.y), Vector2(x, c.y + s * 0.8)]), ink)
	draw_rect(Rect2(Vector2(c.x + s * 0.95, c.y - s * 0.8), Vector2(s * 0.22, s * 1.6)), ink)
