class_name DialogueChoice
extends Button
## A reply on the wood board: a slim, pointed strip with a thin bronze edge and a diamond mark.
## The chosen one warms up, turns gold at the edge and slides out a little.

const BODY := preload("res://ui/theme/fonts/BeVietnamPro-Regular.ttf")
const IDLE := Color(0.16, 0.1, 0.06, 0.55)
const LIT := Color(0.42, 0.25, 0.11, 0.96)
const EDGE := Color(0.66, 0.49, 0.22, 0.4)
const GOLD := Color("#f0cb67")
const TEXT := Color("#dfcfae")
const TEXT_LIT := Color("#fff6e0")
const POINT := 14.0
const SLIDE := 9.0
const FONT_SIZE := 22

var _glow := 0.0
var _tween: Tween


func _init() -> void:
	custom_minimum_size = Vector2(780, 42)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	# The button draws nothing itself; _draw paints the strip and its words.
	var empty := StyleBoxEmpty.new()
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(state, empty)
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color",
			&"font_hover_pressed_color", &"font_disabled_color", &"font_outline_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)
	focus_entered.connect(_light.bind(1.0))
	focus_exited.connect(_light.bind(0.0))


func _light(target: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_method(_set_glow, _glow, target, 0.16)


func _set_glow(value: float) -> void:
	_glow = value
	queue_redraw()


func _draw() -> void:
	var left := SLIDE * _glow
	var right := left + size.x - SLIDE - 2.0
	var top := 2.0
	var bottom := size.y - 2.0
	var mid := size.y * 0.5
	var strip := PackedVector2Array([Vector2(left + POINT, top), Vector2(right - POINT, top), Vector2(right, mid),
			Vector2(right - POINT, bottom), Vector2(left + POINT, bottom), Vector2(left, mid)])
	draw_colored_polygon(strip, IDLE.lerp(LIT, _glow))
	draw_colored_polygon(PackedVector2Array([strip[0], strip[1], strip[2], strip[5]]),
			Color(1.0, 0.84, 0.56, 0.03 + 0.07 * _glow))
	strip.append(strip[0])
	draw_polyline(strip, EDGE.lerp(GOLD, _glow), 1.2 + 0.5 * _glow, true)

	var gem := Vector2(left + 27.0, mid)
	var reach := 4.5 + 1.5 * _glow
	var diamond := PackedVector2Array([gem + Vector2(0, -reach), gem + Vector2(reach, 0),
			gem + Vector2(0, reach), gem + Vector2(-reach, 0)])
	if _glow > 0.5:
		draw_colored_polygon(diamond, GOLD)
	diamond.append(diamond[0])
	draw_polyline(diamond, GOLD if _glow > 0.5 else Color(GOLD, 0.6), 1.2, true)

	var color := TEXT.lerp(TEXT_LIT, _glow)
	if disabled:
		color.a = 0.4
	var baseline := mid + (BODY.get_ascent(FONT_SIZE) - BODY.get_descent(FONT_SIZE)) * 0.5
	draw_string(BODY, Vector2(left + 46.0, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
