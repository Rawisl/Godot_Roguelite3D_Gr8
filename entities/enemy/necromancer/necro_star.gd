class_name NecroStar
extends NecroSpell

## A star of the star rain: it flies at the commander at speed, turning at most turn_rate_deg a
## second. Only once it is inside the star_straight_distance sphere around the commander and heading at
## it does it stop turning and keep its heading. It hurts on
## contact, or fades out over its last star_fade_time and is gone after star_lifetime.

const AIM_HEIGHT := 1.0

var target: Node3D
var data: NecromancerBossData
var on_hit: Callable
var velocity: Vector3 = Vector3.ZERO
var speed: float = 6.0

var _t: float = 0.0
var _straight: bool = false
var _mesh: MeshInstance3D
var _material: ShaderMaterial
var _trail: CPUParticles3D


func setup(p_target: Node3D, p_data: NecromancerBossData, start_dir: Vector3, p_speed: float, material: Material) -> void:
	CoopMode.repeat(self, &"setup", [p_target, p_data, start_dir, p_speed, material])
	target = p_target
	data = p_data
	speed = p_speed
	add_to_group(&"necro_projectile")
	velocity = start_dir.normalized() * speed
	_material = material.duplicate() as ShaderMaterial if material is ShaderMaterial else null
	_mesh = NecroFx.mesh_node(NecroFx.star(), _material if _material != null else material)
	_mesh.scale = Vector3.ONE * 0.62 * size
	add_child(_mesh)
	_trail = NecroFx.particles(NecroFx.chunk(), NecroFx.solid(&"flame"), 12, 0.28, 0.26 * size)
	NecroFx.from_ball(_trail, 0.08 * size, 0.0, 0.3)
	add_child(_trail)


func is_homing() -> bool:
	return not _straight


## 1 while the star is whole, down to 0 over its fade.
func fade() -> float:
	return clampf((data.star_lifetime - _t) / maxf(0.01, data.star_fade_time), 0.0, 1.0)


func tick(delta: float) -> bool:
	_t += delta
	if _t >= data.star_lifetime:
		return false
	var k := fade()
	_mesh.scale = Vector3.ONE * maxf(0.001, k * 0.62 * size)
	_mesh.rotation = Vector3(_t * 5.0, _t * 11.0, 0.0)
	if _material != null:
		_material.set_shader_parameter(&"fade", k)
	_trail.emitting = k >= 1.0
	var valid := target != null and is_instance_valid(target)
	if valid:
		var aim := target.global_position + Vector3.UP * AIM_HEIGHT
		var to_aim := aim - global_position
		var angle := rad_to_deg(velocity.angle_to(to_aim)) if to_aim.length_squared() > 0.0001 else 0.0
		if not _straight and not NecromancerRules.star_homes(to_aim.length(), angle, data):
			_straight = true
		if not _straight:
			var want := (aim - global_position).normalized()
			var cur := velocity.normalized()
			var ang := cur.angle_to(want)
			var max_turn := deg_to_rad(data.star_turn_rate_deg) * delta
			if ang > 0.0001:
				var axis := cur.cross(want)
				if axis.length_squared() < 0.000001:
					axis = Vector3.UP
				cur = cur.rotated(axis.normalized(), minf(ang, max_turn))
			velocity = cur * speed
	global_position += velocity * delta
	if valid and global_position.distance_to(target.global_position + Vector3.UP * AIM_HEIGHT) <= data.star_hit_radius + 0.4:
		on_hit.call(target)
		return false
	return global_position.y > -1.0
