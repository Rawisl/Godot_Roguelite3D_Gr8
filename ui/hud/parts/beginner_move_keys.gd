class_name BeginnerMoveKeys
extends VBoxContainer
## The movement keys left of the commander while the beginner run asks it to walk (BeginnerSteps.MOVE):
## W A S D as on the keyboard, pressed one after the other to show they are to be pressed. They follow
## the commander on screen and go as soon as the player presses one. A phone has no keys:
## BeginnerPointer lights its joystick instead.

const ACTIONS: Array[StringName] = [&"move_up", &"move_left", &"move_down", &"move_right"]

## Pixels between the commander's middle on screen and the near edge of the keys.
@export var gap := 130.0
## Metres above the commander's feet the keys line up with.
@export var height := 0.8
## Pixels kept between the keys and the edge of the screen; past it they go to the other side.
@export var screen_margin := 24.0
## Seconds the keys take to come and to go.
@export var fade_time := 0.25
## Seconds each key stays pressed down in turn.
@export var press_beat := 0.45
## A key up, and a key pressed down (palette `beginner_move_keys`).
@export var cap_style: StyleBox
@export var lit_style: StyleBox
@export var cap_text := Color("#ffedb8")
@export var lit_text := Color("#1c1f26")

var _run: BeginnerRun
var _fade: Tween
var _shown := false
var _lit: Array[bool] = [false, false, false, false]

@onready var _caps: Array[Control] = [%Up, %Left, %Down, %Right]


func _ready() -> void:
	hide()
	set_process(false)
	_run = BeginnerRun.find(get_tree())
	if _run == null or PhoneInput.enabled:
		return
	for i in ACTIONS.size():
		var text := _caps[i].get_child(0) as Label
		text.text = TutorialHint.cap_text(ACTIONS[i])
		text.add_theme_color_override(&"font_color", cap_text)
	_run.step_changed.connect(_on_step_changed)
	_on_step_changed(_run.step)


func _on_step_changed(step: StringName) -> void:
	_show(step == BeginnerSteps.MOVE and not _run.is_quiet())


func _show(wanted: bool) -> void:
	if wanted == _shown:
		return
	_shown = wanted
	if _fade != null:
		_fade.kill()
	if wanted:
		modulate.a = 0.0
		show()
		set_process(true)
		_place()
	_fade = create_tween()
	_fade.tween_property(self, ^"modulate:a", 1.0 if wanted else 0.0, fade_time)
	if not wanted:
		_fade.tween_callback(hide)
		_fade.tween_callback(set_process.bind(false))


func _process(_delta: float) -> void:
	_place()
	if not _shown:
		return
	# A stall opened over the lesson: the keys step aside until its window shuts.
	visible = not TownStallPanel.is_any_open(get_tree())
	if ACTIONS.any(Input.is_action_pressed):
		# The player knows what to do.
		_show(false)
		return
	var pressed := int(TimeManager.real_time / press_beat) % ACTIONS.size()
	for i in ACTIONS.size():
		if (i == pressed) != _lit[i]:
			_light(i, i == pressed)


func _light(index: int, down: bool) -> void:
	_lit[index] = down
	_caps[index].add_theme_stylebox_override(&"panel", lit_style if down else cap_style)
	(_caps[index].get_child(0) as Label).add_theme_color_override(&"font_color", lit_text if down else cap_text)


## Left of the commander on screen, right of it when there is no room; kept where it was while that
## point is behind the camera.
func _place() -> void:
	var hero := _run.stage.commander()
	var camera := get_viewport().get_camera_3d()
	if hero == null or camera == null:
		return
	var at := hero.global_position + Vector3.UP * height
	if camera.is_position_behind(at):
		return
	var parent := get_parent() as Control
	var point := parent.get_global_transform().affine_inverse() * camera.unproject_position(at)
	var box_size := size.max(get_combined_minimum_size())
	var left := point.x - gap - box_size.x
	if left < screen_margin:
		left = point.x + gap
	position = Vector2(left, point.y - box_size.y * 0.5).round()
