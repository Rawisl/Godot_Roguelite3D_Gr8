class_name IronDust
extends CPUParticles3D
## What a heavy body or iron kicks up. Most of it is smoke torn by noise: HAZE rolls out over the ground, RISING goes up
## slowly out of ground that cools, FIRE burns inside before it turns to smoke. The rest is broken earth, grained and lit
## like the ground: LOW rolls, HIGH is small and flies. It thins out before the next red mark matters.

enum Kind { LOW, HIGH, RISING, HAZE, FIRE }

const LOOK := preload("res://art/materials/chained_dragon_stone.tres")
const SOFT := preload("res://art/materials/iron_smoke.tres")
const HOT := preload("res://art/materials/iron_smoke_hot.tres")

## The grey of the ground, that all dust off it goes toward.
const ASH := Color(0.27, 0.27, 0.3)

var _left := 0.0


## Both together: heavy lumps out along the ground and light ones above them. way leans them one way.
static func burst(parent: Node, at: Vector3, radius: float, weight: float, look: DemonFxLook, way := Vector3.ZERO) -> void:
	CoopMode.echo(&"iron_dust", &"burst", [parent, at, radius, weight, look, way])
	puff(parent, Kind.HAZE, at, radius, clampi(roundi((6.0 + radius * 2.2) * weight), 5, 20), look, 3.4 + 3.4 * weight, way)
	puff(parent, Kind.LOW, at, radius, clampi(roundi((3.0 + radius * 0.9) * weight), 2, 9), look, 3.0 + 3.2 * weight, way)
	puff(parent, Kind.HIGH, at, radius * 0.7, clampi(roundi((5.0 + radius * 1.4) * weight), 4, 15), look, 4.0 + 3.0 * weight, way)


## Smoke driven before a front that runs out to reach in seconds.
static func ring(parent: Node, at: Vector3, reach: float, seconds: float, look: DemonFxLook) -> void:
	CoopMode.echo(&"iron_dust", &"ring", [parent, at, reach, seconds, look])
	var count := clampi(roundi(reach * 2.4), 8, 26)
	if not ParticleBudget.has_room(parent.get_tree(), count, true):
		return
	var dust := AbyssPool.take(parent, IronDust) as IronDust
	var speed := reach / maxf(seconds, 0.1)
	dust._dress(Kind.HAZE, count, reach * 0.25, look, speed, Vector3.ZERO)
	dust.emission_shape = EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = reach * 0.3
	dust.emission_ring_inner_radius = reach * 0.18
	dust.emission_ring_height = 0.1
	dust.direction = Vector3.UP
	dust.initial_velocity_min = 0.2
	dust.initial_velocity_max = 0.9
	# Out from the middle, and slower and slower.
	dust.radial_accel_min = speed * 3.2
	dust.radial_accel_max = speed * 4.6
	dust.damping_min = speed * 1.4
	dust.damping_max = speed * 2.2
	dust.lifetime = maxf(seconds * 2.0, 0.7)
	dust._left = dust.lifetime * 1.4
	dust.global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.25)
	dust.restart()


static func puff(parent: Node, kind: Kind, at: Vector3, radius: float, count: int, look: DemonFxLook, speed: float, way := Vector3.ZERO) -> void:
	CoopMode.echo(&"iron_dust", &"puff", [parent, kind, at, radius, count, look, speed, way])
	if not ParticleBudget.has_room(parent.get_tree(), count, true):
		return
	var dust := AbyssPool.take(parent, IronDust) as IronDust
	dust._dress(kind, count, radius, look, speed, way)
	dust.global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.15)
	dust.restart()


