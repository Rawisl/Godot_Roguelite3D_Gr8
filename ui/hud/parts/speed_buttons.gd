extends HBoxContainer
## One button cycles x1, x2 and x3. Its face shows one, two or three solid triangles, not the ">" sign.
## Always shows the real time_scale, also after an automatic reset to x1.

## Wave states where only x1 is allowed.
const LOCKED_STATES: Array[StringName] = [&"BOSS_INTRO"]

## Height of a triangle and the share of its width the next one starts at, so they overlap a little.
@export var triangle_height := 26.0
@export var triangle_step := 0.8
@export var triangle_color := Color(0.949, 0.937, 0.902)
@export var triangle_outline := Color(0.059, 0.067, 0.086)
@export var triangle_outline_width := 2.5
## Space kept clear between the triangles and the button edge.
@export var face_margin := 16.0

@onready var _cycle: Button = %Cycle
@onready var _face: Control = %Face
var _wave_locked := false
var _paused := false

func _ready() -> void:
	_cycle.focus_mode = Control.FOCUS_NONE
	_face.draw.connect(_draw_face)
	_cycle.pressed.connect(_on_pressed)
	EventBus.time_scale_changed.connect(func(_scale: int) -> void: _refresh())
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.pause_changed.connect(_on_pause_changed)
	_refresh()

func _on_pressed() -> void:
	if not _cycle.disabled:
		TimeManager.set_time_scale(TimeManager.get_time_scale() % TimeManager.SCALE_MAX + 1)

func _on_state_changed(new_state: StringName) -> void:
	_wave_locked = new_state in LOCKED_STATES
	_refresh()

func _on_pause_changed(is_paused: bool) -> void:
	_paused = is_paused
	_refresh()

func _refresh() -> void:
	var level := TimeManager.get_time_scale()
	_face.queue_redraw()
	_cycle.disabled = _wave_locked or _paused
	if _paused:
		_cycle.tooltip_text = tr(&"hud.speed.paused")
	elif _wave_locked:
		_cycle.tooltip_text = tr(&"hud.speed.locked")
	else:
		_cycle.tooltip_text = tr(StringName("hud.speed.x%d" % level))

## One triangle pointing right per speed step, centred on the button.
func _draw_face() -> void:
	var count := TimeManager.get_time_scale()
	var height := triangle_height
	var width := height * 0.85
	var step := width * triangle_step
	var total := width + step * (count - 1)
	# However many there are, they stay inside the plate border.
	var room := _face.size.x - 2.0 * face_margin
	if total > room:
		var fit := room / total
		height *= fit
		width *= fit
		step *= fit
		total = room
	var origin := _face.size * 0.5 - Vector2(total * 0.5, height * 0.5)
	var fade := 0.5 if _cycle.disabled else 1.0
	for i in count:
		var left := origin.x + step * i
		var points := PackedVector2Array([Vector2(left, origin.y), Vector2(left + width, origin.y + height * 0.5),
			Vector2(left, origin.y + height)])
		_face.draw_colored_polygon(points, Color(triangle_color, fade))
		points.append(points[0])
		_face.draw_polyline(points, Color(triangle_outline, fade), triangle_outline_width, true)
