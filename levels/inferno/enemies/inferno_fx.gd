extends RefCounted
## The Inferno monsters' effects, built from code: embers, blasts, burning ground, cracks, smoke,
## thrown fire and flying rock. Each call adds its own nodes under holder (world positions) and
## they free themselves. Rings, arcs, flashes and streams are the cave's.

const Cave := preload("res://levels/cave/enemies/cave_fx.gd")
const CRACKS := preload("res://art/shaders/skill_rupture_cracks.gdshader")
const FLOOR := preload("res://levels/inferno/enemies/fx/fire_floor.gdshader")
const FLAMES := preload("res://levels/inferno/enemies/fx/fire_wall.gdshader")

const FIRE := Color(1.0, 0.42, 0.08)
const GOLD := Color(1.0, 0.78, 0.25)
const RED := Color(0.95, 0.14, 0.04)
const SMOKE := Color(0.2, 0.16, 0.15)
const ASH := Color(0.45, 0.4, 0.38)

static var _ember: StandardMaterial3D
# What the sparks are drawn with, built once and shared: a fight throws them many times a second.
static var _quads: Dictionary[float, QuadMesh] = {}
static var _ramps: Dictionary[Color, Gradient] = {}
static var _shrink: Curve
static var _rock: ArrayMesh
static var _stone: StandardMaterial3D


static func ring(holder: Node, at: Vector3, radius: float, color := FIRE, seconds := 0.4, width := 0.35) -> void:
	CoopMode.echo(&"inferno_fx", &"ring", [holder, at, radius, color, seconds, width])
	Cave.ring(holder, at, radius, color, seconds, width)


static func arc(holder: Node, at: Vector3, yaw: float, radius: float, color := FIRE, sweep := 150.0,
		tilt := 0.3) -> void:
	CoopMode.echo(&"inferno_fx", &"arc", [holder, at, yaw, radius, color, sweep, tilt])
	Cave.arc(holder, at, yaw, radius, color, sweep, tilt)


static func flash(holder: Node, at: Vector3, color := GOLD, size := 1.5, seconds := 0.22) -> void:
	CoopMode.echo(&"inferno_fx", &"flash", [holder, at, color, size, seconds])
	Cave.flash(holder, at, color, size, seconds)


static func dust(holder: Node, at: Vector3, radius: float, amount: int, color := Color(0.36, 0.26, 0.22)) -> void:
	CoopMode.echo(&"inferno_fx", &"dust", [holder, at, radius, amount, color])
	Cave.cloud(holder, at + Vector3.UP * 0.2, radius, amount, radius * 0.8, color)


## A cloud that hangs and fades.
static func puff(holder: Node, at: Vector3, radius: float, amount: int, seconds: float, color: Color) -> void:
	CoopMode.echo(&"inferno_fx", &"puff", [holder, at, radius, amount, seconds, color])
	Cave.cloud(holder, at, radius, amount, seconds, color)


## Sparks thrown up and falling back.
static func embers(holder: Node, at: Vector3, count: int, speed: float, color := FIRE, life := 0.7) -> void:
	CoopMode.echo(&"inferno_fx", &"embers", [holder, at, count, speed, color, life])
	var sparks := _sparks(count, life, 0.13, color)
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.direction = Vector3.UP
	sparks.spread = 80.0
	sparks.initial_velocity_min = speed * 0.4
	sparks.initial_velocity_max = speed
	sparks.gravity = Vector3.DOWN * 8.0
	holder.add_child(sparks)
	sparks.global_position = at
	sparks.emitting = true
	Cave._free_after(sparks, life + 0.2)


## Sparks shed by something on the move for as long as the node emits: the look of embers() called with
## per_tick sparks every physics tick, from one node in place of one a tick. The caller adds it, switched off.
static func spark_trail(per_tick: int, speed: float, color := FIRE, life := 0.7) -> CPUParticles3D:
	var sparks := _sparks(roundi(per_tick * Engine.physics_ticks_per_second * life), life, 0.13, color)
	sparks.emitting = false
	sparks.local_coords = false
	sparks.direction = Vector3.UP
	sparks.spread = 80.0
	sparks.initial_velocity_min = speed * 0.4
	sparks.initial_velocity_max = speed
	sparks.gravity = Vector3.DOWN * 8.0
	return sparks


