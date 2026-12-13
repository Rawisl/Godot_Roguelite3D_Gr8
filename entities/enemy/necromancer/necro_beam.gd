class_name NecroBeam
extends NecroSpell

## A laser from in front of the boss, level with the ground, toward its target: it follows the target
## for aim_time (the windup) with nothing drawn, locks (the boss shows its warning box) for lock_time,
## then shoots. The beam grows from the origin to its full length over extend_time, and its hit area
## grows with it: a target is hit once, when the tip passes it within half the width (plus its body).
## The length runs to where the target stood, kept between min_length and max_length. The shot is a
## glowing cylinder with a burst at its origin (the Hazard pillars' laser shader) that fades out over
## FLASH_TIME once it is whole.

signal fired

const FLASH_TIME := 0.3
## Body radius added to the beam's half width for a target without a better measure.
const BODY_RADIUS := 0.4
## Metres the shot carries past the locked point unless overshoot says otherwise.
const OVERSHOOT := 1.0
## The burst ball at the origin is this many beam widths across at its biggest.
const BURST_WIDTHS := 1.6

var origin_fn: Callable
var aim_fn: Callable
var targets_fn: Callable
var on_hit: Callable
## Called once at the lock with the flat origin, the flat direction and the length.
var on_lock: Callable
var width: float = 1.0
var min_length: float = 0.0
## Metres the beam runs past the target's spot.
var overshoot: float = OVERSHOOT
var max_length: float = 30.0
var aim_time: float = 1.0
var lock_time: float = 0.35
## Seconds the beam takes to grow to its full length.
var extend_time: float = 0.3

var _t: float = 0.0
var _locked: bool = false
var _fired: bool = false
var _shot_t: float = 0.0
var _origin: Vector3 = Vector3.ZERO
var _dir: Vector3 = Vector3.FORWARD
var _length: float = 1.0
var _hit: Dictionary = {}
var _shot: MeshInstance3D
var _burst: MeshInstance3D
var _fire_material: Material


func setup(p_width: float, p_max_length: float, p_aim_time: float, p_lock_time: float,
		fire_material: Material) -> void:
	width = p_width
	max_length = p_max_length
	aim_time = p_aim_time
	lock_time = p_lock_time
	_fire_material = fire_material.duplicate() if fire_material != null else null
	var tube := CylinderMesh.new()
	tube.top_radius = 0.5
	tube.bottom_radius = 0.5
	tube.height = 1.0
	tube.radial_segments = 24
	tube.rings = 1
	_shot = _mesh(tube, _fire_material)
	_shot.visible = false
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	_burst = _mesh(ball, _fire_material)
	_burst.visible = false


func _mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func is_fired() -> bool:
	return _fired


## Full length of the beam: from the origin to the locked point (and a little past it).
func beam_length() -> float:
	return _length


## Length the beam has grown to so far (0 before the shot).
func current_length() -> float:
	if not _fired:
		return 0.0
	return _length * clampf(_shot_t / maxf(0.001, extend_time), 0.0, 1.0)


func tick(delta: float) -> bool:
	_t += delta
	if not _locked:
		var from: Vector3 = origin_fn.call()
		var to: Vector3 = aim_fn.call()
		var d := Vector3(to.x - from.x, 0.0, to.z - from.z)
		if d.length_squared() > 0.0001:
			_dir = d.normalized()
			_length = clampf(d.length() + overshoot, min_length, max_length)
		_origin = from
		if _t >= aim_time:
			_locked = true
			if on_lock.is_valid():
				on_lock.call(Vector3(_origin.x, 0.0, _origin.z), _dir, _length, lock_time)
		return true
	if not _fired:
		if _t < aim_time + lock_time:
			return true
		_fired = true
		_shot.visible = true
		_burst.visible = true
		fired.emit()
	_shot_t += delta
	var reach := current_length()
	_hit_along(reach)
	var fade := clampf(1.0 - (_shot_t - extend_time) / FLASH_TIME, 0.0, 1.0)
	_draw_shot(reach, fade)
	return _shot_t < extend_time + FLASH_TIME


## Hits every target the beam's tip has passed, once each. The hit area is the warning box: a
## rectangle from the origin forward, with no round ends (nothing behind or beside the boss).
func _hit_along(reach: float) -> void:
	for t in targets_fn.call():
		var node := t as Node3D
		if node == null or not is_instance_valid(node) or _hit.has(node.get_instance_id()):
			continue
		if in_box(node.global_position, reach):
			_hit[node.get_instance_id()] = true
			on_hit.call(node)


## True when p lies in the beam's box up to reach: between the origin and the tip along the beam, and
## within half its width (plus a body's radius) across it.
func in_box(p: Vector3, reach: float) -> bool:
	var rel := Vector3(p.x - _origin.x, 0.0, p.z - _origin.z)
	var along := rel.dot(_dir)
	if along < 0.0 or along > reach:
		return false
	return (rel - _dir * along).length() <= width * 0.5 + BODY_RADIUS


## The cylinder lies along the beam (its axis is local Y) from the origin to the tip and thins as it
## fades; the burst ball sits at the origin.
func _draw_shot(reach: float, fade: float) -> void:
	var axis_y := _dir
	var axis_x := axis_y.cross(Vector3.UP).normalized()
	var axis_z := axis_x.cross(axis_y).normalized()
	var w := width * lerpf(0.6, 1.0, fade)
	var length := maxf(0.01, reach)
	_shot.global_transform = Transform3D(Basis(axis_x * w, axis_y * length, axis_z * w), _origin + _dir * length * 0.5)
	var swell := width * BURST_WIDTHS * lerpf(1.0, 0.4, fade)
	_burst.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * swell), _origin)
	if _fire_material is ShaderMaterial:
		(_fire_material as ShaderMaterial).set_shader_parameter(&"fade", fade)
