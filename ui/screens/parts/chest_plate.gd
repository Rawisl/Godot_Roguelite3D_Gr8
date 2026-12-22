@tool
class_name ChestPlate
extends StyleBox
## The face of a button of the wood screens (chests, settings, skill cards, credits), made like the chest and the signpost beside it: a rough plank with
## split ends and broken edges on a darker beam, and two hammered iron bands across, each held by two nails.
## glow lets light out of the gap between the plank and the beam, as from a chest about to open.
## The pictures are the wood of the tavern room with a relief, lit from the upper left like the room; they are
## drawn 1.5 times as large as they show.

const PLANKS: Array[Texture2D] = [preload("res://art/ui/chest/plank_0.png"), preload("res://art/ui/chest/plank_1.png"), preload("res://art/ui/chest/plank_2.png")]
const BEAM_LYING := preload("res://art/ui/chest/beam_lying.png")
const BEAM_UPRIGHT := preload("res://art/ui/chest/beam_upright.png")
## The same beams, thicker, for the frames of whole screens.
const POST_LYING := preload("res://art/ui/chest/post_lying.png")
const POST_UPRIGHT := preload("res://art/ui/chest/post_upright.png")
const BAND := preload("res://art/ui/chest/band.png")
const IRON := preload("res://art/ui/chest/iron.png")
const NAIL := preload("res://art/ui/chest/nail.png")
const PICTURE_SCALE := 1.5

## Colour over the wood.
@export var wood := Color(1.0, 0.95, 0.9)
## The bands and the chains.
@export var metal_light := Color("867e76")
## The outline and the gaps.
@export var ink := Color("140b06")
@export var shadow_color := Color(0.0, 0.0, 0.0, 0.45)
@export_group("Shape")
@export var corner := 7.0
## From the side of the plate to the gap between the beam and the plank.
@export var edge := 9.0
@export var band_width := 15.0
## From the side of the plate to its band.
@export var band_inset := 15.0
@export var rivet_radius := 3.4
## How far the plate stands off the ground: its shadow, and the way down when it is pressed.
@export var lift := 5.0
@export var sunk := 0.0
@export_group("Light")
@export_range(0.0, 1.0) var glow := 0.0
@export var glow_color := Color("ffcf5c")
## Lamp light round the plate, for the one that is chosen (0 = none).
@export_range(0.0, 1.0) var lamp := 0.0
@export var lamp_color := Color("ffc56b")
@export_group("Hanging")
## Two chains going up from the plate, and where they are in pixels from each side.
@export var chain_length := 0.0
@export var chain_inset := 60.0


func _draw(item: RID, rect: Rect2) -> void:
	var plate := Rect2(rect.position + Vector2(0.0, sunk), rect.size - Vector2(0.0, lift))
	if plate.size.x < (band_inset + band_width) * 2.0 or plate.size.y < edge * 4.0:
		return
	if lamp > 0.0:
		_draw_lamp(item, plate)
	if chain_length > 0.0:
		for x: float in [plate.position.x + chain_inset, plate.end.x - chain_inset]:
			draw_chain(item, Vector2(x, plate.position.y + 6.0), chain_length, metal_light, ink)
	fill(item, cut(Rect2(rect.position + Vector2(0.0, lift), plate.size), corner), shadow_color, shadow_color)
	# Each button has its own piece of the wood, the same in all its states, and so has each tab of a row.
	_draw_plank(item, plate, hash(item.get_id()) + int(rect.position.x) / 40)
	if glow > 0.0:
		var gap := closed(cut(plate.grow(-edge), 3.0))
		for ring: Vector2 in [Vector2(13.0, 0.12), Vector2(7.0, 0.25), Vector2(2.5, 0.9)]:
			RenderingServer.canvas_item_add_polyline(item, gap, [Color(glow_color, ring.y * glow)], ring.x, true)
	_draw_band(item, plate, plate.position.x + band_inset)
	_draw_band(item, plate, plate.end.x - band_inset - band_width)


