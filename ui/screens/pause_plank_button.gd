extends Button

const WOOD := preload("res://ui/screens/pause_board_art.gd")

var back_facing := false:
	set(value):
		if back_facing != value:
			back_facing = value
			queue_redraw()
var show_caption := true:
	set(value):
		if show_caption != value:
			show_caption = value
			queue_redraw()

enum Symbol { PLAY, SHOP, LEADERBOARD, SETTINGS, SMALL }

@export var stain := Color("#825d39")
@export_group("Colours")
## Caption colour on the play plank.
@export var play_ink := Color("#fff6cf")
## Caption colour on the other planks.
@export var caption_ink := Color("#fffdf6")
## Burnt-in symbol stamp.
@export var stamp_ink := Color("#211810")
## Soft shadow outline under the caption.
@export var caption_shadow := Color("#201710b8")
## Outline around the caption.
@export var caption_outline := Color("#201710")
@export_group("")

@export var symbol: Symbol
@export var points_left := false


func _ready() -> void:
	for state_signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		state_signal.connect(queue_redraw)


func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, WOOD.plank_outline(size, points_left))


func _draw() -> void:
	var wood_color := stain.lightened(0.09) if is_hovered() else stain
	if button_pressed:
		wood_color = wood_color.darkened(0.08)
	if back_facing:
		WOOD.draw_plaque(self, size, name.hash() + 1, get_index() * 2 + 1, stain.darkened(0.24), false, points_left)
		return
	WOOD.draw_plaque(self, size, name.hash(), get_index() * 2, wood_color, has_focus(), points_left)
	if not show_caption:
		return
	var ink := play_ink if symbol == Symbol.PLAY else caption_ink
	var font := get_theme_font(&"font")
	var font_size := get_theme_font_size(&"font_size")
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var icon_space := 0.0 if symbol == Symbol.SMALL else 39.0
	var x := (size.x - text_width + icon_space) * 0.5
	var center_y := (size.y - 6.0) * 0.5
	if symbol != Symbol.SMALL:
		_draw_stamp(Vector2(x - 21.0, center_y + 4.0), stamp_ink)
		_draw_stamp(Vector2(x - 23.0, center_y + 2.0), ink)
	var baseline := center_y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	var origin := Vector2(x, baseline)
	draw_string_outline(font, origin + Vector2(0, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, caption_shadow)
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, caption_outline)
	draw_string(font, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


func _draw_stamp(center: Vector2, ink: Color) -> void:
	draw_set_transform(center, 0, Vector2(0.7, 0.7))
	match symbol:
		Symbol.PLAY:
			var castle := PackedVector2Array([Vector2(-22,15),Vector2(-22,-13),Vector2(-14,-13),
				Vector2(-14,-7),Vector2(-7,-7),Vector2(-7,-15),Vector2(0,-15),
				Vector2(0,-7),Vector2(7,-7),Vector2(7,-13),Vector2(16,-13),
				Vector2(16,15),Vector2(2,15),Vector2(2,7),Vector2(-2,3),Vector2(-7,7),Vector2(-7,15)])
			draw_colored_polygon(castle,ink)
			draw_line(Vector2(-5,-13),Vector2(-5,-29),ink,2,true)
			draw_colored_polygon(PackedVector2Array([Vector2(-5,-29),Vector2(10,-26),Vector2(-5,-21)]),ink)
		Symbol.SHOP:
			draw_polyline(PackedVector2Array([Vector2(-14,-4),Vector2(14,-4),Vector2(11,14),
				Vector2(-11,14),Vector2(-14,-4)]),ink,2.8,true)
			draw_arc(Vector2(0,-4),7,PI,TAU,16,ink,2.8,true)
		Symbol.LEADERBOARD:
			for i in range(3):
				var heights := [17,27,12]
				draw_rect(Rect2(-18+i*13,13-heights[i],9,heights[i]),ink)
		Symbol.SETTINGS:
			for i in range(3):
				var y := -10+i*10
				draw_line(Vector2(-16,y),Vector2(16,y),ink,2,true)
				draw_circle(Vector2(-7 if i%2==0 else 6,y),4,ink,true,-1,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
