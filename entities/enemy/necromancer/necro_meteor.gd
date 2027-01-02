class_name NecroMeteor
extends NecroSpell

## A meteor from a portal: a disc stands upright in the air and opens over the windup, turning to face
## aim_fn's point. At the launch on_launch picks the landing point (and the boss shows its warning ring
## then), and a rock flies straight out of the portal to it, small at first and growing to full size
## over grow_distance so it never pokes through the disc; on_land runs there with the centre and the
## radius.

var radius: float = 2.0
var windup: float = 1.0
var speed: float = 20.0
## Where the portal looks while it opens (the commander now).
var aim_fn: Callable
## Called once at the launch with the rock's start; returns the landing point.
var on_launch: Callable
var on_land: Callable
## Landing point, known from the launch on.
var target: Vector3 = Vector3.ZERO
## Metres the rock flies before it reaches full size.
var grow_distance: float = 2.0

var _t: float = 0.0
var _portal: MeshInstance3D
var _rock: MeshInstance3D
var _trail: CPUParticles3D
var _rim: Array[Node3D] = []
var _flying: bool = false
var _start: Vector3 = Vector3.ZERO


func setup(p_radius: float, p_windup: float, p_speed: float, portal_radius: float,
		portal_material: Material, rock_material: Material) -> void:
	CoopMode.repeat(self, &"setup", [p_radius, p_windup, p_speed, portal_radius, portal_material, rock_material])
	radius = p_radius
	windup = p_windup
	speed = p_speed
	add_to_group(&"necro_hitzone")
	# A swirling hole stood upright, with crystals round its rim.
	_portal = NecroFx.mesh_node(NecroFx.plane(portal_radius * 1.25),
			portal_material.duplicate() if portal_material != null else null)
	add_child(_portal)
	for i in 6:
		var shard := NecroFx.mesh_node(NecroFx.shard(), NecroFx.solid(&"crystal"))
		var angle := TAU * float(i) / 6.0
		var out := Vector3(cos(angle), 0.0, sin(angle))
		shard.position = out * portal_radius * 1.2
		shard.basis = Basis(Quaternion(Vector3.UP, out)) * Basis.from_scale(Vector3.ONE * portal_radius * 0.45)
		_portal.add_child(shard)
		_rim.append(shard)
	_rock = NecroFx.mesh_node(NecroFx.rock(0.66 * size), rock_material)
	_rock.scale = Vector3.ONE * 0.01
	add_child(_rock)
	_trail = NecroFx.particles(NecroFx.chunk(), NecroFx.solid(&"flame"), 36, 0.45, 0.62 * size)
	NecroFx.from_ball(_trail, 0.35 * size, 0.2, 1.2)
	_trail.emitting = false
	add_child(_trail)


func is_flying() -> bool:
	return _flying


## The portal stands upright with its face toward point.
func _face(point: Vector3) -> void:
	var to := point - global_position
	if to.length_squared() < 0.0001:
		return
	var dir := to.normalized()
	_portal.global_basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT) * Basis(Vector3.RIGHT, PI * 0.5)


## Whether the rock waits for the server to say where it is to land.
func launch(to: Vector3) -> void:
	target = to
	windup = _t


func tick(delta: float) -> bool:
	_t += delta
	_portal.rotate_object_local(Vector3.UP, delta * 1.6)
	if not _flying:
		if aim_fn.is_valid():
			_face(aim_fn.call())
		if _t < windup:
			var k := clampf(_t / maxf(0.01, windup), 0.0, 1.0)
			_portal.scale = Vector3.ONE * lerpf(0.1, 1.0, k)
			return true
		_flying = true
		_start = _rock.global_position
		_trail.global_position = _start
		_trail.emitting = true
		if on_launch.is_valid():
			target = on_launch.call(_start)
			CoopMode.repeat(self, &"launch", [target])
		elif target == Vector3.ZERO:
			target = aim_fn.call() if aim_fn.is_valid() else global_position
		_face(target)
	_portal.scale = Vector3.ONE * maxf(0.01, 1.0 - (_t - windup) * 2.0)
	var to := target - _rock.global_position
	var step := speed * delta
	if to.length() <= step:
		if on_land.is_valid():
			on_land.call(target, radius)
		return false
	_rock.global_position += to.normalized() * step
	_rock.scale = Vector3.ONE * clampf(_rock.global_position.distance_to(_start) / maxf(0.01, grow_distance), 0.01, 1.0)
	_rock.rotate_x(delta * 9.0)
	_rock.rotate_z(delta * 6.0)
	_trail.global_position = _rock.global_position
	return true
