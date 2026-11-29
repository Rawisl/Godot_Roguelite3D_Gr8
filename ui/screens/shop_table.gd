extends PanelContainer

const OAK := preload("res://ui/icons/wood/settings_oak.png")
const VIEW_ANGLE := PI / 4
const FRONT_HEIGHT := 108.0
const PLANK_COUNT := 7
var _uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])

var collapse := 0.0:
	set(value):
		collapse = value
		queue_redraw()

func _draw() -> void:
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
		draw_line(l, r, Color("#493020"), 2, true)
	var base_l := Vector2(0, size.y - 6)
	var base_r := Vector2(width, base_l.y)
	draw_rect(Rect2(base_l + Vector2(5,0), Vector2(width,6)), Color("#2c1c16b0"))
	_board(lip_l, lip_r, base_r, base_l, Color("#ae855f"))
	draw_line(lip_l, lip_r, Color("#d3a16f"), 5, true)
	draw_line(base_l, base_r, Color("#41281b"), 5, true)
	for x: float in [12.0, width * 0.5, width - 24.0]:
		var strap := Rect2(x, lip_y + 3, 12, base_l.y - lip_y - 4)
		draw_rect(strap, Color("#554940"))
		draw_line(strap.position, Vector2(x, base_l.y - 2), Color("#9e8870"), 2)
		for y: float in [lip_y + 14, base_l.y - 11]:
			draw_circle(Vector2(x + 6, y), 3.5, Color("#302722"))
			draw_circle(Vector2(x + 5, y - 1), 1.8, Color("#b8a38a"))

func _board(a: Vector2, b: Vector2, c: Vector2, d: Vector2, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([a,b,c,d]), tint, _uv, OAK)
