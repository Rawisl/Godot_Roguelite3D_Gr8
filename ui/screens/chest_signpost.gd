class_name ChestSignpost
extends Node3D
## The signpost of the chest screen, a real thing of the tavern room: a post that stands in the stone floor
## with a board of planks nailed on, in the wood and the stone of the room, framed in dark wood with iron on
## the corners. Its upper plank is for the title, the others for the list of cards. The board is built to a size
## in pixels of the screen and turned a little to the left, to the chest; corners() is where it is seen.
##   plant()   falls from above into the floor: a knock, dust, the slab breaks round it, then it leans to and
##             fro until it stands
##   stand()   is there at once
##   pull()    goes back up out of the room

signal landed
## It is out of the room (pull).
signal pulled

const WOOD := preload("res://contents/assets/environment/menu_room/mat_wood.tres")
## The same relief and iron as the buttons of the screen have (ChestPlate).
const RELIEF := preload("res://art/ui/chest/wood_relief.png")
const STONE := preload("res://contents/assets/environment/menu_room/mat_floor.tres")

## Colour over the wood of the room, how many times its picture fits in a metre across the grain, and how
## rough it is.
@export var wood_tint := Color(0.77, 1.17, 2.24)
@export var wood_repeat := 1.1
@export var wood_relief := 1.6
@export var nail_color := Color("868b94")
@export var iron_color := Color("454b56")
## How dark the wood of the frame and of the title plank is beside the other planks.
@export var frame_tone := 0.36
@export var title_tone := 0.5
## What the frame and its iron show of themselves without light, so all four sides read in the dark corner.
@export var frame_glow := Color("6e4a2c")
@export var iron_glow := Color("555c68")
@export var crack_color := Color(0.02, 0.014, 0.01)
@export_group("Shape")
## How far the board is turned to the left, in degrees.
@export var turn := 11.0
## All in pixels of the screen, as the board is: width of the post, how far it stands over the board, the beams
## of the frame, the arms of the iron on its corners, the height of the title plank and about that of the
## others, the gap between two, and the least space to the right edge of the screen.
@export var post_width := 72.0
@export var post_over := 26.0
@export var beam := 22.0
@export var bracket := 74.0
@export var title_height := 74.0
@export var plank_height := 118.0
@export var plank_gap := 4.0
@export var edge_space := 84.0
## In metres: thickness of a plank and how deep the post goes into the floor.
@export var thickness := 0.045
@export var depth := 0.16
@export_group("Broken floor")
## In metres: how far the slab is broken round the post, the width of the cracks between its pieces, how much
## farther the thin cracks run, and how high the pieces at the post are pushed up (degrees too).
@export var break_radius := 0.5
@export var crack_width := 0.012
@export var crack_reach := 0.42
@export var push_up := 0.03
@export var push_degrees := 24.0
@export_group("Light")
## A lamp that shines on the signpost only, so its wood reads in the dark corner.
@export var lamp_color := Color(1.0, 0.92, 0.82)
@export var lamp_energy := 1.5
@export var lamp_range := 5.0
## The lamp stands this far to the right of the post, in metres: the lights of the room come from the left.
@export var lamp_side := 0.75
@export_group("Fall")
@export var fall_height := 2.6
@export var fall_delay := 0.1
@export var fall_time := 0.36
## How deep it goes before it comes back up (metres), and how far it leans after (degrees).
@export var sink := 0.035
@export var lean := 1.5
@export var pull_time := 0.28

## The render layer that the lamp of the signpost shines on.
const LAMP_LAYER := 1 << 18

## Metres of one pixel on the plane of the boards.
var pixel := 0.002
var _body := Node3D.new()
var _ground := Node3D.new()
var _tween: Tween
## The board from the foot of the post, in metres.
var _board := Rect2()
var _rest_left := 0.0
var _nails: Array[MeshInstance3D] = []
var _pieces: Array[MeshInstance3D] = []


func _init() -> void:
	# Before the camera and the screen, which lays the list on the boards as they are in this frame.
	process_priority = -1
	add_child(_body)
	add_child(_ground)


func _process(delta: float) -> void:
	if _tween != null and not _tween.custom_step(delta):
		_tween = null


