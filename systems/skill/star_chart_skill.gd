class_name StarChartSkill
extends TimedSkill
## Star Chart: the press takes the stars of StarChartRecorder within reach of the commander (they are used up, the
## farther ones stay) and fixes an area from them and from the place the commander stands, which is always a
## corner. BURST_DELAY game seconds later the whole area bursts and every enemy whose hurt box touches it takes
## damage + star_damage for each star used, once, and is stunned for stun seconds (a boss is hurt but never stunned). The area never follows the commander afterwards and the burst
## still comes if the commander dies or walks away: the skill is left on the field. The cooldown counts from
## the cast. It never moves or holds an enemy. Its moment for the sound is "burst". A single tier skill.
##
## The area, from the corners (see outline()): no star, a circle of radius metres round the commander; one star,
## a band BAND_WIDTH wide from the commander to the star; more, the convex hull of the corners grown outward by
## GROW (wider when the corners are almost in line, so the area is never narrower than BAND_WIDTH). Corners
## closer than MERGE_DISTANCE count as one, so a star at the commander's feet is the smaller case. Meta levels
## grow the circle's radius; the metres of the other shapes and the reach of the stars stay as they are.

## Game seconds from the press to the burst.
const BURST_DELAY := 0.6
## Metres the hull of the corners is grown outward by.
const GROW := 1.0
## Metres wide the band of one star is, and the least width of the area of corners almost in line.
const BAND_WIDTH := 3.0
## Corners closer than this on the ground are one corner.
const MERGE_DISTANCE := 0.5
## Corners of the circle's outline, and the angle of one step of a rounded corner of a grown hull.
const CIRCLE_SEGMENTS := 32
const ARC_STEP := PI / 12.0

## The area bursts at point; hit_points is where each enemy it touched stood. outline() is the area.
signal burst(point: Vector3, hit_points: PackedVector3Array)

## Where the stars used stood. Set before the skill is spawned.
var stars := PackedVector3Array()
var _origin := Vector3.ZERO
var _corners: Array[Vector3] = []
var _outline := PackedVector2Array()
var _prism: ConvexPolygonShape3D
var _prism_query: HitboxQuery


## The outline of the area for corners (the commander first, then the stars used) and the circle's radius, as a
## convex polygon of (x, z) ground points in counter-clockwise order. The logic, the picture and the tests all
## read the area from here, so they cannot drift apart. Empty for no corner.
static func outline(corners: Array[Vector3], radius: float) -> PackedVector2Array:
	var flat := _merged(corners)
	if flat.is_empty():
		return PackedVector2Array()
	if flat.size() == 1:
		return _circle(flat[0], radius)
	if flat.size() == 2:
		return _band(flat[0], flat[1])
	var hull := convex_hull(flat)
	if hull.size() < 3:
		return _grow(hull, BAND_WIDTH * 0.5)
	return _grow(hull, maxf(GROW, (BAND_WIDTH - min_width(hull)) * 0.5))


## The corners as a path from the first one (the commander) round the others and back: the order the lines of the
## picture run in. Corners that merge are one.
static func path_order(corners: Array[Vector3]) -> Array[Vector3]:
	var kept: Array[Vector3] = []
	for corner in corners:
		var near := false
		for other in kept:
			if Vector2(corner.x - other.x, corner.z - other.z).length() < MERGE_DISTANCE:
				near = true
				break
		if not near:
			kept.append(corner)
	if kept.size() < 3:
		return kept
	var middle := Vector3.ZERO
	for corner in kept:
		middle += corner
	middle /= float(kept.size())
	var first := kept[0]
	var rest := kept.slice(1)
	var start := atan2(first.z - middle.z, first.x - middle.x)
	rest.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return fposmod(atan2(a.z - middle.z, a.x - middle.x) - start, TAU) < fposmod(atan2(b.z - middle.z, b.x - middle.x) - start, TAU))
	var path: Array[Vector3] = [first]
	path.append_array(rest)
	return path


## Convex hull of points, counter-clockwise, without points that lie on its edges.
static func convex_hull(points: Array[Vector2]) -> Array[Vector2]:
	var sorted := points.duplicate()
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	var hull: Array[Vector2] = []
	for pass_index in 2:
		var start := hull.size()
		for point: Vector2 in sorted:
			while hull.size() >= start + 2 and _cross(hull[hull.size() - 2], hull[hull.size() - 1], point) <= 0.000001:
				hull.pop_back()
			hull.append(point)
		hull.pop_back()
		sorted.reverse()
	return hull


## Metres across the hull at its narrowest.
static func min_width(hull: Array[Vector2]) -> float:
	var narrowest := INF
	for i in hull.size():
		var from := hull[i]
		var edge := (hull[(i + 1) % hull.size()] - from).normalized()
		var widest := 0.0
		for point in hull:
			widest = maxf(widest, absf(edge.cross(point - from)))
		narrowest = minf(narrowest, widest)
	return narrowest


