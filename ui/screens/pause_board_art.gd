extends RefCounted

const SWAY_DURATION := 3.55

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
const PLANK_SIDE := Color("#1d110a")
## Gaps, outlines and the shaded edges of a plank, and its edges towards the light.
const INK := Color("#120a06")
const EDGE_LIGHT := Color("#ffe6c4")
## Light behind the chosen plank.
const LAMP := Color("#ffc56b")
const LAMP_RINGS := 14
const LAMP_STOPS: Array[int] = [0, 3, 6, 9, 12, 14]
## The iron bands: how wide, and how far from the blunt end and from the tip.
const BAND_WIDTH := 20.0
const BAND_INSET := 34.0
const BAND_TIP_INSET := 66.0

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


## One arrow plank of the pause sign, of the same rough wood and hammered iron as the buttons of the wood
## screens (ChestPlate). light is 0 at rest and 1 for the chosen one: light then comes from behind it.
static func draw_plaque(canvas: CanvasItem, extent: Vector2, pick: int, wood: Color, metal: Color, light: float, points_left: bool) -> void:
	var item := canvas.get_canvas_item()
	var face := plank_outline(extent, points_left)
	var mesh := WoodMesh.new(item)
	if light > 0.0:
		_add_lamp(mesh, face, light)
	var uv := PackedVector2Array()
	for point in face:
		uv.append(Vector2(0.03 + 0.94 * point.x / extent.x, 0.06 + 0.88 * point.y / (extent.y - 7.0)))
	mesh.shape(Transform2D(0.0, Vector2(2, 7)) * face, PLANK_SIDE)
	mesh.shape(face, INK)
	mesh.shape(face, wood, uv, ChestPlate.PLANKS[posmod(pick, ChestPlate.PLANKS.size())].get_rid())
	# The edges towards the light shine, the others are dark.
	for i in face.size():
		var from := face[i]
		var to := face[(i + 1) % face.size()]
		var out := (to - from).orthogonal().normalized() * (-1.0 if points_left else 1.0)
		var lit := out.dot(Vector2(-0.54, -0.84))
		mesh.line(from, to, 2.0, Color(EDGE_LIGHT, 0.4 * lit) if lit > 0.0 else Color(INK, -0.9 * lit))
	if light > 0.0:
		mesh.outline(face, 2.5, Color(LAMP, 0.9 * light))
	# Iron bands round the plank, a little longer than it is high.
	var high := extent.y - 7.0
	var bands: Array[Rect2] = []
	for x: float in [BAND_INSET, extent.x - BAND_TIP_INSET - BAND_WIDTH]:
		bands.append(Rect2((extent.x - x - BAND_WIDTH) if points_left else x, 0.0, BAND_WIDTH, high + 3.0))
	for band in bands:
		mesh.fill(ChestPlate.cut(Rect2(band.position + Vector2(0.0, 2.0), band.size + Vector2(4.0, 3.0)), 3.0), Color(INK, 0.6))
		mesh.fill(ChestPlate.cut(band.grow(1.4), 2.0), INK)
	mesh.flush()
	for band in bands:
		RenderingServer.canvas_item_add_texture_rect(item, band, ChestPlate.BAND.get_rid(), false, ChestPlate.metal_tint(metal))
	for band in bands:
		for y: float in [band.position.y + band.size.y * 0.2, band.end.y - band.size.y * 0.2]:
			ChestPlate.draw_rivet(item, Vector2(band.get_center().x, y), 4.4, metal)


## The light behind the chosen plank, round the shape the plank fits in.
static func _add_lamp(mesh: WoodMesh, face: PackedVector2Array, light: float) -> void:
	var hull := Geometry2D.convex_hull(face)
	hull.remove_at(hull.size() - 1)  # The hull comes closed.
	var alphas := WoodMesh.stacked(LAMP_RINGS, 0.07 * light)
	var outlines: Array[PackedVector2Array] = []
	var shown := PackedFloat32Array()
	for ring: int in LAMP_STOPS:
		outlines.append(_rounded_out(hull, 1.0 + ring * 1.9))
		shown.append(alphas[ring])
	mesh.halo(outlines, shown, LAMP)


## A convex shape moved out by `by`, each corner rounded with three points, so every ring has as many.
static func _rounded_out(hull: PackedVector2Array, by: float) -> PackedVector2Array:
	var count := hull.size()
	var middle := Vector2.ZERO
	for point in hull:
		middle += point / count
	var normals := PackedVector2Array()
	for i in count:
		var normal := (hull[(i + 1) % count] - hull[i]).orthogonal().normalized()
		normals.append(normal if normal.dot(hull[i] - middle) > 0.0 else -normal)
	var points := PackedVector2Array()
	for i in count:
		var before := normals[(i - 1 + count) % count]
		for way: Vector2 in [before, (before + normals[i]).normalized(), normals[i]]:
			points.append(hull[i] + way * by)
	return points