## Builds the signpost for a screen of this size; view and fov are the camera at rest, board the place of the
## board on the screen before it is turned and foot_y the height of the screen where the post meets the floor.
func build(view: Transform3D, fov: float, screen: Vector2, board: Rect2, foot_y: float) -> void:
	for part in _body.get_children() + _ground.get_children():
		part.free()
	var share := tan(deg_to_rad(fov) * 0.5) * 2.0 / screen.y
	var foot := Vector2(board.get_center().x, foot_y)
	# The side that comes nearer is seen bigger: the foot goes left until the board fits the screen again.
	for attempt in 6:
		var ray := view.basis * Vector3((foot.x - screen.x * 0.5) * share, (screen.y * 0.5 - foot.y) * share, -1.0)
		var away := -view.origin.y / ray.y
		pixel = share * away
		global_transform = Transform3D(Basis(Vector3.UP, view.basis.get_euler().y - deg_to_rad(turn)), view.origin + ray * away)
		_board = Rect2(-board.size.x * 0.5 * pixel, (foot.y - board.end.y) * pixel, board.size.x * pixel, board.size.y * pixel)
		var right := -INF
		_rest_left = INF
		for corner in corners():
			var seen := view.affine_inverse() * corner
			var x := screen.x * 0.5 - seen.x / seen.z / share
			right = maxf(right, x)
			_rest_left = minf(_rest_left, x)
		foot.x += screen.x - edge_space - right
	_add_post(_board.end.y + post_over * pixel)
	var edge := beam * pixel
	var left := _board.position.x
	var end := _board.end.x
	var top := _board.end.y
	var under_title := top - edge - title_height * pixel
	_add_plank(Vector2(left, top - edge), Vector2(end, under_title), 9, title_tone)
	var from := under_title - edge
	var high := from - _board.position.y - edge
	var count := maxi(roundi(high / pixel / plank_height), 1)
	for i in count:
		_add_plank(Vector2(left, from - high * i / count), Vector2(end, from - high * (i + 1) / count + plank_gap * pixel), i)
	_add_frame(Vector2(left, top), Vector2(end, _board.position.y), under_title)
	_merge(_body, _nails)
	var lamp := OmniLight3D.new()
	lamp.light_color = lamp_color
	lamp.light_energy = lamp_energy
	lamp.light_specular = 0.1
	lamp.omni_range = lamp_range
	lamp.position = Vector3(lamp_side, _board.get_center().y + 0.15, 1.5)
	lamp.light_cull_mask = LAMP_LAYER
	_body.add_child(lamp)
	_add_ground()
	_merge(_ground, _pieces)


func plant() -> void:
	_kill()
	show()
	_body.rotation = Vector3.ZERO
	_ground.hide()
	_body.position = Vector3(0.0, fall_height, 0.0)
	_tween = create_tween()
	_tween.pause()
	_tween.tween_interval(fall_delay)
	_tween.tween_property(_body, ^"position:y", -sink, fall_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_land)
	_tween.tween_property(_body, ^"position:y", 0.0, 0.14).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_body, ^"rotation:z", deg_to_rad(-lean), 0.07)
	for part: float in [0.6, -0.3, 0.0]:
		_tween.tween_property(_body, ^"rotation:z", deg_to_rad(lean) * part, 0.1).set_trans(Tween.TRANS_SINE)


func stand() -> void:
	_kill()
	show()
	_body.transform = Transform3D.IDENTITY
	_ground.scale = Vector3.ONE
	_ground.show()


## Up and out of the room; plant() or stand() brings it back.
func pull() -> void:
	_kill()
	_tween = create_tween()
	_tween.pause()
	_tween.tween_property(_body, ^"position:y", fall_height, pull_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_ground, ^"scale", Vector3.ONE * 0.01, pull_time)
	_tween.tween_callback(func() -> void:
		hide()
		pulled.emit())


## The corners of the board in the room, wherever the fall has it now: upper left, upper right, lower right,
## lower left.
func corners() -> PackedVector3Array:
	var out := PackedVector3Array()
	for at: Vector2 in [Vector2(_board.position.x, _board.end.y), _board.end, Vector2(_board.end.x, _board.position.y), _board.position]:
		out.append(_body.global_transform * Vector3(at.x, at.y, 0.002))
	return out


