extends RefCounted
## The troll's clips, posed here: the model brings none of its own. A pose names where the torso leans,
## where each arm and the club point (seen from the chest) and where the ankles stand; the legs are
## solved to reach them on every frame, so a planted foot stays planted. In the keyed clips the hips
## lead and the head and free arm trail, and the walk covers exactly the ground the unit does.
## Model space: +Z ahead, +X its left, so its club hand is on -X.

const FPS := 30.0
## Metres a second the walk is built for; the unit paces the clip by how fast it really goes.
const WALK_SPEED := 2.0
## Seconds a stride pair takes, and the share of it each foot is on the ground.
const WALK_CYCLE := 0.86
const STANCE := 0.56
## Seconds each part runs behind the pose's own timing.
const LAG := {
	"hips": -0.05, "pelvis": -0.05, "chest": -0.025, "head": 0.06, "arm_l": 0.06, "fore_l": 0.1,
	"arm_r": 0.0, "fore_r": 0.0, "club": 0.02, "foot_r": -0.03, "foot_l": -0.03,
}

## How a key is reached: SNAP speeds into a blow and LINEAR keeps that speed, both along the arc;
## SMOOTH and SLOW carry through.
enum {SMOOTH, SNAP, SLOW, LINEAR}

const LIMBS := {
	"Arm.R": "arm_r", "Forearm.R": "fore_r", "Club": "club",
	"Arm.L": "arm_l", "Forearm.L": "fore_l",
}
const LEGS := [["Thigh.R", "Shin.R", "Foot.R", "foot_r"], ["Thigh.L", "Shin.L", "Foot.L", "foot_l"]]

## The club over the shoulder, weight on both feet.
const STAND := {
	"hips": Vector3(0, -0.04, 0), "pelvis": Vector3.ZERO, "chest": Vector3(6, 0, 0), "head": Vector3(-4, 0, 0),
	"arm_r": Vector3(-0.78, -0.6, 0.18), "fore_r": Vector3(-0.45, 0.35, 0.82), "club": Vector3(-0.3, 0.7, -0.65),
	"arm_l": Vector3(0.6, -0.78, 0.12), "fore_l": Vector3(0.25, -0.85, 0.45),
	"foot_r": Vector3(-0.46, 0.19, -0.05), "foot_l": Vector3(0.46, 0.19, 0.08),
}

static var _cache: AnimationLibrary


## Stand with the given parts changed.
static func _pose(changes: Dictionary) -> Dictionary:
	var pose := STAND.duplicate()
	pose.merge(changes, true)
	return pose


## The weight going from foot to foot, at phase p (0..1) of a stride pair. The right foot comes
## down at 0, the left at 0.5. stride is how far, in model units, a foot travels while down.
static func _walking(p: float, stride: float) -> Dictionary:
	var twist := cos(TAU * p)
	# 1 over the middle of the right foot's stance, -1 over the left's.
	var over := cos(TAU * (p - STANCE * 0.5))
	var dip := cos(TAU * 2.0 * (p - 0.06))
	var late := cos(TAU * 2.0 * (p - 0.18))
	var swing := cos(TAU * (p - 0.06))
	return _pose({
		"hips": Vector3(-0.1 * over, -0.15 - 0.045 * dip, 0.02),
		"pelvis": Vector3(3.0, 9.0 * twist, 4.0 * over),
		"chest": Vector3(10.0 + 3.0 * cos(TAU * 2.0 * (p - 0.12)), -16.0 * cos(TAU * (p - 0.03)), 2.5 * over),
		"head": Vector3(-9.0 - 3.0 * late, 8.0 * cos(TAU * (p - 0.08)), -3.0 * over),
		"arm_r": Vector3(-0.78, -0.6 + 0.07 * late, 0.18 - 0.1 * swing),
		"fore_r": Vector3(-0.45, 0.35 + 0.06 * late, 0.82),
		"club": Vector3(-0.3, 0.7 + 0.12 * late, -0.65),
		"arm_l": Vector3(0.6, -0.75, 0.45 * swing),
		"fore_l": Vector3(0.26, -0.78 + 0.2 * maxf(swing, 0.0), 0.22 + 0.55 * cos(TAU * (p - 0.12))),
		"foot_r": _foot(-0.44, p, stride),
		"foot_l": _foot(0.44, fposmod(p + 0.5, 1.0), stride),
	})


