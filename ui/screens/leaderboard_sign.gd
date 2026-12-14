extends Control

const OAK := preload("res://ui/icons/wood/settings_oak.png")

@export_group("Colours")
## Tint the oak independently of the trim and hanging chains.
@export var plank_tint := Color.WHITE
## Dark outer frame of the sign.
@export var plank_frame := Color("#39281d")
## Inner trim line of the sign.
@export var plank_trim := Color("#ab8353")
## Dark band behind the hanging chain.
@export var chain_shadow := Color("#2e2928")
## Hanging chain links.
@export var chain_link := Color("#aca191")
## Dark base of the nails.
@export var nail_shadow := Color("#47382b")
## Nail heads.
@export var nail_head := Color("#c4a374")
@export_group("")

func _draw() -> void:
	var plank := Rect2(Vector2.ZERO, size)
	draw_texture_rect(OAK, plank, false, plank_tint)
	draw_rect(plank.grow(-2), plank_frame, false, 4)
	draw_rect(plank.grow(-6), plank_trim, false, 2)
	for x: float in [34.0, size.x - 34.0]:
		draw_line(Vector2(x,-30), Vector2(x,12), chain_shadow, 8, true)
		for y in [-26,-16,-6,4]:
			draw_arc(Vector2(x,y), 5, 0, TAU, 14, chain_link, 2, true)
		draw_circle(Vector2(x,13),6,nail_shadow)
		draw_circle(Vector2(x,12),3,nail_head)
