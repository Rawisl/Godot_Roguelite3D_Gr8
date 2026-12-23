@tool
class_name ChestBoard
extends StyleBox
## A board of the wood screens, of the same wood and metal as their buttons (ChestPlate): beams round a dark
## recess, held at the corners by riveted iron. The words stand on the plain recess. It can hang on two chains.
## With a wall it is the frame of a screen: the stones show between the beams.

## Colour over the wood of the room.
@export var wood := Color(0.72, 0.68, 0.64)
@export var metal_light := Color("867e76")
@export var recess_top := Color("120b07")
@export var recess_bottom := Color("20140c")
@export var ink := Color("120a06")
## Stones in the place of the recess, their colour, and how large one picture of them is.
@export var wall: Texture2D
@export var wall_tint := Color(0.24, 0.215, 0.19)
@export var wall_tile := 660.0
@export var shadow_color := Color(0.0, 0.0, 0.0, 0.4)
@export_group("Shape")
@export var corner := 16.0
@export var beam := 18.0
## Length of the arms of the iron on the corners.
@export var bracket := 46.0
@export var rivet_radius := 3.6
@export var chain_length := 0.0
## The same chains going on down from the board, to hold what hangs under it.
@export var tail_length := 0.0
## Where the chains hang from, in pixels from each side.
@export var chain_inset := 34.0


func _draw(item: RID, rect: Rect2) -> void:
	if rect.size.x < bracket * 2.0 or rect.size.y < bracket * 2.0:
		return
	for x: float in [rect.position.x + chain_inset, rect.end.x - chain_inset]:
		if chain_length > 0.0:
			ChestPlate.draw_chain(item, Vector2(x, rect.position.y + 6.0), chain_length, metal_light, ink)
		if tail_length > 0.0:
			ChestPlate.draw_chain(item, Vector2(x, rect.end.y + tail_length), tail_length + 6.0, metal_light, ink)
	for step: float in [10.0, 6.0]:
		ChestPlate.fill(item, ChestPlate.cut(Rect2(rect.position + Vector2(0.0, step), rect.size).grow(step * 0.3), corner), shadow_color, shadow_color)
	ChestPlate.fill(item, ChestPlate.cut(rect, corner), ink, ink)
	RenderingServer.canvas_item_add_polyline(item, ChestPlate.closed(ChestPlate.cut(rect, corner)), [ink], 1.5, true)
	var frame := rect.grow(-2.5)
	_draw_beams(item, frame)
	var hole := rect.grow(-2.5 - beam)
	ChestPlate.fill(item, ChestPlate.cut(hole, corner * 0.6), ink, ink)
	hole = hole.grow(-3.0)
	ChestPlate.fill(item, ChestPlate.cut(hole, corner * 0.5), recess_top, recess_bottom)
	if wall != null:
		_draw_wall(item, hole)
	# The edge of the lower beam catches the light.
	RenderingServer.canvas_item_add_line(item, Vector2(hole.position.x + 8.0, hole.end.y + 2.5), Vector2(hole.end.x - 8.0, hole.end.y + 2.5), Color(1.0, 0.8, 0.55, 0.3), 1.5)
	for side: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		_draw_bracket(item, frame, side)


## The stones, darker towards the beams that stand out over them.
func _draw_wall(item: RID, hole: Rect2) -> void:
	var share := wall_tile / wall.get_width()
	RenderingServer.canvas_item_add_set_transform(item, Transform2D(0.0, Vector2(share, share), 0.0, hole.position))
	RenderingServer.canvas_item_add_texture_rect(item, Rect2(Vector2.ZERO, hole.size / share), wall.get_rid(), true, wall_tint)
	RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)
	for step in 12:
		var ring := PackedVector2Array(_corners(hole.grow(-2.0 - step * 4.0)))
		RenderingServer.canvas_item_add_polyline(item, ChestPlate.closed(ring), [Color(ink, 0.5 * pow(1.0 - step / 12.0, 1.6))], 4.0)


## Four beams of the room's wood, the grain along each, the upright ones between the others.
func _draw_beams(item: RID, frame: Rect2) -> void:
	var deep := beam + 2.0
	for side: float in [0.0, 1.0]:
		var post := Rect2(frame.position.x + (frame.size.x - deep) * side, frame.position.y + deep, deep, frame.size.y - deep * 2.0)
		ChestPlate.beam(item, _corners(post), post, wood, 4 + int(side) * 7)
	for side: float in [0.0, 1.0]:
		var bar := Rect2(frame.position.x, frame.position.y + (frame.size.y - deep) * side, frame.size.x, deep)
		var c := corner - 1.0
		var points := PackedVector2Array([bar.position + Vector2(c, 0.0), Vector2(bar.end.x - c, bar.position.y),
				Vector2(bar.end.x, bar.position.y + c), bar.end, Vector2(bar.position.x, bar.end.y), bar.position + Vector2(0.0, c)])
		if side > 0.0:
			points = PackedVector2Array([bar.position, Vector2(bar.end.x, bar.position.y), bar.end - Vector2(0.0, c),
					bar.end - Vector2(c, 0.0), Vector2(bar.position.x + c, bar.end.y), Vector2(bar.position.x, bar.end.y - c)])
		ChestPlate.beam(item, points, bar, wood, 9 + int(side) * 14)


static func _corners(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])


## The iron round one corner; side points from the corner into the board.
func _draw_bracket(item: RID, frame: Rect2, side: Vector2) -> void:
	var at := Vector2(frame.position.x if side.x > 0.0 else frame.end.x, frame.position.y if side.y > 0.0 else frame.end.y)
	var cut := corner - 1.0
	var shape := func(grow: float) -> PackedVector2Array:
		var wide := beam + grow
		var arm := bracket + grow
		var points := PackedVector2Array([Vector2(cut, 0), Vector2(arm, 0), Vector2(arm + 7.0, wide * 0.5), Vector2(arm, wide),
				Vector2(wide + 6.0, wide), Vector2(wide, wide + 6.0), Vector2(wide, arm), Vector2(wide * 0.5, arm + 7.0),
				Vector2(0, arm), Vector2(0, cut)])
		for i in points.size():
			points[i] = at + points[i] * side
		return points
	ChestPlate.fill(item, shape.call(2.5), ink, ink)
	var over := maxf(60.0, bracket + 10.0)
	var face: PackedVector2Array = shape.call(0.0)
	ChestPlate.iron(item, face, at - Vector2(over, over) * Vector2(float(side.x < 0.0), float(side.y < 0.0)), metal_light, over)
	# The edges towards the light shine, the others are dark.
	for i in face.size():
		var a := face[i]
		var b := face[(i + 1) % face.size()]
		var out := (b - a).orthogonal().normalized() * -side.x * side.y
		var lit := out.dot(Vector2(0.54, 0.84))
		RenderingServer.canvas_item_add_line(item, a, b, Color(1.0, 0.95, 0.86, 0.35 * lit) if lit > 0.0 else Color(ink, -0.6 * lit), 1.8, true)
	for spot: Vector2 in [Vector2(bracket - 7.0, beam * 0.5), Vector2(beam * 0.5, bracket - 7.0)]:
		ChestPlate.draw_rivet(item, at + spot * side, rivet_radius, metal_light)
