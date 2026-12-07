class_name HitboxQuery
extends RefCounted

## A reusable overlap query for one attack. It keeps one set of query parameters, asks the physics
## space which hurt boxes (and structure bodies) a shape touches, and turns every collider into
## its owner so a boss with several hurt parts is returned once.
##
## Usage: keep one instance per attack, set the shape(s) once, then call hit() with the space and
## the shape's world transform whenever the attack lands or ticks.

## Physics layer of every enemy hurt box (HurtBox areas).
const ENEMY_HURT_LAYER := 4
## Physics layer of structure bodies: towers, the fortress.
const STRUCTURE_LAYER := 8
## Physics layer of the commander's hurt box (HurtBox area; the body stays on layer 2).
const COMMANDER_HURT_LAYER := 128
const OWNER_GROUPS: Array[StringName] = [&"tower", &"fortress"]

var max_results: int = 32
## Which attack the query belongs to (a skill id for the skills), for debug tools only.
var tag: StringName = &""
## Debug observer, empty in the game: a tool such as the skill lab sets it to see every query as it
## runs, called with (tag, shapes, xform, mask); the mask tells an enemy attack (it hits the
## commander's hurt layer) from the commander's own. Set it back to Callable() when the tool closes.
static var observer: Callable = Callable()

var _params := PhysicsShapeQueryParameters3D.new()
var _shapes: Array[Shape3D] = []
var _seen: Dictionary = {}


func _init(mask: int, p_max_results: int = 32) -> void:
	max_results = p_max_results
	_params.collision_mask = mask
	_params.collide_with_areas = true
	_params.collide_with_bodies = (mask & STRUCTURE_LAYER) != 0


func set_mask(mask: int) -> void:
	_params.collision_mask = mask
	_params.collide_with_bodies = (mask & STRUCTURE_LAYER) != 0


## Nodes the query never returns (the attacker itself), given as their collision RIDs.
func set_exclude(rids: Array[RID]) -> void:
	_params.exclude = rids


func set_shape(shape: Shape3D) -> void:
	_shapes.clear()
	if shape != null:
		_shapes.append(shape)


## Several shapes sharing one transform (the halves of a wide sector); a node touched by more
## than one is still returned once.
func set_shapes(shapes: Array) -> void:
	_shapes.clear()
	for shape in shapes:
		if shape is Shape3D:
			_shapes.append(shape)


## Every owner touched by the shape(s) at xform, each once. Order follows the physics engine.
func hit(space: PhysicsDirectSpaceState3D, xform: Transform3D) -> Array[Node3D]:
	var owners: Array[Node3D] = []
	if space == null:
		return owners
	_seen.clear()
	_params.transform = xform
	if observer.is_valid():
		observer.call(tag, _shapes, xform, _params.collision_mask)
	for shape in _shapes:
		_params.shape = shape
		for result in space.intersect_shape(_params, max_results):
			var owner_node := resolve_owner(result.get("collider"))
			if owner_node == null:
				continue
			var id := owner_node.get_instance_id()
			if _seen.has(id):
				continue
			_seen[id] = true
			owners.append(owner_node)
	return owners


## The node a collider stands for: the parent of a HurtBox area, or a tower or fortress
## body itself. Anything else (other bodies, other areas) is not a target.
static func resolve_owner(collider: Object) -> Node3D:
	if collider is Area3D:
		var area := collider as Area3D
		if area.name == &"HurtBox":
			return area.get_parent() as Node3D
		return null
	if collider is PhysicsBody3D:
		var body := collider as Node3D
		for group in OWNER_GROUPS:
			if body.is_in_group(group):
				return body
	return null


## A flat pie slice as convex shapes in a frame where forward is -Z, the apex is the origin and the
## prism spans y 0..height. Up to 180 degrees is one shape; wider arcs are two halves (a convex
## shape cannot be reflex). Give all of them the same transform.
static func make_sector_prism(radius: float, arc_deg: float, height: float, segments: int = 12) -> Array[ConvexPolygonShape3D]:
	var shapes: Array[ConvexPolygonShape3D] = []
	var count := 1 if arc_deg <= 180.0 else 2
	for i in count:
		shapes.append(ConvexPolygonShape3D.new())
	update_sector_prism(shapes, radius, arc_deg, height, segments)
	return shapes


## Rewrites the points of shapes from make_sector_prism after radius, arc or height changed.
## The shape count must still match the arc (one up to 180 degrees, two above).
static func update_sector_prism(shapes: Array[ConvexPolygonShape3D], radius: float, arc_deg: float, height: float, segments: int = 12) -> void:
	var half := deg_to_rad(clampf(arc_deg, 1.0, 360.0)) * 0.5
	if shapes.size() == 1:
		shapes[0].points = _sector_points(-half, half, radius, height, segments)
	elif shapes.size() == 2:
		shapes[0].points = _sector_points(-half, 0.0, radius, height, segments)
		shapes[1].points = _sector_points(0.0, half, radius, height, segments)


static func _sector_points(from_angle: float, to_angle: float, radius: float, height: float, segments: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	var steps := maxi(segments, 1)
	for y in [0.0, height]:
		points.append(Vector3(0.0, y, 0.0))
		for i in steps + 1:
			var a := lerpf(from_angle, to_angle, float(i) / float(steps))
			points.append(Vector3(sin(a) * radius, y, -cos(a) * radius))
	return points
