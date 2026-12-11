class_name NecroPoisonTrail
extends NecroSpell

## The poison a cloud leaves along its path, as one area: every spot added is a disc, and all the
## discs are one mesh (drawn so overlaps do not darken), with purple smoke rising from each. It hurts like a burn: every tick_interval,
## a commander inside any disc takes one tick, however many discs it stands on. It lasts lifetime
## after its last spot and fades out over its last FADE_TIME.

const FADE_TIME := 0.5
const LIFT := 0.04
const SEGMENTS := 24

var radius: float = 1.5
var tick_interval: float = 0.5
var lifetime: float = 4.0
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


func setup(p_radius: float, p_tick_interval: float, p_lifetime: float, material: Material, smoke_material: Material = null) -> void:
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
	_rebuild()
	_add_smoke(spot)


## Purple smoke puffs rising slowly from the disc at spot.
func _add_smoke(spot: Vector3) -> void:
	if _smoke_material == null:
		return
	var puff := SphereMesh.new()
	puff.radius = radius * 0.25
	puff.height = radius * 0.5
	puff.material = _smoke_material
	var smoke := CPUParticles3D.new()
	smoke.mesh = puff
	smoke.amount = 6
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
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.3))
	fade.add_point(Vector2(0.4, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	smoke.scale_amount_curve = fade
	add_child(smoke)
	smoke.global_position = Vector3(spot.x, global_position.y + 0.2, spot.z)
	smoke.emitting = true
	_smokes.append(smoke)


## True when p (world) lies inside any disc.
func covers(p: Vector3) -> bool:
	for s in _spots:
		if Vector2(p.x - s.x, p.z - s.z).length() <= radius:
			return true
	return false


func tick(delta: float) -> bool:
	_left -= delta
	if _left <= 0.0:
		return false
	if _left <= FADE_TIME + 1.6:
		for smoke in _smokes:
			smoke.emitting = false
	_clock += delta
	if _clock >= tick_interval:
		_clock -= tick_interval
		var cmd: Node3D = target_fn.call() if target_fn.is_valid() else null
		if cmd != null and is_instance_valid(cmd) and covers(cmd.global_position) and on_tick.is_valid():
			on_tick.call(cmd)
	_mesh.transparency = 1.0 - clampf(_left / FADE_TIME, 0.0, 1.0)
	return true


## One mesh of every disc, flat on the ground around this node.
func _rebuild() -> void:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	for s in _spots:
		var c := to_local(s)
		c.y = LIFT
		for i in SEGMENTS:
			var a0 := TAU * float(i) / SEGMENTS
			var a1 := TAU * float(i + 1) / SEGMENTS
			var p0 := c + Vector3(cos(a0), 0.0, sin(a0)) * radius
			var p1 := c + Vector3(cos(a1), 0.0, sin(a1)) * radius
			verts.append_array([c, p1, p0])
			uvs.append_array([Vector2(c.x, c.z) * 0.25, Vector2(p1.x, p1.z) * 0.25, Vector2(p0.x, p0.z) * 0.25])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	if not verts.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh.mesh = mesh
