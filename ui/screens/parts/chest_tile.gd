@tool
class_name ChestTile
extends StyleBox
## A small piece of the wood screens beside ChestPlate and ChestBoard: a face of rough wood, or a dark recess, in a
## hammered metal rim. The rim of a skill card takes the colour of its tier.

const FACE := preload("res://art/ui/chest/face.png")

## A wooden face; off, the plain recess.
@export var wooden := true
## Colour over the wood.
@export var wood := Color(0.5, 0.46, 0.43)
@export var recess_top := Color("120b07")
@export var recess_bottom := Color("20140c")
@export var rim := Color("867e76")
@export var rim_width := 4.0
@export var corner := 7.0
@export var ink := Color("120a06")
@export var shadow_color := Color(0.0, 0.0, 0.0, 0.4)
## Which part of the wood the face shows.
@export var pick := 0


func _draw(item: RID, rect: Rect2) -> void:
	if rect.size.x < rim_width * 4.0 or rect.size.y < rim_width * 4.0:
		return
	ChestPlate.fill(item, ChestPlate.cut(Rect2(rect.position + Vector2(0.0, 3.0), rect.size), corner), shadow_color, shadow_color)
	ChestPlate.fill(item, ChestPlate.cut(rect, corner), ink, ink)
	var metal := rect.grow(-1.5)
	ChestPlate.iron(item, ChestPlate.cut(metal, corner - 0.5), metal.position, rim, maxf(metal.size.x, metal.size.y))
	var hole := metal.grow(-rim_width)
	var turn := maxf(corner - rim_width * 0.6, 1.0)
	ChestPlate.fill(item, ChestPlate.cut(hole, turn), ink, ink)
	hole = hole.grow(-1.5)
	var points := ChestPlate.cut(hole, turn)
	if not wooden:
		ChestPlate.fill(item, points, recess_top, recess_bottom)
		return
	var size := FACE.get_size()
	var used := (hole.size * ChestPlate.PICTURE_SCALE).min(size * 0.9)
	var from := size * 0.05 + (size * 0.9 - used) * Vector2(posmod(pick, 7) / 6.0, posmod(pick / 7, 5) / 4.0)
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	for point in points:
		uvs.append((from + (point - hole.position) / hole.size * used) / size)
		colors.append(wood)
	RenderingServer.canvas_item_add_polygon(item, points, colors, uvs, FACE.get_rid())
