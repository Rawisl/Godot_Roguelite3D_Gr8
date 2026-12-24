extends Node3D
## The Stinger's jointed tail: one skinned mesh whose joints sway, whip forward when it strikes, coil
## round the body while it rolls, and bend so that the sting lands on a given point (aim).

## Seconds of one whip, and how far each joint opens (back, then forward).
const WHIP_TIME := 0.55
const WHIP_BACK := -0.1
const WHIP_REACH := 0.13
const CURL_SPEED := 3.5
## Lean of the first joint and of each after it while coiled: out behind, then down and under the
## belly, the way the rolling body itself closes.
const COILED := [-1.5, -0.35]
## Length of the sting past the last joint, and how far each joint leans back before a stab.
const STING := 0.5
const DRAWN := 0.07
## The tail stretches for a stab, up to this, until its arch passes CLEARANCE metres over the head.
const STRETCH_MAX := 1.65
const CLEARANCE := 0.55
## Leans while it lies out straight behind the body for a sweep.
const TRAILING := [-1.52, -0.012]
const TRAIL_SPEED := 6.0
## Radians a second the tail turns to its mark: while drawing back, and once it goes for it.
const TURN_SPEED := 10.0
const TURN_SPEED_OUT := 60.0
const HOME_SPEED := 3.0

var _rig := Skeleton3D.new()
var _lengths: PackedFloat32Array
var _angles: PackedFloat32Array
var _time := 0.0
var _whip := -1.0
var _curl := 0.0
var _curl_aim := 0.0
var _aiming := false
var _point := Vector3.ZERO
## -1 drawn back, 0 at rest, 1 with the sting on the point.
var _out := 0.0
var _yaw := 0.0
## A place in the world the arch has to pass over: the top of the head.
var _over := Vector3.INF
var _trail := 0.0
var _trail_aim := 0.0


func build(worn: Resource, paint: Material) -> void:
	transform = worn.tail_at
	_lengths = worn.tail_lengths
	_angles = worn.tail_angles
	# Not "Skeleton3D": the boss looks its own skeleton up by that name.
	_rig.name = "TailRig"
	add_child(_rig)
	var before := 0.0
	for k in _angles.size():
		_rig.add_bone("joint_%d" % k)
		if k > 0:
			_rig.set_bone_parent(k, k - 1)
		var at := Vector3.ZERO if k == 0 else Vector3(0, _lengths[k - 1], 0)
		_rig.set_bone_rest(k, Transform3D(Basis(Vector3.RIGHT, _angles[k] - before), at))
		before = _angles[k]
	_rig.reset_bone_poses()
	var mesh := BossLooks.piece(worn.tail, paint)
	_rig.add_child(mesh)
	mesh.skin = _rig.create_skin_from_rest_transforms()
	mesh.skeleton = ^".."


## The sting stabs over the head.
func whip() -> void:
	_whip = 0.0


## share 0..1: how tightly it lies coiled round a rolling body.
func curl(share: float) -> void:
	_curl_aim = clampf(share, 0.0, 1.0)


## The sting goes for a point in the world; call it every frame. out: -1 drawn back, 1 on the point.
## over: what the tail has to pass above on its way.
func aim(point: Vector3, out: float, over := Vector3.INF) -> void:
	_aiming = true
	_point = point
	_over = over
	_out = clampf(out, -1.0, 1.0)


## The tail goes back to swaying.
func rest() -> void:
	_aiming = false
	_trail_aim = 0.0


## The tail lies out straight behind, for the body to swing round.
func trail() -> void:
	_aiming = false
	_trail_aim = 1.0


## Lean of the first joint, of each one after it and the stretch that put the sting on _point, with the
## arch over _over.
func _solve() -> Vector3:
	var into := global_transform.affine_inverse()
	var to := into * _point
	var way := Vector2(Vector2(to.x, to.z).length(), to.y)
	var length := STING
	for part in _lengths:
		length += part
	var over := Vector2(-1.0, 0.0)
	if _over.is_finite():
		var top := into * _over
		over = Vector2(Vector2(top.x, top.z).dot(Vector2(to.x, to.z).normalized()), top.y + CLEARANCE)
	var stretch := clampf(1.1 * way.length() / length, 1.0, STRETCH_MAX)
	var bent := _bend_to(way, stretch)
	while stretch < STRETCH_MAX and over.x > 0.0 and _height_at(over.x, bent) < over.y:
		stretch = minf(stretch + 0.06, STRETCH_MAX)
		bent = _bend_to(way, stretch)
	return bent


