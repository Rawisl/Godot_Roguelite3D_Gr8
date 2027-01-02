class_name DragonSmoke
extends CPUParticles3D
## Smoke of the Black Dragon's fire: soft puffs that swell, rise, turn and are torn apart, lit from inside at first. An extra: left out
## when the particle budget is full.

const LOOK := preload("res://art/materials/dragon_smoke.tres")
const LIFE := 1.15
## A puff is so much wider than the size asked for: most of its rim is thin.
const PUFF := 2.6

static var _swell: Curve
static var _puff: QuadMesh

var _left := 0.0
var _streams := false


## Thrown from round a point toward way at speed metres a second. size is the width of a puff's heart in metres at its largest.
static func puff(parent: Node, at: Vector3, way: Vector3, count: int, look: DemonFxLook, speed: float = 3.0, spread_radius: float = 0.5, size: float = 1.0) -> DragonSmoke:
	CoopMode.echo(&"dragon_smoke", &"puff", [parent, at, way, count, look, speed, spread_radius, size])
	if count <= 0 or not ParticleBudget.has_room(parent.get_tree(), count, true):
		return null
	var smoke := AbyssPool.take(parent, DragonSmoke) as DragonSmoke
	smoke._dress(count, look, spread_radius, size)
	smoke.global_position = at
	smoke.direction = way.normalized()
	smoke.spread = 28.0
	smoke.initial_velocity_min = speed * 0.4
	smoke.initial_velocity_max = speed
	smoke._left = LIFE * 1.6
	smoke.restart()
	return smoke


## Left behind by a part that moves, until stop().
static func trail(part: Node3D, count: int, look: DemonFxLook, spread_radius: float = 0.3, size: float = 0.9) -> DragonSmoke:
	CoopMode.echo(&"dragon_smoke", &"trail", [part, count, look, spread_radius, size])
	var smoke := DragonSmoke.new()
	part.add_child(smoke)
	smoke._dress(count, look, spread_radius, size)
	smoke.one_shot = false
	smoke.explosiveness = 0.0
	smoke.direction = Vector3.UP
	smoke.spread = 60.0
	smoke.initial_velocity_min = 0.2
	smoke.initial_velocity_max = 0.8
	smoke._streams = true
	smoke.emitting = ParticleBudget.has_room(part.get_tree(), count, true)
	CoopMode.track(smoke)
	return smoke


func stop() -> void:
	CoopMode.refine(self, &"stop", [])
	emitting = false
	_streams = false
	_left = LIFE


func _dress(count: int, look: DemonFxLook, spread_radius: float, size: float) -> void:
	name = "Smoke"
	if not is_in_group(ParticleBudget.GROUP):
		add_to_group(ParticleBudget.GROUP)
	emitting = false
	one_shot = true
	explosiveness = 0.75
	randomness = 0.5
	amount = maxi(count, 1)
	lifetime = LIFE
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _puff == null:
		_puff = QuadMesh.new()
	mesh = _puff
	material_override = LOOK
	emission_shape = EMISSION_SHAPE_SPHERE
	emission_sphere_radius = maxf(spread_radius, 0.01)
	gravity = Vector3(0.0, 2.4, 0.0)
	damping_min = 1.5
	damping_max = 3.0
	angle_min = -180.0
	angle_max = 180.0
	angular_velocity_min = -28.0
	angular_velocity_max = 28.0
	scale_amount_min = size * PUFF * 0.6
	scale_amount_max = size * PUFF
	if _swell == null:
		_swell = Curve.new()
		_swell.add_point(Vector2(0.0, 0.25))
		_swell.add_point(Vector2(0.4, 0.8))
		_swell.add_point(Vector2(1.0, 1.15))
	scale_amount_curve = _swell
	# The shader sees to how it fades; this is only what colour it is.
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ramp.colors = PackedColorArray([look.ink.lerp(look.glow, 0.3), look.ink.lerp(look.dust, 0.55), look.ink.lerp(look.dust, 0.75)])
	color_ramp = ramp
	look.paint(self)


func active_particles() -> int:
	return amount if visible and (emitting or _left > 0.0) else 0


func _process(delta: float) -> void:
	var pace := TimeManager.arena_scale_for(self)
	speed_scale = pace
	if _streams:
		return
	_left -= delta * pace
	if _left <= 0.0:
		emitting = false
		AbyssPool.give_back(self)