## Down, it goes back at the pace of the ground; up, it swings forward, leaving and landing at that
## same pace so nothing jerks.
static func _foot(x: float, p: float, stride: float) -> Vector3:
	if p < STANCE:
		return Vector3(x, 0.19, stride * (0.5 - p / STANCE))
	var u := (p - STANCE) / (1.0 - STANCE)
	var pace := -stride / STANCE * (1.0 - STANCE)
	var u2 := u * u
	var u3 := u2 * u
	var z := (2.0 * u3 - 3.0 * u2 + 1.0) * -stride * 0.5 + (u3 - 2.0 * u2 + u) * pace * 0.6 \
			+ (-2.0 * u3 + 3.0 * u2) * stride * 0.5 + (u3 - u2) * pace * 0.6
	return Vector3(x * 1.06, 0.19 + 0.26 * sin(PI * u), z)


## Slow breathing, a look round.
static func _idling(p: float) -> Dictionary:
	var breath := 0.5 - 0.5 * cos(TAU * p * 2.0)
	return _pose({
		"hips": Vector3(0.03 * sin(TAU * p), -0.04 - 0.05 * breath, 0),
		"chest": Vector3(3.0 + 7.0 * breath, 2.0 * sin(TAU * p), 0),
		"head": Vector3(-3.0 - 4.0 * breath, 13.0 * sin(TAU * (p - 0.1)), 0),
		"arm_l": Vector3(0.6 + 0.07 * breath, -0.78, 0.12),
		"club": Vector3(-0.3, 0.7 - 0.08 * breath, -0.65),
	})