## How far to the left the board reaches on the screen, once it stands.
func rest_left() -> float:
	return _rest_left


func is_standing() -> bool:
	return _ground.visible and _body.transform.is_equal_approx(Transform3D.IDENTITY)


func _kill() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null


func _land() -> void:
	_ground.scale = Vector3(0.4, 0.2, 0.4)
	_ground.show()
	create_tween().tween_property(_ground, ^"scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	landed.emit()


## A number from 0 to 1 that is the same every time, so the planks never change between two visits.
func _any(i: int, step: int) -> float:
	return float((i * step + 11) % 10) / 9.0


## Wood with its grain along the local y of the part, its own piece of the picture for each part.
func _wood(i: int, tone := 1.0) -> StandardMaterial3D:
	var wood := WOOD.duplicate() as StandardMaterial3D
	wood.uv1_world_triplanar = false
	# The picture is four times as long as wide.
	wood.uv1_scale = Vector3(1.0, 0.25, 1.0) * wood_repeat
	wood.normal_enabled = true
	wood.normal_texture = RELIEF
	wood.normal_scale = wood_relief
	wood.uv1_offset = Vector3(0.37, 0.23, 0.61) * float(i)
	var tint := wood_tint * tone * lerpf(0.86, 1.08, _any(i, 29))
	wood.albedo_color = Color(tint.r, tint.g, tint.b)
	return wood


func _add_post(top: float) -> void:
	var half := post_width * pixel * 0.5
	# A stake: a point on top, and one under the floor.
	_add_part(_body, PackedVector2Array([Vector2(-half, -depth * 0.4), Vector2(0.0, -depth), Vector2(half, -depth * 0.4), Vector2(half, top - half * 0.7),
			Vector2(0.0, top), Vector2(-half, top - half * 0.7)]), half * 2.0, _wood(20, 0.8)).position.z = -thickness - half


func _add_plank(from: Vector2, to: Vector2, i: int, tone := 1.0) -> void:
	var outline := PackedVector2Array([from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)])
	_add_part(_body, _on_side(outline), thickness * lerpf(0.8, 1.0, _any(i, 13)), _wood(i, tone), true).position.z = -thickness * 0.5