func _dress(kind: Kind, count: int, radius: float, look: DemonFxLook, speed: float, way: Vector3) -> void:
	name = "Dust"
	add_to_group(ParticleBudget.GROUP)
	emitting = false
	one_shot = true
	local_coords = false
	amount = count
	randomness = 0.5
	var soft := kind == Kind.HAZE or kind == Kind.RISING or kind == Kind.FIRE
	mesh = _soft_quad() if soft else AbyssShapes.slab() if kind == Kind.LOW else AbyssShapes.rock()
	material_override = HOT if kind == Kind.FIRE else SOFT if soft else LOOK
	radial_accel_min = 0.0
	radial_accel_max = 0.0
	anim_offset_max = 1.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emission_shape = EMISSION_SHAPE_SPHERE
	emission_sphere_radius = maxf(radius * 0.4, 0.1)
	angle_min = -180.0
	angle_max = 180.0
	angular_velocity_min = -120.0
	angular_velocity_max = 120.0
	explosiveness = 0.95
	var leaning := way.length_squared() > 0.01
	direction = (way.normalized() + Vector3.UP * (1.2 if kind == Kind.HIGH or kind == Kind.RISING else 0.12)).normalized() if leaning else Vector3.UP
	match kind:
		Kind.LOW:
			lifetime = 0.75
			spread = 55.0 if leaning else 180.0
			flatness = 0.92
			direction = direction if leaning else Vector3.RIGHT
			gravity = Vector3(0.0, 0.7, 0.0)
			scale_amount_min = 0.2
			scale_amount_max = 0.6
			damping_min = speed * 1.0
			damping_max = speed * 1.5
		Kind.HIGH:
			lifetime = 0.7
			spread = 42.0
			flatness = 0.0
			gravity = Vector3(0.0, -9.0, 0.0)
			scale_amount_min = 0.07
			scale_amount_max = 0.22
			damping_min = 0.5
			damping_max = 1.5
		Kind.HAZE:
			lifetime = 0.8
			spread = 60.0 if leaning else 180.0
			flatness = 0.95
			direction = direction if leaning else Vector3.RIGHT
			gravity = Vector3(0.0, 0.9, 0.0)
			scale_amount_min = 1.5
			scale_amount_max = 3.2
			damping_min = speed * 1.0
			damping_max = speed * 1.4
			angular_velocity_min = -30.0
			angular_velocity_max = 30.0
		Kind.RISING:
			lifetime = 1.3
			explosiveness = 0.35
			spread = 25.0
			flatness = 0.0
			gravity = Vector3(0.0, 0.5, 0.0)
			emission_sphere_radius = maxf(radius, 0.1)
			scale_amount_min = 0.9
			scale_amount_max = 2.2
			damping_min = 0.4
			damping_max = 1.0
		Kind.FIRE:
			lifetime = 0.65
			explosiveness = 0.8
			spread = 28.0
			flatness = 0.0
			gravity = Vector3(0.0, 3.0, 0.0)
			scale_amount_min = 0.7
			scale_amount_max = 1.7
			damping_min = speed * 1.2
			damping_max = speed * 1.9
	initial_velocity_min = speed * 0.4
	initial_velocity_max = speed
	scale_amount_curve = _swelling() if soft else _bulging()
	color = Color(look.dust.lerp(ASH, 0.4), 1.0)
	if not soft:
		# Cold stones: only what a blow has just torn out of the ground glows.
		ShaderParams.set_param(self, &"heat", 0.0)
	hue_variation_min = 0.0
	_left = lifetime * 1.4


static var _curve: Curve
static var _quad: QuadMesh
static var _swell: Curve


static func _soft_quad() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
	return _quad


static func _swelling() -> Curve:
	if _swell == null:
		_swell = Curve.new()
		for point: Vector2 in [Vector2(0.0, 0.3), Vector2(0.25, 0.75), Vector2(1.0, 1.0)]:
			_swell.add_point(point)
	return _swell


static func _bulging() -> Curve:
	if _curve == null:
		_curve = Curve.new()
		for point: Vector2 in [Vector2(0.0, 0.25), Vector2(0.22, 1.0), Vector2(0.6, 0.75), Vector2(1.0, 0.0)]:
			_curve.add_point(point)
	return _curve


func active_particles() -> int:
	return amount if visible and _left > 0.0 else 0


func _process(delta: float) -> void:
	speed_scale = TimeManager.arena_scale_for(self)
	_left -= delta * speed_scale
	if _left <= 0.0:
		emitting = false
		AbyssPool.give_back(self)