static func _clips() -> Dictionary:
	# Overhead: swung up past the shoulder, held, then brought down through the floor ahead.
	var lift := _pose({"hips": Vector3(0, -0.07, -0.05), "chest": Vector3(-8, -16, 0), "head": Vector3(4, 10, 0),
			"arm_r": Vector3(-0.92, 0.3, 0.25), "fore_r": Vector3(-0.4, 0.9, 0.2), "club": Vector3(-0.2, 0.85, -0.5),
			"arm_l": Vector3(0.6, -0.3, 0.75), "fore_l": Vector3(0.2, 0.1, 0.97)})
	var peak := _pose({"hips": Vector3(0, 0.03, -0.14), "pelvis": Vector3(-8, -10, 0), "chest": Vector3(-22, -14, -5),
			"head": Vector3(14, 22, 0), "arm_r": Vector3(-0.75, 0.66, -0.1), "fore_r": Vector3(-0.3, 0.75, -0.6),
			"club": Vector3(0.05, -0.35, -0.94), "arm_l": Vector3(0.45, 0.05, 0.89), "fore_l": Vector3(0.05, 0.45, 0.89),
			"foot_l": Vector3(0.46, 0.19, 0.3)})
	var coil := peak.duplicate()
	coil.merge({"hips": Vector3(0, -0.06, -0.18), "chest": Vector3(-26, -18, -6)}, true)
	var slam := _pose({"hips": Vector3(0, -0.3, 0.2), "pelvis": Vector3(14, 8, 0), "chest": Vector3(30, 14, 4),
			"head": Vector3(-30, -8, 0), "arm_r": Vector3(-0.42, -0.45, 0.79), "fore_r": Vector3(-0.1, -0.5, 0.86),
			"club": Vector3(0.12, 0.45, 0.89), "arm_l": Vector3(0.75, -0.25, -0.6), "fore_l": Vector3(0.6, -0.3, -0.74),
			"foot_r": Vector3(-0.55, 0.19, -0.3), "foot_l": Vector3(0.5, 0.19, 0.45)})
	var over := peak.duplicate()
	over.merge({"hips": Vector3(0, -0.08, 0.02), "pelvis": Vector3(3, -1, 0), "chest": Vector3(2, -2, 0),
			"head": Vector3(-8, 6, 0), "arm_r": Vector3(-0.66, 0.6, 0.45), "fore_r": Vector3(-0.2, 0.75, 0.63),
			"club": Vector3(-0.05, 0.98, 0.15)}, true)
	var sink := slam.duplicate()
	sink.merge({"hips": Vector3(0, -0.36, 0.22), "chest": Vector3(36, 14, 4), "club": Vector3(0.12, 0.58, 0.81)}, true)

	# Backhand: wound far round to its right, then dragged right across the front.
	var draw := _pose({"hips": Vector3(-0.1, -0.16, -0.06), "pelvis": Vector3(0, -16, 0), "chest": Vector3(8, -28, -8),
			"head": Vector3(-4, 46, 0), "arm_r": Vector3(-0.96, 0.0, -0.28), "fore_r": Vector3(-0.85, 0.2, -0.49),
			"club": Vector3(-0.65, 0.3, -0.7), "arm_l": Vector3(0.3, -0.25, 0.92), "fore_l": Vector3(0.0, -0.1, 0.99),
			"foot_l": Vector3(0.46, 0.19, 0.34)})
	var across := _pose({"hips": Vector3(0.04, -0.2, 0.14), "pelvis": Vector3(6, 14, 0), "chest": Vector3(16, 16, 3),
			"head": Vector3(-12, -14, 0), "arm_r": Vector3(-0.55, -0.2, 0.81), "fore_r": Vector3(0.05, -0.18, 0.98),
			"club": Vector3(0.3, 0.22, 0.93), "arm_l": Vector3(0.9, -0.3, -0.3), "fore_l": Vector3(0.78, -0.55, 0.05),
			"foot_r": Vector3(-0.5, 0.19, -0.22), "foot_l": Vector3(0.48, 0.19, 0.42)})
	var follow := across.duplicate()
	follow.merge({"pelvis": Vector3(6, 26, 0), "chest": Vector3(14, 28, 8), "head": Vector3(-10, -34, 0),
			"arm_r": Vector3(0.12, -0.25, 0.96), "fore_r": Vector3(0.7, -0.1, 0.7), "club": Vector3(0.95, 0.2, 0.25)}, true)

	# A short hop and both arms down.
	var rise := _pose({"hips": Vector3(0, 0.22, 0), "chest": Vector3(-20, -8, 0), "head": Vector3(12, 6, 0),
			"arm_r": Vector3(-0.6, 0.78, -0.18), "fore_r": Vector3(-0.15, 0.75, -0.64), "club": Vector3(0, 0.1, -1),
			"arm_l": Vector3(0.6, 0.78, -0.18), "fore_l": Vector3(0.15, 0.95, -0.27),
			"foot_r": Vector3(-0.48, 0.45, -0.12), "foot_l": Vector3(0.48, 0.45, -0.05)})
	var thud := slam.duplicate()
	thud.merge({"hips": Vector3(0, -0.34, 0.14), "pelvis": Vector3(12, 0, 0), "chest": Vector3(32, 4, 0),
			"club": Vector3(0.05, 0.45, 0.89), "arm_l": Vector3(0.42, -0.55, 0.72), "fore_l": Vector3(0.1, -0.75, 0.65),
			"foot_r": Vector3(-0.55, 0.19, -0.1), "foot_l": Vector3(0.55, 0.19, 0.25)}, true)

	var roar := _pose({"hips": Vector3(0, -0.18, -0.08), "pelvis": Vector3(-6, 0, 0), "chest": Vector3(-24, 0, 0),
			"head": Vector3(-20, 0, 0), "arm_r": Vector3(-0.95, 0.1, -0.3), "fore_r": Vector3(-0.6, 0.78, 0.15),
			"club": Vector3(-0.5, 0.85, -0.15), "arm_l": Vector3(0.95, 0.1, -0.3), "fore_l": Vector3(0.6, 0.78, 0.15),
			"foot_r": Vector3(-0.58, 0.19, -0.05), "foot_l": Vector3(0.58, 0.19, 0.12)})
	var roar_shake := roar.duplicate()
	roar_shake.merge({"chest": Vector3(-18, 8, 0), "head": Vector3(-26, -12, 6)}, true)

	var flinch := _pose({"hips": Vector3(0, -0.1, -0.1), "chest": Vector3(-16, 14, 6), "head": Vector3(-18, 8, 10),
			"arm_l": Vector3(0.9, -0.4, 0.2)})

	# Reels, drops to its knees, topples on its face.
	var reel := roar.duplicate()
	reel.merge({"hips": Vector3(0, -0.05, -0.22), "chest": Vector3(-30, 12, 8), "head": Vector3(-28, 10, 0),
			"foot_r": Vector3(-0.5, 0.19, -0.42)}, true)
	var knees := _pose({"hips": Vector3(0, -0.5, -0.06), "pelvis": Vector3(6, 0, 0), "chest": Vector3(12, -6, 0),
			"head": Vector3(24, 0, 8), "arm_r": Vector3(-0.6, -0.8, 0.1), "fore_r": Vector3(-0.3, -0.9, 0.3),
			"club": Vector3(-0.62, 0.15, 0.77), "arm_l": Vector3(0.6, -0.8, 0.1), "fore_l": Vector3(0.3, -0.9, 0.3),
			"foot_r": Vector3(-0.45, 0.16, -0.55), "foot_l": Vector3(0.45, 0.16, -0.5)})
	var down := _pose({"hips": Vector3(0, -0.44, 0.3), "pelvis": Vector3(76, 0, 0), "chest": Vector3(4, -4, 3),
			"head": Vector3(-68, 34, 0), "arm_r": Vector3(-0.75, 0.66, -0.1), "fore_r": Vector3(-0.2, 0.98, -0.05),
			"club": Vector3(-0.45, 0.89, -0.05), "arm_l": Vector3(0.8, 0.55, -0.2), "fore_l": Vector3(0.3, 0.95, -0.1),
			"foot_r": Vector3(-0.5, 0.2, -0.62), "foot_l": Vector3(0.5, 0.2, -0.6)})
	var bounce := down.duplicate()
	bounce.merge({"hips": Vector3(0, -0.36, 0.3), "pelvis": Vector3(70, 0, 0), "head": Vector3(-72, 34, 0)}, true)

	return {
		# name: [[time, pose, ease]...]
		&"Smash": [[0.0, STAND, SMOOTH], [0.34, lift, SMOOTH], [0.56, peak, SLOW], [0.69, coil, SMOOTH],
				[0.77, over, SNAP], [0.84, slam, LINEAR], [1.0, sink, SLOW], [1.15, sink, SMOOTH], [1.6, STAND, SMOOTH]],
		&"Swipe": [[0.0, STAND, SMOOTH], [0.55, draw, SLOW], [0.74, draw, SMOOTH], [0.84, across, SNAP],
				[0.98, follow, SLOW], [1.12, follow, SMOOTH], [1.6, STAND, SMOOTH]],
		&"Pound": [[0.0, STAND, SMOOTH], [0.24, rise, SLOW], [0.32, over, SNAP], [0.38, thud, LINEAR], [0.5, thud, SMOOTH],
				[0.62, STAND, SMOOTH]],
		&"Roar": [[0.0, STAND, SMOOTH], [0.25, roar, SNAP], [0.4, roar_shake, SMOOTH], [0.55, roar, SMOOTH],
				[0.68, roar_shake, SMOOTH], [0.9, STAND, SMOOTH]],
		&"Hit": [[0.0, STAND, SMOOTH], [0.1, flinch, SNAP], [0.45, STAND, SMOOTH]],
		&"Death": [[0.0, STAND, SMOOTH], [0.3, reel, SLOW], [0.8, knees, SNAP], [0.98, knees, SMOOTH],
				[1.35, down, SNAP], [1.5, bounce, SLOW], [1.66, down, SNAP], [2.2, down, SMOOTH]],
	}


