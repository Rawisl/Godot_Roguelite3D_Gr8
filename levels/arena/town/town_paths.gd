class_name TownPaths
extends RefCounted
## Where the townsfolk can walk: a half-metre grid over the town outline with the obstacle boxes
## cut out. Built from the same outline and boxes that hold the commander, so it follows any
## change to them without hand-placed waypoints and without touching the enemies' navmesh.

const CELL := 0.5
## Room a walker keeps from the outline and from the obstacles.
const CLEARANCE := 0.45
## The least room left when cutting a corner or stepping round someone, between the grid's points.
const ELBOW := 0.3

var _boundary: PackedVector2Array
## Each obstacle box as [its transform inverted, its height in the world, its half sides].
var _boxes: Array[Array] = []
var _east_limit: float
var _grid := AStarGrid2D.new()
var _origin := Vector2.ZERO


## `east_limit` keeps walkers out of the gate passage.
func _init(boundary: PackedVector2Array, obstacles: Array[CollisionShape3D], east_limit: float) -> void:
	_boundary = boundary
	for obstacle in obstacles:
		var box := obstacle.shape as BoxShape3D
		if box != null:
			_boxes.append([obstacle.global_transform.affine_inverse(), obstacle.global_position.y,
					Vector2(box.size.x, box.size.z) * 0.5])
	_east_limit = east_limit
	var bounds := Rect2(boundary[0], Vector2.ZERO)
	for point in boundary:
		bounds = bounds.expand(point)
	_origin = bounds.position
	_grid.region = Rect2i(Vector2i.ZERO, Vector2i((bounds.size / CELL).ceil()) + Vector2i.ONE)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = _origin
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for x in _grid.region.size.x:
		for y in _grid.region.size.y:
			var cell := Vector2i(x, y)
			var at := _grid.get_point_position(cell)
			if at.x > east_limit or not _inside(at, CLEARANCE) or _blocked(at, CLEARANCE):
				_grid.set_point_solid(cell)


func is_free(at: Vector2) -> bool:
	var cell := _cell(at)
	return _grid.is_in_boundsv(cell) and not _grid.is_point_solid(cell)


## True when the very point, not just its grid cell, has room for a walker.
func is_open(at: Vector2) -> bool:
	return at.x <= _east_limit and _inside(at, ELBOW) and not _blocked(at, ELBOW)


## A place to stand `distance` from `target`, on the side nearest `from`. INF when none has room.
func beside(target: Vector2, from: Vector2, distance: float) -> Vector2:
	var toward := target.direction_to(from)
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2]:
		var at := target + toward.rotated(turn) * distance
		if is_free(at) and is_open(at):
			return at
	return Vector2.INF


## Points to walk through from `from` to `to`, `from` left out. Empty when there is no way. `quick`
## cuts the corners against the grid instead of the true outlines: rougher, and many times cheaper
## when dozens of ways are wanted in one frame.
func path(from: Vector2, to: Vector2, quick := false) -> PackedVector2Array:
	var start := _nearest_free(_cell(from))
	var goal := _nearest_free(_cell(to))
	var cells := _grid.get_id_path(start, goal)
	if cells.is_empty():
		return PackedVector2Array()
	var points := PackedVector2Array()
	for cell in cells:
		points.append(_grid.get_point_position(cell))
	if is_free(to):
		points[points.size() - 1] = to
	# Cut the grid's stair steps: keep a point only where the straight line to the next is blocked.
	var smooth := PackedVector2Array()
	var anchor := from
	for i in range(1, points.size()):
		if not (_grid_line(anchor, points[i]) if quick else clear_line(anchor, points[i])):
			anchor = points[i - 1]
			smooth.append(anchor)
	smooth.append(points[points.size() - 1])
	return smooth


## True when the straight walk from `from` to `to` keeps clear of everything.
func clear_line(from: Vector2, to: Vector2) -> bool:
	var steps := ceili(from.distance_to(to) / (CELL * 0.2))
	for i in range(1, steps + 1):
		if not is_open(from.lerp(to, float(i) / steps)):
			return false
	return true


## clear_line by the grid's cells.
func _grid_line(from: Vector2, to: Vector2) -> bool:
	var steps := ceili(from.distance_to(to) / (CELL * 0.5))
	for i in range(1, steps + 1):
		if not is_free(from.lerp(to, float(i) / steps)):
			return false
	return true


func _cell(at: Vector2) -> Vector2i:
	return Vector2i(((at - _origin) / CELL).round())


func _nearest_free(cell: Vector2i) -> Vector2i:
	cell = cell.clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)
	for ring in 12:
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				var near := cell + Vector2i(x, y)
				if _grid.is_in_boundsv(near) and not _grid.is_point_solid(near):
					return near
	return cell


func _inside(at: Vector2, room: float) -> bool:
	if not Geometry2D.is_point_in_polygon(at, _boundary):
		return false
	for i in _boundary.size():
		var nearest := Geometry2D.get_closest_point_to_segment(at, _boundary[i], _boundary[(i + 1) % _boundary.size()])
		if at.distance_to(nearest) < room:
			return false
	return true


func _blocked(at: Vector2, room: float) -> bool:
	for box in _boxes:
		var local: Vector3 = (box[0] as Transform3D) * Vector3(at.x, box[1], at.y)
		var half: Vector2 = box[2]
		if absf(local.x) < half.x + room and absf(local.z) < half.y + room:
			return true
	return false
