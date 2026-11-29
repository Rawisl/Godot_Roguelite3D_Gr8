extends RefCounted

const SWAY_DURATION := 3.55

const GRAIN := preload("res://contents/assets/environment/menu_room/textures/wood_column_face.png")


## Dark socket ring around the chain hole.
const BORE_SOCKET := Color("#2c211a")
## Worn iron rim of the chain hole.
const BORE_RIM := Color("#756c59")
## Black inside of the chain hole.
const BORE_HOLE := Color("#161615")
## Dark outline under the hanging chain.
const CHAIN_SHADOW := Color("#211e1b")
## Iron body of the hanging chain.
const CHAIN_LINK := Color("#756e63")
## Light glint on the lower chain links.
const CHAIN_SHINE := Color("#b8afa1")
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
## Shadow inside knife gouges on the wood.
const GOUGE_SHADOW := Color(0.16,0.095,0.045,0.28)
## Lit ridge along knife gouges.
const GOUGE_RIDGE := Color(0.96,0.76,0.51,0.23)
## Dark weathering scratches.
const SCRATCH_DARK := Color(0.12,0.08,0.05,0.30)
## Pale edge of weathering scratches.
const SCRATCH_LIGHT := Color(0.91,0.76,0.57,0.36)
## Thin weathering cracks along the grain.
const CRACK_LINE := Color(0.18,0.11,0.07,0.31)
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
		var half_width := 5.2 if index % 2 == 0 else 2.3
		var points := PackedVector2Array()
		for step in range(25):
			var angle := TAU * step / 24.0
			points.append(center + Vector2(cos(angle) * half_width, sin(angle) * 10.0).rotated(tilt))
		canvas.draw_polyline(points, CHAIN_SHADOW, 6.5, true)
		canvas.draw_polyline(points, CHAIN_LINK, 3.9, true)
		canvas.draw_polyline(points.slice(12, 20), CHAIN_SHINE, 1.35, true)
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


static func draw_plaque(canvas: CanvasItem, extent: Vector2, seed_value: int, stain: Color, focused: bool, points_left: bool) -> void:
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
	canvas.draw_set_transform(Vector2(70,6), 0, Vector2.ONE)
	draw_weathering(canvas, extent - Vector2(140,19), seed_value)
	_draw_gouges(canvas, extent - Vector2(140,19), seed_value)
	canvas.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	face.append(face[0])
	var rim := RIM_FOCUSED if focused else RIM_IDLE
	canvas.draw_polyline(face, rim, 2.5 if focused else 1.1, true)
	for pos in [Vector2(78,12), Vector2(extent.x-79, extent.y-18)]:
		_rivet(canvas, pos, 4.8)
		canvas.draw_line(pos-Vector2(2,-1),pos+Vector2(2,-1),NAIL_SLOT,1.5,true)


static func _draw_gouges(canvas: CanvasItem, area: Vector2, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 73
	for i in range(43):
		var tip := Vector2(rng.randf_range(0.01,0.9),rng.randf_range(0.10,0.90)) * area
		var ridge := tip + Vector2(rng.randf_range(4,12),rng.randf_range(-2,0))
		var end := ridge + Vector2(rng.randf_range(3,14),rng.randf_range(-1,1))
		canvas.draw_colored_polygon(PackedVector2Array([tip,ridge-Vector2(0,1.7),end,ridge+Vector2.DOWN]),
			GOUGE_SHADOW)
		canvas.draw_line(ridge+Vector2.DOWN,end,GOUGE_RIDGE,1,true)


static func draw_weathering(canvas: CanvasItem, extent: Vector2, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# Short, lengthwise checks and exposed fibres follow the grain of each timber.
	for i in range(clampi(roundi(extent.x * extent.y / 580.0), 8, 118)):
		var start := Vector2(rng.randf_range(0.02,0.88), rng.randf_range(0.05,0.95)) * extent
		var length := minf(extent.x-start.x, rng.randf_range(6,extent.x*0.15))
		var mid := start + Vector2(length*0.47,rng.randf_range(-1.5,1.5))
		var end := start + Vector2(length,rng.randf_range(-1,1))
		canvas.draw_polyline(PackedVector2Array([start,mid,end]), SCRATCH_DARK, 1.3, true)
		if i % 4 == 0:
			canvas.draw_line(mid+Vector2.DOWN*1.6,end,SCRATCH_LIGHT,1.4,true)
	var knot := Vector2(rng.randf_range(0.17,0.81), rng.randf_range(0.2,0.8)) * extent
	for ring in range(1,4):
		var line := PackedVector2Array()
		for i in range(25):
			var angle := TAU*i/24.0
			line.append(knot + Vector2(cos(angle)*ring*3.7, sin(angle)*ring*minf(1.1,extent.y*0.022)))
		canvas.draw_polyline(line,CRACK_LINE,1,true)


static func _rivet(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	canvas.draw_circle(center + Vector2(1,2), radius+1, RIVET_SHADOW, true, -1, true)
	canvas.draw_circle(center, radius, RIVET_HEAD, true, -1, true)
	canvas.draw_arc(center, radius-1, PI, TAU, 10, RIVET_SHINE, 1.3, true)
