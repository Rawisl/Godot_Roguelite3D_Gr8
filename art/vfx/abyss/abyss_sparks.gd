class_name AbyssSparks
extends CPUParticles3D
## Embers, chips, smoke and motes of the abyss. They always go somewhere: along the stroke that threw them, out of the
## ground, into the hand that draws them in. A one-shot throw returns to the pool; a stream runs until stop().

## EMBER is drawn out along its flight, CHIP tumbles and falls, SMOKE swells and rises, MOTE is a small ember that floats.
enum Kind { EMBER, CHIP, SMOKE, MOTE }

const BIT := preload("res://art/materials/abyss_ember.tres")
const CHIP := preload("res://art/materials/abyss_chip.tres")
const SMOKE := preload("res://art/materials/demon_dust.tres")
const SOFT_BIT := preload("res://art/materials/abyss_soft_ember.tres")
const SOFT_CHIP := preload("res://art/materials/abyss_soft_chip.tres")
const SOFT_SMOKE := preload("res://art/materials/abyss_soft_smoke.tres")

var _life_left := 0.0
var _streaming := false

static var _quad: QuadMesh


## Thrown from a point toward way, spread degrees round it, at speed metres a second.
static func throw(parent: Node, kind: Kind, at: Vector3, way: Vector3, count: int, look: DemonFxLook, speed: float = 6.0,
		cone: float = 30.0, radius: float = 0.1) -> AbyssSparks:
	CoopMode.echo(&"abyss_sparks", &"throw", [parent, kind, at, way, count, look, speed, cone, radius])
	var sparks := _take(parent, kind, count, look)
	if sparks == null:
		return null
	sparks.emission_shape = EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = radius
	sparks.direction = way.normalized() if way.length_squared() > 0.0001 else Vector3.UP
	sparks.spread = cone
	sparks._fly(at, speed)
	return sparks


## Thrown from many points at once, each along a way of its own: off the edge of a blade, out of a crack.
static func throw_from(parent: Node, kind: Kind, points: PackedVector3Array, ways: PackedVector3Array, count: int,
		look: DemonFxLook, speed: float = 6.0, cone: float = 18.0) -> AbyssSparks:
	CoopMode.echo(&"abyss_sparks", &"throw_from", [parent, kind, points, ways, count, look, speed, cone])
	if points.is_empty():
		return null
	var sparks := _take(parent, kind, count, look)
	if sparks == null:
		return null
	sparks.emission_shape = EMISSION_SHAPE_DIRECTED_POINTS
	sparks.emission_points = points
	sparks.emission_normals = ways
	sparks.direction = Vector3.BACK
	sparks.spread = cone
	sparks._fly(Vector3.ZERO, speed)
	return sparks


## Drawn in from radius metres round a point, to be there when seconds are over.
static func gather(parent: Node, at: Vector3, radius: float, seconds: float, count: int, look: DemonFxLook) -> AbyssSparks:
	CoopMode.echo(&"abyss_sparks", &"gather", [parent, at, radius, seconds, count, look])
	var sparks := _take(parent, Kind.MOTE, count, look)
	if sparks == null:
		return null
	sparks.emission_shape = EMISSION_SHAPE_SPHERE_SURFACE
	sparks.emission_sphere_radius = radius
	sparks.lifetime = maxf(seconds * 0.6, 0.12)
	sparks.explosiveness = 0.0
	sparks.gravity = Vector3.ZERO
	sparks._fly(at, 0.0)
	sparks.radial_accel_min = -2.0 * radius / (sparks.lifetime * sparks.lifetime)
	sparks.radial_accel_max = sparks.radial_accel_min
	sparks._life_left = seconds + sparks.lifetime
	return sparks


## A stream hung on a part of a body, left behind in the world as the part moves. It starts silent: see flow().
static func stream(part: Node3D, kind: Kind, count: int, look: DemonFxLook) -> AbyssSparks:
	var sparks := AbyssSparks.new()
	part.add_child(sparks)
	sparks._dress(kind, count, look)
	sparks.one_shot = false
	sparks.explosiveness = 0.0
	sparks._streaming = true
	return sparks


func flow(on: bool) -> void:
	if emitting != on:
		emitting = on


## Lets what is in the air go out, then is gone. For a stream.
func stop() -> void:
	emitting = false
	_streaming = false
	_life_left = lifetime


static func _take(parent: Node, kind: Kind, count: int, look: DemonFxLook) -> AbyssSparks:
	if count <= 0 or not ParticleBudget.has_room(parent.get_tree(), count, true):
		return null
	var sparks := AbyssPool.take(parent, AbyssSparks, look.soft) as AbyssSparks
	sparks._dress(kind, count, look)
	return sparks


