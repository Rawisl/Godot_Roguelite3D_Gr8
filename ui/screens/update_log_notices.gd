extends Control
## Two pinned notices flank the readable changelog on the castle noticeboard.

const OAK := preload("res://ui/icons/wood/settings_oak.png")
const TYPE := preload("res://ui/theme/fonts/castle_serif.tres")
const INK := Color("#4d3428")

func _draw() -> void:
	var board := Rect2(Vector2(66, 92), size - Vector2(132, 162))
	draw_texture_rect(OAK, board, false, Color("#b89b7e"))
	draw_rect(board, Color("#513724"), false, 6)
	for i in range(1, 7):
		var y := board.position.y + board.size.y * i / 7
		draw_line(Vector2(board.position.x, y), Vector2(board.end.x, y), Color("#4c3426"), 3)
		draw_line(Vector2(board.position.x, y + 2), Vector2(board.end.x, y + 2), Color("#a88765"), 1)
	_draw_notice(Vector2(158, size.y * 0.43), -0.074, true)
	_draw_notice(Vector2(size.x - 158, size.y * 0.54), 0.062, false)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_notice(center: Vector2, angle: float, wanted: bool) -> void:
	var paper := PackedVector2Array([Vector2(-81,-108), Vector2(-31,-106), Vector2(18,-109),
		Vector2(80,-106), Vector2(78,-34), Vector2(82,65), Vector2(77,105),
		Vector2(49,103), Vector2(41,98), Vector2(37,105), Vector2(-26,107), Vector2(-80,102)])
	draw_set_transform(center + Vector2(3, 6), angle)
	draw_colored_polygon(paper, Color("#301e16aa"))
	draw_set_transform(center, angle)
	draw_colored_polygon(paper, Color("#d9b985") if wanted else Color("#e3cda5"))
	draw_rect(Rect2(-72,-96,144,190), Color("#957345"), false, 1.5)
	draw_string(TYPE, Vector2(-72,-62), tr(&"update_log.notice.wanted" if wanted else &"update_log.notice.patrol"), HORIZONTAL_ALIGNMENT_CENTER, 144, 19, INK)
	draw_line(Vector2(-58,-54), Vector2(58,-54), INK, 1.5)
	if wanted:
		var portrait := PackedVector2Array([Vector2(-46,-38),Vector2(-17,-22),Vector2(13,-23),
			Vector2(45,-40),Vector2(37,-5),Vector2(45,9),Vector2(28,12),Vector2(0,37),
			Vector2(-30,13),Vector2(-44,10),Vector2(-36,-3)])
		draw_colored_polygon(portrait, INK)
		for side in [-1,1]:
			draw_line(Vector2(side*24,1), Vector2(side*10,6), Color("#d9b985"), 3, true)
	else:
		draw_rect(Rect2(-52,-40,104,75), Color("#ae9872"), false, 1)
		var route := PackedVector2Array([Vector2(-38,22), Vector2(-26,3), Vector2(-6,10),
			Vector2(8,-13), Vector2(31,-26)])
		draw_polyline(route, INK, 2, true)
		for stop in route:
			draw_circle(stop, 3, INK)
	for i in 3:
		draw_line(Vector2(-52,50+i*7), Vector2(23-i*7,50+i*7), Color("#92734f"), 1.5)
	draw_circle(Vector2(46,65),12,Color("#884d38"),true,-1,true)
	draw_arc(Vector2(46,65),8,0,TAU,20,Color("#b47a51"),1.5,true)
	draw_circle(Vector2(0,-96),5,Color("#514335"))
	draw_circle(Vector2(-1,-98),2.5,Color("#bba17d"))
