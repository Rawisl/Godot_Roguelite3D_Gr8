class_name HpBar
extends Control
## One HUD health bar. The fill jumps to the new value at once; what was just lost stays behind as a
## pale trail that waits and then slides down. The number shows while the bar is hovered, or always
## with `always_show_value`, and
## under the low threshold the border of this bar glows red. The end icon is a child node, so it stays
## white above the fill, the trail and the border.

## Seconds the trail stands still after the last hit.
@export var trail_hold := 0.35
## Share of the whole bar the trail loses per second once it moves.
@export var trail_speed := 0.6
## Share of the bar height the top edge leans right of the bottom edge, so the bar is cut on the diagonal.
@export var lean := 0.5
@export var border_color := Color(0.051, 0.051, 0.059)
@export var border_width := 1.5
@export var track_color := Color(0.0510, 0.0588, 0.0745, 0.92)
@export var low_color := Color(0.898, 0.282, 0.302)
## Smallest share of the bar a living target shows, so the last few HP never read as an empty bar.
## Width at the left end that sits under the avatar. The bar is a trapezoid: its left side is straight and
## sits at the avatar edge, and that straight side is 0%. Only the right end leans.
@export var hidden_head := 0.0
## The left side leans too, tucked into the avatar. The vertical line through its top corner is 0%, so the
## small triangle at the left is always filled and is not real HP.
@export var slanted_head := false
@export var min_visible_share := 0.06
## Art for the fill. It is laid over the whole bar and the fill only uncovers it, so it never squashes
## as the HP drops. Without it the fill is the flat colour below.
@export var fill_texture: Texture2D
## Keeps the number on screen instead of showing it only under the pointer.
@export var always_show_value := false:
	set(show_it):
		always_show_value = show_it
		if _label != null:
			_label.visible = show_it

const Feedback := preload("res://ui/hud/parts/health_feedback.gd")
## Matches the glint of the enemy and boss bars.
const HEAL_TIME := Feedback.HEAL_TIME
const LOSS_TIME := 0.42

var fill_color := Color(0.702, 0.149, 0.118)
var trail_color := Color(1, 1, 1, 0.4)

var value := 0.0
var max_value := 0.0
var trail_value := 0.0
var is_low := false

## Eases heals and losses; see set_animated. A bar that never calls it keeps the plain trail.
var animate_changes := false

var _hold := 0.0
## Set by set_animated(false): changes show at once, without any trail.
var _instant := false
## HP the fill is drawn at; it trails value while a heal eases in.
var _fill := 0.0
var _heal_start := 0.0
var _heal_elapsed := 0.0
var _loss_start := 0.0
var _loss_elapsed := 0.0
var _sweep_left := 0.0
var _healing := false
var _has_value := false
var _blink: Tween
var _hit_blink: Tween

@onready var _label: Label = $Value
@onready var _low_border: Control = $LowBorder

func _ready() -> void:
	_label.visible = always_show_value or PhoneInput.enabled
	_low_border.hide()
	_low_border.draw.connect(_draw_low_border)
	if not PhoneInput.enabled:
		mouse_entered.connect(_label.show)
		mouse_exited.connect(func() -> void: _label.visible = always_show_value)
	set_process(false)

## Forgets the last value, so the next one appears without a trail.
func reset() -> void:
	_has_value = false
	_sweep_left = 0.0
	_hold = 0.0
	set_process(false)

func set_animated(enabled: bool) -> void:
	animate_changes = enabled
	_instant = not enabled
	if not enabled:
		_sweep_left = 0.0
		_fill = value
		trail_value = value
		_hold = 0.0
		set_process(false)
		queue_redraw()

func set_hp(hp: int, max_hp: int) -> void:
	var changing := animate_changes and _has_value and max_hp == max_value and value > 0.0
	var heal := changing and hp > value
	if changing and hp != value:
		_healing = heal
		_sweep_left = HEAL_TIME
	elif not changing:
		_sweep_left = 0.0
	if heal:
		_heal_start = _fill
		_heal_elapsed = 0.0
	elif hp != value or not _has_value or max_hp != max_value:
		_fill = hp
	max_value = max_hp
	if not _has_value or _instant or (animate_changes and not changing):
		_has_value = true
		trail_value = hp
	elif hp < value:
		trail_value = maxf(trail_value, value)
		_hold = trail_hold
		_loss_start = trail_value
		_loss_elapsed = 0.0
	value = hp
	trail_value = clampf(trail_value, value, maxf(max_value, value))
	if trail_value <= value:
		_hold = 0.0
	set_process(trail_value > value or _fill < value or _sweep_left > 0.0)
	_label.text = UiFormat.tr_fmt(&"hud.ratio", {"value": hp, "max": max_hp})
	queue_redraw()

## With reduced flashing the red border stays solid.
func set_low(low: bool, reduce_flash: bool, blink_period: float) -> void:
	is_low = low
	_stop_hit_blink()
	_low_border.visible = low
	if _blink != null:
		_blink.kill()
		_blink = null
	_low_border.modulate.a = 1.0
	if low and not reduce_flash:
		_blink = create_tween().set_ignore_time_scale().set_loops()
		_blink.tween_property(_low_border, "modulate:a", 0.2, blink_period * 0.5)
		_blink.tween_property(_low_border, "modulate:a", 1.0, blink_period * 0.5)

