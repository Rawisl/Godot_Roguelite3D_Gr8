class_name CentipedeFlair
extends Node3D
## The centipede's extra dressing, next to CentipedeFx: a colour of bone and venom for each
## appearance, dust under its roll, a mark on the ground where its scythes land, the shell flying
## off when the armour breaks, embers off the bare body, and the pile it leaves. Looks only.

## Appearance 1, 2, 3 (waves 10, 20, 30), then round again. hue is the venom's, -1 keeps the
## authored green.
const VARIANTS: Array[Dictionary] = [
	{"body": Color(1, 1, 1), "hue": -1.0, "aura": Color(0.55, 1.0, 0.22)},
	{"body": Color(0.7, 0.56, 1.2), "hue": 0.77, "aura": Color(0.72, 0.36, 1.0)},
	{"body": Color(1.25, 0.4, 0.32), "hue": 0.085, "aura": Color(1.0, 0.42, 0.1)},
]
## Hue of the authored venom green.
const BASE_HUE := 0.27
const PARTICLE := preload("res://art/materials/boss_roll_eye_particle.tres")
const BONE := Color(0.86, 0.81, 0.68)
const DUST := Color(0.56, 0.49, 0.38, 0.75)

static var _soft: StandardMaterial3D
static var _shard_materials: Dictionary = {}  # Color -> StandardMaterial3D

var variant := 0
## Body length and width in metres.
var _length := 5.4
var _width := 3.3
var _roll_dust: CPUParticles3D
var _roll_chips: CPUParticles3D
var _embers: CPUParticles3D
var _originals: Array[Material] = []
var _ramps: Dictionary = {}  # CPUParticles3D -> authored Gradient


func setup(length: float, width: float) -> void:
	_length = length
	_width = width
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	_roll_dust = _particles(26, 0.9, false, DUST, 1.5, Vector2(0.6, 2.2), Vector3(0, 0.8, 0), 80.0, width * 0.4)
	_roll_dust.position = Vector3(0, 0.3, -length * 0.25)
	_roll_chips = _particles(14, 0.7, false, Color(BONE, 1.0), 0.22, Vector2(2.5, 5.5), Vector3(0, -12, 0), 55.0, width * 0.35)
	_roll_chips.position = Vector3(0, 0.4, -length * 0.2)
	_embers = _particles(36, 1.4, false, Color.WHITE, 0.24, Vector2(0.4, 1.4), Vector3(0, 1.6, 0), 30.0, 0.0)
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_embers.emission_box_extents = Vector3(width * 0.4, 0.8, length * 0.45)
	_embers.position = Vector3(0, 1.4, 0)
	for node: CPUParticles3D in [_roll_dust, _roll_chips, _embers]:
		add_child(node)


## Colours the body and the spit for one appearance. Always from the authored materials, so
## calling it again does not stack.
func wear(index: int, body: MeshInstance3D, fx: Node) -> void:
	variant = posmod(index, VARIANTS.size())
	var look := VARIANTS[variant]
	if body != null and body.mesh != null:
		if _originals.is_empty():
			for i in body.mesh.get_surface_count():
				_originals.append(body.get_active_material(i))
		for i in _originals.size():
			var material := _originals[i] as BaseMaterial3D
			if material == null:
				continue
			var tinted := material.duplicate() as BaseMaterial3D
			tinted.albedo_color = material.albedo_color * (look.body as Color)
			body.set_surface_override_material(i, tinted if variant != 0 else null)
	_embers.color = look.aura
	if fx == null:
		return
	for particles: CPUParticles3D in fx.find_children("*", "CPUParticles3D", true, false):
		if not (particles.name in [&"Core", &"Drops", &"Smoke"]) or particles.color_ramp == null:
			continue
		if not _ramps.has(particles):
			_ramps[particles] = [particles.color_ramp, particles.material_override]
		var ramp := (_ramps[particles][0] as Gradient).duplicate() as Gradient
		var colors := ramp.colors
		for i in colors.size():
			colors[i] = venom(colors[i], variant)
		ramp.colors = colors
		particles.color_ramp = ramp
		var blob := _ramps[particles][1] as ShaderMaterial
		if blob != null:
			var copy := blob.duplicate() as ShaderMaterial
			copy.set_shader_parameter(&"hot_color", venom(blob.get_shader_parameter(&"hot_color"), variant))
			particles.material_override = copy


