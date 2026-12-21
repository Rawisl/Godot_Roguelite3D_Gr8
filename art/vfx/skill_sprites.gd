class_name SkillSprites
extends Node3D
## A pool of small glowing sprites for skill effects: expanding floor rings, bursts, sparks, glass-like
## fragments, rune glyphs and soft lights, all drawn from one multimesh (skill_sprite.gdshader) so a
## whole skill's particles cost one draw call. Sprites fly on their own (a velocity with drag and
## fall) or run on a spiral round a point or a node. Callers spawn them at the moments of their
## skill and call advance() every frame with game time; busy() says whether any are left.
## Sprite state lives in parallel packed arrays and the multimesh is filled with one buffer a frame.
## The arrays and the multimesh start small and double when a spawn needs room, up to POOL, so a
## small effect allocates and uploads only what it uses.
## The live sprites count against ParticleBudget: a spawn that would go over the limit is dropped.

const KIND_RING := 0
const KIND_BURST := 1
const KIND_SPARK := 2
const KIND_FRAGMENT := 3
const KIND_GLYPH := 4
const KIND_GLOW := 5
## Most sprites alive at once; a spawn past it is dropped.
const POOL := 720
## Room made at the first spawn; it doubles from there.
const FIRST_ROOM := 32
## Floats of one instance in the multimesh buffer: a 3 x 4 transform, a colour and the custom data.
const STRIDE := 20
## Floats of spiral state per sprite: radius, angle, turn speed, radial speed, radial accel, height,
## rise speed and end radius.
const SPIRAL := 8

## The sprite material; the default one when empty.
@export var material: ShaderMaterial

## 1 normal, 0 when flashing is reduced.
var flicker := 1.0:
	set(value):
		if value == flicker:
			return
		flicker = value
		if _material != null:
			_material.set_shader_parameter(&"flicker", value)

var _material: ShaderMaterial
var _mm: MultiMesh
var _n := 0
## Sprites the arrays and the multimesh have room for now.
var _room := 0
var _next_id := 1
## Live particles of the other sources, read when the pool is idle and once a frame while it runs.
var _others := 0

var _id := PackedInt32Array()
var _kind := PackedInt32Array()
var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _color := PackedColorArray()
var _size := PackedFloat32Array()
var _life := PackedFloat32Array()
var _age := PackedFloat32Array()
var _seed := PackedFloat32Array()
var _drag := PackedFloat32Array()
var _fall := PackedFloat32Array()
var _is_spiral := PackedByteArray()
var _centre := PackedVector3Array()
var _spiral := PackedFloat32Array()
# Untyped: an anchor node may be freed while its sprites still show.
var _anchor: Array = []
var _axis: Array[Basis] = []
var _buffer := PackedFloat32Array()


func _ready() -> void:
	add_to_group(ParticleBudget.GROUP)
	_material = (material if material != null else _default_material()).duplicate() as ShaderMaterial
	_material.set_shader_parameter(&"flicker", flicker)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.visible_instance_count = 0
	# The sprites are placed in world space anywhere on the map, so culling is switched off with one
	# box far bigger than any level.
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
	return _n > 0


## Live sprites, for ParticleBudget.
func active_particles() -> int:
	return _n


## Drops every sprite.
func clear() -> void:
	_n = 0
	_id.fill(0)
	_anchor.fill(null)
	if _mm != null:
		_mm.visible_instance_count = 0


## A sprite flying from `at` at `vel`, slowing by `drag` a second and falling `fall` metres a second
## squared. Returns its handle for move_sprite(), or -1 when it was dropped (pool full or over budget).
func spawn(kind: int, at: Vector3, vel: Vector3, size: float, life: float, color: Color, drag := 0.0,
		fall := 0.0) -> int:
	var i := _add(kind, at, vel, size, life, color, drag, fall)
	return _id[i] if i >= 0 else -1


## A sprite that turns round `centre` (or round `anchor` when given, plus `centre` as an offset):
## starting `radius` metres out at `angle`, turning `omega` radians a second, its distance changing
## `radial` metres a second (negative draws it in) and that speed changing `accel` a second, and its
## height `rise` metres a second. The turn is in the floor plane, or in the plane across the Y axis of
## `axis` when one is given. It ends when it reaches `min_radius` or its life is over. Returns its
## handle, or -1 when it was dropped.
func spawn_spiral(kind: int, centre: Vector3, anchor: Node3D, radius: float, angle: float, omega: float,
		radial: float, accel: float, height: float, rise: float, size: float, life: float, color: Color,
		min_radius := 0.0, axis := Basis.IDENTITY) -> int:
	var i := _add(kind, centre, Vector3.ZERO, size, life, color, 0.0, 0.0)
	if i < 0:
		return -1
	_is_spiral[i] = 1
	_centre[i] = centre
	_anchor[i] = anchor
	_axis[i] = axis
	var o := i * SPIRAL
	_spiral[o] = radius
	_spiral[o + 1] = angle
	_spiral[o + 2] = omega
	_spiral[o + 3] = radial
	_spiral[o + 4] = accel
	_spiral[o + 5] = height
	_spiral[o + 6] = rise
	_spiral[o + 7] = min_radius
	return _id[i]


## Moves a flying sprite to `at`. Does nothing when the handle is -1 or the sprite is gone.
func move_sprite(handle: int, at: Vector3) -> void:
	if handle < 0:
		return
	var i := _id.find(handle)
	if i >= 0 and i < _n:
		_pos[i] = at