## Dark beams round the board and under the title, and iron with nails on the four corners.
func _add_frame(from: Vector2, to: Vector2, under_title: float) -> void:
	var edge := beam * pixel
	var thick := thickness * 1.5
	var dark := _wood(12, frame_tone)
	dark.emission_enabled = true
	dark.emission = frame_glow
	dark.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	dark.emission_texture = dark.albedo_texture
	for y: float in [from.y, under_title, to.y + edge]:
		var lying := PackedVector2Array([Vector2(from.x, y), Vector2(to.x, y), Vector2(to.x, y - edge), Vector2(from.x, y - edge)])
		_add_part(_body, _on_side(lying), thick, dark, true).position.z = -thickness * 0.5
	for x: float in [from.x, to.x - edge]:
		var standing := PackedVector2Array([Vector2(x, from.y), Vector2(x + edge, from.y), Vector2(x + edge, to.y), Vector2(x, to.y)])
		_add_part(_body, standing, thick * 1.05, dark).position.z = -thickness * 0.5
	var iron := StandardMaterial3D.new()
	iron.albedo_color = iron_color
	iron.albedo_texture = ChestPlate.IRON
	iron.uv1_triplanar = true
	iron.uv1_scale = Vector3.ONE * ChestPlate.PICTURE_SCALE / (ChestPlate.IRON.get_width() * pixel)
	iron.roughness = 0.5
	iron.metallic = 0.0
	iron.emission_enabled = true
	iron.emission = iron_glow
	iron.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	iron.emission_texture = ChestPlate.IRON
	var arm := bracket * pixel
	var wide := edge * 1.12
	var out := 3.0 * pixel
	for side: Vector2 in [Vector2(1, -1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var at := Vector2(from.x if side.x > 0.0 else to.x, from.y if side.y < 0.0 else to.y)
		var outline := PackedVector2Array([Vector2(-out, -out), Vector2(arm, -out), Vector2(arm + wide * 0.4, wide * 0.5), Vector2(arm, wide), Vector2(wide, wide), Vector2(wide, arm), Vector2(wide * 0.5, arm + wide * 0.4), Vector2(-out, arm)])
		for i in outline.size():
			outline[i] = at + outline[i] * side
		_add_part(_body, outline, thick * 1.25, iron).position.z = -thickness * 0.5
		for spot: Vector2 in [Vector2(0.5, 0.5) * edge, Vector2(arm - edge * 0.4, edge * 0.5), Vector2(edge * 0.5, arm - edge * 0.4)]:
			_add_nail(at + spot * side, (thick * 1.25 - thickness) * 0.5)


func _add_nail(at: Vector2, z: float) -> void:
	var head := SphereMesh.new()
	head.radius = 4.5 * pixel
	head.height = head.radius * 1.4
	head.radial_segments = 8
	head.rings = 4
	var iron := StandardMaterial3D.new()
	iron.albedo_color = nail_color
	iron.roughness = 0.45
	iron.metallic = 0.3
	var nail := MeshInstance3D.new()
	nail.mesh = head
	nail.material_override = iron
	nail.layers |= LAMP_LAYER
	nail.rotation.x = PI * 0.5
	nail.position = Vector3(at.x, at.y, z)
	_body.add_child(nail)
	_nails.append(nail)


## The slab round the foot is broken: a dark hole in the shape of a star, thin cracks that run on from its
## corners, and over it the pieces of the slab with a gap between them, in the stone of the floor at that very
## place. The ones at the post are pushed up.
func _add_ground() -> void:
	var middle := Vector3(0.0, 0.0, -thickness - post_width * pixel * 0.5)
	var sides := 10
	var rings: Array[PackedVector2Array] = []
	for ring in 4:
		var points := PackedVector2Array()
		for k in sides:
			var out: float = [post_width * pixel * 0.42, break_radius * 0.36, break_radius * 0.68, break_radius][ring]
			var angle := TAU * (k + (_any(k + ring * 3, 37) - 0.5) * 0.62) / sides
			points.append(Vector2.from_angle(angle) * out * (lerpf(0.78, 1.2, _any(k * 2 + ring, 53)) if ring > 0 else 1.0))
		rings.append(points)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in sides:
		var next := (k + 1) % sides
		_triangle(tool, _flat(Vector2.ZERO), _flat(rings[3][k]), _flat(rings[3][next]), Vector3.UP)
		# A thin crack from this corner, thinner and bent at every step.
		var at := rings[3][k] * 0.96
		var way := at.normalized()
		var width := crack_width * 0.9
		for part in 4:
			way = way.rotated(lerpf(-0.75, 0.75, _any(k * 3 + part, 71)))
			var to := at + way * crack_reach * lerpf(0.12, 0.38, _any(k + part, 47))
			var side := way.orthogonal() * width
			_triangle(tool, _flat(at - side), _flat(at + side), _flat(to + side * 0.6), Vector3.UP)
			_triangle(tool, _flat(at - side), _flat(to + side * 0.6), _flat(to - side * 0.6), Vector3.UP)
			at = to
			width *= 0.62
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = crack_color
	var hole := MeshInstance3D.new()
	hole.mesh = tool.commit()
	hole.material_override = dark
	hole.position = middle
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground.add_child(hole)
	for ring in 3:
		var near := 1.0 - ring / 2.0
		for k in sides:
			# Some pieces of the outer rings hold together in pairs.
			if ring > 0 and _any(k + ring, 29) > 0.75 and k % 2 == 1:
				continue
			var last := (k + 1) % sides
			var outline := PackedVector2Array([rings[ring][k], rings[ring + 1][k], rings[ring + 1][last], rings[ring][last]])
			if ring > 0 and k % 2 == 0 and _any(k + 1 + ring, 29) > 0.75:
				var far := (k + 2) % sides
				outline = PackedVector2Array([rings[ring][k], rings[ring + 1][k], rings[ring + 1][last], rings[ring + 1][far], rings[ring][far], rings[ring][last]])
			var cut := Geometry2D.offset_polygon(outline, -crack_width * lerpf(0.35, 0.6, near))
			if cut.is_empty():
				continue
			var centre := Vector2.ZERO
			for at in cut[0]:
				centre += at / cut[0].size()
			var shape := PackedVector2Array()
			for at in cut[0]:
				# Lying down turns the plane: its y becomes -z.
				shape.append(Vector2(at.x - centre.x, centre.y - at.y))
			var piece := _add_part(_ground, shape, 0.05, STONE)
			_pieces.append(piece)
			var out := Vector3(centre.x, 0.0, centre.y).normalized()
			var tilt := deg_to_rad(push_degrees) * near * lerpf(0.55, 1.15, _any(k, 61)) + deg_to_rad(lerpf(-2.0, 3.0, _any(k + ring, 13)))
			piece.basis = Basis(Vector3(out.z, 0.0, -out.x), tilt) * Basis(Vector3.RIGHT, -PI * 0.5)
			piece.position = middle + Vector3(centre.x, push_up * near * lerpf(0.5, 1.2, _any(k, 41)) - 0.018, centre.y)


## A point of the floor, just over the slab.
func _flat(at: Vector2) -> Vector3:
	return Vector3(at.x, 0.003, at.y)


## Makes one mesh of many small parts of the same material, so they are drawn at once. They throw no shadow.
func _merge(to: Node3D, parts: Array[MeshInstance3D]) -> void:
	var tool := SurfaceTool.new()
	for part in parts:
		tool.append_from(part.mesh, 0, part.transform)
	var whole := MeshInstance3D.new()
	whole.mesh = tool.commit()
	whole.material_override = parts[0].material_override
	whole.layers = parts[0].layers
	whole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(whole)
	for part in parts:
		part.free()
	parts.clear()


func _on_side(outline: PackedVector2Array) -> PackedVector2Array:
	var turned := PackedVector2Array()
	for at in outline:
		turned.append(Vector2(-at.y, at.x))
	return turned


## A flat shape of some thickness, its middle at z = 0. A lying part was drawn by _on_side() and is turned back.
func _add_part(to: Node3D, outline: PackedVector2Array, thick: float, material: Material, lying := false) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := thick * 0.5
	if Geometry2D.is_polygon_clockwise(outline):
		outline = outline.duplicate()
		outline.reverse()
	# The front edge is bevelled, so it catches the light.
	var bevel := minf(thick * 0.18, 0.008)
	var face := outline
	var inner := Geometry2D.offset_polygon(outline, -bevel)
	if inner.size() == 1 and inner[0].size() == outline.size():
		face = _matched(inner[0], outline)
	var triangles := Geometry2D.triangulate_polygon(face)
	for k in range(0, triangles.size(), 3):
		_triangle(tool, _up(face[triangles[k]], half), _up(face[triangles[k + 1]], half), _up(face[triangles[k + 2]], half), Vector3.BACK)
	var last := outline.size() - 1
	for k in outline.size():
		var a := outline[last]
		var b := outline[k]
		var out := Vector3((b - a).y, -(b - a).x, 0.0).normalized()
		var edge := half - (bevel if face != outline else 0.0)
		_quad(tool, _up(a, edge), _up(b, edge), _up(b, -half), _up(a, -half), out)
		if face != outline:
			_quad(tool, _up(face[last], half), _up(face[k], half), _up(b, edge), _up(a, edge), (out + Vector3.BACK).normalized())
		last = k
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.material_override = material
	if to == _body:
		part.layers |= LAMP_LAYER
	if lying:
		part.rotation.z = -PI * 0.5
	to.add_child(part)
	return part


## The points of an offset shape in the order of the shape it came from.
func _matched(shape: PackedVector2Array, like: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for at in like:
		var best := shape[0]
		for other in shape:
			if other.distance_squared_to(at) < best.distance_squared_to(at):
				best = other
		out.append(best)
	return out


func _up(at: Vector2, z: float) -> Vector3:
	return Vector3(at.x, at.y, z)


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	_triangle(tool, a, b, c, normal)
	_triangle(tool, a, c, d, normal)


## A triangle that faces along normal, whichever way its corners go round.
func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	var order := [a, c, b] if (b - a).cross(c - a).dot(normal) > 0.0 else [a, b, c]
	for corner: Vector3 in order:
		tool.set_normal(normal)
		tool.add_vertex(corner)