func _bend_to(way: Vector2, stretch: float) -> Vector3:
	var low := 0.0
	var high := TAU / (_angles.size() + 1)
	for i in 12:
		var middle := (low + high) * 0.5
		if _arc(middle).length() * stretch > way.length():
			low = middle
		else:
			high = middle
	var arc := _arc(low)
	return Vector3(atan2(way.x, way.y) - atan2(arc.x, arc.y), low, stretch)


## The highest the bent tail is where it passes ahead of the root by this much.
func _height_at(ahead: float, bent: Vector3) -> float:
	var at := Vector2.ZERO
	var best := -INF
	for k in _angles.size():
		var turn := bent.x + bent.y * k
		var next := at + Vector2(sin(turn), cos(turn)) * (_lengths[k] if k < _lengths.size() else STING) * bent.z
		if (at.x - ahead) * (next.x - ahead) <= 0.0 and at.x != next.x:
			best = maxf(best, lerpf(at.y, next.y, (ahead - at.x) / (next.x - at.x)))
		at = next
	return best


## Where the sting is, ahead and up, when the first joint stands upright and each next one leans by bend.
func _arc(bend: float) -> Vector2:
	var at := Vector2.ZERO
	for k in _angles.size():
		at += Vector2(sin(bend * k), cos(bend * k)) * (_lengths[k] if k < _lengths.size() else STING)
	return at


func _process(delta: float) -> void:
	_time += delta
	_curl = move_toward(_curl, _curl_aim, CURL_SPEED * delta)
	_trail = move_toward(_trail, _trail_aim, TRAIL_SPEED * delta)
	var open := 0.0
	if _whip >= 0.0:
		_whip += delta / WHIP_TIME
		if _whip >= 1.0:
			_whip = -1.0
		else:
			# Draws back a third of the way, then snaps through.
			open = lerpf(0.0, WHIP_BACK, sin(minf(_whip / 0.35, 1.0) * PI * 0.5)) if _whip < 0.35 \
					else lerpf(WHIP_BACK, WHIP_REACH, sin((_whip - 0.35) / 0.65 * PI))
	if _aiming:
		var to := global_transform.affine_inverse() * _point
		_yaw = rotate_toward(_yaw, atan2(to.x, to.z), (TURN_SPEED_OUT if _out > -0.5 else TURN_SPEED) * delta)
	elif _out != 0.0 or _yaw != 0.0:
		_out = move_toward(_out, 0.0, HOME_SPEED * delta)
		_yaw = rotate_toward(_yaw, 0.0, HOME_SPEED * delta)
	_rig.rotation.y = _yaw
	var bent := _solve() if _out > 0.0 else Vector3(0.0, 0.0, 1.0)
	var before := 0.0
	var last := _angles.size() - 1
	for k in _angles.size():
		var up := float(k) / last
		var lean := _angles[k] - before
		before = _angles[k]
		lean += sin(_time * 1.7 - up * 2.4) * 0.022 + open * up
		var side := sin(_time * 1.2 - up * 1.8) * 0.03
		if _curl > 0.0:
			lean = lerpf(lean, COILED[0] if k == 0 else COILED[1], smoothstep(0.0, 1.0, _curl))
			side *= 1.0 - _curl
		if _trail > 0.0:
			lean = lerpf(lean, TRAILING[0] if k == 0 else TRAILING[1], smoothstep(0.0, 1.0, _trail))
			side *= 1.0 - _trail
		if _out < 0.0 and k > 0:
			lean += DRAWN * _out
		elif _out > 0.0:
			lean = lerpf(lean, bent.x if k == 0 else bent.y, _out)
			side *= 1.0 - _out
		if k > 0:
			_rig.set_bone_pose_position(k, Vector3(0.0, _lengths[k - 1] * lerpf(1.0, bent.z, maxf(_out, 0.0)), 0.0))
		_rig.set_bone_pose_rotation(k, Quaternion(Vector3.RIGHT, lean) * Quaternion(Vector3.BACK, side))
