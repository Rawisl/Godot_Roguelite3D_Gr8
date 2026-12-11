class_name NecroBeam
extends NecroSpell

## A laser from in front of the boss to its target: a thin aim line follows the target for aim_time
## (the windup), locks, shows its warning box for lock_time, then fires once along the locked line,
## from the origin to where the target stood. Every target closer to that line than half the width
## (plus its body) is hit once. The staff laser aims at the commander, the big laser at the Fortress.

const AIM_WIDTH_SHARE := 0.15
const FLASH_TIME := 0.3
## Body radius added to the beam's half width for a target without a better measure.
const BODY_RADIUS := 0.4
## Metres the shot carries past the locked point, so a target standing on it is inside.
const OVERSHOOT := 1.0

var origin_fn: Callable
var aim_fn: Callable
var targets_fn: Callable
var on_hit: Callable
## Called once at the lock with the flat origin, the flat direction and the length.
var on_lock: Callable
var width: float = 1.0
var max_length: float = 30.0
var aim_time: float = 1.0
var lock_time: float = 0.35

var _t: float = 0.0
var _locked: bool = false
var _fired: bool = false
var _dir: Vector3 = Vector3.FORWARD
var _length: float = 1.0
var _mesh: MeshInstance3D
var _fire_material: Material


func setup(p_width: float, p_max_length: float, p_aim_time: float, p_lock_time: float,
		aim_material: Material, fire_material: Material) -> void:
	width = p_width
	max_length = p_max_length
	aim_time = p_aim_time
	lock_time = p_lock_time
	_fire_material = fire_material
	var box := BoxMesh.new()
	box.size = Vector3(1, 1, 1)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = box
	_mesh.material_override = aim_material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)


func is_fired() -> bool:
	return _fired


## Length of the beam: from the origin to the locked point (and a little past it).
func beam_length() -> float:
	return _length


func tick(delta: float) -> bool:
	_t += delta
	var from: Vector3 = origin_fn.call()
	if not _locked:
		var to: Vector3 = aim_fn.call()
		var d := to - from
		if d.length_squared() > 0.0001:
			_dir = d.normalized()
			_length = minf(d.length() + OVERSHOOT, max_length)
	if not _locked and _t >= aim_time:
		_locked = true
		if on_lock.is_valid():
			var flat := Vector3(_dir.x, 0.0, _dir.z)
			on_lock.call(Vector3(from.x, 0.0, from.z), flat.normalized() if flat.length_squared() > 0.0001 else Vector3.FORWARD,
					_length * flat.length(), lock_time)
	_draw(from, width * (1.0 if _fired else AIM_WIDTH_SHARE))
	if not _fired and _t >= aim_time + lock_time:
		_fired = true
		_mesh.material_override = _fire_material
		_fire(from)
	return _t < aim_time + lock_time + FLASH_TIME


func _fire(from: Vector3) -> void:
	var to := from + _dir * _length
	for t in targets_fn.call():
		var node := t as Node3D
		if node == null or not is_instance_valid(node):
			continue
		if flat_segment_distance(node.global_position, from, to) <= width * 0.5 + BODY_RADIUS:
			on_hit.call(node)


func _draw(from: Vector3, w: float) -> void:
	if _mesh == null:
		return
	var mid := from + _dir * _length * 0.5
	var basis := Basis.looking_at(_dir, Vector3.UP if absf(_dir.y) < 0.99 else Vector3.RIGHT)
	_mesh.global_transform = Transform3D(basis.scaled(Vector3(w, w, _length)), mid)
