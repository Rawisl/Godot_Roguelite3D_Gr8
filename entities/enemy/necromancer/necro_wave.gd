class_name NecroWave
extends NecroSpell

## One shock wave of the last stand: a flat band on the ground that grows from the centre to
## max_radius at speed. Only the band hurts, and only once: on_sweep(from, to) is called each tick
## with the radius covered since the last one until it returns true (the boss deals the damage).

var max_radius: float = 15.0
var speed: float = 10.0
var width: float = 1.5
var radius: float = 0.0
## Called with (from, to) radii each tick; returns true once it hurt someone, then it stops.
var on_sweep: Callable

var _hit: bool = false
var _ring: MeshInstance3D
var _torus: TorusMesh


func setup(p_max_radius: float, p_speed: float, p_width: float, material: Material) -> void:
	max_radius = p_max_radius
	speed = p_speed
	width = p_width
	_torus = TorusMesh.new()
	_torus.rings = 64
	_torus.ring_segments = 6
	_ring = MeshInstance3D.new()
	_ring.mesh = _torus
	_ring.material_override = material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Squashed flat: a band lying on the ground.
	_ring.scale = Vector3(1.0, 0.08, 1.0)
	_ring.position.y = 0.05
	add_child(_ring)
	_shape()


func tick(delta: float) -> bool:
	var from := radius
	radius = minf(max_radius, radius + speed * delta)
	_shape()
	if not _hit and on_sweep.is_valid():
		_hit = bool(on_sweep.call(from, radius))
	return radius < max_radius


## True once it hurt someone.
func has_hit() -> bool:
	return _hit


func _shape() -> void:
	if _torus == null:
		return
	var half := width * 0.5
	# Inner first down to nothing, so the torus never passes through inner >= outer while it changes.
	_torus.inner_radius = 0.01
	_torus.outer_radius = maxf(0.02, radius + half)
	_torus.inner_radius = maxf(0.01, radius - half)
	# Fades over the last quarter of its run.
	_ring.transparency = clampf((radius / maxf(0.01, max_radius) - 0.75) / 0.25, 0.0, 1.0)
