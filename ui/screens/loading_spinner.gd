class_name LoadingSpinner
extends Control
## A Grunt's skull, printed in the ink style of the arena loading cards, that rocks from side to
## side while something loads: two frames, tilted one way then the other, swapped every
## frame_time. It fades in only after appear_delay, so a short wait shows nothing. The Web build shows the same skull in HTML (see export_templates/game_web.html),
## since this one stops while the page's main thread is busy.

const HEAD := preload("res://ui/screens/loading_head.png")

## Tilt of each frame from upright, in degrees: one frame leans left, the other right.
@export var tilt_degrees: float = 12.0
## Seconds each frame stays on screen.
@export var frame_time: float = 0.25
@export var appear_delay: float = 0.3
@export var appear_time: float = 0.25

var _time := 0.0
var _appear: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)


func start(immediate := false) -> void:
	if not visible:
		_time = 0.0
	visible = true
	set_process(true)
	if _appear != null:
		_appear.kill()
		_appear = null
	if immediate:
		modulate.a = 1.0
		return
	modulate.a = 0.0
	_appear = create_tween().set_ignore_time_scale(true)
	_appear.tween_interval(appear_delay)
	_appear.tween_property(self, ^"modulate:a", 1.0, appear_time)


func stop() -> void:
	if _appear != null:
		_appear.kill()
		_appear = null
	visible = false
	set_process(false)


## 0 or 1: which of the two frames shows now.
func get_frame() -> int:
	return int(_time / frame_time) % 2


## Tilt of the frame now, in degrees: -tilt_degrees then +tilt_degrees.
func get_tilt() -> float:
	return -tilt_degrees if get_frame() == 0 else tilt_degrees


func _process(delta: float) -> void:
	var frame := get_frame()
	_time += delta
	if get_frame() != frame:
		queue_redraw()


func _draw() -> void:
	var centre := size * 0.5
	draw_set_transform(centre, deg_to_rad(get_tilt()))
	draw_texture_rect(HEAD, Rect2(-size * 0.5, size), false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
