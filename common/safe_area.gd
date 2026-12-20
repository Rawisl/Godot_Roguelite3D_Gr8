class_name SafeArea
extends RefCounted
## The part of the screen at the edges that the device keeps for itself: the notch and the home bar
## of an iPhone. A native build asks the display server; a web build asks the page, which reads the
## browser's env(safe-area-inset-*) (window.gr8SafeInsets in export_templates/game_web.html), since
## the page covers the whole screen (viewport-fit=cover) and the display server knows nothing of it.


## A bottom inset in canvas units to use instead of the device's; negative for none. For tests and
## previews on a desktop, which keeps no strip.
static var bottom_override := -1.0


## The bottom inset in `control`'s own units; 0 where nothing is kept.
static func bottom_inset(control: Control) -> float:
	var screen_px := bottom_override if bottom_override >= 0.0 else _bottom_inset_screen(control)
	if screen_px <= 0.0:
		return 0.0
	var scale_y := control.get_global_transform_with_canvas().get_scale().y
	return screen_px / maxf(scale_y, 0.001)


## The bottom inset in canvas units of `control`'s viewport.
static func _bottom_inset_screen(control: Control) -> float:
	var canvas := control.get_viewport_rect().size
	if OS.has_feature("web"):
		var raw: Variant = JavaScriptBridge.eval("window.gr8SafeInsets ? window.gr8SafeInsets() : ''", true)
		var parts := str(raw).split(",")
		if parts.size() < 6:
			return 0.0
		var page_height := float(parts[5])
		return float(parts[2]) * canvas.y / page_height if page_height > 0.0 else 0.0
	var window := Vector2(DisplayServer.window_get_size())
	if window.y <= 0.0:
		return 0.0
	var safe := Rect2(DisplayServer.get_display_safe_area())
	safe.position -= Vector2(DisplayServer.window_get_position())
	var kept := (window.y - safe.end.y) if safe.has_area() else 0.0
	return maxf(kept, 0.0) * canvas.y / window.y
