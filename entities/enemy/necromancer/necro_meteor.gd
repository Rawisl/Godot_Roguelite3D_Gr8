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
var _flying: bool = false
var _start: Vector3 = Vector3.ZERO


func setup(p_radius: float, p_windup: float, p_speed: float, portal_radius: float,
		portal_material: Material, rock_material: Material) -> void:
	radius = p_radius
	windup = p_windup
	speed = p_speed
	add_to_group(&"necro_hitzone")
	var disc := CylinderMesh.new()
	disc.top_radius = portal_radius
	disc.bottom_radius = portal_radius
	disc.height = 0.05
	disc.radial_segments = 40
	_portal = MeshInstance3D.new()
	_portal.mesh = disc
	_portal.material_override = portal_material
	_portal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_portal)
	var sphere := SphereMesh.new()
	sphere.radius = 0.6 * size
	sphere.height = 1.2 * size
	sphere.radial_segments = 16
	sphere.rings = 8
	_rock = MeshInstance3D.new()
	_rock.mesh = sphere
	_rock.material_override = rock_material
	_rock.scale = Vector3.ONE * 0.01
	add_child(_rock)


func is_flying() -> bool:
	return _flying


## The portal stands upright with its face toward point.
func _face(point: Vector3) -> void:
	var to := point - global_position
	if to.length_squared() < 0.0001:
		return
	var dir := to.normalized()
	_portal.global_basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT) * Basis(Vector3.RIGHT, PI * 0.5)


func tick(delta: float) -> bool:
	_t += delta
	if not _flying:
		if aim_fn.is_valid():
			_face(aim_fn.call())
		if _t < windup:
			var k := clampf(_t / maxf(0.01, windup), 0.0, 1.0)
			_portal.scale = Vector3.ONE * lerpf(0.1, 1.0, k)
			return true
		_flying = true
		_start = _rock.global_position
		target = on_launch.call(_start) if on_launch.is_valid() else (aim_fn.call() if aim_fn.is_valid() else global_position)
		_face(target)
	_portal.scale = Vector3.ONE * maxf(0.01, 1.0 - (_t - windup) * 2.0)
	var to := target - _rock.global_position
	var step := speed * delta
	if to.length() <= step:
		on_land.call(target, radius)
		return false
	_rock.global_position += to.normalized() * step
	_rock.scale = Vector3.ONE * clampf(_rock.global_position.distance_to(_start) / maxf(0.01, grow_distance), 0.01, 1.0)
	return true
