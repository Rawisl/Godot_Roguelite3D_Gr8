class_name LoadingSpinner
extends Control
## Ring of dots that fade one after another while the run is handed over. It fades in only after
## appear_delay, so a short wait shows nothing. The Web build shows the same ring in HTML (see
## export_templates/game_web.html), since this one stops while the page's main thread is busy.

@export var dot_color: Color = Color("#4a443d")
@export var dot_count: int = 8
@export var dot_diameter: float = 5.5
@export var ring_radius: float = 13.0
## Seconds for the bright dot to go once round the ring.
@export var cycle_time: float = 0.9
## Opacity of a dot at the end of its fade.
@export var min_alpha: float = 0.15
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


## Opacity of dot i now: 1 when the bright head passes it, down to min_alpha one cycle later.
func get_dot_alpha(i: int) -> float:
	var phase := fposmod(_time / cycle_time - float(i) / dot_count, 1.0)
	return lerpf(1.0, min_alpha, phase)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	for i in dot_count:
		var angle := TAU * i / dot_count
		var color := dot_color
		color.a *= get_dot_alpha(i)
		draw_circle(center + Vector2(cos(angle), sin(angle)) * ring_radius, dot_diameter * 0.5, color, true, -1.0, true)
