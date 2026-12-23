class_name CenterCard
extends Control
## A card in the middle of the screen over a dim backdrop that pauses the run while it is up
## (TimeManager.REASON_GUIDE, like the guide pages). Its button, Enter or Esc closes it; closed
## is sent after the pause is released. HazardIntro and TutorialDone show their own content.
## With a home button set, the card grows out of it when it opens and shrinks back into it when
## it closes, so the player sees where to open it again.

signal closed

## Seconds the card takes to grow out of or shrink into its home button.
const FLY_TIME := 0.32

## The button that opens the card again; while it shows, the card flies to and from it.
var home: Control

@onready var _button: Button = %GoButton
@onready var _center: Control = $Center
@onready var _dim: Control = $Dim
var _tween: Tween
var _closing := false
var _countdown: Countdown


## Only informational cards time out. Keep the button centred and the ring out of its hit area.
class Countdown extends Control:
	signal elapsed
	const SECONDS := 4.0
	var remaining := SECONDS

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		size = Vector2(48, 48)
		position = Vector2(get_parent_control().size.x + 16, (get_parent_control().size.y - size.y) * 0.5)
		stop()

	func start() -> void:
		remaining = SECONDS
		show()
		queue_redraw()
		set_process(true)

	func stop() -> void:
		set_process(false)
		hide()

	func _process(delta: float) -> void:
		if TimeManager.has_pause_reason(TimeManager.REASON_USER) or ScreenManager.has_dialog():
			return
		remaining -= delta / maxf(Engine.time_scale, 0.001)
		if remaining <= 0.0:
			stop()
			elapsed.emit()
		else:
			queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var gold := Color("ffda71")
		draw_circle(center, 22.0, Color("261b14"), true, -1, true)
		draw_circle(center, 21.0, Color("79603b"), false, 4.0, true)
		draw_arc(center, 21.0, -PI / 2, TAU * remaining / SECONDS - PI / 2, 64, gold, 4.0, true)
		var font := get_parent_control().get_theme_font(&"font")
		var baseline := center.y + (font.get_ascent(26) - font.get_descent(26)) * 0.5
		draw_string(font, Vector2(0, baseline), str(ceili(remaining)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, gold)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	_button.focus_mode = Control.FOCUS_ALL
	_button.pressed.connect(close)


## A card taken from the tree while it is up, as its run scene is left, never gets to close(): its
## hold is given back here, or the next screen would stay paused.
func _exit_tree() -> void:
	if visible:
		TimeManager.release_pause(TimeManager.REASON_GUIDE)


func open(auto_close := false) -> void:
	if visible:
		return
	show()
	TimeManager.request_pause(TimeManager.REASON_GUIDE)
	_button.grab_focus.call_deferred()
	_fly(false)
	if auto_close:
		if _countdown == null:
			_countdown = Countdown.new()
			_button.add_child(_countdown)
			_countdown.elapsed.connect(close)
		_countdown.start()


func close() -> void:
	if not visible or _closing:
		return
	_closing = true
	if _countdown != null:
		_countdown.stop()
	if _fly(true):
		await _tween.finished
	_closing = false
	hide()
	_reset_fly()
	TimeManager.release_pause(TimeManager.REASON_GUIDE)
	closed.emit()


## Moves the card between the middle of the screen and its home button. False without a home
## button on screen, when the card simply shows or hides. The offset transform moves the window
## without the CenterContainer laying it out again.
func _fly(shrink: bool) -> bool:
	if _tween:
		_tween.kill()
	_reset_fly()
	if home == null or not home.is_visible_in_tree():
		return false
	var window := _window()
	var card_center := window.get_global_rect().get_center() if window.size.x > 0 else get_global_rect().get_center()
	var away := (home.get_global_rect().get_center() - card_center) / window.get_global_transform().get_scale()
	var small := Vector2.ONE * 0.06
	_tween = create_tween().set_parallel()
	if shrink:
		_tween.tween_property(window, ^"offset_transform_position", away, FLY_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween.tween_property(window, ^"offset_transform_scale", small, FLY_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween.tween_property(window, ^"modulate:a", 0.0, FLY_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_property(_dim, ^"modulate:a", 0.0, FLY_TIME)
	else:
		window.offset_transform_position = away
		window.offset_transform_scale = small
		window.modulate.a = 0.0
		_dim.modulate.a = 0.0
		_tween.tween_property(window, ^"offset_transform_position", Vector2.ZERO, FLY_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(window, ^"offset_transform_scale", Vector2.ONE, FLY_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(window, ^"modulate:a", 1.0, FLY_TIME * 0.6)
		_tween.tween_property(_dim, ^"modulate:a", 1.0, FLY_TIME)
	return true


func _window() -> Control:
	return _center.get_child(0) as Control


func _reset_fly() -> void:
	var window := _window()
	window.offset_transform_enabled = true
	window.offset_transform_visual_only = true
	window.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	window.offset_transform_position = Vector2.ZERO
	window.offset_transform_scale = Vector2.ONE
	window.modulate.a = 1.0
	_dim.modulate.a = 1.0


## Runs before the pause menu's key, so Esc closes the card instead of opening the menu over it.
func _input(event: InputEvent) -> void:
	if not visible or _closing or event.is_echo():
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		close()
