class_name XpFill
extends Control
## XP ring around the avatar. It starts at six o'clock, right of the level diamond, and fills clockwise.

## Inner and outer edge of the ring, as shares of half the control size.
@export var inner_radius := 0.845
@export var outer_radius := 0.972
## Dark band behind the ring; it also hides the heads of the HP bars.
@export var track_color := Color(0.051, 0.059, 0.075)
@export var fill_color := Color(0.96, 0.74, 0.25)
## How fast the ring follows a new value: the share of the remaining gap closed per second.
@export var follow_rate := 7.0

const SEGMENTS := 128

## Share of the ring that shows, 0..1. It follows the target below a little at a time.
var ratio := 0.0
var _target := 0.0

func _ready() -> void:
	set_process(false)

## The ring grows or shrinks towards the new share.
func set_share(share: float) -> void:
	_target = clampf(share, 0.0, 1.0)
	set_process(true)

## The ring jumps to the new share at once, with no sweep.
func snap_share(share: float) -> void:
	set_share(share)
	ratio = _target
	set_process(false)
	queue_redraw()

## Real time, so the ring does not fill faster at x2 and x3.
func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	ratio = lerpf(ratio, _target, 1.0 - exp(-follow_rate * real))
	if absf(ratio - _target) < 0.0005:
		ratio = _target
		set_process(false)
	queue_redraw()

func _draw() -> void:
	_draw_band(0.0, 1.0, track_color)
	_draw_band(0.0, ratio, fill_color)

## The part of the ring between two shares of a turn, drawn as one smooth arc.
func _draw_band(from: float, to: float, color: Color) -> void:
	if to - from < 0.0005:
		return
	var half := size.x * 0.5
	var width := half * (outer_radius - inner_radius)
	var radius := half * (outer_radius + inner_radius) * 0.5
	var start := TAU * from + PI * 0.5
	draw_arc(size * 0.5, radius, start, TAU * to + PI * 0.5, maxi(8, ceili((to - from) * SEGMENTS)), color, width, true)
