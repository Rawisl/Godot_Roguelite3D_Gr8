class_name PlayBookButton
extends Button
## A place on the pages of the book that can be pressed: nothing to see by itself, the page lights up instead
## (PlayBookPage.hot). It covers the four corners the place has on the screen.

signal light_changed

## The place as PlayBookPage names it.
var place := &""
var is_lit := false
var _corners := PackedVector2Array()


func _init(new_place := &"", words := "") -> void:
	place = new_place
	name = String(new_place).to_pascal_case()
	flat = true
	accessibility_name = words
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _ready() -> void:
	mouse_entered.connect(AudioManager.play.bind(&"menu_select"))
	for changed: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, visibility_changed]:
		changed.connect(_refresh)


## A place that is not open yet takes neither the pointer nor the keyboard.
func set_sealed(sealed: bool) -> void:
	disabled = sealed
	mouse_filter = Control.MOUSE_FILTER_IGNORE if sealed else Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE if sealed else Control.FOCUS_ALL


## Lies on four corners of the screen, going round.
func lie_on(corners: PackedVector2Array) -> void:
	var box := Rect2(corners[0], Vector2.ZERO)
	for corner in corners:
		box = box.expand(corner)
	position = box.position
	size = box.size
	_corners.clear()
	for corner in corners:
		_corners.append(corner - box.position)


func _has_point(at: Vector2) -> bool:
	return _corners.size() < 3 or Geometry2D.is_point_in_polygon(at, _corners)


func _refresh() -> void:
	var lit := is_visible_in_tree() and (is_hovered() or has_focus(true))
	if lit != is_lit:
		is_lit = lit
		light_changed.emit()