func _dress(kind: Kind, count: int, look: DemonFxLook) -> void:
	name = "Sparks"
	if not is_in_group(ParticleBudget.GROUP):
		add_to_group(ParticleBudget.GROUP)
	emitting = false
	one_shot = true
	explosiveness = 0.9
	randomness = 0.4
	amount = count
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	radial_accel_min = 0.0
	radial_accel_max = 0.0
	damping_min = 0.0
	damping_max = 0.0
	angular_velocity_min = 0.0
	angular_velocity_max = 0.0
	angle_min = 0.0
	angle_max = 0.0
	particle_flag_align_y = kind == Kind.EMBER
	particle_flag_rotate_y = false
	anim_offset_max = 0.0
	match kind:
		Kind.EMBER:
			_shape(AbyssShapes.spark(), BIT, 0.45, Vector2(0.28, 0.75), Vector3(0.0, -5.0, 0.0))
			damping_min = 3.0
			damping_max = 7.0
			color_ramp = _ramp([look.core, look.glow.lightened(0.15), look.glow.darkened(0.5)])
			scale_amount_curve = _shrinking()
		Kind.MOTE:
			_shape(AbyssShapes.spark(), BIT, 0.8, Vector2(0.14, 0.32), Vector3(0.0, 1.6, 0.0))
			damping_min = 1.0
			damping_max = 2.0
			color_ramp = _ramp([look.core, look.glow.lightened(0.1), look.glow.darkened(0.6)])
			scale_amount_curve = _shrinking()
		Kind.CHIP:
			_shape(AbyssShapes.shard(), CHIP, 0.7, Vector2(0.25, 0.6), Vector3(0.0, -13.0, 0.0))
			angle_min = -180.0
			angle_max = 180.0
			angular_velocity_min = -500.0
			angular_velocity_max = 500.0
			color_ramp = _ramp([look.glow.lightened(0.25), look.glow.darkened(0.2), look.ink.lightened(0.08)])
			scale_amount_curve = _shrinking()
		Kind.SMOKE:
			if _quad == null:
				_quad = QuadMesh.new()
			_shape(_quad, SMOKE, 0.9, Vector2(1.0, 1.9), Vector3(0.0, 2.2, 0.0))
			damping_min = 2.0
			damping_max = 3.0
			var dark := look.ink.lerp(look.dust, 0.35)
			color_ramp = _ramp([Color(dark, 0.0), Color(dark, 0.6), Color(dark, 0.0)])
			scale_amount_curve = _swelling()
	if look.soft:
		_soften(kind, look)


## No solid piece but the chips: sparks are streaks of light, smoke rolls.
func _soften(kind: Kind, look: DemonFxLook) -> void:
	if _quad == null:
		_quad = QuadMesh.new()
	match kind:
		Kind.EMBER, Kind.MOTE:
			mesh = _quad
			material_override = SOFT_BIT
			particle_flag_align_y = true
			color_ramp = _ramp([look.core, look.glow.lightened(0.2), Color(look.glow.darkened(0.4), 0.0)])
		Kind.CHIP:
			material_override = SOFT_CHIP
			color_ramp = _ramp([look.glow.lightened(0.1), look.ink.lerp(look.glow, 0.3), look.ink.lightened(0.06)])
		Kind.SMOKE:
			material_override = SOFT_SMOKE
			lifetime = 1.15
			# Which piece of the noise each puff is cut from.
			anim_offset_max = 1.0
			var dark := look.ink.lerp(look.dust, 0.55)
			color_ramp = _ramp([Color(look.ink.lerp(look.glow, 0.55), 0.0), Color(dark, 0.85), Color(dark, 0.0)])
			color_ramp.offsets = PackedFloat32Array([0.0, 0.22, 1.0])


func _shape(what: Mesh, material: Material, life: float, sizes: Vector2, pull: Vector3) -> void:
	mesh = what
	material_override = material
	lifetime = life
	scale_amount_min = sizes.x
	scale_amount_max = sizes.y
	gravity = pull


func _fly(at: Vector3, speed: float) -> void:
	global_transform = Transform3D(Basis.IDENTITY, at)
	initial_velocity_min = speed * 0.45
	initial_velocity_max = speed
	_streaming = false
	_life_left = lifetime * 1.3 + 0.1
	restart()


static func _ramp(colours: Array) -> Gradient:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	ramp.colors = PackedColorArray(colours)
	return ramp


static var _curves: Array[Curve] = []


static func _shrinking() -> Curve:
	return _curve(0)


static func _swelling() -> Curve:
	return _curve(1)


static func _curve(index: int) -> Curve:
	if _curves.is_empty():
		var shrinking := Curve.new()
		shrinking.add_point(Vector2(0.0, 1.0))
		shrinking.add_point(Vector2(0.5, 0.75))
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
	if _life_left <= 0.0:
		emitting = false
		AbyssPool.give_back(self)
