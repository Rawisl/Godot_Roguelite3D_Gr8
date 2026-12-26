class_name WaveClock
extends Control
## mm:ss left on the wave clock, on a small plate under the wave counter. Yellow in PREP, white in
## combat, red inside the wave warning window.
## When the clock restarts the old time fades out and the new one fades in. Hidden while there is
## no clock, such as during a boss wave. The effects run on real time.
## With prep_only (a campaign map) it only shows in PREP: it slides down from behind the wave plate, counts, and
## slides back up when the PREP is over.

@export_group("Colours")
@export var combat_colour := Color(1, 1, 1)
@export var prep_colour := Color("#e8c25a")
@export var warning_colour := Color("#e5484d")
@export_group("Effects")
## Time of each half of the fade between two clocks.
@export var fade_time := 0.25
## Seconds the slide takes, and how far up the clock is tucked away behind the wave plate, in px.
@export var slide_time := 0.35
@export var slide_height := 59.0

## Clock changes played so far.
var swap_count := 0
## Set by the wave counter.
var prep_only := false:
	set(value):
		if value == prep_only:
			return
		prep_only = value
		_reset_slide()

var _shown := 0
var _fade: Tween
var _slide: Tween
## With prep_only: whether the clock is out, or on its way there.
var _is_out := false

## Where the clock rests when it is out.
@onready var _rest_y := position.y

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

## True while the clock can be seen at rest or sliding out.
func is_out() -> bool:
	return visible and (not prep_only or _is_out)


## Shows the whole seconds left; 0 or less means there is no clock.
func show_time(seconds: int, prep: bool) -> void:
	if prep_only:
		var out := prep and seconds > 0
		_slide_to(out)
		if not out:
			# The time it stopped at goes up with the plate.
			_shown = 0
			return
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

func _slide_to(out: bool) -> void:
	if out == _is_out:
		return
	_is_out = out
	if _slide != null:
		_slide.kill()
	visible = true
	_slide = create_tween().set_ignore_time_scale().set_trans(Tween.TRANS_BACK if out else Tween.TRANS_SINE)
	_slide.set_ease(Tween.EASE_OUT if out else Tween.EASE_IN)
	_slide.tween_property(self, ^"position:y", _rest_y - (0.0 if out else slide_height), slide_time)
	if not out:
		_slide.tween_callback(hide)


## Puts the clock where its mode keeps it: tucked away on a campaign map, else at rest.
func _reset_slide() -> void:
	if _slide != null:
		_slide.kill()
	_is_out = false
	_shown = 0
	visible = false
	position.y = _rest_y - (slide_height if prep_only else 0.0)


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
