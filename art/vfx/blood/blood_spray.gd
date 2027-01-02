class_name BloodSpray
extends CPUParticles3D
## Blood in the air. Drops have a head and a tail, lie along their flight and fall; clots tumble; mist is short and dark.
## Everything goes somewhere: along the blow, down, round a circle, or into whoever drinks it.
## A throw returns to the pool; a stream hangs on a part and runs until stop().

## DROP is drawn out and falls, CLOT is a splinter that tumbles, MIST swells and is gone, FLESH is a heavy scrap, DUST
## circles a rite, SOUL is black and curls inward.
enum Kind { DROP, CLOT, MIST, FLESH, DUST, SOUL }

const LIQUID := preload("res://art/materials/blood_liquid.tres")
const SOLID := preload("res://art/materials/blood_clot.tres")
const MISTY := preload("res://art/materials/blood_mist.tres")

var _life_left := 0.0
var _streaming := false

static var _quad: QuadMesh
static var _curves: Array[Curve] = []


## Thrown from a point toward way, cone degrees round it, at speed metres a second.
static func throw(parent: Node, kind: Kind, at: Vector3, way: Vector3, count: int, look: DemonFxLook, speed: float = 5.0,
		cone: float = 40.0, radius: float = 0.15) -> BloodSpray:
	CoopMode.echo(&"blood_spray", &"throw", [parent, kind, at, way, count, look, speed, cone, radius])
	var spray := _take(parent, kind, count, look)
	if spray == null:
		return null
	spray.emission_shape = EMISSION_SHAPE_SPHERE
	spray.emission_sphere_radius = radius
	spray.direction = way.normalized() if way.length_squared() > 0.0001 else Vector3.UP
	spray.spread = cone
	spray._fly(at, speed)
	return spray


## Thrown from many points at once, each along a way of its own: off an edge, up along a ring.
static func throw_from(parent: Node, kind: Kind, points: PackedVector3Array, ways: PackedVector3Array, count: int,
		look: DemonFxLook, speed: float = 5.0, cone: float = 20.0) -> BloodSpray:
	CoopMode.echo(&"blood_spray", &"throw_from", [parent, kind, points, ways, count, look, speed, cone])
	if points.is_empty():
		return null
	var spray := _take(parent, kind, count, look)
	if spray == null:
		return null
	spray.emission_shape = EMISSION_SHAPE_DIRECTED_POINTS
	spray.emission_points = points
	spray.emission_normals = ways
	spray.direction = Vector3.BACK
	spray.spread = cone
	spray._fly(Vector3.ZERO, speed)
	return spray


## Drawn in from radius metres round a point for so many seconds, curling as it goes. flat draws it in over the ground.
static func gather(parent: Node, kind: Kind, at: Vector3, radius: float, seconds: float, count: int, look: DemonFxLook,
		flat: bool = false) -> BloodSpray:
	CoopMode.echo(&"blood_spray", &"gather", [parent, kind, at, radius, seconds, count, look, flat])
	var spray := _take(parent, kind, count, look)
	if spray == null:
		return null
	spray.emission_shape = EMISSION_SHAPE_RING if flat else EMISSION_SHAPE_SPHERE_SURFACE
	spray.emission_sphere_radius = radius
	spray.emission_ring_axis = Vector3.UP
	spray.emission_ring_radius = radius
	spray.emission_ring_inner_radius = radius * 0.55
	spray.emission_ring_height = 0.5
	spray.lifetime = clampf(seconds * 0.6, 0.15, 0.9)
	spray.explosiveness = 0.0
	spray.gravity = Vector3.ZERO
	spray.one_shot = false
	spray._fly(at, 0.0)
	spray.radial_accel_min = -2.0 * radius / (spray.lifetime * spray.lifetime)
	spray.radial_accel_max = spray.radial_accel_min
	spray.tangential_accel_min = radius * 1.5
	spray.tangential_accel_max = radius * 3.0
	spray._life_left = seconds
	CoopMode.track(spray)
	return spray


## Hung on a part of a body, left behind in the world as the part moves. Silent until flow(true).
static func stream(part: Node3D, kind: Kind, count: int, look: DemonFxLook, radius: float = 0.3) -> BloodSpray:
	var spray := BloodSpray.new()
	part.add_child(spray)
	spray._dress(kind, count, look)
	spray.one_shot = false
	spray.explosiveness = 0.0
	spray.emission_shape = EMISSION_SHAPE_SPHERE
	spray.emission_sphere_radius = radius
	spray.direction = Vector3.DOWN
	spray.initial_velocity_max = 0.6
	spray._streaming = true
	return spray


func flow(on: bool) -> void:
	if emitting != on:
		emitting = on


## What is in the air ends its way, then the stream is gone.
func stop() -> void:
	emitting = false
	_streaming = false
	_life_left = lifetime


static func _take(parent: Node, kind: Kind, count: int, look: DemonFxLook) -> BloodSpray:
	if count <= 0 or not ParticleBudget.has_room(parent.get_tree(), count, true):
		return null
	var spray := AbyssPool.take(parent, BloodSpray) as BloodSpray
	spray._dress(kind, count, look)
	return spray


