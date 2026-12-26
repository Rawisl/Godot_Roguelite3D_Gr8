extends Control
## The board of rough planks the changelog is pinned to, and a notice on each side of it.

const TYPE := preload("res://ui/theme/fonts/castle_serif_vi.tres")

@export_group("Colours")
## Ink for notice headings, portraits and route lines.
@export var ink := Color("#4d3428")
## Colour over the planks of the board, and the dark gaps between them.
@export var plank_tint := Color(0.62, 0.56, 0.51)
@export var plank_gap := Color("#120a06")
## Iron rivets at both ends of each plank.
@export var rivet := Color("#615a53")
## Shadow under each notice.
@export var paper_shadow := Color("#301e16aa")
## Wanted poster paper and its tape strips.
@export var wanted_paper := Color("#d9b985")
## Patrol notice paper.
@export var patrol_paper := Color("#e3cda5")
## Inner border on each notice.
@export var paper_border := Color("#957345")
## Frame around the wanted portrait.
@export var portrait_frame := Color("#ae9872")
## Scribbled text lines at the bottom of a notice.
@export var text_lines := Color("#92734f")
## Wax seal disc.
@export var seal_wax := Color("#884d38")
## Ring pressed into the wax seal.
@export var seal_ring := Color("#b47a51")
## Dark base of the pin at the top.
@export var pin_shadow := Color("#514335")
## Head of the pin at the top.
@export var pin_head := Color("#bba17d")
@export_group("")
## How far the board stays from the edges of the frame, and the height of one plank.
@export var board_inset := Vector2(62, 78)
@export var plank_height := 100.0

func _draw() -> void:
	_draw_board(Rect2(board_inset, size - board_inset * 2.0))
	_draw_notice(Vector2(158, size.y * 0.43), -0.074, true)
	_draw_notice(Vector2(size.x - 158, size.y * 0.54), 0.062, false)
	draw_set_transform_matrix(Transform2D.IDENTITY)

## Rows of the planks the buttons are made of, two or three to a row, the joints never above each other.
func _draw_board(board: Rect2) -> void:
	draw_rect(board.grow(5.0), plank_gap)
	var rows := maxi(1, roundi(board.size.y / plank_height))
	var high := board.size.y / rows
	for row in rows:
		var joints: Array = [[0.0, 0.36, 1.0], [0.0, 0.62, 1.0], [0.0, 0.3, 0.7, 1.0]][row % 3]
		for i in joints.size() - 1:
			var from := board.position.x + board.size.x * float(joints[i])
			var to := board.position.x + board.size.x * float(joints[i + 1])
			var picture := ChestPlate.PLANKS[(row + i * 2) % ChestPlate.PLANKS.size()]
			var place := Rect2(from, board.position.y + high * row, to - from, high)
			draw_texture_rect(picture, place, false, plank_tint.darkened(0.12 * ((row + i) % 2)))
			for x: float in [from + 20.0, to - 20.0]:
				ChestPlate.draw_rivet(get_canvas_item(), Vector2(x, place.get_center().y), 4.0, rivet)


func _draw_notice(center: Vector2, angle: float, wanted: bool) -> void:
	var paper := PackedVector2Array([Vector2(-81,-108), Vector2(-31,-106), Vector2(18,-109),
		Vector2(80,-106), Vector2(78,-34), Vector2(82,65), Vector2(77,105),
		Vector2(49,103), Vector2(41,98), Vector2(37,105), Vector2(-26,107), Vector2(-80,102)])
	draw_set_transform(center + Vector2(3, 6), angle)
	draw_colored_polygon(paper, paper_shadow)
	draw_set_transform(center, angle)
	draw_colored_polygon(paper, wanted_paper if wanted else patrol_paper)
	draw_rect(Rect2(-72,-96,144,190), paper_border, false, 1.5)
	draw_string(TYPE, Vector2(-72,-62), tr(&"update_log.notice.wanted" if wanted else &"update_log.notice.patrol"), HORIZONTAL_ALIGNMENT_CENTER, 144, 19, ink)
	draw_line(Vector2(-58,-54), Vector2(58,-54), ink, 1.5)
	if wanted:
		var portrait := PackedVector2Array([Vector2(-46,-38),Vector2(-17,-22),Vector2(13,-23),
			Vector2(45,-40),Vector2(37,-5),Vector2(45,9),Vector2(28,12),Vector2(0,37),
			Vector2(-30,13),Vector2(-44,10),Vector2(-36,-3)])
		draw_colored_polygon(portrait, ink)
		for side in [-1,1]:
			draw_line(Vector2(side*24,1), Vector2(side*10,6), wanted_paper, 3, true)
	else:
		draw_rect(Rect2(-52,-40,104,75), portrait_frame, false, 1)
		var route := PackedVector2Array([Vector2(-38,22), Vector2(-26,3), Vector2(-6,10),
			Vector2(8,-13), Vector2(31,-26)])
		draw_polyline(route, ink, 2, true)
		for stop in route:
			draw_circle(stop, 3, ink)
	for i in 3:
		draw_line(Vector2(-52,50+i*7), Vector2(23-i*7,50+i*7), text_lines, 1.5)
	draw_circle(Vector2(46,65),12,seal_wax,true,-1,true)
	draw_arc(Vector2(46,65),8,0,TAU,20,seal_ring,1.5,true)
	draw_circle(Vector2(0,-96),5,pin_shadow)
	draw_circle(Vector2(-1,-98),2.5,pin_head)
