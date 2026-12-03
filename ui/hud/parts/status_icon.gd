class_name StatusIcon
extends Control
## One status effect of the commander: a drawn glyph under a dark fan that shows the time
## already gone, like a skill on cooldown (HUD-38). Drawn, so it needs no texture.

@export var effect_id: StringName
@export var back_color := Color(0.1098, 0.1216, 0.149)
@export var glyph_color := Color(0.9098, 0.7608, 0.3529)
@export var shade_color := Color(0, 0, 0, 0.65)
@export var point_count := 32

var time_left := 0.0
var duration := 0.0

## Share of the effect still left, 0..1.
var ratio: float:
	get: return clampf(time_left / duration, 0.0, 1.0) if duration > 0.0 else 0.0


func start(seconds: float) -> void:
	duration = seconds
	time_left = seconds
	visible = true
	queue_redraw()


func stop() -> void:
	time_left = 0.0
	visible = false


func _process(delta: float) -> void:
	# The HUD runs while paused; the effect does not.
	if not visible or get_tree().paused:
		return
	time_left = maxf(0.0, time_left - delta)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), back_color)
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	if effect_id == StatusComponent.STUN:
		# A four-point star.
		var star := PackedVector2Array()
		for i in 8:
			var angle := TAU * i / 8.0 - PI * 0.5
			star.append(c + Vector2.from_angle(angle) * r * (0.75 if i % 2 == 0 else 0.25))
		draw_colored_polygon(star, glyph_color)
	else:
		# Two chevrons pointing down.
		for offset: float in [-0.3, 0.2]:
			var tip := c + Vector2(0.0, r * (offset + 0.3))
			draw_polyline(PackedVector2Array([
				tip + Vector2(-r * 0.55, -r * 0.4), tip, tip + Vector2(r * 0.55, -r * 0.4)]),
				glyph_color, 4.0)
	_draw_shade(c, r)


## The fan grows clockwise from the top as the time runs out.
func _draw_shade(c: Vector2, r: float) -> void:
	var gone := 1.0 - ratio
	if gone <= 0.01:
		return
	var steps := maxi(2, ceili(point_count * gone))
	var fan := PackedVector2Array([c])
	for i in steps + 1:
		fan.append(c + Vector2.from_angle(-PI * 0.5 + TAU * gone * i / steps) * r)
	if gone >= 0.99:
		draw_circle(c, r, shade_color)
	else:
		draw_colored_polygon(fan, shade_color)
