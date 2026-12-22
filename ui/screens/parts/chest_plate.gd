@tool
class_name ChestPlate
extends StyleBox
## The face of a button of the chest screen, made like the chest itself: dark boards with a seam between
## them, held at both ends by a riveted metal strap that points inwards, with a rim of the same metal round
## the cut corners. glow lets light out of the upper seam, as from a chest about to open.

@export var wood_top := Color("6b4023")
@export var wood_bottom := Color("41240f")
@export var metal_light := Color("ffd980")
@export var metal_dark := Color("a8701f")
## The outline, the seams and the ring round the rivets.
@export var ink := Color("1d100a")
@export var shadow_color := Color(0.0, 0.0, 0.0, 0.45)
@export_group("Shape")
@export var corner := 14.0
@export var rim := 3.0
@export var strap_width := 24.0
## How far the point of a strap reaches past it.
@export var strap_point := 10.0
@export var rivet_radius := 4.0
## The seams between the boards, in shares of the height. Light comes out of the first.
@export var seams: PackedFloat32Array = [0.25, 0.77]
## How far the plate stands off the ground: its shadow, and the way down when it is pressed.
@export var lift := 5.0
@export var sunk := 0.0
@export_group("Light")
@export_range(0.0, 1.0) var glow := 0.0
@export var glow_color := Color("ffcf5c")


func _draw(item: RID, rect: Rect2) -> void:
	var plate := Rect2(rect.position + Vector2(0.0, sunk), rect.size - Vector2(0.0, lift))
	if plate.size.x < strap_width * 2.0 or plate.size.y < corner * 2.0:
		return
	_fill(item, _cut(Rect2(rect.position + Vector2(0.0, lift), plate.size), corner), shadow_color, shadow_color)
	_fill(item, _cut(plate, corner), ink, ink)
	RenderingServer.canvas_item_add_polyline(item, _closed(_cut(plate, corner)), [ink], 1.5, true)
	_fill(item, _cut(plate.grow(-2.0), corner - 1.0), metal_light, metal_dark)
	_fill(item, _cut(plate.grow(-2.0 - rim), corner - 2.0), ink, ink)
	var face := plate.grow(-3.5 - rim)
	_draw_boards(item, face)
	_draw_strap(item, face, 1.0)
	_draw_strap(item, face, -1.0)


func _draw_boards(item: RID, face: Rect2) -> void:
	var left := face.position.x + strap_width * 0.5
	var right := face.end.x - strap_width * 0.5
	RenderingServer.canvas_item_add_polygon(item, [Vector2(left, face.position.y), Vector2(right, face.position.y),
			Vector2(right, face.end.y), Vector2(left, face.end.y)], [wood_top, wood_top, wood_bottom, wood_bottom])
	# The light on the upper edge of the first board.
	_line(item, left, right, face.position.y + 1.0, Color(wood_top.lightened(0.35), 0.6), 2.0)
	# Short strokes of grain, the same ones each time.
	var grain := Color(ink, 0.28)
	var step := 0
	var x := left + strap_width
	while x < right - strap_width:
		var length := 34.0 + float((step * 37) % 41)
		var y := face.position.y + face.size.y * (0.13 + 0.125 * float((step * 5) % 7))
		_line(item, x, minf(x + length, right), y, grain, 1.5)
		x += 29.0 + float((step * 23) % 19)
		step += 1
	for i in seams.size():
		var y := face.position.y + face.size.y * seams[i]
		if i == 0 and glow > 0.0:
			for ring: Vector2 in [Vector2(20.0, 0.12), Vector2(12.0, 0.22), Vector2(6.0, 0.5)]:
				_line(item, left, right, y, Color(glow_color, ring.y * glow), ring.x)
			_line(item, left, right, y, glow_color.lerp(Color.WHITE, 0.45 * glow), 2.5)
		else:
			_line(item, left, right, y, Color(ink, 0.85), 2.5)
			_line(item, left, right, y + 2.0, Color(wood_top.lightened(0.3), 0.35), 1.5)


## side is 1 for the strap on the left, -1 for the one on the right.
func _draw_strap(item: RID, face: Rect2, side: float) -> void:
	var edge := face.position.x if side > 0.0 else face.end.x
	var top := face.position.y
	var bottom := face.end.y
	var middle := face.get_center().y
	var cut := corner - 4.0
	var shape := func(width: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(edge + side * cut, top), Vector2(edge + side * width, top),
				Vector2(edge + side * width, middle - strap_point), Vector2(edge + side * (width + strap_point), middle),
				Vector2(edge + side * width, middle + strap_point), Vector2(edge + side * width, bottom),
				Vector2(edge + side * cut, bottom), Vector2(edge, bottom - cut), Vector2(edge, top + cut)])
	_fill(item, shape.call(strap_width + 3.0), ink, ink)
	_fill(item, shape.call(strap_width), metal_light, metal_dark)
	for y: float in [top + face.size.y * 0.2, bottom - face.size.y * 0.2]:
		var at := Vector2(edge + side * strap_width * 0.54, y)
		RenderingServer.canvas_item_add_circle(item, at, rivet_radius + 1.8, Color(ink, 0.8), true)
		RenderingServer.canvas_item_add_circle(item, at, rivet_radius, metal_light.lerp(metal_dark, 0.35), true)
		RenderingServer.canvas_item_add_circle(item, at - Vector2(1.0, 1.2), rivet_radius * 0.45, metal_light.lightened(0.5), true)


## A shape shaded from top to bottom.
func _fill(item: RID, points: PackedVector2Array, top_color: Color, bottom_color: Color) -> void:
	var top := INF
	var bottom := -INF
	for point in points:
		top = minf(top, point.y)
		bottom = maxf(bottom, point.y)
	var colors := PackedColorArray()
	for point in points:
		colors.append(top_color.lerp(bottom_color, (point.y - top) / maxf(bottom - top, 1.0)))
	RenderingServer.canvas_item_add_polygon(item, points, colors)


func _line(item: RID, from_x: float, to_x: float, y: float, color: Color, width: float) -> void:
	RenderingServer.canvas_item_add_line(item, Vector2(from_x, y), Vector2(to_x, y), color, width)


func _cut(rect: Rect2, cut: float) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([Vector2(a.x + cut, a.y), Vector2(b.x - cut, a.y), Vector2(b.x, a.y + cut),
			Vector2(b.x, b.y - cut), Vector2(b.x - cut, b.y), Vector2(a.x + cut, b.y), Vector2(a.x, b.y - cut),
			Vector2(a.x, a.y + cut)])


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	points.append(points[0])
	return points
