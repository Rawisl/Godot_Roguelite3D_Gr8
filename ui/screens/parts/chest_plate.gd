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
## The rings of the lamp light, and those of them its one shape is drawn through.
const LAMP_RINGS := 18
const LAMP_STOPS: Array[int] = [0, 4, 8, 12, 15, 18]

static var _links: Dictionary[Array, Array] = {}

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
	var mesh := WoodMesh.new(item)
	if lamp > 0.0:
		_add_lamp(mesh, plate)
	if chain_length > 0.0:
		for x: float in [plate.position.x + chain_inset, plate.end.x - chain_inset]:
			add_chain(mesh, Vector2(x, plate.position.y + 6.0), chain_length, metal_light, ink)
	mesh.fill(cut(Rect2(rect.position + Vector2(0.0, lift), plate.size), corner), shadow_color)
	mesh.flush()
	# Each button has its own piece of the wood, the same in all its states, and so has each tab of a row.
	_draw_plank(item, plate, hash(item.get_id()) + int(rect.position.x) / 40)
	if glow > 0.0:
		_add_glow(mesh, plate)
	var bands: Array[Rect2] = []
	for x: float in [plate.position.x + band_inset, plate.end.x - band_inset - band_width]:
		# An iron band over the plate, a little longer than it is high, as those of the chest.
		bands.append(Rect2(x, plate.position.y - 2.0, band_width, plate.size.y + 4.0))
	for band in bands:
		mesh.fill(cut(Rect2(band.position + Vector2(-0.5, 1.0), band.size + Vector2(4.0, 1.5)), 3.0), Color(ink, 0.6))
		mesh.fill(cut(band.grow(1.2), 2.0), ink)
	mesh.flush()
	for band in bands:
		RenderingServer.canvas_item_add_texture_rect(item, band, BAND.get_rid(), false, metal_tint(metal_light))
	for band in bands:
		for y: float in [band.position.y + band.size.y * 0.2, band.end.y - band.size.y * 0.2]:
			draw_rivet(item, Vector2(band.get_center().x, y), rivet_radius, metal_light)


## A soft halo round the plate, thinner the farther out.
func _add_lamp(mesh: WoodMesh, plate: Rect2) -> void:
	var alphas := WoodMesh.stacked(LAMP_RINGS, 0.075 * lamp)
	var outlines: Array[PackedVector2Array] = []
	var shown := PackedFloat32Array()
	for ring: int in LAMP_STOPS:
		outlines.append(cut(plate.grow(1.0 + ring * 1.9), corner + ring * 1.3))
		shown.append(alphas[ring])
	mesh.halo(outlines, shown, lamp_color)


## Light out of the gap between the beam and the plank: a bright thread in two wider, fainter ones.
func _add_glow(mesh: WoodMesh, plate: Rect2) -> void:
	var gap := plate.grow(-edge)
	var faint := 0.12 * glow
	var middle := 1.0 - (1.0 - faint) * (1.0 - 0.25 * glow)
	var thread := 1.0 - (1.0 - middle) * (1.0 - 0.9 * glow)
	var steps: Array[Vector2] = [Vector2(-7.0, 0.0), Vector2(-5.5, faint), Vector2(-3.0, middle), Vector2(-1.0, thread),
			Vector2(1.0, thread), Vector2(3.0, middle), Vector2(5.5, faint), Vector2(7.0, 0.0)]
	var inner := PackedVector2Array()
	for i in steps.size():
		# The corners open with the line, so that it keeps its width on the slant too.
		var outer := cut(gap.grow(steps[i].x), maxf(3.0 + steps[i].x * 0.586, 0.0))
		if i > 0:
			mesh.band(outer, inner, Color(glow_color, steps[i].y), Color(glow_color, steps[i - 1].y))
		inner = outer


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


## The colour laid over the grey pictures of the iron, which are a little darker than the metal.
static func metal_tint(metal: Color) -> Color:
	return Color(metal.r * 1.2, metal.g * 1.2, metal.b * 1.2)