## color turned to the variant's venom hue.
static func venom(color: Color, index: int) -> Color:
	var hue: float = VARIANTS[posmod(index, VARIANTS.size())].hue
	if hue < 0.0:
		return color
	return Color.from_hsv(wrapf(color.h - BASE_HUE + hue, 0.0, 1.0), color.s, color.v, color.a)


## Colours a spit pool and lets it bubble: called by the pool itself once it stands.
static func dress_pool(pool: Node3D, mesh: GeometryInstance3D, radius: float, index: int) -> CPUParticles3D:
	for param: StringName in [&"core_color", &"rim_color", &"bubble_color"]:
		var color: Variant = ShaderParams.get_param(mesh, param)
		if color != null:
			ShaderParams.set_param(mesh, param, venom(color, index))
	var aura: Color = VARIANTS[posmod(index, VARIANTS.size())].aura
	var bubbles := _particles(22, 1.1, false, Color(aura, 0.85), 0.3, Vector2(0.2, 0.9), Vector3(0, 0.9, 0), 25.0, 0.0)
	bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bubbles.emission_box_extents = Vector3(radius * 0.65, 0.05, radius * 0.65)
	bubbles.position.y = 0.15
	pool.add_child(bubbles)
	bubbles.emitting = true
	var splash := _particles(26, 0.7, true, Color(aura, 0.95), 0.5, Vector2(3.0, 6.5), Vector3(0, -14, 0), 60.0, radius * 0.2)
	splash.position.y = 0.2
	pool.add_child(splash)
	splash.emitting = true
	return bubbles


## share 0..1 of the roll's top speed.
func roll(share: float) -> void:
	_roll_dust.emitting = share > 0.15
	_roll_chips.emitting = share > 0.5


## The scythes landing in the box that starts at origin and reaches reach metres along forward.
func strike(origin: Vector3, forward: Vector3, reach: float, heavy: bool) -> void:
	var at := origin + forward * reach * 0.6
	at.y = global_position.y + 0.15
	_burst(at, 16 if heavy else 8, DUST, 1.4 if heavy else 0.9, Vector2(1.5, 4.0), Vector3(0, -2, 0), 85.0, 0.6)
	_burst(at, 10 if heavy else 5, VARIANTS[variant].aura, 0.2, Vector2(3.0, 7.0), Vector3(0, -12, 0), 55.0, 0.3)
	if heavy:
		_ring(at, reach * 0.8, Color(VARIANTS[variant].aura, 0.8), 0.35)


## The armour gives way: plates fly, a ring runs out, and the body smoulders from then on.
func break_armor() -> void:
	var centre := global_position + Vector3.UP * 1.4
	_shards(centre, 16, Vector3(0.55, 0.12, 0.4), BONE * (VARIANTS[variant].body as Color), 6.0)
	_burst(centre, 30, DUST, 1.8, Vector2(3.0, 7.0), Vector3(0, -3, 0), 180.0, 1.0)
	_burst(centre, 30, VARIANTS[variant].aura, 0.3, Vector2(4.0, 9.0), Vector3(0, -8, 0), 180.0, 0.6)
	_ring(global_position + Vector3.UP * 0.2, _length * 1.3, Color(VARIANTS[variant].aura, 0.9), 0.55)
	_embers.emitting = true


func enrage() -> void:
	_embers.color = Color(1.0, 0.14, 0.08)
	_embers.emitting = true


## The end: the whole length of it comes apart over fall_time seconds.
func die(fall_time: float) -> void:
	roll(0.0)
	_embers.emitting = false
	var forward := global_basis.z.normalized()
	for i in 4:
		var at := global_position + forward * _length * (0.4 - i * 0.27) + Vector3.UP * 1.0
		var tween := create_tween()
		tween.tween_interval(fall_time * 0.2 * i + 0.01)
		tween.tween_callback(func() -> void:
			_shards(at, 7, Vector3(0.45, 0.14, 0.2), BONE * (VARIANTS[variant].body as Color), 4.0)
			_burst(at, 14, DUST, 1.8, Vector2(1.0, 3.5), Vector3(0, -1, 0), 120.0, 1.0)
			_burst(at, 10, VARIANTS[variant].aura, 0.28, Vector2(2.0, 5.0), Vector3(0, 1.0, 0), 90.0, 0.5))