func _dress(kind: Kind, count: int, look: DemonFxLook) -> void:
	name = "Spray"
	if not is_in_group(ParticleBudget.GROUP):
		add_to_group(ParticleBudget.GROUP)
		add_to_group(HitReactionManager.NO_FLASH_GROUP)
	emitting = false
	one_shot = true
	explosiveness = 0.92
	randomness = 0.45
	amount = count
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	radial_accel_min = 0.0
	radial_accel_max = 0.0
	tangential_accel_min = 0.0
	tangential_accel_max = 0.0
	damping_min = 0.0
	damping_max = 0.0
	angular_velocity_min = 0.0
	angular_velocity_max = 0.0
	angle_min = 0.0
	angle_max = 0.0
	particle_flag_align_y = kind == Kind.DROP or kind == Kind.SOUL
	match kind:
		Kind.DROP:
			_shape(BloodShapes.drop(), LIQUID, 0.75, Vector2(0.08, 0.34), Vector3(0.0, -11.0, 0.0))
			color_ramp = _ramp([look.glow.lightened(0.1), look.glow, look.glow.darkened(0.45)])
			scale_amount_curve = _curve(0)
		Kind.CLOT:
			_shape(AbyssShapes.shard(), SOLID, 0.8, Vector2(0.08, 0.26), Vector3(0.0, -13.0, 0.0))
			_tumble(520.0)
			color_ramp = _ramp([look.glow, look.glow.darkened(0.5), look.ink])
			scale_amount_curve = _curve(0)
		Kind.FLESH:
			_shape(AbyssShapes.rock(), SOLID, 0.95, Vector2(0.12, 0.34), Vector3(0.0, -14.0, 0.0))
			_tumble(360.0)
			color_ramp = _ramp([look.dust.lightened(0.15), look.dust, look.ink])
			scale_amount_curve = _curve(0)
		Kind.MIST:
			if _quad == null:
				_quad = QuadMesh.new()
			_shape(_quad, MISTY, 1.15, Vector2(1.2, 2.6), Vector3(0.0, 0.7, 0.0))
			damping_min = 2.0
			damping_max = 3.5
			angle_min = -180.0
			angle_max = 180.0
			var dark := look.ink.lerp(look.glow, 0.42)
			color_ramp = _ramp([Color(dark, 0.0), Color(dark, 0.5), Color(look.ink, 0.0)])
			scale_amount_curve = _curve(1)
		Kind.DUST:
			_shape(AbyssShapes.shard(), SOLID, 1.0, Vector2(0.06, 0.16), Vector3(0.0, 0.9, 0.0))
			_tumble(200.0)
			color_ramp = _ramp([look.ink, look.glow, look.ink])
			scale_amount_curve = _curve(0)
		Kind.SOUL:
			_shape(BloodShapes.drop(), LIQUID, 0.9, Vector2(0.08, 0.3), Vector3.ZERO)
			color_ramp = _ramp([look.ink, look.ink.lerp(look.glow, 0.35), look.glow])
			scale_amount_curve = _curve(0)


func _shape(what: Mesh, material: Material, life: float, sizes: Vector2, pull: Vector3) -> void:
	mesh = what
	material_override = material
	lifetime = life
	scale_amount_min = sizes.x
	scale_amount_max = sizes.y
	gravity = pull


func _tumble(degrees: float) -> void:
	angle_min = -180.0
	angle_max = 180.0
	angular_velocity_min = -degrees
	angular_velocity_max = degrees


func _fly(at: Vector3, speed: float) -> void:
	global_transform = Transform3D(Basis.IDENTITY, at)
	initial_velocity_min = speed * 0.4
	initial_velocity_max = speed
	_streaming = false
	_life_left = lifetime * 1.3 + 0.1
	restart()


static func _ramp(colours: Array) -> Gradient:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	ramp.colors = PackedColorArray(colours)
	return ramp


## 0 shrinks away, 1 swells.
static func _curve(index: int) -> Curve:
	if _curves.is_empty():
		var shrinking := Curve.new()
		shrinking.add_point(Vector2(0.0, 0.7))
		shrinking.add_point(Vector2(0.15, 1.0))
		shrinking.add_point(Vector2(0.7, 0.8))
		shrinking.add_point(Vector2(1.0, 0.0))
		var swelling := Curve.new()
		swelling.add_point(Vector2(0.0, 0.35))
		swelling.add_point(Vector2(1.0, 1.0))
		_curves.assign([shrinking, swelling])
	return _curves[index]


func active_particles() -> int:
	return amount if visible and (emitting or _life_left > 0.0) else 0


func _process(delta: float) -> void:
	var pace := TimeManager.arena_scale_for(self)
	speed_scale = pace
	if _streaming:
		return
	_life_left -= delta * pace
	if _life_left > 0.0:
		return
	if emitting and not one_shot:
		# A draw that has ended: what is under way still arrives.
		emitting = false
		_life_left = lifetime
		return
	emitting = false
	AbyssPool.give_back(self)
