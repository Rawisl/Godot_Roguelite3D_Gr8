extends HBoxContainer
## One button cycles x1, x2 and x3, and its label says which: "x1", "x2" or "x3".
## Always shows the real time_scale, also after an automatic reset to x1.

## Wave states where only x1 is allowed.
const LOCKED_STATES: Array[StringName] = [&"BOSS_INTRO"]

## Colour of the speed label and of its dark outline (transparent drops the outline).
@export var mark_color := Color(0.949, 0.937, 0.902)
@export var mark_outline := Color(0.059, 0.067, 0.086)

@onready var _cycle: Button = %Cycle
var _wave_locked := false
var _paused := false

func _ready() -> void:
	# Two players share one clock, which always runs at x1.
	visible = not CoopMode.is_on()
	_cycle.focus_mode = Control.FOCUS_NONE
	_cycle.pressed.connect(_on_pressed)
	EventBus.time_scale_changed.connect(func(_scale: int) -> void: refresh())
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.pause_changed.connect(_on_pause_changed)
	refresh()

func _on_pressed() -> void:
	if not _cycle.disabled:
		TimeManager.set_time_scale(TimeManager.get_time_scale() % TimeManager.SCALE_MAX + 1)

func _on_state_changed(new_state: StringName) -> void:
	_wave_locked = new_state in LOCKED_STATES
	refresh()

func _on_pause_changed(is_paused: bool) -> void:
	_paused = is_paused
	refresh()

## Shows the current speed; also call it after changing the colours.
func refresh() -> void:
	var level := TimeManager.get_time_scale()
	_cycle.text = "x%d" % level
	for color: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		_cycle.add_theme_color_override(color, mark_color)
	_cycle.add_theme_color_override(&"font_disabled_color", Color(mark_color, 0.5))
	_cycle.add_theme_color_override(&"font_outline_color", mark_outline)
	if mark_outline.a <= 0.0:
		_cycle.add_theme_constant_override(&"outline_size", 0)
	_cycle.disabled = _wave_locked or _paused
	if _paused:
		_cycle.tooltip_text = tr(&"hud.speed.paused")
	elif _wave_locked:
		_cycle.tooltip_text = tr(&"hud.speed.locked")
	else:
		_cycle.tooltip_text = tr(StringName("hud.speed.x%d" % level))
