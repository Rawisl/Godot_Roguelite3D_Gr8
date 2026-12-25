@tool
class_name WoodMesh
extends RefCounted
## The shapes of one canvas item, gathered into as few draw calls as their pictures allow. A polygon, a
## polyline or a chain link handed to the canvas by itself is a draw call of its own (three, with soft edges), with a
## buffer of its own that is made again each time the item is redrawn. A button of the wood screens has dozens of
## them, and so had an empty skill slot of the HUD with its dashed rim.
## Shapes show in the order they are added. They are sent by flush(), and whenever the picture changes, so
## flush before anything else is drawn on the same item.

## How wide the soft edge of a line is, in pixels.
const FEATHER := 1.0

var _item: RID
var _texture := RID()
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()


## Without an item the shapes are only gathered, to be stamped into another mesh.
func _init(item := RID()) -> void:
	_item = item


func flush() -> void:
	if _points.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(_item, PackedInt32Array(), _points, _colors, _uvs,
			PackedInt32Array(), PackedFloat32Array(), _texture)
	clear()


## Forgets the shapes gathered so far.
func clear() -> void:
	_points.clear()
	_colors.clear()
	_uvs.clear()


## A convex shape in one colour.
func fill(points: PackedVector2Array, color: Color) -> void:
	_use(RID())
	for i in range(1, points.size() - 1):
		_triangle(points[0], points[i], points[i + 1], color, color, color)


## A convex shape shaded from top to bottom.
func shaded(points: PackedVector2Array, top_color: Color, bottom_color: Color) -> void:
	var top := INF
	var bottom := -INF
	for point in points:
		top = minf(top, point.y)
		bottom = maxf(bottom, point.y)
	var colors := PackedColorArray()
	for point in points:
		colors.append(top_color.lerp(bottom_color, (point.y - top) / maxf(bottom - top, 1.0)))
	_use(RID())
	for i in range(1, points.size() - 1):
		_triangle(points[0], points[i], points[i + 1], colors[0], colors[i], colors[i + 1])


## Any simple shape, hollows and all, in one colour; with uvs, in a picture.
func shape(points: PackedVector2Array, color: Color, uvs := PackedVector2Array(), texture := RID()) -> void:
	_use(texture)
	for corner in Geometry2D.triangulate_polygon(points):
		_points.append(points[corner])
		_colors.append(color)
		if texture.is_valid():
			_uvs.append(uvs[corner])


## The band between two outlines with as many corners each, shaded across it. With a picture, the picture is
## laid from from, over pixels wide.
func band(outer: PackedVector2Array, inner: PackedVector2Array, outer_color: Color, inner_color: Color,
		texture := RID(), from := Vector2.ZERO, over := 1.0) -> void:
	_use(texture)
	var start := _points.size()
	var count := outer.size()
	for i in count:
		var j := (i + 1) % count
		_quad(outer[i], outer[j], inner[j], inner[i], outer_color, inner_color)
	if texture.is_valid():
		_uvs.append_array(Transform2D(0.0, Vector2.ONE / over, 0.0, -from / over) * _points.slice(start))


## One piece of a band, corners in order: the first two in the outer colour, the last two in the inner one.
func band_piece(a: Vector2, b: Vector2, c: Vector2, d: Vector2, outer_color: Color, inner_color: Color) -> void:
	_use(RID())
	_quad(a, b, c, d, outer_color, inner_color)


## A straight line with soft edges.
func line(from: Vector2, to: Vector2, width: float, color: Color) -> void:
	var side := (to - from).orthogonal().normalized()
	var core := side * maxf(width - FEATHER, 0.0) * 0.5
	var edge := side * (width + FEATHER) * 0.5
	var clear := Color(color, 0.0)
	_use(RID())
	_quad(from + edge, to + edge, to + core, from + core, clear, color)
	_quad(from + core, to + core, to - core, from - core, color, color)
	_quad(from - core, to - core, to - edge, from - edge, color, clear)


## The line round a closed shape, a straight line a side.
func outline(points: PackedVector2Array, width: float, color: Color) -> void:
	for i in points.size():
		line(points[i], points[(i + 1) % points.size()], width, color)


## A filled circle with a soft edge.
func disc(center: Vector2, radius: float, color: Color, corners := 48) -> void:
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	for k in corners:
		var way := Vector2.from_angle(TAU * k / corners)
		inner.append(center + way * (radius - FEATHER * 0.5))
		outer.append(center + way * (radius + FEATHER * 0.5))
	fill(inner, color)
	band(outer, inner, Color(color, 0.0), color)


## Part of a circle's line, from one angle to another, with soft edges along it.
func arc(center: Vector2, radius: float, from: float, to: float, width: float, color: Color, pieces := 48) -> void:
	var clear := Color(color, 0.0)
	var half := width * 0.5
	var rows: Array[float] = [radius + half + FEATHER * 0.5, radius + half - FEATHER * 0.5, radius - half + FEATHER * 0.5, radius - half - FEATHER * 0.5]
	_use(RID())
	for k in pieces:
		var a := Vector2.from_angle(lerpf(from, to, float(k) / pieces))
		var b := Vector2.from_angle(lerpf(from, to, float(k + 1) / pieces))
		for row in 3:
			_quad(center + a * rows[row], center + b * rows[row], center + b * rows[row + 1], center + a * rows[row + 1],
					clear if row == 0 else color, clear if row == 2 else color)


