class_name BeginnerMouseHint
extends Control
## The first attack of the beginner run (BeginnerSteps.FIRST_ATTACK), the fight going on: a mouse beside
## the commander with its left button pressed again and again, as the movement keys show before it
## (BeginnerMoveKeys). A phone has no mouse: a ring blinks round its attack button instead. Both go with
## the step, BeginnerData.attack_hint seconds after it began.

## Pixels between the commander's middle on screen and the near edge of the mouse.
@export var gap := 130.0
## Metres above the commander's feet the mouse lines up with.
@export var height := 0.8
## Pixels kept between the mouse and the edge of the screen; past it, it goes to the other side.
@export var screen_margin := 24.0
## Seconds the mouse takes to come and to go.
@export var fade_time := 0.25
## Seconds the left button stays down, then up.
@export var press_beat := 0.3
## The mouse's size in pixels, and the share of its height the buttons take.
@export var mouse_size := Vector2(62.0, 90.0)
@export var button_share := 0.42
## Palette `beginner_mouse_hint`, as the keys of `beginner_move_keys`: the body, its edge, the pressed
## button and its edge.
@export var body_color := Color("#1c1f26eb")
@export var edge_color := Color("#e8c25a")
@export var lit_color := Color("#ffc83d")
@export var lit_edge := Color("#ffedb8")
## The ring round the phone's attack button: its width and how far out of the button it sits.
@export var ring_width := 6.0
@export var ring_room := 6.0

var _run: BeginnerRun
var _fade: Tween
var _shown := false
var _body := StyleBoxFlat.new()
var _lit := StyleBoxFlat.new()


func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	_run = BeginnerRun.find(get_tree())
	if _run == null or not _run.practice.is_empty():
		return
	var half := int(mouse_size.x * 0.5)
	_body.bg_color = body_color
	_body.border_color = edge_color
	_body.set_border_width_all(3)
	_body.set_corner_radius_all(half)
	_body.corner_detail = 10
	_body.shadow_color = Color(0, 0, 0, 0.35)
	_body.shadow_size = 6
	_lit.bg_color = lit_color
	_lit.border_color = lit_edge
	_lit.set_border_width_all(2)
	_lit.corner_radius_top_left = half - 3
	_lit.corner_detail = 10
	_run.step_changed.connect(_on_step_changed)
	_on_step_changed(_run.step)


func _on_step_changed(step: StringName) -> void:
	_show(step == BeginnerSteps.FIRST_ATTACK and not _run.is_quiet())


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
	queue_redraw()


func _pressed() -> bool:
	return int(TimeManager.real_time / press_beat) % 2 == 0


## Beside the commander on a PC, the whole HUD on a phone, where the ring is drawn over the button.
func _place() -> void:
	if PhoneInput.enabled:
		position = Vector2.ZERO
		size = (get_parent() as Control).size
		return
	size = mouse_size
	var hero := _run.stage.commander()
	var camera := get_viewport().get_camera_3d()
	if hero == null or camera == null:
		return
	var at := hero.global_position + Vector3.UP * height
	if camera.is_position_behind(at):
		return
	var parent := get_parent() as Control
	var point := parent.get_global_transform().affine_inverse() * camera.unproject_position(at)
	var left := point.x - gap - size.x
	if left < screen_margin:
		left = point.x + gap
	position = Vector2(left, point.y - size.y * 0.5).round()


func _draw() -> void:
	if PhoneInput.enabled:
		_draw_ring()
		return
	var half := mouse_size.x * 0.5
	draw_style_box(_body, Rect2(Vector2.ZERO, mouse_size))
	var split := mouse_size.y * button_share
	if _pressed():
		draw_style_box(_lit, Rect2(Vector2(3.0, 3.0), Vector2(half - 4.0, split - 4.0)))
	draw_line(Vector2(3.0, split), Vector2(mouse_size.x - 3.0, split), edge_color, 2.0)
	draw_line(Vector2(half, 3.0), Vector2(half, split), edge_color, 2.0)


func _draw_ring() -> void:
	var controls := get_parent().get_node_or_null(^"PhoneControls") as Control
	if controls == null or not _pressed():
		return
	var rect: Rect2 = get_global_transform().affine_inverse() * (controls.call(&"attack_rect") as Rect2)
	draw_arc(rect.get_center(), rect.size.x * 0.5 + ring_room, 0.0, TAU, 48, lit_color, ring_width, true)
