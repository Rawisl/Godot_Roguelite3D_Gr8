class_name UpgradePing
extends Control
## Says that a card can be upgraded: a round button (its parent) trembles now and then, and a pale neon
## ring leaves its border, grows and fades. Add it as a child of the button; it reads the size of it.
## Runs on TimeManager.real_time, so every card pings together and a redrawn screen does not restart it.

@export var ring_color := Color(1.0, 0.91, 0.58, 1.0)
## Seconds from one ring to the next, and how long a ring takes to grow and fade.
@export var period := 1.8
@export var ring_time := 1.2
## Radius of the ring at its end as a share of the button's; it starts on the border (1.0).
@export var ring_grow := 1.9
@export var ring_width := 2.0
## Width and strength of the glow round the ring.
@export var glow_width := 7.0
@export var glow_alpha := 0.28
## The tremble at the start of each period: how far the button turns (radians), how fast and how long.
@export var shake_angle := 0.16
@export var shake_turns := 4.0
@export var shake_time := 0.5

var _clock := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock = fmod(TimeManager.real_time, period)
	var button := get_parent() as Control
	if button != null:
		button.pivot_offset = button.size * 0.5
		button.rotation = shake_at(_clock)
	queue_redraw()


## Turns the ping on or off; off leaves the button straight.
func set_active(on: bool) -> void:
	visible = on
	set_process(on)
	var button := get_parent() as Control
	if not on and button != null:
		button.rotation = 0.0


## Turn of the button at this time of the period, dying down to 0 at shake_time.
func shake_at(clock: float) -> float:
	if clock >= shake_time:
		return 0.0
	var share := clock / shake_time
	return sin(share * shake_turns * TAU) * shake_angle * (1.0 - share)


## Radius of the ring at this time of the period, for a button of this radius.
func radius_at(clock: float, button_radius: float) -> float:
	var share := clampf(clock / ring_time, 0.0, 1.0)
	return button_radius * lerpf(1.0, ring_grow, 1.0 - pow(1.0 - share, 2.0))


func _draw() -> void:
	if _clock >= ring_time:
		return
	var fade := 1.0 - _clock / ring_time
	var centre := size * 0.5
	var radius := radius_at(_clock, minf(size.x, size.y) * 0.5)
	draw_arc(centre, radius, 0.0, TAU, 48, Color(ring_color, ring_color.a * glow_alpha * fade), glow_width, true)
	draw_arc(centre, radius, 0.0, TAU, 48, Color(ring_color, ring_color.a * glow_alpha * fade), glow_width * 0.6, true)
	draw_arc(centre, radius, 0.0, TAU, 48, Color(ring_color, ring_color.a * fade), ring_width, true)