## A beam of the wood in a shape inside rect, its grain along the longer side. pick chooses the piece.
static func add_beam(mesh: WoodMesh, points: PackedVector2Array, rect: Rect2, tint: Color, pick: int) -> void:
	var upright := rect.size.y > rect.size.x
	var thick := minf(rect.size.x, rect.size.y)
	var picture := (POST_UPRIGHT if upright else POST_LYING) if thick > 26.0 else BEAM_UPRIGHT if upright else BEAM_LYING
	var size := picture.get_size() / PICTURE_SCALE
	var along := rect.size.y if upright else rect.size.x
	var whole := (size.y if upright else size.x) * thick / (size.x if upright else size.y)
	if along > whole * 1.3:
		_add_long_beam(mesh, points, rect, tint, picture, ceili(along / whole))
		return
	var used := minf(along / whole, 1.0)
	var from := (1.0 - used) * float(posmod(pick, 17)) / 16.0
	var uvs := PackedVector2Array()
	for point in points:
		var at := (point - rect.position) / rect.size
		uvs.append(Vector2(at.x, from + used * at.y) if upright else Vector2(from + used * at.x, at.y))
	mesh.shape(points, tint, uvs, picture.get_rid())


## A beam longer than its picture: pieces one after the other, every second one turned round so that they meet.
static func _add_long_beam(mesh: WoodMesh, points: PackedVector2Array, rect: Rect2, tint: Color, picture: Texture2D,
		pieces: int) -> void:
	var upright := rect.size.y > rect.size.x
	var step := (Vector2(0.0, rect.size.y) if upright else Vector2(rect.size.x, 0.0)) / pieces
	for i in pieces:
		var piece := Rect2(rect.position + step * i, Vector2(rect.size.x, step.y) if upright else Vector2(step.x, rect.size.y))
		var corners := PackedVector2Array([piece.position, Vector2(piece.end.x, piece.position.y), piece.end, Vector2(piece.position.x, piece.end.y)])
		for part in Geometry2D.intersect_polygons(points, corners):
			var uvs := PackedVector2Array()
			for point in part:
				var at := (point - piece.position) / piece.size
				if i % 2 == 1:
					at = Vector2(at.x, 1.0 - at.y) if upright else Vector2(1.0 - at.x, at.y)
				uvs.append(at)
			mesh.shape(part, tint, uvs, picture.get_rid())


static func cut(rect: Rect2, by: float) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([Vector2(a.x + by, a.y), Vector2(b.x - by, a.y), Vector2(b.x, a.y + by),
			Vector2(b.x, b.y - by), Vector2(b.x - by, b.y), Vector2(a.x + by, b.y), Vector2(a.x, b.y - by),
			Vector2(a.x, a.y + by)])


## A hammered nail; radius is that of its head.
static func draw_rivet(item: RID, at: Vector2, radius: float, metal: Color) -> void:
	var half := Vector2.ONE * radius * 1.5
	RenderingServer.canvas_item_add_texture_rect(item, Rect2(at - half, half * 2.0), NAIL.get_rid(), false, metal_tint(metal))


## A chain going up from a point: links seen from the front and from the side in turn.
static func add_chain(mesh: WoodMesh, from: Vector2, length: float, metal: Color, line: Color) -> void:
	var links := _links_of(metal, line)
	var pitch := 13.0
	for i in ceili(length / pitch):
		mesh.stamp(links[i % 2], Transform2D(0.0, from - Vector2(0.0, pitch * (i + 0.5))))


## The link seen from the front and the one seen from the side, shaped once for each pair of colours.
static func _links_of(metal: Color, line: Color) -> Array:
	var key := [metal, line]
	if not _links.has(key):
		var front := WoodMesh.new()
		front.oval(Vector2.ZERO, Vector2(5.0, 8.5), 6.0, line)
		front.oval(Vector2.ZERO, Vector2(5.0, 8.5), 2.8, metal)
		var side := WoodMesh.new()
		side.line(Vector2(0.0, -9.0), Vector2(0.0, 9.0), 6.5, line)
		side.line(Vector2(0.0, -7.5), Vector2(0.0, 7.5), 3.0, metal.darkened(0.25))
		_links[key] = [front, side]
	return _links[key]
