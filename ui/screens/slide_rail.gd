class_name SlideRail
extends Control
## A row of controls that slides sideways: dragged with the mouse or a finger (and thrown on release),
## or moved with the mouse wheel, where down slides to the right and up to the left. Wheel turns in
## a quick run speed it up, and every move eases instead of jumping. Past either end it stretches a
## little and springs back. The row is one child (set_content); its parts are left to take the mouse
## (mouse_filter PASS) so a click on them still works, and `dragged` tells a click from a drag.

## Pixels one wheel turn moves, the share a turn inside a run of turns adds, and the most it grows to.
@export var wheel_step := 140.0
@export var wheel_boost_step := 0.12
@export var wheel_boost_max := 3.5
## Seconds between two turns that still count as one run, and the quiet time after which the move settles.
@export var wheel_run_time := 0.18
@export var settle_delay := 0.14
## How far past an end a wheel turn and a drag may go, and how stiff the stretch is (higher = stiffer).
@export var wheel_edge_give := 120.0
@export var drag_edge_give := 250.0
@export var edge_stiffness := 6.0
## Per second: how fast the row closes on its goal while the wheel moves it, and while it springs back.
@export var ease_rate := 8.0
@export var rebound_rate := 11.0
## Per second: how fast a thrown row slows down.
@export var friction := 3.2
@export var drag_threshold := 8.0

## Where the row is, in pixels from its start (can pass either end a little).
var offset := 0.0
## True once the press that is held (or was last held) moved past the drag threshold.
var dragged := false

var _content: Control
var _goal := NAN
var _velocity := 0.0
var _clock := 0.0
var _last_turn := -10.0
var _run := 0
var _pressed := false
var _dragging := false
var _press_x := 0.0
var _press_offset := 0.0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS


func set_content(content: Control) -> void:
	_content = content
	add_child(content)


## Slides back to the start with no easing.
func reset() -> void:
	offset = 0.0
	_goal = NAN
	_velocity = 0.0
	_run = 0
	_last_turn = -10.0
	_apply()


func max_offset() -> float:
	if _content == null:
		return 0.0
	return maxf(0.0, _content.size.x - size.x)


func _process(delta: float) -> void:
	if _content == null:
		return
	_clock += delta
	_content.size = Vector2(_content.get_combined_minimum_size().x, size.y)
	var limit := max_offset()
	if _dragging:
		pass
	elif not is_nan(_goal):
		var quiet := _clock - _last_turn > settle_delay
		if quiet:
			_goal = clampf(_goal, 0.0, limit)
		offset = lerpf(offset, _goal, 1.0 - exp(-ease_rate * delta))
		if absf(_goal - offset) < 0.4:
			offset = _goal
			if quiet:
				_goal = NAN
	elif offset < 0.0 or offset > limit:
		var edge := 0.0 if offset < 0.0 else limit
		offset = lerpf(offset, edge, 1.0 - exp(-rebound_rate * delta))
		if absf(edge - offset) < 0.4:
			offset = edge
		_velocity = 0.0
	elif absf(_velocity) > 4.0:
		offset += _velocity * delta
		_velocity *= exp(-friction * delta)
	else:
		_velocity = 0.0
	_apply()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		match button.button_index:
			MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT:
				_turn(1.0)
				accept_event()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT:
				_turn(-1.0)
				accept_event()
			MOUSE_BUTTON_LEFT:
				if button.pressed:
					_pressed = true
					_dragging = false
					dragged = false
					_press_x = get_global_mouse_position().x
					_press_offset = offset
					_goal = NAN
					_velocity = 0.0


## The drag follows the mouse over any control, and its release is seen wherever it happens.
func _input(event: InputEvent) -> void:
	if not _pressed:
		return
	if event is InputEventMouseMotion:
		var distance := get_global_mouse_position().x - _press_x
		if not _dragging and absf(distance) < drag_threshold:
			return
		_dragging = true
		dragged = true
		offset = clampf(_press_offset - distance, -drag_edge_give, max_offset() + drag_edge_give)
		_velocity = -(event as InputEventMouseMotion).velocity.x
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
			_pressed = false
			_dragging = false


## One wheel turn: the goal moves on by a step, longer inside a quick run of turns.
func _turn(direction: float) -> void:
	_run = _run + 1 if _clock - _last_turn < wheel_run_time else 0
	_last_turn = _clock
	var boost := minf(1.0 + float(_run) * wheel_boost_step, wheel_boost_max)
	if is_nan(_goal):
		_goal = offset
	_goal = clampf(_goal + direction * wheel_step * boost, -wheel_edge_give, max_offset() + wheel_edge_give)
	_velocity = 0.0


## Where the row is drawn: past an end it only follows a little of the distance.
func _apply() -> void:
	var limit := max_offset()
	var shown := offset
	if offset < 0.0:
		shown = -sqrt(-offset) * edge_stiffness
	elif offset > limit:
		shown = limit + sqrt(offset - limit) * edge_stiffness
	_content.position = Vector2(-shown, 0.0)
