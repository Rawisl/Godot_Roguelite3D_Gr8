class_name NecroBeam
extends NecroSpell

## A laser from in front of the boss, level with the ground, toward its target: it follows the target
## for aim_time (the windup) with nothing drawn, locks (the boss shows its warning box) for lock_time,
## then shoots. The beam grows from the origin to its full length over extend_time, and its hit area
## grows with it: a target is hit once, when the tip passes it within half the width (plus its body).
## The length runs to where the target stood, kept between min_length and max_length. While it aims
## and locks an orb gathers at its origin. The shot is a banded beam round a white core with crystals
## winding along it, a rune circle where it leaves and a spinning star at its tip; it fades out over
## FLASH_TIME once it is whole.

signal fired

const FLASH_TIME := 0.3
## Body radius added to the beam's half width for a target without a better measure.
const BODY_RADIUS := 0.4
## Metres the shot carries past the locked point unless overshoot says otherwise.
const OVERSHOOT := 1.0
## The burst ball at the origin is this many beam widths across at its biggest.
const BURST_WIDTHS := 1.6
## Crystals winding round the shot, and turns they make along it.
const COIL_SHARDS := 12
const COIL_TURNS := 2.0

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
var _core: MeshInstance3D
var _muzzle: MeshInstance3D
var _tip: MeshInstance3D
var _coil: Array[MeshInstance3D] = []
var _sparks: CPUParticles3D
var _charge: Node3D
var _charge_shards: Array[MeshInstance3D] = []


func setup(p_width: float, p_max_length: float, p_aim_time: float, p_lock_time: float,
		fire_material: Material) -> void:
	CoopMode.repeat(self, &"setup", [p_width, p_max_length, p_aim_time, p_lock_time, fire_material])
	width = p_width
	max_length = p_max_length
	aim_time = p_aim_time
	lock_time = p_lock_time
	_fire_material = fire_material.duplicate() if fire_material != null else null
	_shot = _mesh(NecroFx.tube(24), _fire_material)
	_shot.visible = false
	_burst = _mesh(NecroFx.ball(12, 6), _fire_material)
	_burst.visible = false
	_build_dressing()


## Everything round the beam itself: looks only, the hit box is the beam's width and length.
func _build_dressing() -> void:
	_core = _mesh(NecroFx.tube(12), NecroFx.energy({&"color_mid": NecroFx.CORE, &"color_edge": NecroFx.LIGHT,
			&"scroll": 7.0, &"tile_v": 5.0, &"alpha_max": 1.0}))
	_core.visible = false
	_muzzle = NecroFx.ground(NecroFx.SIGIL, width * 0.62, {&"spin": 3.0})
	add_child(_muzzle)
	_muzzle.visible = false
	var piece := clampf(width * 0.14, 0.3, 1.1)
	for i in COIL_SHARDS:
		var shard := _mesh(NecroFx.shard(), NecroFx.solid(&"crystal"))
		shard.scale = Vector3.ONE * piece
		shard.visible = false
		_coil.append(shard)
	_tip = _mesh(NecroFx.star(), NecroFx.solid(&"star"))
	_tip.visible = false
	_sparks = NecroFx.particles(NecroFx.chunk(), NecroFx.solid(&"flame"), 16, 0.35, piece * 0.8)
	NecroFx.from_ball(_sparks, width * 0.2, width * 1.0, width * 2.0)
	_sparks.emitting = false
	add_child(_sparks)
	_charge = Node3D.new()
	_charge.visible = false
	add_child(_charge)
	var orb := NecroFx.mesh_node(NecroFx.ball(12, 6), NecroFx.energy({&"tile_u": 4.0, &"scroll": 4.0}))
	orb.name = "Orb"
	_charge.add_child(orb)
	for i in 5:
		var shard := NecroFx.mesh_node(NecroFx.shard(), NecroFx.solid(&"flame"))
		_charge.add_child(shard)
		_charge_shards.append(shard)


## The orb gathering at the origin over the aim and the lock: crystals fall into it, faster and
## faster.
func _draw_charge() -> void:
	var k := clampf(_t / maxf(0.01, aim_time + lock_time), 0.0, 1.0)
	_charge.visible = true
	_charge.global_position = _origin
	var size_now := clampf(width * 0.3, 0.6, 2.4) * (0.25 + 0.75 * k)
	(_charge.get_node(^"Orb") as Node3D).scale = Vector3.ONE * size_now * (1.0 + 0.08 * sin(_t * 30.0))
	for i in _charge_shards.size():
		var fall := fposmod(_t * (1.2 + k * 1.6) + float(i) / _charge_shards.size(), 1.0)
		var angle := TAU * float(i) / _charge_shards.size() + _t * 2.0
		var out := Vector3(cos(angle), sin(angle * 1.7) * 0.5, sin(angle)).normalized()
		var shard := _charge_shards[i]
		shard.position = out * (size_now * 0.5 + (1.0 - fall) * size_now * 1.3)
		shard.basis = Basis(Quaternion(Vector3.UP, out)) * Basis.from_scale(Vector3.ONE * size_now * 0.3 * sin(fall * PI))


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
		_draw_charge()
		if _t >= aim_time:
			_locked = true
			if on_lock.is_valid():
				on_lock.call(Vector3(_origin.x, 0.0, _origin.z), _dir, _length, lock_time)
		return true
	if not _fired:
		if _t < aim_time + lock_time:
			_draw_charge()
			return true
		_fired = true
		_charge.visible = false
		_core.visible = true
		_muzzle.visible = true
		_tip.visible = true
		_sparks.emitting = true
		for shard in _coil:
			shard.visible = true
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
	var core_w := w * 0.42 * (0.9 + 0.1 * sin(_shot_t * 60.0))
	_core.global_transform = Transform3D(Basis(axis_x * core_w, axis_y * length, axis_z * core_w), _origin + _dir * length * 0.5)
	NecroFx.set_param(_core, &"fade", fade)
	# The circle stands across the beam just ahead of the burst.
	_muzzle.global_transform = Transform3D(Basis(axis_x, axis_y, axis_z) * Basis.from_scale(Vector3.ONE * lerpf(0.6, 1.0, fade)),
			_origin + _dir * width * 0.12)
	NecroFx.set_param(_muzzle, &"fade", fade)
	var piece := clampf(width * 0.14, 0.3, 1.1) * fade
	for i in _coil.size():
		var along := fposmod(float(i) / _coil.size() + _shot_t * 1.8, 1.0)
		var angle := along * TAU * COIL_TURNS + _shot_t * 7.0
		var around := (axis_x * cos(angle) + axis_z * sin(angle)) * w * 0.58
		var shown := 1.0 if along * _length <= reach else 0.0
		_coil[i].global_transform = Transform3D(Basis(axis_x, axis_y, axis_z) * Basis.from_scale(Vector3.ONE * maxf(0.001, piece * shown)),
				_origin + _dir * along * _length + around)
	var tip := _origin + _dir * length
	_tip.global_transform = Transform3D(Basis(Vector3.UP, _shot_t * 14.0) * Basis.from_scale(Vector3.ONE * maxf(0.001, width * 0.75 * fade)), tip)
	_sparks.global_position = tip
	_sparks.emitting = fade > 0.5