## The clips for this skeleton, built once. path is the skeleton as the clips' tracks name it, and
## scale the size the model is drawn at.
static func library(skeleton: Skeleton3D, path: String, scale: float) -> AnimationLibrary:
	if _cache != null:
		return _cache
	_cache = AnimationLibrary.new()
	var stride := WALK_SPEED / scale * WALK_CYCLE * STANCE
	_cache.add_animation(&"Walk", _bake(skeleton, path, WALK_CYCLE, true,
			func(t: float) -> Dictionary: return _walking(fposmod(t / WALK_CYCLE, 1.0), stride)))
	_cache.add_animation(&"Idle", _bake(skeleton, path, 3.6, true,
			func(t: float) -> Dictionary: return _idling(fposmod(t / 3.6, 1.0))))
	var clips := _clips()
	for name: StringName in clips:
		var keys: Array = clips[name]
		_cache.add_animation(name, _bake(skeleton, path, keys[-1][0], false,
				func(t: float) -> Dictionary: return _sample(keys, t)))
	return _cache


## The pose of a keyed clip at time, every part on its own lag.
static func _sample(keys: Array, time: float) -> Dictionary:
	var pose := {}
	for part: String in STAND:
		var t := clampf(time - float(LAG.get(part, 0.0)), 0.0, keys[-1][0])
		var i := 0
		while i < keys.size() - 2 and t > keys[i + 1][0]:
			i += 1
		var t0: float = keys[i][0]
		var t1: float = keys[i + 1][0]
		var u := clampf((t - t0) / (t1 - t0), 0.0, 1.0)
		var a: Vector3 = keys[i][1][part]
		var b: Vector3 = keys[i + 1][1][part]
		var ease: int = keys[i + 1][2]
		if ease == SNAP or ease == LINEAR:
			var v := u * u if ease == SNAP else u
			pose[part] = a.slerp(b, v) if LIMBS.values().has(part) else a.lerp(b, v)
			continue
		var u2 := u * u
		var u3 := u2 * u
		pose[part] = (2.0 * u3 - 3.0 * u2 + 1.0) * a + (u3 - 2.0 * u2 + u) * (t1 - t0) * _slope(keys, i, part) \
				+ (-2.0 * u3 + 3.0 * u2) * b + (u3 - u2) * (t1 - t0) * _slope(keys, i + 1, part)
	return pose