## A line through all the points, bent at each without a gap or an overlap, with soft edges. A closed one comes back
## to its first point, which is not given twice.
func path(points: PackedVector2Array, width: float, color: Color, closed := false) -> void:
	var count := points.size()
	var clear := Color(color, 0.0)
	var core := maxf(width - FEATHER, 0.0) * 0.5
	var rim := (width + FEATHER) * 0.5
	var sides := PackedVector2Array()
	for i in count:
		var into := points[i] - points[(i - 1 + count) % count] if i > 0 or closed else Vector2.ZERO
		var out := points[(i + 1) % count] - points[i] if i < count - 1 or closed else Vector2.ZERO
		var a := (into if into != Vector2.ZERO else out).normalized().orthogonal()
		var b := (out if out != Vector2.ZERO else into).normalized().orthogonal()
		var side := (a + b).normalized()
		# Longer in a bend, so the line keeps its width; a very sharp one is cut short.
		sides.append(side / maxf(side.dot(a), 0.4))
	_use(RID())
	for i in count if closed else count - 1:
		var j := (i + 1) % count
		_quad(points[i] + sides[i] * rim, points[j] + sides[j] * rim, points[j] + sides[j] * core, points[i] + sides[i] * core, clear, color)
		_quad(points[i] + sides[i] * core, points[j] + sides[j] * core, points[j] - sides[j] * core, points[i] - sides[i] * core, color, color)
		_quad(points[i] - sides[i] * core, points[j] - sides[j] * core, points[j] - sides[j] * rim, points[i] - sides[i] * rim, color, clear)


## An oval drawn with a line of this width, with soft edges.
func oval(center: Vector2, radii: Vector2, width: float, color: Color) -> void:
	var clear := Color(color, 0.0)
	var half := width * 0.5
	var rings: Array[PackedVector2Array] = []
	for by: float in [half + FEATHER * 0.5, half - FEATHER * 0.5, FEATHER * 0.5 - half, -half - FEATHER * 0.5]:
		var ring := PackedVector2Array()
		for k in 16:
			ring.append(center + Vector2.from_angle(TAU * k / 16.0) * (radii + Vector2(by, by)))
		rings.append(ring)
	band(rings[0], rings[1], clear, color)
	band(rings[1], rings[2], color, color)
	band(rings[2], rings[3], color, clear)


## Light round a shape: outlines one outside the next, the inner one first and all with as many corners, and
## how much of color shows on each. The middle shows as much as the inner one.
func halo(outlines: Array[PackedVector2Array], alphas: PackedFloat32Array, color: Color) -> void:
	fill(outlines[0], Color(color, alphas[0]))
	for i in range(1, outlines.size()):
		band(outlines[i], outlines[i - 1], Color(color, alphas[i]), Color(color, alphas[i - 1]))


## What shows from each of count rings outwards when they lie on each other, ring 0 the smallest and the
## strongest, each one covering all that is inside it. One value more than the rings: nothing, past the last.
static func stacked(count: int, strength: float) -> PackedFloat32Array:
	var alphas := PackedFloat32Array()
	alphas.resize(count + 1)
	var clear := 1.0
	for ring in range(count - 1, -1, -1):
		clear *= 1.0 - strength * (1.0 - float(ring) / count)
		alphas[ring] = 1.0 - clear
	return alphas


## The shapes gathered in other, laid down through at, their colours times tint; other keeps them.
func stamp(other: WoodMesh, at: Transform2D, tint := Color.WHITE) -> void:
	_use(other._texture)
	_points.append_array(at * other._points)
	if tint == Color.WHITE:
		_colors.append_array(other._colors)
	else:
		for color in other._colors:
			_colors.append(color * tint)
	_uvs.append_array(other._uvs)


func _use(texture: RID) -> void:
	if texture != _texture:
		flush()
		_texture = texture


func _triangle(a: Vector2, b: Vector2, c: Vector2, color_a: Color, color_b: Color, color_c: Color) -> void:
	_points.append(a)
	_points.append(b)
	_points.append(c)
	_colors.append(color_a)
	_colors.append(color_b)
	_colors.append(color_c)


## Corners in order, the first two in one colour and the last two in the other. Written out: most of a board
## is quads, and two calls more for each double the time it takes.
func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, near: Color, far: Color) -> void:
	_points.append(a)
	_points.append(b)
	_points.append(c)
	_points.append(a)
	_points.append(c)
	_points.append(d)
	_colors.append(near)
	_colors.append(near)
	_colors.append(far)
	_colors.append(near)
	_colors.append(far)
	_colors.append(far)
