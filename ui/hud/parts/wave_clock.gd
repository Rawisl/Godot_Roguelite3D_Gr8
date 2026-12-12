class_name WaveClock
extends Control
## mm:ss left on the wave clock, on a small plate under the wave counter. Yellow in PREP, white in
## combat, red inside the wave warning window.
## When the clock restarts the old time fades out and the new one fades in. Hidden while there is
## no clock, such as during a boss wave. The effects run on real time.

@export_group("Colours")
@export var combat_colour := Color(1, 1, 1)
@export var prep_colour := Color("#e8c25a")
@export var warning_colour := Color("#e5484d")
@export_group("Effects")
## Time of each half of the fade between two clocks.
@export var fade_time := 0.25

## Clock changes played so far.
var swap_count := 0

var _shown := 0
var _fade: Tween

@onready var _plate: Control = $Plate
@onready var _content: Control = $Content
@onready var _icon: TextureRect = %Icon
@onready var _row: HBoxContainer = %ClockRow
@onready var _minutes: Label = %Minutes
@onready var _seconds: Label = %Seconds

func _ready() -> void:
	visible = false

## The wave manager is looked up again only when the one held is gone, not every frame.
var _manager: WaveManager

func _process(_delta: float) -> void:
	if not is_instance_valid(_manager):
		_manager = get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	var manager := _manager
	if manager == null or not manager.wave_clock_enabled or manager.clock_held:
		show_time(0, false)
		return
	show_time(ceili(manager.wave_timer - WaveManager.TIME_EPSILON), manager.wave_state == Enums.WaveState.PREP)

## Shows the whole seconds left; 0 or less means there is no clock.
func show_time(seconds: int, prep: bool) -> void:
	if seconds <= 0:
		_shown = 0
		if _fade != null:
			_fade.kill()
		_show_panel(false)
		return
	var colour := _colour_for(seconds, prep)
	if _shown > 0 and seconds > _shown:
		_swap(seconds, colour, _shown == 1)
	elif _fade == null or not _fade.is_running():
		_write(seconds, colour)
	visible = true
	_show_panel(true)
	_shown = seconds

## Only the plate and the time are hidden, so the warning border on this node can finish.
func _show_panel(on: bool) -> void:
	_plate.visible = on
	_content.visible = on

func _is_warning(seconds: int) -> bool:
	return seconds > 0 and seconds <= ceili(GameConfig.wave_warning_window)

func _colour_for(seconds: int, prep: bool) -> Color:
	if _is_warning(seconds):
		return warning_colour
	return prep_colour if prep else combat_colour

func _write(seconds: int, colour: Color) -> void:
	_minutes.text = "%02d:" % floori(seconds / 60.0)
	_seconds.text = "%02d" % (seconds % 60)
	_row.modulate = colour
	_icon.self_modulate = Color(colour, 1.0)

## Fades the old time out (as 00:00 when it ran out) and the new one in.
func _swap(seconds: int, colour: Color, ran_out: bool) -> void:
	swap_count += 1
	if _fade != null:
		_fade.kill()
	if ran_out:
		_write(0, warning_colour)
	_fade = create_tween().set_ignore_time_scale()
	_fade.tween_property(_row, "modulate:a", 0.0, fade_time)
	_fade.tween_callback(_write.bind(seconds, Color(colour, 0.0)))
	_fade.tween_property(_row, "modulate:a", colour.a, fade_time)
