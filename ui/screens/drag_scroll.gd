extends ScrollContainer
## Touch scrolling is native. Also let desktop players drag the page by its text or margins.
var _tracking := false
var _dragging := false
var _start_y := 0.0
var _start_scroll := 0

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_tracking = false
		_dragging = false
		if not event.pressed or not is_visible_in_tree():
			return
		var target := get_viewport().gui_get_hovered_control()
		if target == null or (target != self and not is_ancestor_of(target)):
			return
		while target != self:
			if target is BaseButton or target is Range or target is LineEdit:
				return
			target = target.get_parent_control()
		_tracking = true
		_start_y = event.position.y
		_start_scroll = scroll_vertical
	elif event is InputEventMouseMotion and _tracking:
		if not is_visible_in_tree() or not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_tracking = false
			return
		var distance := _start_y - float(event.position.y)
		if _dragging or absf(distance) >= 5.0:
			_dragging = true
			scroll_vertical = _start_scroll + roundi(distance)
			get_viewport().set_input_as_handled()
