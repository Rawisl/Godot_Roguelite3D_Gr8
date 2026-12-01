extends RefCounted

const SWAY_DURATION := 3.55
const WOOD_MARKS := preload("res://ui/screens/pause_wood_marks.png")

const GRAIN := preload("res://contents/assets/environment/menu_room/textures/wood_column_face.png")


## Dark socket ring around the chain hole.
const BORE_SOCKET := Color("#2c211a")
## Worn iron rim of the chain hole.
const BORE_RIM := Color("#756c59")
## Black inside of the chain hole.
const BORE_HOLE := Color("#161615")
## Wide and edge-on iron links share an atlas so the chains draw as textured quads.
const LINKS := preload("res://ui/screens/pause_chain_links.svg")
const LINK_RECT := Rect2(-10, -14, 20, 28)
const LINK_SOURCE := Vector2(40, 56)
## Lit lower edge of the chain hole.
const BORE_SHINE := Color("#8b7963")
## Dark side face of a plaque plank.
const PLANK_SIDE := Color("#39291f")
## Tint over the wood grain texture on a plaque face.
const PLANK_GRAIN_TINT := Color(0.68,0.53,0.39,0.26)
## Pale splintered fibres at the plank tip.
const FIBRE_LIGHT := Color(0.82,0.61,0.38,0.33)
## Dark crack line beside the splintered fibres.
const FIBRE_DARK := Color(0.18,0.11,0.07,0.65)
## Plaque rim while the button has focus.
const RIM_FOCUSED := Color("#edc083")
## Plaque rim while the button is idle.
const RIM_IDLE := Color("#977b5c")
## Slot line on the plaque nail heads.
const NAIL_SLOT := Color("#382d26")
## Drop shadow under a rivet.
const RIVET_SHADOW := Color("#33251d")
## Brass rivet head.
const RIVET_HEAD := Color("#95714b")
## Lit top edge of a rivet.
const RIVET_SHINE := Color("#d0ab76")

static func draw_noticeboard(canvas: Control, time: float, bottom_y: float) -> void:
	var w := canvas.size.x
	var top_y := (canvas.get_global_transform().affine_inverse() * Vector2.ZERO).y
	for x: float in [w * 0.25, w * 0.75]:
		_draw_suspension(canvas, Vector2(x, bottom_y), top_y, time)


# The anchor stays fixed. Lower links lag behind the upper ones and carry the planks.
static func chain_offset(y: float, top_y: float, time: float) -> float:
	var depth := clampf((y - top_y) / maxf(455.0 - top_y, 1.0), 0.0, 1.0)
	var damping := exp(-maxf(time - 0.8, 0.0) * 0.68)
	var settle := 1.0 - smoothstep(2.55, SWAY_DURATION, time)
	var swing := 126.0 * sin(TAU * time / 1.05 - depth * 0.95)
	var ripple := 17.0 * sin(time * 11.0 - depth * 3.6)
	return depth * damping * settle * (swing + ripple)


static func _draw_suspension(canvas: CanvasItem, hole: Vector2, top_y: float, time: float) -> void:
	# The lowest link passes through the iron-lined bore in the corner strap.
	var bore := hole + Vector2(chain_offset(hole.y, top_y, time), 0)
	canvas.draw_circle(bore, 12.5, BORE_SOCKET, true, -1, true)
	canvas.draw_circle(bore, 10.5, BORE_RIM, true, -1, true)
	canvas.draw_circle(bore, 7.7, BORE_HOLE, true, -1, true)
	var pitch := 15.0
	var count := ceili((hole.y - top_y) / pitch) + 2
	for index in range(count - 1, -1, -1):
		var center := hole - Vector2(0, 9.5 + index * pitch)
		var shift := chain_offset(center.y, top_y, time)
		var tilt := -atan((chain_offset(center.y + 4.0, top_y, time) - chain_offset(center.y - 4.0, top_y, time)) / 8.0)
		center.x += shift
		canvas.draw_set_transform(center, tilt)
		var source := Rect2(Vector2(index % 2 * LINK_SOURCE.x, 0), LINK_SOURCE)
		canvas.draw_texture_rect_region(LINKS, LINK_RECT, source)
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_arc(bore, 9.5, 0.26, PI - 0.26, 14, BORE_SHINE, 2.2, true)


static func plank_outline(extent: Vector2, points_left: bool) -> PackedVector2Array:
	var w := extent.x
	var h := extent.y - 7.0
	var points := PackedVector2Array([Vector2(2,5),Vector2(w*0.46,1),Vector2(w-52,3),
		Vector2(w-2,h*0.49),Vector2(w-50,h-2),Vector2(w*0.35,h),Vector2(3,h-3),
		Vector2(4,h*0.7),Vector2(19,h*0.64),Vector2(2,h*0.61)])
	if points_left:
		for i in range(points.size()):
			points[i].x = w - points[i].x
	return points


static func draw_plaque(canvas: CanvasItem, extent: Vector2, seed_value: int, marks_row: int, stain: Color, focused: bool, points_left: bool) -> void:
	var face := plank_outline(extent, points_left)
	var side := PackedVector2Array()
	var shade := PackedColorArray()
	var uv := PackedVector2Array()
	for point in face:
		side.append(point + Vector2(2, 7))
		shade.append(stain.lightened(0.10).lerp(stain.darkened(0.25), point.y / extent.y))
		uv.append(Vector2(point.y / 195.0, (point.x + seed_value % 145) / 530.0))
	canvas.draw_colored_polygon(side, PLANK_SIDE)
	canvas.draw_polygon(face, shade)
	canvas.draw_polygon(face, PackedColorArray([PLANK_GRAIN_TINT]), uv, GRAIN)
	# Pale fractured wood on the broken ends contrasts with the old, darker face.
	for i in range(face.size()):
		var start := face[i]
		var end := face[(i+1) % face.size()]
		if absf(start.x-end.x) < 75.0 and absf(start.y-end.y) > 1.0:
			var inward := 1.0 if start.x < extent.x*0.5 else -1.0
			var fibre := end + Vector2(inward*10.0, 0)
			canvas.draw_colored_polygon(PackedVector2Array([start,end,fibre]), FIBRE_LIGHT)
			canvas.draw_line(end, fibre+Vector2(inward*9.0,0), FIBRE_DARK,1,true)
	# Each row stores the original scratches and gouges at twice their design resolution.
	var marks := Rect2(Vector2(70, 6), extent - Vector2(140, 19))
	canvas.draw_texture_rect_region(WOOD_MARKS, marks, Rect2(2, marks_row * 160 + 2, 1020, 154))
	face.append(face[0])
	var rim := RIM_FOCUSED if focused else RIM_IDLE
	canvas.draw_polyline(face, rim, 2.5 if focused else 1.1, true)
	for pos in [Vector2(78,12), Vector2(extent.x-79, extent.y-18)]:
		_rivet(canvas, pos, 4.8)
		canvas.draw_line(pos-Vector2(2,-1),pos+Vector2(2,-1),NAIL_SLOT,1.5,true)


static func _rivet(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	canvas.draw_circle(center + Vector2(1,2), radius+1, RIVET_SHADOW, true, -1, true)
	canvas.draw_circle(center, radius, RIVET_HEAD, true, -1, true)
	canvas.draw_arc(center, radius-1, PI, TAU, 10, RIVET_SHINE, 1.3, true)