## How fast a part passes through key i: it carries on through, and only stops at the ends, around
## a blow and where it is held.
static func _slope(keys: Array, i: int, part: String) -> Vector3:
	if i == 0 or i == keys.size() - 1 or keys[i][2] == SNAP or keys[i][2] == LINEAR \
			or keys[i + 1][2] == SNAP or keys[i + 1][2] == LINEAR:
		return Vector3.ZERO
	var before: Vector3 = keys[i - 1][1][part]
	var here: Vector3 = keys[i][1][part]
	var after: Vector3 = keys[i + 1][1][part]
	if before.is_equal_approx(here) or here.is_equal_approx(after):
		return Vector3.ZERO
	return (after - before) / (keys[i + 1][0] - keys[i - 1][0])


static func _bake(skeleton: Skeleton3D, path: String, length: float, looping: bool, pose_at: Callable) -> Animation:
	var animation := Animation.new()
	animation.length = length
	animation.loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE
	var tracks: Array[int] = []
	for bone in skeleton.get_bone_count():
		var track := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(track, "%s:%s" % [path, skeleton.get_bone_name(bone)])
		tracks.append(track)
	var move := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(move, "%s:Hips" % path)
	var frames := roundi(length * FPS)
	for frame in frames + 1:
		var time := length * frame / frames
		var solved := solve(skeleton, pose_at.call(time))
		for bone in tracks.size():
			animation.rotation_track_insert_key(tracks[bone], time, solved[bone])
		animation.position_track_insert_key(move, time, solved[&"hips"])
	return animation