## A sample of each kind, for the warm-up before the first fight.
func get_warmup_nodes() -> Array[Node]:
	return [_particles(4, 0.3, true, Color.WHITE, 0.2, Vector2(1, 2), Vector3.ZERO, 40.0, 0.1)]


## Effects outlive the boss and stay where they happened, so they go to its parent.
func _world() -> Node:
	var boss := get_parent()
	return boss.get_parent() if boss != null and boss.get_parent() != null else self


func _burst(at: Vector3, amount: int, color: Color, size: float, speed: Vector2, gravity: Vector3,
		spread: float, radius: float) -> void:
	var particles := _particles(amount, 0.75, true, color, size, speed, gravity, spread, radius)
	_world().add_child(particles)
	particles.global_position = at
	particles.finished.connect(particles.queue_free)
	particles.emitting = true


static func _particles(amount: int, lifetime: float, one_shot: bool, color: Color, size: float,
		speed: Vector2, gravity: Vector3, spread: float, radius: float) -> CPUParticles3D:
	if _soft == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		texture.width = 32
		texture.height = 32
		_soft = PARTICLE.duplicate() as StandardMaterial3D
		_soft.albedo_color = Color.WHITE
		_soft.albedo_texture = texture
	var particles := CPUParticles3D.new()
	particles.emitting = false
	particles.amount = amount
	particles.lifetime = lifetime
	particles.one_shot = one_shot
	particles.explosiveness = 0.95 if one_shot else 0.0
	particles.local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	particles.mesh = quad
	particles.material_override = _soft
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.color = color
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	particles.color_ramp = fade
	particles.direction = Vector3.UP
	particles.spread = spread
	particles.initial_velocity_min = speed.x
	particles.initial_velocity_max = speed.y
	particles.gravity = gravity
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.3
	if radius > 0.0:
		particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		particles.emission_sphere_radius = radius
	return particles


## A flat ring on the floor that runs out to radius and fades.
func _ring(at: Vector3, radius: float, color: Color, seconds: float) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 40
	torus.ring_segments = 6
	ring.mesh = torus
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world().add_child(ring)
	ring.global_position = at
	ring.scale = Vector3(0.2, 0.12, 0.2) * Vector3(radius, 1.0, radius)
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(radius, 0.12, radius), seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(material, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(ring.queue_free)


## Pieces of shell thrown out from at, falling to the floor and shrinking away.
func _shards(at: Vector3, count: int, size: Vector3, color: Color, speed: float) -> void:
	var material: StandardMaterial3D = _shard_materials.get(color)
	if material == null:
		material = StandardMaterial3D.new()
		material.albedo_color = color
		_shard_materials[color] = material
	var floor_y := global_position.y + 0.1
	for i in count:
		var shard := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size * randf_range(0.6, 1.3)
		shard.mesh = box
		shard.material_override = material
		_world().add_child(shard)
		shard.global_position = at
		var angle := TAU * i / count + randf_range(-0.3, 0.3)
		var away := Vector3(cos(angle), 0.0, sin(angle)) * speed * randf_range(0.5, 1.1)
		var rise := randf_range(0.5, 1.3) * speed
		var flight := randf_range(0.6, 0.95)
		var spin := Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
		var tween := shard.create_tween()
		tween.tween_method(func(t: float) -> void:
			var pos := at + away * t + Vector3.UP * (rise * t - 9.0 * t * t)
			shard.global_position = Vector3(pos.x, maxf(pos.y, floor_y), pos.z)
			shard.rotation = spin * minf(t, flight * 0.8), 0.0, flight, flight)
		tween.tween_interval(randf_range(0.6, 1.2))
		tween.tween_property(shard, "scale", Vector3.ONE * 0.01, 0.35)
		tween.tween_callback(shard.queue_free)