## Moves the sprites on and writes them to the multimesh.
func advance(delta: float) -> void:
	if _mm == null or _n == 0:
		return
	_others = _count_others()
	var i := 0
	while i < _n:
		_age[i] += delta
		var done := _age[i] >= _life[i]
		if _is_spiral[i] == 1:
			done = _step_spiral(i, delta) or done
		else:
			var vel := _vel[i]
			vel *= maxf(1.0 - _drag[i] * delta, 0.0)
			vel.y -= _fall[i] * delta
			_vel[i] = vel
			_pos[i] += vel * delta
		if done:
			_remove(i)
			continue
		i += 1
	_write()


## The material used when none is set. A subclass can use another shader.
func _default_material() -> ShaderMaterial:
	return preload("res://art/materials/skill_sprite.tres")


func _add(kind: int, at: Vector3, vel: Vector3, size: float, life: float, color: Color, drag: float,
		fall: float) -> int:
	if _mm == null or _n >= POOL:
		return -1
	if _n == 0:
		_others = _count_others()
	if _others + _n >= ParticleBudget.limit:
		return -1
	if _n >= _room:
		_grow()
	var i := _n
	_n += 1
	_id[i] = _next_id
	_next_id = _next_id % 0x7ffffff0 + 1
	_kind[i] = kind
	_pos[i] = at
	_vel[i] = vel
	_color[i] = color
	_size[i] = size
	_life[i] = maxf(life, 0.01)
	_age[i] = 0.0
	_seed[i] = randf()
	_drag[i] = drag
	_fall[i] = fall
	_is_spiral[i] = 0
	return i


## Doubles the room (FIRST_ROOM at the first spawn, POOL at most). The reallocated multimesh holds
## undefined data on some renderers (garbage transforms, even NaN, that flash over the screen), so the
## buffer is handed back at once: a spawn after advance() is drawn this frame before _write runs again.
func _grow() -> void:
	_room = mini(maxi(_room * 2, FIRST_ROOM), POOL)
	_id.resize(_room)
	_kind.resize(_room)
	_pos.resize(_room)
	_vel.resize(_room)
	_color.resize(_room)
	_size.resize(_room)
	_life.resize(_room)
	_age.resize(_room)
	_seed.resize(_room)
	_drag.resize(_room)
	_fall.resize(_room)
	_is_spiral.resize(_room)
	_centre.resize(_room)
	_spiral.resize(_room * SPIRAL)
	_anchor.resize(_room)
	_axis.resize(_room)
	_buffer.resize(_room * STRIDE)
	_mm.instance_count = _room
	RenderingServer.multimesh_set_buffer(_mm.get_rid(), _buffer)
	_mm.visible_instance_count = _n


func _count_others() -> int:
	if not is_inside_tree():
		return 0
	return maxi(ParticleBudget.used(get_tree()) - _n, 0)


## Drops sprite i by moving the last one into its place.
func _remove(i: int) -> void:
	var last := _n - 1
	if i != last:
		_id[i] = _id[last]
		_kind[i] = _kind[last]
		_pos[i] = _pos[last]
		_vel[i] = _vel[last]
		_color[i] = _color[last]
		_size[i] = _size[last]
		_life[i] = _life[last]
		_age[i] = _age[last]
		_seed[i] = _seed[last]
		_drag[i] = _drag[last]
		_fall[i] = _fall[last]
		_is_spiral[i] = _is_spiral[last]
		_centre[i] = _centre[last]
		_anchor[i] = _anchor[last]
		_axis[i] = _axis[last]
		for j in SPIRAL:
			_spiral[i * SPIRAL + j] = _spiral[last * SPIRAL + j]
	_id[last] = 0
	_anchor[last] = null
	_n = last


## Fills the buffer of every live sprite and hands it to the multimesh in one call. The transform
## is a plain uniform scale and a position, so the off-diagonal zeros of the buffer are never touched.
func _write() -> void:
	_mm.visible_instance_count = _n
	if _n == 0:
		return
	for i in _n:
		var k := _age[i] / _life[i]
		var kind := _kind[i]
		var s := _size[i]
		if kind == KIND_SPARK:
			s *= 1.0 - 0.5 * k
		elif kind == KIND_FRAGMENT:
			s *= 1.0 - 0.4 * k
		var p := _pos[i]
		var c := _color[i]
		var o := i * STRIDE
		_buffer[o] = s
		_buffer[o + 3] = p.x
		_buffer[o + 5] = s
		_buffer[o + 7] = p.y
		_buffer[o + 10] = s
		_buffer[o + 11] = p.z
		_buffer[o + 12] = c.r
		_buffer[o + 13] = c.g
		_buffer[o + 14] = c.b
		_buffer[o + 15] = c.a
		_buffer[o + 16] = k
		_buffer[o + 17] = _seed[i]
		_buffer[o + 18] = float(kind)
	RenderingServer.multimesh_set_buffer(_mm.get_rid(), _buffer)


## Advances a spiral sprite; true when it has reached its end radius.
func _step_spiral(i: int, delta: float) -> bool:
	var o := i * SPIRAL
	var angle := _spiral[o + 1] + _spiral[o + 2] * delta
	var radial := _spiral[o + 3] + _spiral[o + 4] * delta
	var radius := maxf(_spiral[o] + radial * delta, 0.0)
	var height := _spiral[o + 5] + _spiral[o + 6] * delta
	_spiral[o] = radius
	_spiral[o + 1] = angle
	_spiral[o + 3] = radial
	_spiral[o + 5] = height
	var centre := _centre[i]
	var anchor: Variant = _anchor[i]
	if anchor != null and is_instance_valid(anchor):
		centre += (anchor as Node3D).global_position
	_pos[i] = centre + _axis[i] * Vector3(cos(angle) * radius, height, sin(angle) * radius)
	return radius <= _spiral[o + 7] and radial < 0.0
