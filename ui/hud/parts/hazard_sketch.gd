@tool
class_name HazardSketch
extends Control
## A small drawn picture of the Hazard room for the first-visit card, seen from the side, in the
## palette of the HUD. PILLARS: five pillars that grow taller with their number, the commander
## cutting the shortest first. LASER: a pillar charging, the red warning strip on the floor and the
## commander dashing off it. BOSS: the boss stunned with its HP bar dropping once the pillars fall.

enum Kind { PILLARS, LASER, BOSS }

@export var kind: Kind = Kind.PILLARS:
	set(value):
		kind = value
		queue_redraw()

const SKY := Color(0.1098, 0.1216, 0.149)
const FLOOR := Color(0.2471, 0.2039, 0.1725)
const FLOOR_EDGE := Color(0.9686, 0.8941, 0.749, 0.25)
const STONE := Color(0.6627, 0.6549, 0.6235)
const STONE_DARK := Color(0.4, 0.38, 0.36)
const GOLD := Color(0.9098, 0.7608, 0.3529)
const CREAM := Color(0.949, 0.9373, 0.902)
const RED := Color(0.898, 0.282, 0.302)
const HERO := Color(0.95, 0.45, 0.2)
const VIOLET := Color(0.55, 0.42, 0.85)


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	draw_rect(box, SKY)
	var ground := size.y * 0.78
	draw_rect(Rect2(0, ground, size.x, size.y - ground), FLOOR)
	draw_line(Vector2(0, ground), Vector2(size.x, ground), FLOOR_EDGE, 2.0)
	match kind:
		Kind.PILLARS:
			_draw_pillars(ground)
		Kind.LASER:
			_draw_laser(ground)
		Kind.BOSS:
			_draw_boss(ground)


func _draw_pillars(ground: float) -> void:
	var order := [3, 1, 4, 2, 5]
	var step := size.x / 6.0
	for i in order.size():
		var number: int = order[i]
		var x := step * (i + 1)
		var height := size.y * (0.16 + number * 0.08)
		var first := number == 1
		_pillar(x, ground, height, GOLD if first else STONE, false)
		_number(Vector2(x, ground - height - 12.0), str(number), GOLD if first else CREAM)
	# The commander next to the shortest pillar, with the cut drawn across it.
	var hero_x := step * 2.0 - step * 0.55
	_hero(Vector2(hero_x, ground))
	var cut := Vector2(step * 2.0, ground - size.y * 0.16)
	draw_line(cut + Vector2(-12, 8), cut + Vector2(12, -16), CREAM, 3.0, true)


func _draw_laser(ground: float) -> void:
	var pillar_x := size.x * 0.16
	var height := size.y * 0.5
	_pillar(pillar_x, ground, height, STONE, true)
	var core := Vector2(pillar_x, ground - height * 0.7)
	# The warning strip on the floor, then the beam level with the core.
	var strip := Rect2(pillar_x, ground + 4.0, size.x - pillar_x, 10.0)
	draw_rect(strip, Color(RED, 0.45))
	draw_line(core, Vector2(size.x, core.y), Color(RED, 0.9), 5.0, true)
	draw_line(core, Vector2(size.x, core.y), Color(1, 0.85, 0.85, 0.9), 1.5, true)
	# The commander dashing up and out of the beam, with speed lines behind it.
	var hero := Vector2(size.x * 0.68, ground - size.y * 0.02)
	_hero(hero)
	for i in 3:
		var y := hero.y - 14.0 - i * 8.0
		draw_line(Vector2(hero.x - 34.0 - i * 4.0, y), Vector2(hero.x - 14.0, y), Color(CREAM, 0.7), 2.0, true)
	var ghost := Vector2(size.x * 0.52, core.y + size.y * 0.06)
	draw_circle(ghost, 9.0, Color(HERO, 0.3))


func _draw_boss(ground: float) -> void:
	# Broken pillars at the sides.
	for x in [size.x * 0.1, size.x * 0.9]:
		_pillar(x, ground, size.y * 0.12, STONE_DARK, false)
	var center := Vector2(size.x * 0.5, ground - size.y * 0.24)
	var radius := size.y * 0.2
	var theme := HazardTheme.current(get_tree())
	draw_circle(center, radius, theme.sketch_color if theme != null else VIOLET)
	draw_arc(center, radius, 0.0, TAU, 40, Color(0, 0, 0, 0.5), 3.0, true)
	# Closed, dizzy eyes and the stars of the stun.
	for side in [-1.0, 1.0]:
		var eye := center + Vector2(side * radius * 0.38, -radius * 0.1)
		draw_line(eye + Vector2(-6, -6), eye + Vector2(6, 6), SKY, 3.0, true)
		draw_line(eye + Vector2(-6, 6), eye + Vector2(6, -6), SKY, 3.0, true)
	for i in 3:
		var angle := -PI * 0.5 + (i - 1) * 0.7
		_star(center + Vector2.from_angle(angle) * radius * 1.35, 7.0)
	# The HP bar above: what the pillars took away is the dark part.
	var bar := Rect2(size.x * 0.2, size.y * 0.08, size.x * 0.6, 10.0)
	draw_rect(bar, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * 0.6, bar.size.y)), RED)
	draw_rect(Rect2(bar.position + Vector2(bar.size.x * 0.6, 0), Vector2(bar.size.x * 0.4, bar.size.y)), Color(RED, 0.25))
	_hero(Vector2(size.x * 0.26, ground))


func _pillar(x: float, ground: float, height: float, colour: Color, charging: bool) -> void:
	var width := size.x * 0.07
	draw_rect(Rect2(x - width * 0.5, ground - height, width, height), colour)
	draw_rect(Rect2(x - width * 0.5, ground - height, width, height), Color(0, 0, 0, 0.35), false, 2.0)
	var core := Vector2(x, ground - height * 0.7)
	if charging:
		draw_circle(core, width * 0.9, Color(RED, 0.35))
	draw_circle(core, width * 0.28, RED if charging else Color(0.4, 0.85, 1.0))


func _hero(feet: Vector2) -> void:
	draw_circle(feet + Vector2(0, -10), 10.0, HERO)
	draw_circle(feet + Vector2(0, -26), 7.0, CREAM)
	draw_line(feet + Vector2(8, -14), feet + Vector2(22, -30), CREAM, 3.0, true)


func _star(at: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var r := radius if i % 2 == 0 else radius * 0.45
		points.append(at + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * r)
	draw_colored_polygon(points, GOLD)


func _number(at: Vector2, text: String, colour: Color) -> void:
	var font := get_theme_default_font()
	var font_size := 18
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, at + Vector2(-width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