## One red blink of the border for a hit while the bar is not low: it shows at full, fades out and
## goes. With reduced flashing it holds solid for the same time instead. A low bar already pulses, and hits during a blink do not start another, so it never
## flashes faster than 1 / blink_period a second.
func flash_hit(reduce_flash: bool, blink_period: float) -> void:
	if is_low or is_hit_blinking():
		return
	_low_border.modulate.a = 1.0
	_low_border.show()
	_hit_blink = create_tween().set_ignore_time_scale()
	if reduce_flash:
		_hit_blink.tween_interval(blink_period)
	else:
		_hit_blink.tween_property(_low_border, "modulate:a", 0.0, blink_period)
	_hit_blink.tween_callback(_stop_hit_blink)

func is_hit_blinking() -> bool:
	return _hit_blink != null and _hit_blink.is_valid()

func _stop_hit_blink() -> void:
	if _hit_blink == null:
		return
	_hit_blink.kill()
	_hit_blink = null
	if not is_low:
		_low_border.hide()
	_low_border.modulate.a = 1.0

func is_pulsing() -> bool:
	return _blink != null and _blink.is_valid()

## Real time, so the trail does not run faster at x2 and x3.
func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	if _sweep_left > 0.0:
		_sweep_left = maxf(0.0, _sweep_left - real)
		queue_redraw()
	if _fill < value:
		_heal_elapsed += real
		_fill = value if _heal_elapsed >= HEAL_TIME else lerpf(_heal_start, value, 1.0 - pow(1.0 - _heal_elapsed / HEAL_TIME, 3.0))
		queue_redraw()
	if _hold > 0.0:
		_hold -= real
		return
	if animate_changes and trail_value > value:
		_loss_elapsed += real
		var t := minf(_loss_elapsed / LOSS_TIME, 1.0)
		trail_value = minf(trail_value, lerpf(_loss_start, value, t * (2.0 - t)))
	else:
		trail_value = maxf(value, trail_value - trail_speed * max_value * real)
	set_process(trail_value > value or _fill < value or _sweep_left > 0.0)
	queue_redraw()

## Outline of the slanted bar, `inset` px inside the control.
func _shape(inset: float = 0.0) -> PackedVector2Array:
	var skew := size.y * lean
	var left := hidden_head
	var top_left := left + (skew if slanted_head else 0.0)
	return PackedVector2Array([Vector2(top_left + inset, inset), Vector2(size.x - inset, inset),
		Vector2(size.x - skew - inset, size.y - inset), Vector2(left + inset, size.y - inset)])

## The bar's edge, in its own pixels.
func get_outline() -> PackedVector2Array:
	return _shape()

## Share of the bar shown for an amount: any HP left shows at least `min_visible_share`.
func visible_share(amount: float) -> float:
	if max_value <= 0.0 or amount <= 0.0:
		return 0.0
	return clampf(maxf(amount / max_value, min_visible_share), 0.0, 1.0)

## The slanted piece of the bar between two shares of its run.
func _band(from: float, to: float) -> PackedVector2Array:
	var skew := size.y * lean
	var left := hidden_head
	var start := left + (skew if slanted_head else 0.0)
	var run := size.x - start
	var top_from := start + run * from
	var top_to := start + run * to
	return PackedVector2Array([Vector2(top_from, 0.0), Vector2(top_to, 0.0),
		Vector2(maxf(left, top_to - skew), size.y), Vector2(maxf(left, top_from - skew), size.y)])

func _draw() -> void:
	_fill_band(0.0, 1.0, track_color)
	var ratio := visible_share(value)
	var trail := maxf(visible_share(trail_value), ratio)
	if trail > ratio:
		_fill_band(ratio, trail, trail_color)
	var filled := visible_share(_fill)
	if filled > 0.0:
		_fill_art(0.0, filled)
	if ratio > filled:
		_fill_band(filled, ratio, Color(0.32, 0.92, 0.62, 0.9))
	if _sweep_left > 0.0 and ratio > 0.0:
		_draw_sweep(ratio)
	var outline := _shape(border_width * 0.5)
	outline.append(outline[0])
	draw_polyline(outline, border_color, border_width, true)

## Highlight the change even when one HP spans just a few pixels. Stay inside the real HP edge.
func _draw_sweep(ratio: float) -> void:
	var remaining := _sweep_left / HEAL_TIME
	var travel := minf(0.32, ratio)
	var head := ratio - travel * (remaining if _healing else 1.0 - remaining)
	var tint := Color(0.46, 1.0, 0.72) if _healing else Color(1.0, 0.79, 0.48)
	for width in [0.11, 0.065, 0.025]:
		tint.a = remaining * (0.52 if width < 0.03 else 0.24)
		draw_colored_polygon(_band(maxf(0.0, head - width), minf(ratio, head + width)), tint)

## A filled piece of the bar with a thin antialiased line over its outline, so the slanted edges are smooth.
func _fill_band(from: float, to: float, color: Color) -> void:
	var points := _band(from, to)
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, color, 1.0, true)

## The HP fill: the art cut to the slanted piece, or the flat colour when there is no art.
func _fill_art(from: float, to: float) -> void:
	if fill_texture == null:
		_fill_band(from, to, fill_color)
		return
	var points := _band(from, to)
	var uvs := PackedVector2Array()
	for point in points:
		uvs.append(Vector2(point.x / size.x, point.y / size.y))
	draw_colored_polygon(points, Color.WHITE, uvs, fill_texture)
	points.append(points[0])
	draw_polyline(points, fill_color, 1.0, true)

func _draw_low_border() -> void:
	var outline := _shape(border_width * 0.5)
	outline.append(outline[0])
	_low_border.draw_polyline(outline, low_color, 3.0, true)