## Corners of the cast as the skill holds them: the commander, then the stars used.
func corners() -> Array[Vector3]:
	return _corners


## The area of this cast, fixed at the press.
func area_outline() -> PackedVector2Array:
	return _outline


## Number of stars used up by this cast.
func star_count() -> int:
	return stars.size()


## Damage in percent of the base damage that every enemy in the area takes.
func total_damage() -> float:
	return value(&"damage") + float(stars.size()) * value(&"star_damage")


func _ready() -> void:
	super._ready()
	_origin = caster.global_position
	_corners = [_origin]
	for star in stars:
		_corners.append(star)
	_outline = outline(_corners, value(&"radius"))
	_build_shape()


func _advance(from: float, to: float) -> bool:
	if crossed(from, to, BURST_DELAY):
		_burst()
		return false
	return to < BURST_DELAY


## Enemies whose hurt box touches the area now, nearest to the commander first.
func targets_in_area() -> Array[Node3D]:
	var world := get_world_3d()
	if world == null or _prism_query == null:
		return []
	var xform := Transform3D(Basis.IDENTITY, _origin)
	var hits := _prism_query.hit(world.direct_space_state, xform)
	return SkillGeometry.damageable(SkillHitOrder.order(hits, caster, SkillHitOrder.caster_aim(caster)))


func _burst() -> void:
	var struck := targets_in_area()
	var points := PackedVector3Array()
	for enemy in struck:
		points.append(enemy.global_position)
	EventBus.skill_moment.emit(data.id, &"burst", _origin)
	burst.emit(_origin, points)
	var damage := total_damage()
	for enemy in struck:
		if is_instance_valid(enemy):
			hit(enemy, damage, flat_dir(_origin, enemy), true)
			if is_instance_valid(enemy) and enemy.has_method(&"apply_hard_stun"):
				enemy.call(&"apply_hard_stun", value(&"stun"))


## The hit prism: the outline stood up from the ground to the skill's hit height, in a frame at the commander's feet.
func _build_shape() -> void:
	if _outline.size() < 3:
		return
	var points := PackedVector3Array()
	for height in [0.0, data.hit_height]:
		for corner in _outline:
			points.append(Vector3(corner.x - _origin.x, height, corner.y - _origin.z))
	_prism = ConvexPolygonShape3D.new()
	_prism.points = points
	_prism_query = SkillGeometry.make_query(_prism, data.id)


## The ground points of corners, corners nearer than MERGE_DISTANCE to one already kept dropped.
static func _merged(corners: Array[Vector3]) -> Array[Vector2]:
	var kept: Array[Vector2] = []
	for corner in corners:
		var flat := Vector2(corner.x, corner.z)
		var near := false
		for other in kept:
			if flat.distance_to(other) < MERGE_DISTANCE:
				near = true
				break
		if not near:
			kept.append(flat)
	return kept


static func _circle(centre: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in CIRCLE_SEGMENTS:
		points.append(centre + Vector2.from_angle(TAU * float(i) / float(CIRCLE_SEGMENTS)) * radius)
	return points


## A rectangle BAND_WIDTH wide from a to b.
static func _band(a: Vector2, b: Vector2) -> PackedVector2Array:
	var side := (b - a).normalized().orthogonal() * BAND_WIDTH * 0.5
	return PackedVector2Array([a + side, b + side, b - side, a - side])


## The hull grown outward by metres: its edges moved out and its corners rounded. A hull of two points
## (corners in a line) becomes a capsule.
static func _grow(hull: Array[Vector2], metres: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var count := hull.size()
	for i in count:
		var here := hull[i]
		var in_dir := (here - hull[(i - 1 + count) % count]).normalized()
		var out_dir := (hull[(i + 1) % count] - here).normalized()
		var from_angle := atan2(-in_dir.x, in_dir.y)
		var sweep := fposmod(atan2(-out_dir.x, out_dir.y) - from_angle, TAU)
		if sweep > PI + 0.01:
			sweep = 0.0
		var steps := maxi(ceili(sweep / ARC_STEP), 1) if sweep > 0.0001 else 0
		if steps == 0:
			points.append(here + Vector2.from_angle(from_angle) * metres)
			continue
		for k in steps + 1:
			points.append(here + Vector2.from_angle(from_angle + sweep * float(k) / float(steps)) * metres)
	return points


## Twice the signed area of the triangle a, b, c: positive when c is to the left of a to b.
static func _cross(a: Vector2, b: Vector2, c: Vector2) -> float:
	return (b - a).cross(c - a)