static func _turn(degrees: Vector3) -> Basis:
	return Basis.from_euler(degrees * PI / 180.0, EULER_ORDER_YXZ)


## The shortest turn that brings from onto to.
static func _aim(from: Vector3, to: Vector3) -> Basis:
	return Basis(Quaternion(from.normalized(), to.normalized()))


## Local rotation of every bone, and the hips' position, for one pose.
static func solve(skeleton: Skeleton3D, pose: Dictionary) -> Dictionary:
	var globals: Array[Transform3D] = []
	var result := {}
	var chest := Basis.IDENTITY
	var knees := {}
	for bone in skeleton.get_bone_count():
		var name := skeleton.get_bone_name(bone)
		var parent := skeleton.get_bone_parent(bone)
		var above := globals[parent] if parent >= 0 else Transform3D.IDENTITY
		var rest := skeleton.get_bone_rest(bone)
		var global := above * rest
		if name == "Hips":
			global.origin += pose["hips"]
			result[&"hips"] = above.affine_inverse() * global.origin
			global.basis = _turn(pose["pelvis"]) * global.basis
		elif name == "Chest":
			global.basis = _turn(pose["pelvis"]) * _turn(pose["chest"]) * _turn(pose["pelvis"]).inverse() * global.basis
			chest = _turn(pose["pelvis"]) * _turn(pose["chest"])
		elif name == "Head":
			global.basis = chest * _turn(pose["head"]) * chest.inverse() * global.basis
		elif LIMBS.has(name):
			global.basis = _aim(global.basis.y, chest * (pose[LIMBS[name]] as Vector3)) * global.basis
		else:
			for leg: Array in LEGS:
				if name == leg[0]:
					knees[leg[0]] = _knee(skeleton, global.origin, pose[leg[3]], leg)
					global.basis = _aim(global.basis.y, knees[leg[0]] - global.origin) * global.basis
				elif name == leg[1]:
					global.basis = _aim(global.basis.y, (pose[leg[3]] as Vector3) - global.origin) * global.basis
				elif name == leg[2]:
					global.basis = _aim(global.basis.y, Vector3(0.0, -0.2, 1.0)) * global.basis
		globals.append(global)
		result[bone] = (above.basis.inverse() * global.basis).get_rotation_quaternion()
	return result


## Where the knee goes for the ankle to reach target, bent forward.
static func _knee(skeleton: Skeleton3D, hip: Vector3, target: Vector3, leg: Array) -> Vector3:
	var thigh := skeleton.get_bone_rest(skeleton.find_bone(leg[1])).origin.length()
	var shin := skeleton.get_bone_rest(skeleton.find_bone(leg[2])).origin.length()
	var to := target - hip
	var reach := clampf(to.length(), absf(thigh - shin) + 0.01, thigh + shin - 0.001)
	var along := to.normalized()
	var bend := acos(clampf((thigh * thigh + reach * reach - shin * shin) / (2.0 * thigh * reach), -1.0, 1.0))
	var pole := Vector3(0.0, 0.0, 1.0)
	pole = (pole - along * pole.dot(along)).normalized()
	return hip + (along * cos(bend) + pole * sin(bend)) * thigh
