extends Resource
## Sizes are fractions of the shorter side of the usable menu area.
@export_range(0.05, 0.25, 0.005) var button_fraction := 0.09
@export_range(0.0, 0.12, 0.005) var edge_fraction := 0.04
@export_range(0.0, 0.12, 0.005) var gap_fraction := 0.03

## buttons stand in the top right corner, the first one outermost; a hidden one leaves no gap.
func apply(layout: Control, buttons: Array[Button]) -> void:
	var area := Rect2(Vector2.ZERO, layout.size)
	if not OS.has_feature("web"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		safe.position -= Vector2(DisplayServer.window_get_position())
		var to_ui := layout.size / Vector2(DisplayServer.window_get_size()).max(Vector2.ONE)
		var clipped := area.intersection(Rect2(safe.position * to_ui, safe.size * to_ui))
		if clipped.has_area():
			area = clipped
	var short_edge := minf(area.size.x, area.size.y)
	var side := short_edge * button_fraction
	var corner := Vector2(area.end.x, area.position.y) + Vector2(-1, 1) * short_edge * edge_fraction
	for button in buttons:
		# Scale the artwork, unread badge and touch target together.
		button.scale = Vector2.ONE * side / button.size.x
		button.position = corner - Vector2(side, 0)
		if button.visible:
			corner.x -= side + short_edge * gap_fraction
