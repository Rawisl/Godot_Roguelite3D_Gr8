extends PanelContainer

const OAK := preload("res://ui/icons/wood/settings_oak.png")
const VIEW_ANGLE := PI / 4
const FRONT_HEIGHT := 108.0
const PLANK_COUNT := 7
@export_group("Colours")
## Seams between table planks.
@export var plank_seam := Color("#493020")
## Shadow under the table front.
@export var table_shadow := Color("#2c1c16b0")
## Tint of the table front board.
@export var front_board := Color("#ae855f")
## Lit front lip of the table top.
@export var lip_highlight := Color("#d3a16f")
## Dark bottom edge of the table front.
@export var base_edge := Color("#41281b")
## Iron straps on the table front.
@export var strap_iron := Color("#554940")
## Lit edge of the iron straps.
@export var strap_edge := Color("#9e8870")
## Dark base of strap rivets.
@export var rivet_shadow := Color("#302722")
## Strap rivet heads.
@export var rivet_head := Color("#b8a38a")
@export_group("")

var _uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])

## Off when the crates stand on a board in the menu room, which is their surface already.
var draw_table := true:
	set(value):
		draw_table = value
		queue_redraw()

var collapse := 0.0:
	set(value):
		collapse = value
		queue_redraw()

func _draw() -> void:
	if not draw_table:
		return
	# Move the timber independently so the crates briefly hang as their support gives way.
	var pivot := size * Vector2(0.48, 0.98)
	var surface := Transform2D(deg_to_rad(6.0 * collapse), Vector2(1, 1.0 - 0.92 * collapse), 0, Vector2.ZERO)
	surface.origin = pivot - surface * pivot
	draw_set_transform_matrix(surface)
	var width := size.x - 8.0
	var lip_y := size.y - FRONT_HEIGHT
	var depth := minf(width * 0.82 * sin(VIEW_ANGLE), lip_y)
	var back_y := lip_y - depth
	var inset := width * 0.105
	var back_l := Vector2(inset, back_y)
	var back_r := Vector2(width - inset, back_y)
	var lip_l := Vector2(0, lip_y)
	var lip_r := Vector2(width, lip_y)
	# The boards widen towards the viewer. Keep their grain parallel to the counter.
	for i in PLANK_COUNT:
		var near := float(i + 1) / PLANK_COUNT
		var far := float(i) / PLANK_COUNT
		var l := back_l.lerp(lip_l, near)
		var r := back_r.lerp(lip_r, near)
		_board(back_l.lerp(lip_l, far), back_r.lerp(lip_r, far), r, l,
				Color.WHITE.darkened(0.18 * (1.0 - near)))
		draw_line(l, r, plank_seam, 2, true)
	var base_l := Vector2(0, size.y - 6)
	var base_r := Vector2(width, base_l.y)
	draw_rect(Rect2(base_l + Vector2(5,0), Vector2(width,6)), table_shadow)
	_board(lip_l, lip_r, base_r, base_l, front_board)
	draw_line(lip_l, lip_r, lip_highlight, 5, true)
	draw_line(base_l, base_r, base_edge, 5, true)
	for x: float in [12.0, width * 0.5, width - 24.0]:
		var strap := Rect2(x, lip_y + 3, 12, base_l.y - lip_y - 4)
		draw_rect(strap, strap_iron)
		draw_line(strap.position, Vector2(x, base_l.y - 2), strap_edge, 2)
		for y: float in [lip_y + 14, base_l.y - 11]:
			draw_circle(Vector2(x + 6, y), 3.5, rivet_shadow)
			draw_circle(Vector2(x + 5, y - 1), 1.8, rivet_head)

func _board(a: Vector2, b: Vector2, c: Vector2, d: Vector2, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([a,b,c,d]), tint, _uv, OAK)
