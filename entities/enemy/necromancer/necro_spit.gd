class_name NecroSpit
extends NecroSpell

## The stream of a phantom's spit: purple drops shot out in a cone along forward for a while. No
## damage of its own; the boss hurts once in the cone.

var lifetime: float = 1.0
var _t: float = 0.0
var _particles: CPUParticles3D


func setup(forward: Vector3, reach: float, arc_deg: float, p_lifetime: float, material: Material) -> void:
	lifetime = p_lifetime
	_particles = CPUParticles3D.new()
	var drop := SphereMesh.new()
	drop.radius = 0.12
	drop.height = 0.24
	drop.material = material
	_particles.mesh = drop
	_particles.amount = 90
	_particles.lifetime = 0.45
	_particles.direction = forward.normalized()
	_particles.spread = arc_deg * 0.5
	_particles.initial_velocity_min = reach / 0.45 * 0.8
	_particles.initial_velocity_max = reach / 0.45
	_particles.gravity = Vector3(0.0, -6.0, 0.0)
	_particles.scale_amount_min = 0.6
	_particles.scale_amount_max = 1.4
	_particles.emitting = true
	add_child(_particles)


func tick(delta: float) -> bool:
	_t += delta
	if _t >= lifetime and _particles.emitting:
		_particles.emitting = false
	return _t < lifetime + _particles.lifetime
