class_name TownArea
extends Node3D
## The walkable part of the fortress quarter behind the gate: the outline the commander cannot
## leave, the places it appears in and the two spots the gate is used from. Only the outline is
## kept here; what stands inside it has its own collision.

const GROUP := &"town_area"
## The stalls the commander can use inside.
const STALL_NONE := &""
const STALL_SHOP := &"SHOP"
const STALL_SMITHY := &"SMITHY"

## Outline on the ground plane as world (x, z) points, in order around the area.
@export var boundary: PackedVector2Array
## Where a revived commander lands.
@export var revive_point: Marker3D
## Where a commander that walks in through the gate appears.
@export var entry_point: Marker3D
## Where the gate is used from inside, and from the arena.
@export var inside_gate: Marker3D
@export var outside_gate: Marker3D
## The open gateway the commander walks through.
@export var gate: TownGate
## Horizontal reach of the gate key around each of those two spots.
@export var inside_gate_range: float = 2.0
@export var outside_gate_range: float = 3.0
## Camera focus limits and size while the commander is inside.
@export var camera_bounds: CameraBounds
## Where each stall is used from, and how close the commander has to be.
@export var shop_point: Marker3D
@export var smithy_point: Marker3D
## The models of each stall, the one its beacon floats over first. Left empty, the tallest mesh by the spot is taken for it.
@export var shop_models: Array[GeometryInstance3D] = []
@export var smithy_models: Array[GeometryInstance3D] = []
@export var stall_range: float = 1.8
## Above 0, a stall is also in reach this far from any side of its building, so a wide one can be
## used from wherever the commander stands against it.
@export var stall_reach_around: float = 0.0

var _footprints: Dictionary[StringName, Rect2] = {}


func _ready() -> void:
	add_to_group(GROUP)


static func find(tree: SceneTree) -> TownArea:
	return tree.get_first_node_in_group(GROUP) as TownArea


## The point itself while it is inside the outline, else the nearest point of the outline.
## The height is left alone. Without an outline nothing is limited.
func clamp_point(point: Vector3) -> Vector3:
	var flat := Vector2(point.x, point.z)
	if boundary.size() < 3 or Geometry2D.is_point_in_polygon(flat, boundary):
		return point
	var best := boundary[0]
	var best_distance := INF
	for i in boundary.size():
		var candidate := Geometry2D.get_closest_point_to_segment(flat, boundary[i], boundary[(i + 1) % boundary.size()])
		var distance := flat.distance_squared_to(candidate)
		if distance < best_distance:
			best = candidate
			best_distance = distance
	return Vector3(best.x, point.y, best.y)


## The spot a stall is used from, null for an unknown stall or an unmarked one.
func get_stall_point(id: StringName) -> Marker3D:
	match id:
		STALL_SHOP:
			return shop_point
		STALL_SMITHY:
			return smithy_point
	return null


## The models of a stall that a click opens it by, empty when none stands there.
func get_stall_models(id: StringName) -> Array[GeometryInstance3D]:
	var models := shop_models if id == STALL_SHOP else smithy_models
	if not models.is_empty():
		return models
	var spot := get_stall_point(id)
	var building := TownMarkers.building_at(spot.global_position, get_tree()) if spot != null else null
	var found: Array[GeometryInstance3D] = []
	if building != null:
		found.append(building)
	return found


## The nearest stall in reach of point, STALL_NONE when none is.
func stall_at(point: Vector3) -> StringName:
	var best := STALL_NONE
	var nearest := INF
	for id: StringName in [STALL_SHOP, STALL_SMITHY]:
		var marker := get_stall_point(id)
		if marker == null:
			continue
		var offset := point - marker.global_position
		var distance := Vector2(offset.x, offset.z).length()
		var reached := distance <= stall_range
		if stall_reach_around > 0.0:
			var beside := _distance_to_building(id, Vector2(point.x, point.z))
			reached = reached or beside <= stall_reach_around
			distance = minf(distance, beside)
		if reached and distance <= nearest:
			best = id
			nearest = distance
	return best


## Ground distance from flat to the box around a stall's building, INF when it has none.
func _distance_to_building(id: StringName, flat: Vector2) -> float:
	if not _footprints.has(id):
		var models := get_stall_models(id)
		if models.is_empty():
			return INF
		var box := models[0].global_transform * TownMarkers.box_of(models[0])
		_footprints[id] = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	var rect := _footprints[id]
	return flat.distance_to(flat.clamp(rect.position, rect.end))


## True when point is in reach of the gate on the given side.
func is_at_gate(point: Vector3, inside: bool) -> bool:
	var marker := inside_gate if inside else outside_gate
	if marker == null:
		return false
	var reach := inside_gate_range if inside else outside_gate_range
	var offset := point - marker.global_position
	return Vector2(offset.x, offset.z).length() <= reach
