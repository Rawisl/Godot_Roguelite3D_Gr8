class_name DemonArea
extends RefCounted
## The ground a demon's blow covers: a circle, a strip laid out from the demon, or a cone in front of it. The
## red mark on the ground, the hit and the burst all read the same one.

enum Shape { CIRCLE, LINE, CONE }

## What the kind of every mark begins with. Each area goes on with a number of its own: two demons that aim at one spot
## have two marks there, and a blow cut short takes away only its own.
const MARK := "demon_blow"

var shape: Shape
## Middle of a circle; where a strip or a cone starts.
var origin: Vector3
var way := Vector3.FORWARD
## Radius of a circle or a cone, length of a strip.
var reach: float
## Metres round the middle of a circle that are safe, 0 for none.
var inner := 0.0
var width := 0.0
var arc_deg := 0.0

var _kind := StringName("%s_%d" % [MARK, get_instance_id()])


static func circle(centre: Vector3, radius: float) -> DemonArea:
	var area := DemonArea.new()
	area.shape = Shape.CIRCLE
	area.origin = centre
	area.reach = radius
	return area


## A circle with a safe middle.
static func ring(centre: Vector3, hole: float, radius: float) -> DemonArea:
	var area := circle(centre, radius)
	area.inner = hole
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


## As plain values, for the players of a co-op run, and back.
func pack() -> Array:
	return [shape, origin, way, reach, width, arc_deg, inner]


static func unpack(values: Array) -> DemonArea:
	var area := DemonArea.new()
	area.shape = values[0]
	area.origin = values[1]
	area.way = values[2]
	area.reach = values[3]
	area.width = values[4]
	area.arc_deg = values[5]
	area.inner = values[6]
	return area


## Whether a body of that radius standing at the point is touched, seen from above.
func touches(point: Vector3, radius: float) -> bool:
	var to := Vector2(point.x - origin.x, point.z - origin.z)
	var gap := to.length()
	if shape == Shape.CIRCLE:
		# Who stands in the hole is safe, though its rim is touched.
		return gap <= reach + radius and (inner <= 0.0 or gap > inner)
	var ahead := to.dot(Vector2(way.x, way.z))
	if shape == Shape.LINE:
		var aside := absf(to.cross(Vector2(way.x, way.z)))
		return Vector2(ahead - clampf(ahead, 0.0, reach), maxf(aside - width * 0.5, 0.0)).length() <= radius
	if gap <= radius:
		return true
	return gap <= reach + radius and acos(clampf(ahead / gap, -1.0, 1.0)) <= deg_to_rad(arc_deg) * 0.5 + asin(radius / gap)


## One of the equal parts of a strip, the first at its foot.
func part(index: int, count: int) -> DemonArea:
	var long := reach / count
	return DemonArea.line(origin + way * long * index, way, long, width)


## A point inside, spread evenly; share runs from 0 near the origin to 1 at the far edge.
func point_at(share: float, side: float) -> Vector3:
	var right := way.cross(Vector3.UP)
	match shape:
		Shape.LINE:
			return origin + way * reach * share + right * width * 0.45 * side
		Shape.CONE:
			return origin + way.rotated(Vector3.UP, deg_to_rad(arc_deg) * 0.45 * side) * reach * sqrt(share)
	return origin + Vector3.FORWARD.rotated(Vector3.UP, PI * side) * lerpf(inner, reach * 0.92, sqrt(share))


## Marks the ground in red for the wind-up.
func mark(seconds: float) -> void:
	if inner > 0.0:
		EventBus.band_telegraph_started.emit(_kind, origin, inner, reach, seconds)
		return
	if shape == Shape.CIRCLE:
		EventBus.telegraph_started.emit(_kind, origin, reach, seconds)
		return
	EventBus.melee_telegraph_started.emit(_kind, origin, way, reach, arc_deg, width, seconds)


func unmark() -> void:
	EventBus.telegraph_cancelled.emit(_kind, origin)


## Carries the ground and its mark to another place, elapsed game seconds into the wind-up.
func carry_to(place: Vector3, elapsed: float) -> void:
	var from := origin
	origin = place
	EventBus.telegraph_updated.emit(_kind, from, origin, elapsed)


## Whether a telegraph of this kind is the mark of a demon's blow.
static func is_mark(kind: StringName) -> bool:
	return kind.begins_with(MARK)
