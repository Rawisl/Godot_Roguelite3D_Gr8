extends Control
## The cast bar over the commander's head while it uses a skill, as in the skill lab: it fills over
## the skill's use time, turns green once a dodge no longer takes the skill's effect away (the white
## mark), fills up and fades when the skill ends, and turns red when the cast is cut. It starts on
## EventBus.skill_cast and reads the commander's time left once the cast is set up, and follows the
## commander on screen. Game time: it stops while the run is paused. Reading a travel scroll fills it
## too, from EventBus.scroll_cast_changed, with no mark: red when a hit or a move breaks the reading.

enum State { HIDDEN, RUNNING, DONE, CUT }

## Bar size in pixels and how high over the commander's feet it sits, in metres.
@export var bar_size := Vector2(110.0, 10.0)
@export var bar_height := 2.6
## Seconds the bar stays full after a skill ends, and red after a cast is cut.
@export var done_hold := 0.3
@export var cut_hold := 1.0
@export var label_size := 14
@export var back_color := Color(0.0, 0.0, 0.0, 0.85)
@export var fill_color := Color(1.0, 0.55, 0.1, 1.0)
@export var kept_color := Color(0.2, 0.85, 0.3, 1.0)
@export var mark_color := Color(1.0, 1.0, 1.0, 1.0)
@export var cut_color := Color(0.9, 0.15, 0.15, 1.0)

## A scroll that ends with this little left (one physics step or so) was read through.
const SCROLL_DONE_MARGIN := 0.1

var _state := State.HIDDEN
var _skill: StringName = &""
var _total := 0.0
var _elapsed := 0.0
var _keep := INF
var _hold := 0.0
var _back: ColorRect
var _fill: ColorRect
var _mark: ColorRect
var _label: Label
## True while the bar shows a scroll being read instead of a skill.
var _scroll := false
## Seconds the scroll reading had left at its last update.
var _scroll_left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = bar_size
	visible = false
	_back = _rect(back_color, bar_size)
	_fill = _rect(fill_color, Vector2(0.0, bar_size.y))
	_mark = _rect(mark_color, Vector2(2.0, bar_size.y))
	_label = Label.new()
	_label.text = tr(&"hud.cast_bar")
	_label.add_theme_font_size_override(&"font_size", label_size)
	_label.position = Vector2(0.0, -float(label_size) - 6.0)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	EventBus.skill_cast.connect(_on_skill_cast)
	EventBus.skill_cast_interrupted.connect(_on_skill_cast_interrupted)
	EventBus.scroll_cast_changed.connect(_on_scroll_cast_changed)
	EventBus.run_started.connect(_hide_bar)
	EventBus.commander_died.connect(_hide_bar)


func _rect(color: Color, rect_size: Vector2) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.size = rect_size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


func _commander() -> Node3D:
	return get_tree().get_first_node_in_group(&"commander") as Node3D


func _on_skill_cast(skill_id: StringName, _slot: int, _level: int, _origin: Vector3, _radius: float) -> void:
	_skill = skill_id
	# The commander sets its use time right after the runner announces the cast.
	_start.call_deferred()


func _start() -> void:
	_scroll = false
	var commander := _commander()
	if commander == null or not commander.has_method(&"get_skill_time_left"):
		return
	_total = float(commander.call(&"get_skill_time_left"))
	_elapsed = 0.0
	_state = State.RUNNING if _total > 0.0 else State.DONE
	_hold = done_hold
	_fill.color = fill_color
	var runner := commander.get(&"skill_runner") as SkillRunner
	_keep = SkillRunner.keep_after(_skill, runner.is_high_tier(_skill)) if runner != null else INF
	_mark.visible = _total > 0.0 and _keep < _total
	if _mark.visible:
		_mark.position.x = bar_size.x * _keep / _total - 1.0
	_place()


## The scroll ends at 0 both when it is read through and when it breaks: the time it had left
## before tells which.
func _on_scroll_cast_changed(seconds_left: float) -> void:
	if seconds_left > 0.0:
		if not (_scroll and _state == State.RUNNING):
			_scroll = true
			_state = State.RUNNING
			_total = maxf(GameConfig.scroll_cast_time, seconds_left)
			_keep = INF
			_mark.visible = false
			_fill.color = fill_color
		_scroll_left = seconds_left
		_elapsed = _total - seconds_left
		_place()
		return
	if not _scroll or _state != State.RUNNING:
		return
	if _scroll_left <= SCROLL_DONE_MARGIN:
		_state = State.DONE
		_elapsed = _total
		_hold = done_hold
	else:
		_state = State.CUT
		_hold = cut_hold
		_fill.color = cut_color


func _on_skill_cast_interrupted(_skill_id: StringName) -> void:
	if _state != State.RUNNING:
		return
	_state = State.CUT
	_hold = cut_hold
	_fill.color = cut_color


func _hide_bar() -> void:
	_state = State.HIDDEN
	visible = false


func _process(delta: float) -> void:
	if _state == State.HIDDEN:
		return
	var commander := _commander()
	if commander == null:
		_hide_bar()
		return
	var paused := TimeManager.is_paused or get_tree().paused
	# delta is already game time: Engine.time_scale scales it.
	var step := 0.0 if paused else delta
	match _state:
		State.RUNNING when _scroll:
			pass
		State.RUNNING:
			_elapsed += step
			if _elapsed >= _keep:
				_fill.color = kept_color
			if _elapsed >= _total or commander.get(&"is_using_skill") != true:
				_state = State.DONE
				_elapsed = _total
		State.DONE, State.CUT:
			_hold -= step
			if _hold <= 0.0:
				_hide_bar()
				return
	var fraction := 1.0 if _total <= 0.0 or _state == State.DONE else clampf(_elapsed / _total, 0.0, 1.0)
	_fill.size = Vector2(bar_size.x * fraction, bar_size.y)
	_place()


## Over the commander's head on screen; hidden while that point is behind the camera.
func _place() -> void:
	var commander := _commander()
	var camera := get_viewport().get_camera_3d()
	if commander == null or camera == null:
		visible = false
		return
	var head := commander.global_position + Vector3.UP * bar_height
	visible = not camera.is_position_behind(head)
	position = camera.unproject_position(head) - Vector2(bar_size.x * 0.5, bar_size.y)
