class_name NecroPoisonTrail
extends NecroSpell

## The poison a cloud leaves along its path, as one area: every spot added is a disc, and all the
## discs are one mesh (drawn so overlaps do not darken), with purple smoke rising from each. It hurts like a burn: every tick_interval,
## a commander inside any disc takes one tick, however many discs it stands on. It waits hold_time
## for its cloud, then lasts lifetime after its last spot and fades out over its last FADE_TIME.

const FADE_TIME := 0.5
const LIFT := 0.04
const SEGMENTS := 24

var radius: float = 1.5
var tick_interval: float = 0.5
var lifetime: float = 4.0
## Seconds the cloud still drips for; the lifetime only runs down after them.
var hold_time: float = 0.0
## Returns the commander to test, or null.
var target_fn: Callable
## Called with the commander for each tick it stands in the poison.
var on_tick: Callable

var _spots: PackedVector3Array = PackedVector3Array()
var _left: float = 0.0
var _clock: float = 0.0
var _mesh: MeshInstance3D
var _material: Material
var _smoke_material: Material
var _smokes: Array[CPUParticles3D] = []
var _smoke_on: bool = true
var _puff: SphereMesh
var _puff_fade: Curve
var _verts: PackedVector3Array = PackedVector3Array()
var _uvs: PackedVector2Array = PackedVector2Array()


func setup(p_radius: float, p_tick_interval: float, p_lifetime: float, material: Material, smoke_material: Material = null) -> void:
	CoopMode.repeat(self, &"setup", [p_radius, p_tick_interval, p_lifetime, material, smoke_material])
	_smoke_material = smoke_material
	radius = p_radius
	tick_interval = p_tick_interval
	lifetime = p_lifetime
	_left = lifetime
	_material = material.duplicate() if material != null else null
	_mesh = MeshInstance3D.new()
	_mesh.material_override = _material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	add_to_group(&"necro_pool")


func spot_count() -> int:
	return _spots.size()


## Adds a disc at spot (world position) and keeps the poison for lifetime from now.
func add_spot(spot: Vector3) -> void:
	_spots.append(spot)
	_left = lifetime
	_add_disc(spot)
	_add_smoke(spot)


## Purple smoke puffs rising slowly from the disc at spot.
func _add_smoke(spot: Vector3) -> void:
	if _smoke_material == null:
		return
	_make_puff()
	var smoke := CPUParticles3D.new()
	smoke.mesh = _puff
	smoke.amount = 5
	smoke.lifetime = 1.6
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = radius * 0.7
	smoke.direction = Vector3.UP
	smoke.spread = 15.0
	smoke.initial_velocity_min = 0.4
	smoke.initial_velocity_max = 0.9
	smoke.gravity = Vector3.ZERO
	smoke.scale_amount_min = 0.5
	smoke.scale_amount_max = 1.1
	smoke.scale_amount_curve = _puff_fade
	add_child(smoke)
	smoke.position = to_local(Vector3(spot.x, global_position.y + 0.2, spot.z)) if is_inside_tree() else Vector3.UP * 0.2
	smoke.emitting = true
	_smokes.append(smoke)


## One disc and its smoke at the origin, for the shader warm-up (which builds it out of the tree).
func build_sample() -> void:
	_append_disc(Vector3.ZERO)
	_add_smoke(Vector3.ZERO)


## The puff mesh and its size curve, made once and shared by every spot's smoke.
func _make_puff() -> void:
	if _puff != null:
		return
	_puff = SphereMesh.new()
	_puff.radius = radius * 0.25
	_puff.height = radius * 0.5
	_puff.radial_segments = 8
	_puff.rings = 4
	_puff.material = _smoke_material
	_puff_fade = Curve.new()
	_puff_fade.add_point(Vector2(0.0, 0.3))
	_puff_fade.add_point(Vector2(0.4, 1.0))
	_puff_fade.add_point(Vector2(1.0, 0.0))


## True when p (world) lies inside any disc.
func covers(p: Vector3) -> bool:
	for s in _spots:
		if Vector2(p.x - s.x, p.z - s.z).length() <= radius:
			return true
	return false


func tick(delta: float) -> bool:
	if hold_time > 0.0:
		hold_time -= delta
	else:
		_left -= delta
	if _left <= 0.0:
		return false
	if _smoke_on and _left <= FADE_TIME + 1.6:
		_smoke_on = false
		for smoke in _smokes:
			smoke.emitting = false
	_clock += delta
	if _clock >= tick_interval:
		_clock -= tick_interval
		var cmd: Node3D = target_fn.call() if target_fn.is_valid() else null
		if cmd != null and is_instance_valid(cmd) and covers(cmd.global_position) and on_tick.is_valid():
			on_tick.call(cmd)
	if _material is ShaderMaterial:
		(_material as ShaderMaterial).set_shader_parameter(&"fade", clampf(_left / FADE_TIME, 0.0, 1.0))
	return true


## Adds the disc at s to the one mesh of every disc, flat on the ground around this node.
func _add_disc(s: Vector3) -> void:
	_append_disc(to_local(s))


func _append_disc(c: Vector3) -> void:
	c.y = LIFT
	for i in SEGMENTS:
		var a0 := TAU * float(i) / SEGMENTS
		var a1 := TAU * float(i + 1) / SEGMENTS
		var p0 := c + Vector3(cos(a0), 0.0, sin(a0)) * radius
		var p1 := c + Vector3(cos(a1), 0.0, sin(a1)) * radius
		_verts.append_array([c, p1, p0])
		_uvs.append_array([Vector2(c.x, c.z) * 0.25, Vector2(p1.x, p1.z) * 0.25, Vector2(p0.x, p0.z) * 0.25])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh.mesh = mesh