## Embers rising for as long as the node lives; the caller adds and frees it.
static func rising(radius: float, amount: int, color := FIRE, life := 0.9, size := 0.11) -> CPUParticles3D:
	var sparks := _sparks(amount, life, size, color)
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = radius
	sparks.direction = Vector3.UP
	sparks.spread = 20.0
	sparks.initial_velocity_min = 0.4
	sparks.initial_velocity_max = 1.4
	sparks.gravity = Vector3.UP * 0.8
	return sparks


## A burst of fire: flash, shock ring, embers and a roll of smoke.
static func blast(holder: Node, at: Vector3, radius: float) -> void:
	CoopMode.echo(&"inferno_fx", &"blast", [holder, at, radius])
	flash(holder, at + Vector3.UP * 0.6, GOLD, radius * 2.0, 0.24)
	Cave.ring(holder, at, radius, FIRE, 0.35, 0.45)
	embers(holder, at + Vector3.UP * 0.3, 18, radius * 2.6)
	Cave.cloud(holder, at + Vector3.UP * 0.5, radius * 0.7, 9, radius * 0.6, SMOKE)


## Burning ground, radius wide, for seconds. Returns it, to move or free early.
static func fire_floor(holder: Node, at: Vector3, radius: float, seconds: float) -> Node3D:
	CoopMode.echo(&"inferno_fx", &"fire_floor", [holder, at, radius, seconds])
	var root := Cave._root(holder, at + Vector3.UP * 0.06)
	var material := ShaderMaterial.new()
	material.shader = FLOOR
	material.set_shader_parameter(&"seed", randf() * 30.0)
	material.set_shader_parameter(&"fade", 1.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	Cave._mesh(root, plane, material)
	var sparks := rising(radius * 0.6, 8)
	sparks.scale = Vector3(1.0, 0.1, 1.0)
	root.add_child(sparks)
	root.scale = Vector3(0.2, 1.0, 0.2)
	var tween := root.create_tween()
	tween.tween_property(root, "scale", Vector3.ONE, 0.18).set_ease(Tween.EASE_OUT)
	tween.tween_interval(maxf(0.0, seconds - 0.6))
	tween.tween_property(material, "shader_parameter/fade", 0.0, 0.45)
	tween.tween_callback(root.queue_free)
	return root


## Glowing cracks splitting the floor out to radius.
static func cracks(holder: Node, at: Vector3, radius: float, seconds := 1.4) -> void:
	CoopMode.echo(&"inferno_fx", &"cracks", [holder, at, radius, seconds])
	var material := ShaderMaterial.new()
	material.shader = CRACKS
	material.set_shader_parameter(&"core_color", GOLD)
	material.set_shader_parameter(&"glow_color", RED)
	material.set_shader_parameter(&"seed", randf() * 20.0)
	material.set_shader_parameter(&"progress", 0.0)
	material.set_shader_parameter(&"fade", 1.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (radius * 2.0 / 0.95)
	var node := Cave._mesh(Cave._root(holder, at + Vector3.UP * 0.05), plane, material)
	var tween := node.create_tween()
	tween.tween_property(material, "shader_parameter/progress", 1.0, 0.16)
	tween.tween_interval(seconds * 0.45)
	tween.tween_property(material, "shader_parameter/fade", 0.0, seconds * 0.55)
	Cave._free_after(node.get_parent(), seconds + 0.2)


## A lumpy stone one metre across, shared by everything that throws rock.
static func rock_mesh() -> ArrayMesh:
	if _rock != null:
		return _rock
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 6
	sphere.rings = 3
	var arrays := sphere.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for index in indices:
		var point := points[index]
		# The same point moves the same way wherever it repeats, so the lump stays closed.
		var jitter := 0.72 + 0.5 * absf(fposmod(sin(point.dot(Vector3(91.7, 47.3, 63.1))) * 437.5, 1.0) - 0.5) * 2.0
		tool.add_vertex(point * jitter)
	tool.generate_normals()
	_rock = tool.commit()
	return _rock


static func stone_material() -> StandardMaterial3D:
	if _stone == null:
		_stone = StandardMaterial3D.new()
		_stone.albedo_color = Color(0.3, 0.18, 0.14)
		_stone.emission_enabled = true
		_stone.emission = Color(0.5, 0.12, 0.02)
		_stone.emission_energy_multiplier = 0.45
	return _stone


## Rocks knocked out of at, tumbling to the floor at floor_y.
static func rocks(holder: Node, at: Vector3, count: int, spread: float, size: float, floor_y: float,
		seconds := 0.7) -> void:
	CoopMode.echo(&"inferno_fx", &"rocks", [holder, at, count, spread, size, floor_y, seconds])
	var root := Cave._root(holder, at)
	for i in count:
		var rock := Cave._mesh(root, rock_mesh(), stone_material())
		rock.scale = Vector3.ONE * size * randf_range(0.6, 1.4)
		var turn := randf() * TAU
		var end := Vector3(cos(turn), 0.0, sin(turn)) * spread * randf_range(0.35, 1.0)
		var fall := floor_y - at.y
		var rise := randf_range(0.5, 1.5)
		var axis := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized()
		var full := rock.scale
		var tween := rock.create_tween()
		tween.tween_method(func(u: float) -> void:
			var place := end * u + Vector3.UP * (fall * u * u + rise * 4.0 * u * (1.0 - u))
			rock.transform = Transform3D(Basis(axis, u * 7.0).scaled(full), place), 0.0, 1.0, seconds)
		tween.tween_interval(0.35)
		tween.tween_property(rock, "scale", Vector3.ONE * 0.01, 0.25)
	Cave._free_after(root, seconds + 0.75)


## A ball of fire with a tail of sparks; the caller moves and frees it.
static func orb(holder: Node, at: Vector3, size: float, color := FIRE) -> Node3D:
	var root := Cave._root(holder, at)
	var sphere := SphereMesh.new()
	sphere.radius = size * 0.5
	sphere.height = size
	sphere.radial_segments = 8
	sphere.rings = 4
	Cave._mesh(root, sphere, Cave.glow_material(Color(color, 0.95), false))
	var halo := SphereMesh.new()
	halo.radius = size * 0.85
	halo.height = size * 1.7
	halo.radial_segments = 8
	halo.rings = 4
	Cave._mesh(root, halo, Cave.glow_material(Color(color, 0.35)))
	var tail := _sparks(12, 0.35, size * 0.5, color)
	tail.local_coords = false
	tail.gravity = Vector3.ZERO
	root.add_child(tail)
	return root


## A round soft-edged dot, so no spark or mote shows as a square.
static func dot() -> Texture2D:
	return Cave._puff_material().albedo_texture


## Full size at birth, nothing at death.
static func shrink_curve() -> Curve:
	if _shrink == null:
		_shrink = Curve.new()
		_shrink.add_point(Vector2(0.0, 1.0))
		_shrink.add_point(Vector2(1.0, 0.0))
	return _shrink


static func _quad(size: float) -> QuadMesh:
	if not _quads.has(size):
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * size * 1.5
		quad.material = _ember
		_quads[size] = quad
	return _quads[size]


static func _ramp(color: Color) -> Gradient:
	if not _ramps.has(color):
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		ramp.colors = PackedColorArray([GOLD, color, Color(RED, 0.0)])
		_ramps[color] = ramp
	return _ramps[color]


## A spark emitter. Its mesh, curve and ramp are shared: give it others, never change these in place.
static func _sparks(amount: int, life: float, size: float, color: Color) -> CPUParticles3D:
	if _ember == null:
		_ember = StandardMaterial3D.new()
		_ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ember.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ember.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_ember.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_ember.billboard_keep_scale = true
		_ember.vertex_color_use_as_albedo = true
		_ember.albedo_texture = dot()
	var sparks := CPUParticles3D.new()
	sparks.amount = amount
	sparks.lifetime = life
	sparks.mesh = _quad(size)
	sparks.scale_amount_curve = shrink_curve()
	sparks.color_ramp = _ramp(color)
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sparks
