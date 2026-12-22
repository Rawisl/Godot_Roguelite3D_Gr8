class_name DemonArea
extends RefCounted
## The ground a demon's blow covers: a circle, a strip laid out from the demon, or a cone in front of it. The
## red mark on the ground, the hit and the burst all read the same one.

enum Shape { CIRCLE, LINE, CONE }

const MARK := &"demon_blow"

var shape: Shape
## Middle of a circle; where a strip or a cone starts.
var origin: Vector3
var way := Vector3.FORWARD
## Radius of a circle or a cone, length of a strip.
var reach: float
var width := 0.0
var arc_deg := 0.0


static func circle(centre: Vector3, radius: float) -> DemonArea:
	var area := DemonArea.new()
	area.shape = Shape.CIRCLE
	area.origin = centre
	area.reach = radius
	return area


static func line(from: Vector3, towards: Vector3, length: float, wide: float) -> DemonArea:
	var area := DemonArea.new()
	area.shape = Shape.LINE
	area.origin = from
	area.way = towards
	area.reach = length
	area.width = wide
	return area


static func cone(from: Vector3, towards: Vector3, radius: float, arc: float) -> DemonArea:
	var area := DemonArea.new()
	area.shape = Shape.CONE
	area.origin = from
	area.way = towards
	area.reach = radius
	area.arc_deg = arc
	return area


## Whether a body of that radius standing at the point is touched, seen from above.
func touches(point: Vector3, radius: float) -> bool:
	var to := Vector2(point.x - origin.x, point.z - origin.z)
	var gap := to.length()
	if shape == Shape.CIRCLE:
		return gap <= reach + radius
	var ahead := to.dot(Vector2(way.x, way.z))
	if shape == Shape.LINE:
		var aside := absf(to.cross(Vector2(way.x, way.z)))
		return Vector2(ahead - clampf(ahead, 0.0, reach), maxf(aside - width * 0.5, 0.0)).length() <= radius
	if gap <= radius:
		return true
	return gap <= reach + radius and acos(clampf(ahead / gap, -1.0, 1.0)) <= deg_to_rad(arc_deg) * 0.5 + asin(radius / gap)


## A point inside, spread evenly; share runs from 0 near the origin to 1 at the far edge.
func point_at(share: float, side: float) -> Vector3:
	var right := way.cross(Vector3.UP)
	match shape:
		Shape.LINE:
			return origin + way * reach * share + right * width * 0.45 * side
		Shape.CONE:
			return origin + way.rotated(Vector3.UP, deg_to_rad(arc_deg) * 0.45 * side) * reach * sqrt(share)
	return origin + Vector3.FORWARD.rotated(Vector3.UP, PI * side) * reach * 0.92 * sqrt(share)


## Marks the ground in red for the wind-up.
func mark(seconds: float) -> void:
	if shape == Shape.CIRCLE:
		EventBus.telegraph_started.emit(MARK, origin, reach, seconds)
		return
	EventBus.melee_telegraph_started.emit(MARK, origin, way, reach, arc_deg, width, seconds)


func unmark() -> void:
	EventBus.telegraph_cancelled.emit(MARK, origin)
