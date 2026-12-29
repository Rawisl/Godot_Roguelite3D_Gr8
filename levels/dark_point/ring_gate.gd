class_name RingGate
extends TownGate
## The gateway of a round home zone: the whole circle is one gate. The node stands in the middle of
## the zone. The commander crosses the line anywhere, by the same rules as the timber gate: free at
## any time, shut from the outside for a moment after it went out, always open on the way out.
## What is seen is the dome of the barrier (BarrierDome): it turns red from the spot the commander went out while it
## keeps the commander out, and blue again as it opens.

const SEGMENTS := 64
const CURTAIN: ShaderMaterial = preload("res://art/materials/dark_point_barrier.tres")

## Radius of the line.
@export var radius: float = 6.5
## Game seconds the red takes round the ring, and the blue as it comes back (no shorter than the red).
@export var shut_seconds: float = 0.55
@export var open_seconds: float = 0.8

## How far round the ring the red and then the blue have come, 0 to 1. The curtain is red where only the
## first has passed.
var shut_spread := 0.0
var open_spread := 0.0


func _ready() -> void:
	super()
	# The material is shared: a run left while the curtain was red would start red.
	_show_curtain()


func _exit_tree() -> void:
	shut_spread = 0.0
	open_spread = 0.0
	_show_curtain()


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


## The ring has no doors: the curtain shows whether it is open.
func _swing_doors(town: TownState, delta: float) -> void:
	var shut := not town.is_gate_open()
	if not shut and shut_spread == 0.0:
		return
	if shut_spread == 0.0 or (not shut and open_spread == 0.0 and shut_spread == 1.0):
		# Each change starts beside the commander. A red still on its way keeps the start it has.
		_start_change_at(_commander.global_position)
	shut_spread = move_toward(shut_spread, 1.0, delta / shut_seconds)
	open_spread = move_toward(open_spread, 0.0 if shut else 1.0, delta / open_seconds)
	if open_spread == 1.0:
		shut_spread = 0.0
		open_spread = 0.0
	_show_curtain()


func _start_change_at(point: Vector3) -> void:
	var local := to_local(point)
	var way := Vector2(local.x, local.z)
	if not way.is_zero_approx():
		CURTAIN.set_shader_parameter(&"change_from", way.normalized())


func _show_curtain() -> void:
	CURTAIN.set_shader_parameter(&"shut_spread", shut_spread)
	CURTAIN.set_shader_parameter(&"open_spread", open_spread)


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
