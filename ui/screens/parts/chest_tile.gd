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
	var mesh := WoodMesh.new(item)
	# Ring inside ring, none drawn under another: the deck has dozens of these.
	var face := ChestPlate.cut(rect, corner)
	mesh.band(ChestPlate.cut(Rect2(rect.position, rect.size + Vector2(0.0, 3.0)), corner), face, shadow_color, shadow_color)
	var metal := rect.grow(-1.5)
	var inside := ChestPlate.cut(metal, corner - 0.5)
	mesh.band(face, inside, ink, ink)
	var hole := metal.grow(-rim_width)
	var turn := maxf(corner - rim_width * 0.6, 1.0)
	var mouth := ChestPlate.cut(hole, turn)
	hole = hole.grow(-1.5)
	var points := ChestPlate.cut(hole, turn)
	# Before the metal, so all that has no picture is one draw call; the rings only touch.
	mesh.band(mouth, points, ink, ink)
	if not wooden:
		mesh.shaded(points, recess_top, recess_bottom)
	var iron := ChestPlate.metal_tint(rim)
	mesh.band(inside, mouth, iron, iron, ChestPlate.IRON.get_rid(), metal.position, maxf(metal.size.x, metal.size.y))
	if wooden:
		var size := FACE.get_size()
		var used := (hole.size * ChestPlate.PICTURE_SCALE).min(size * 0.9)
		var from := size * 0.05 + (size * 0.9 - used) * Vector2(posmod(pick, 7) / 6.0, posmod(pick / 7, 5) / 4.0)
		var uvs := PackedVector2Array()
		for point in points:
			uvs.append((from + (point - hole.position) / hole.size * used) / size)
		mesh.shape(points, wood, uvs, FACE.get_rid())
	mesh.flush()