## A soft halo round the plate, thinner the farther out.
func _draw_lamp(item: RID, plate: Rect2) -> void:
	var rings := 18
	for ring in rings:
		var share := 1.0 - float(ring) / rings
		var soft := Color(lamp_color, 0.075 * share * lamp)
		fill(item, cut(plate.grow(1.0 + ring * 1.9), corner + ring * 1.3), soft, soft)


## The plank in three pieces of its picture: both ends as they are and what fits between, joined under the bands.
func _draw_plank(item: RID, plate: Rect2, pick: int) -> void:
	var picture := PLANKS[posmod(pick, PLANKS.size())]
	var size := picture.get_size()
	var share := size.y / plate.size.y
	var end := band_inset + band_width * 0.5
	var middle := plate.size.x - end * 2.0
	var used := minf(middle * share, size.x - end * share * 2.0)
	var from := end * share + (size.x - end * share * 2.0 - used) * float(posmod(pick / 3, 17)) / 16.0
	var top := plate.position
	_draw_piece(item, picture, Rect2(top, Vector2(end, plate.size.y)), Rect2(0.0, 0.0, end * share, size.y))
	_draw_piece(item, picture, Rect2(top + Vector2(end, 0.0), Vector2(middle, plate.size.y)), Rect2(from, 0.0, used, size.y))
	_draw_piece(item, picture, Rect2(top + Vector2(end + middle, 0.0), Vector2(end, plate.size.y)), Rect2(size.x - end * share, 0.0, end * share, size.y))


func _draw_piece(item: RID, picture: Texture2D, to: Rect2, from: Rect2) -> void:
	RenderingServer.canvas_item_add_texture_rect_region(item, to, picture.get_rid(), from, wood)


## An iron band over the plate, a little longer than it is high, as those of the chest.
func _draw_band(item: RID, plate: Rect2, x: float) -> void:
	var band := Rect2(x, plate.position.y - 2.0, band_width, plate.size.y + 4.0)
	fill(item, cut(Rect2(band.position + Vector2(-0.5, 1.0), band.size + Vector2(4.0, 1.5)), 3.0), Color(ink, 0.6), Color(ink, 0.6))
	fill(item, cut(band.grow(1.2), 2.0), ink, ink)
	RenderingServer.canvas_item_add_texture_rect(item, band, BAND.get_rid(), false, metal_tint(metal_light))
	for y: float in [band.position.y + band.size.y * 0.2, band.end.y - band.size.y * 0.2]:
		draw_rivet(item, Vector2(band.get_center().x, y), rivet_radius, metal_light)


## The colour laid over the grey pictures of the iron, which are a little darker than the metal.
static func metal_tint(metal: Color) -> Color:
	return Color(metal.r * 1.2, metal.g * 1.2, metal.b * 1.2)


## A beam of the wood in a shape inside rect, its grain along the longer side. pick chooses the piece.
static func beam(item: RID, points: PackedVector2Array, rect: Rect2, tint: Color, pick: int) -> void:
	var upright := rect.size.y > rect.size.x
	var thick := minf(rect.size.x, rect.size.y)
	var picture := (POST_UPRIGHT if upright else POST_LYING) if thick > 26.0 else BEAM_UPRIGHT if upright else BEAM_LYING
	var size := picture.get_size() / PICTURE_SCALE
	var along := rect.size.y if upright else rect.size.x
	var whole := (size.y if upright else size.x) * thick / (size.x if upright else size.y)
	if along > whole * 1.3:
		_draw_long_beam(item, points, rect, tint, picture, ceili(along / whole))
		return
	var used := minf(along / whole, 1.0)
	var from := (1.0 - used) * float(posmod(pick, 17)) / 16.0
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	for point in points:
		var at := (point - rect.position) / rect.size
		uvs.append(Vector2(at.x, from + used * at.y) if upright else Vector2(from + used * at.x, at.y))
		colors.append(tint)
	RenderingServer.canvas_item_add_polygon(item, points, colors, uvs, picture.get_rid())


