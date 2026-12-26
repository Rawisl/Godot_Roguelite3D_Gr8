class_name NearObstacles
extends RefCounted
## Whether something units steer around (a tower, rubble) stands near a point. Units avoid only such obstacles, never
## each other, yet with avoidance on the navigation server works every one of them out in every tick. Enemy asks here
## and leaves avoidance off while there is nothing near to avoid.

## Physics ticks the obstacles of a map are kept before they are read again: a tower goes up or falls at any time.
const KEEP_TICKS := 15
## Enemy.gd puts obstacles on the first avoidance layer (NavigationAgent3D.avoidance_mask).
const LAYER := 1

## Map -> Vector3 of each obstacle: x and z of its middle, and its reach in y.
static var _spots: Dictionary[RID, PackedVector3Array] = {}
static var _read_at := -KEEP_TICKS


## True when the edge of an obstacle of this navigation map is within reach metres of at, on the flat.
static func any_near(map: RID, at: Vector3, reach: float) -> bool:
	var now := Engine.get_physics_frames()
	if now - _read_at >= KEEP_TICKS:
		_read_at = now
		_spots.clear()
	if not _spots.has(map):
		_spots[map] = _read(map)
	for spot in _spots[map]:
		var far := reach + spot.y
		var x := at.x - spot.x
		var z := at.z - spot.z
		if x * x + z * z <= far * far:
			return true
	return false


## Reads the obstacles again at the next question; for tests.
static func forget() -> void:
	_spots.clear()


static func _read(map: RID) -> PackedVector3Array:
	var found := PackedVector3Array()
	if not map.is_valid():
		return found
	for obstacle in NavigationServer3D.map_get_obstacles(map):
		if not NavigationServer3D.obstacle_get_avoidance_enabled(obstacle) \
				or NavigationServer3D.obstacle_get_avoidance_layers(obstacle) & LAYER == 0:
			continue
		var size := NavigationServer3D.obstacle_get_radius(obstacle)
		for corner in NavigationServer3D.obstacle_get_vertices(obstacle):
			size = maxf(size, Vector2(corner.x, corner.z).length())
		if size > 0.0:
			var middle := NavigationServer3D.obstacle_get_position(obstacle)
			found.append(Vector3(middle.x, size, middle.z))
	return found
