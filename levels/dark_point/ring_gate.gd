class_name RingGate
extends TownGate
## The gateway of a round home zone: the whole circle is one gate. The node stands in the middle of
## the zone. The commander crosses the line anywhere, by the same rules as the timber gate: free
## between waves, shut from the outside while a wave runs, always open on the way out.

const SEGMENTS := 64

## Radius of the line.
@export var radius: float = 6.5


## x: metres past the line toward the middle (negative: outside). There is no off-the-middle: y is 0.
func offset_of(point: Vector3) -> Vector2:
	var local := to_local(point)
	return Vector2(radius - Vector2(local.x, local.z).length(), 0.0)


func keep_to_side(commander: CharacterBody3D, inside: bool) -> void:
	var offset := offset_of(commander.global_position)
	if absf(offset.x) > REACH:
		return
	var clearance := BARRIER_THICKNESS * 0.5 + _body_radius(commander) + BARRIER_GAP
	var limit := BARRIER_DEPTH + clearance if inside else BARRIER_DEPTH - clearance
	if (inside and offset.x >= limit) or (not inside and offset.x <= limit):
		return
	var out := to_local(commander.global_position)
	var height := out.y
	out.y = 0.0
	out = out.normalized() * (radius - limit)
	commander.global_position = to_global(Vector3(out.x, height, out.z))


## A thin wall all the way round. Both faces stop a body, so it holds from inside as well.
func _build_barrier() -> void:
	var faces := PackedVector3Array()
	var line := radius - BARRIER_DEPTH
	for i in SEGMENTS:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / SEGMENTS) * line
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i + 1) / SEGMENTS) * line
		var up := Vector3.UP * BARRIER_HEIGHT
		faces.append_array([a, b, b + up, a, b + up, a + up])
	var wall := ConcavePolygonShape3D.new()
	wall.backface_collision = true
	wall.set_faces(faces)
	_barrier_shape = CollisionShape3D.new()
	_barrier_shape.shape = wall
	var body := StaticBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 0
	body.add_child(_barrier_shape)
	add_child(body)
	_barrier_shape.disabled = true