## A beam longer than its picture: pieces one after the other, every second one turned round so that they meet.
static func _draw_long_beam(item: RID, points: PackedVector2Array, rect: Rect2, tint: Color, picture: Texture2D, pieces: int) -> void:
	var upright := rect.size.y > rect.size.x
	var step := (Vector2(0.0, rect.size.y) if upright else Vector2(rect.size.x, 0.0)) / pieces
	for i in pieces:
		var piece := Rect2(rect.position + step * i, Vector2(rect.size.x, step.y) if upright else Vector2(step.x, rect.size.y))
		var corners := PackedVector2Array([piece.position, Vector2(piece.end.x, piece.position.y), piece.end, Vector2(piece.position.x, piece.end.y)])
		for shape in Geometry2D.intersect_polygons(points, corners):
			var uvs := PackedVector2Array()
			var colors := PackedColorArray()
			for point in shape:
				var at := (point - piece.position) / piece.size
				if i % 2 == 1:
					at = Vector2(at.x, 1.0 - at.y) if upright else Vector2(1.0 - at.x, at.y)
				uvs.append(at)
				colors.append(tint)
			RenderingServer.canvas_item_add_polygon(item, shape, colors, uvs, picture.get_rid())


## A shape of the hammered iron, no farther than over pixels from from: that is how wide the picture is laid.
static func iron(item: RID, points: PackedVector2Array, from: Vector2, metal: Color, over := 60.0) -> void:
	var size := Vector2(over, over)
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	for point in points:
		uvs.append((point - from) / size)
		colors.append(metal_tint(metal))
	RenderingServer.canvas_item_add_polygon(item, points, colors, uvs, IRON.get_rid())


## A shape shaded from top to bottom.
static func fill(item: RID, points: PackedVector2Array, top_color: Color, bottom_color: Color) -> void:
	var top := INF
	var bottom := -INF
	for point in points:
		top = minf(top, point.y)
		bottom = maxf(bottom, point.y)
	var colors := PackedColorArray()
	for point in points:
		colors.append(top_color.lerp(bottom_color, (point.y - top) / maxf(bottom - top, 1.0)))
	RenderingServer.canvas_item_add_polygon(item, points, colors)


static func cut(rect: Rect2, by: float) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([Vector2(a.x + by, a.y), Vector2(b.x - by, a.y), Vector2(b.x, a.y + by),
			Vector2(b.x, b.y - by), Vector2(b.x - by, b.y), Vector2(a.x + by, b.y), Vector2(a.x, b.y - by),
			Vector2(a.x, a.y + by)])


static func closed(points: PackedVector2Array) -> PackedVector2Array:
	points.append(points[0])
	return points


## A hammered nail; radius is that of its head.
static func draw_rivet(item: RID, at: Vector2, radius: float, metal: Color) -> void:
	var half := Vector2.ONE * radius * 1.5
	RenderingServer.canvas_item_add_texture_rect(item, Rect2(at - half, half * 2.0), NAIL.get_rid(), false, metal_tint(metal))


## A chain going up from a point: links seen from the front and from the side in turn.
static func draw_chain(item: RID, from: Vector2, length: float, metal: Color, line: Color) -> void:
	var pitch := 13.0
	for i in ceili(length / pitch):
		var at := from - Vector2(0.0, pitch * (i + 0.5))
		if i % 2 == 1:
			RenderingServer.canvas_item_add_line(item, at - Vector2(0.0, 9.0), at + Vector2(0.0, 9.0), line, 6.5, true)
			RenderingServer.canvas_item_add_line(item, at - Vector2(0.0, 7.5), at + Vector2(0.0, 7.5), metal.darkened(0.25), 3.0, true)
			continue
		var ring := PackedVector2Array()
		for k in 17:
			ring.append(at + Vector2(cos(TAU * k / 16.0) * 5.0, sin(TAU * k / 16.0) * 8.5))
		RenderingServer.canvas_item_add_polyline(item, ring, [line], 6.0, true)
		RenderingServer.canvas_item_add_polyline(item, ring, [metal], 2.8, true)
