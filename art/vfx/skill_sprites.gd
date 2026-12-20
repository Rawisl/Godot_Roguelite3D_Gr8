class_name SkillSprites
extends Node3D
## A pool of small glowing sprites for skill effects: expanding floor rings, bursts, sparks, glass-like
## fragments, rune glyphs and soft lights, all drawn from one multimesh (skill_sprite.gdshader) so a
## whole skill's particles cost one draw call. Sprites fly on their own (a velocity with drag and
## fall) or run on a spiral round a point or a node. Callers spawn them at the moments of their
## skill and call advance() every frame with game time; busy() says whether any are left.

const KIND_RING := 0
const KIND_BURST := 1
const KIND_SPARK := 2
const KIND_FRAGMENT := 3
const KIND_GLYPH := 4
const KIND_GLOW := 5
## Most sprites alive at once; a spawn past it is dropped.
const POOL := 720

@export var material: ShaderMaterial = preload("res://art/materials/skill_sprite.tres")

## 1 normal, 0 when flashing is reduced.
var flicker := 1.0:
	set(value):
		flicker = value
		if _material != null:
			_material.set_shader_parameter(&"flicker", value)

var _material: ShaderMaterial
var _mm: MultiMesh
var _live: Array[Dictionary] = []


func _ready() -> void:
	_material = material.duplicate() as ShaderMaterial
	_material.set_shader_parameter(&"flicker", flicker)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.instance_count = POOL
	_mm.visible_instance_count = 0
	_mm.custom_aabb = AABB(Vector3(-300.0, -60.0, -300.0), Vector3(600.0, 120.0, 600.0))
	var node := MultiMeshInstance3D.new()
	node.name = "Sprites"
	node.multimesh = _mm
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	# Sprites are placed in world space.
	top_level = true
	global_transform = Transform3D.IDENTITY


## True while any sprite is still showing.
func busy() -> bool:
	return not _live.is_empty()


## Drops every sprite.
func clear() -> void:
	_live.clear()
	if _mm != null:
		_mm.visible_instance_count = 0


## A sprite flying from `at` at `vel`, slowing by `drag` a second and falling `fall` metres a second
## squared. Returns its entry (empty when the pool is full), whose "pos" may be moved while it shows.
func spawn(kind: int, at: Vector3, vel: Vector3, size: float, life: float, color: Color, drag := 0.0,
		fall := 0.0) -> Dictionary:
	if _live.size() >= POOL or _mm == null:
		return {}
	var entry := {"kind": kind, "pos": at, "vel": vel, "size": size, "life": maxf(life, 0.01), "age": 0.0,
		"color": color, "seed": randf(), "drag": drag, "fall": fall, "spiral": false}
	_live.append(entry)
	return entry


## A sprite that turns round `centre` (or round `anchor` when given, plus `centre` as an offset):
## starting `radius` metres out at `angle`, turning `omega` radians a second, its distance changing
## `radial` metres a second (negative draws it in) and that speed changing `accel` a second, and its
## height `rise` metres a second. The turn is in the floor plane, or in the plane across the Y axis of
## `axis` when one is given. It ends when it reaches `min_radius` or its life is over.
func spawn_spiral(kind: int, centre: Vector3, anchor: Node3D, radius: float, angle: float, omega: float,
		radial: float, accel: float, height: float, rise: float, size: float, life: float, color: Color,
		min_radius := 0.0, axis := Basis.IDENTITY) -> Dictionary:
	var entry := spawn(kind, centre, Vector3.ZERO, size, life, color)
	if entry.is_empty():
		return entry
	entry["spiral"] = true
	entry["centre"] = centre
	entry["anchor"] = anchor
	entry["radius"] = radius
	entry["angle"] = angle
	entry["omega"] = omega
	entry["radial"] = radial
	entry["accel"] = accel
	entry["height"] = height
	entry["rise"] = rise
	entry["min_radius"] = min_radius
	entry["axis"] = axis
	return entry


## Moves the sprites on and writes them to the multimesh.
func advance(delta: float) -> void:
	if _mm == null:
		return
	var i := 0
	while i < _live.size():
		var p := _live[i]
		p.age += delta
		var done: bool = p.age >= p.life
		if p.spiral:
			done = _step_spiral(p, delta) or done
		else:
			var vel: Vector3 = p.vel
			vel *= maxf(1.0 - float(p.drag) * delta, 0.0)
			vel.y -= float(p.fall) * delta
			p.vel = vel
			p.pos = (p.pos as Vector3) + vel * delta
		if done:
			_live[i] = _live[_live.size() - 1]
			_live.pop_back()
			continue
		var k: float = p.age / p.life
		var size: float = p.size
		if p.kind == KIND_SPARK:
			size *= 1.0 - 0.5 * k
		elif p.kind == KIND_FRAGMENT:
			size *= 1.0 - 0.4 * k
		_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), p.pos))
		_mm.set_instance_color(i, p.color)
		_mm.set_instance_custom_data(i, Color(k, p.seed, float(p.kind), 0.0))
		i += 1
	_mm.visible_instance_count = _live.size()


## Advances a spiral sprite; true when it has reached its end radius.
func _step_spiral(p: Dictionary, delta: float) -> bool:
	p.angle += float(p.omega) * delta
	p.radial += float(p.accel) * delta
	p.radius = maxf(float(p.radius) + float(p.radial) * delta, 0.0)
	p.height += float(p.rise) * delta
	var centre: Vector3 = p.centre
	var anchor: Variant = p.anchor
	if anchor != null and is_instance_valid(anchor):
		centre += (anchor as Node3D).global_position
	p.pos = centre + (p.axis as Basis) * Vector3(cos(p.angle) * p.radius, p.height, sin(p.angle) * p.radius)
	return float(p.radius) <= float(p.min_radius) and float(p.radial) < 0.0
