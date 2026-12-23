extends RefCounted
## The two-headed bosses' armour breaks, posed here on the KayKit large rig, which has no clip for
## it. Each of the three has its own. A pose says where the torso leans, where each arm points, where
## the ankles stand, how each of the two heads hangs and how what a hand holds is turned. Directions
## are in skeleton space: +Z ahead, +X its left.

const Poses := preload("res://levels/cave/enemies/golem_clips.gd")

const FPS := 30.0
const LENGTH := 2.5
## Seconds into each break at which the armour bursts off.
const BURSTS := {&"jailer": 1.55, &"shield": 1.54, &"priest": 1.79}
## Height of the ankle over the floor in the rest pose.
const ANKLE := 0.29


## The boss's library, holding Break, baked for skeleton as it stands now, in its idle: the breaks
## start and end in that stance, and a held thing's turn is counted from how it is held there.
## necks are the two heads' pivots by their track key, held the sides ("l", "r") whose hand holds
## something.
static func library(skeleton: Skeleton3D, body: Node3D, variant: StringName, necks: Dictionary,
		held: Array) -> AnimationLibrary:
	var stand := _stand(skeleton)
	var slots := {}
	for side: String in held:
		slots[side] = skeleton.get_bone_global_pose(skeleton.find_bone("handslot." + side)).basis.orthonormalized()
	var clips := AnimationLibrary.new()
	clips.add_animation(&"Break", _bake(skeleton, body, _keys(variant, stand), necks, slots))
	return clips


static func _stand(skeleton: Skeleton3D) -> Dictionary:
	var at := func(bone: String) -> Vector3: return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	var hips := skeleton.find_bone("hips")
	var pose := {"hips": (at.call("hips") as Vector3) - skeleton.get_bone_global_rest(hips).origin,
			"pelvis": Vector3.ZERO, "chest": Vector3.ZERO, "head": Vector3.ZERO, "neck_l": Vector3.ZERO,
			"neck_r": Vector3.ZERO, "grip_l": Vector3.ZERO, "grip_r": Vector3.ZERO}
	for side: String in ["l", "r"]:
		var elbow: Vector3 = at.call("lowerarm." + side)
		pose["arm_" + side] = (elbow - (at.call("upperarm." + side) as Vector3)).normalized()
		pose["fore_" + side] = ((at.call("wrist." + side) as Vector3) - elbow).normalized()
		pose["foot_" + side] = at.call("foot." + side)
	return pose


static func _with(base: Dictionary, changes: Dictionary) -> Dictionary:
	var pose := base.duplicate()
	pose.merge(changes, true)
	return pose


## Both arms the same, mirrored: upper and fore are given for the left one.
static func _arms(base: Dictionary, upper: Vector3, fore: Vector3, changes: Dictionary = {}) -> Dictionary:
	var pose := _with(base, {"arm_l": upper, "fore_l": fore, "arm_r": upper * Vector3(-1, 1, 1),
			"fore_r": fore * Vector3(-1, 1, 1)})
	pose.merge(changes, true)
	return pose


static func _keys(variant: StringName, stand: Dictionary) -> Array:
	match variant:
		&"shield":
			return _shield(stand)
		&"priest":
			return _priest(stand)
	return _jailer(stand)


## The jailer: the blow throws its heads apart, it drops to a knee by its planted axe and shakes them,
## hauls its chain arm in across its chest and tears both arms open.
static func _jailer(stand: Dictionary) -> Array:
	var recoil := _with(stand, {"hips": Vector3(0, -0.08, -0.24), "pelvis": Vector3(-6, 10, 0), "chest": Vector3(-24, 18, 0),
			"head": Vector3(-14, 8, 0), "neck_l": Vector3(-14, 10, -28), "neck_r": Vector3(-8, -18, 24),
			"arm_l": Vector3(0.86, 0.14, -0.4), "fore_l": Vector3(0.6, 0.66, -0.36), "arm_r": Vector3(-0.82, -0.08, -0.56),
			"fore_r": Vector3(-0.7, 0.34, -0.62), "grip_r": Vector3(-34, 0, 30), "foot_r": Vector3(-0.46, ANKLE, -0.56)})
	var kneel := _with(stand, {"hips": Vector3(0, -0.52, -0.04), "pelvis": Vector3(14, -8, 0), "chest": Vector3(28, -10, 0),
			"head": Vector3(14, 0, 0), "neck_l": Vector3(30, 0, -14), "neck_r": Vector3(22, 0, 18),
			"arm_r": Vector3(-0.86, -0.44, 0.26), "fore_r": Vector3(-0.32, -0.2, 0.93), "grip_r": Vector3(8, 0, 0),
			"arm_l": Vector3(0.48, -0.87, 0.1), "fore_l": Vector3(0.16, -0.98, 0.12),
			"foot_l": Vector3(0.46, ANKLE, 0.42), "foot_r": Vector3(-0.42, ANKLE, -0.62)})
	var sag := _with(kneel, {"hips": Vector3(0, -0.57, -0.04), "chest": Vector3(34, -10, 0), "neck_l": Vector3(36, 0, -16),
			"neck_r": Vector3(30, 0, 20)})
	# One head shakes it off one way, the other the other.
	var daze_a := _with(sag, {"neck_l": Vector3(14, 34, -8), "neck_r": Vector3(16, -30, 8), "chest": Vector3(30, -4, 0)})
	var daze_b := _with(sag, {"neck_l": Vector3(14, -30, 8), "neck_r": Vector3(16, 34, -8), "chest": Vector3(30, -16, 0)})
	var strain := _with(stand, {"hips": Vector3(0, -0.34, -0.02), "pelvis": Vector3(14, 0, 0), "chest": Vector3(32, 0, 0),
			"head": Vector3(14, 0, 0), "neck_l": Vector3(20, -16, 10), "neck_r": Vector3(20, 16, -10),
			"arm_l": Vector3(0.3, -0.42, 0.86), "fore_l": Vector3(-0.86, 0.14, 0.5), "arm_r": Vector3(-0.74, -0.62, 0.26),
			"fore_r": Vector3(-0.3, -0.6, 0.74), "grip_r": Vector3(50, 0, 30),
			"foot_l": Vector3(0.58, ANKLE, 0.12), "foot_r": Vector3(-0.58, ANKLE, -0.14)})
	var strain_a := _with(strain, {"chest": Vector3(36, 8, 0), "hips": Vector3(0, -0.4, -0.02)})
	var strain_b := _with(strain, {"chest": Vector3(36, -8, 0), "hips": Vector3(0, -0.42, -0.02)})
	var tear := _arms(stand, Vector3(0.97, 0.18, -0.16), Vector3(0.88, 0.47, 0.06), {"hips": Vector3(0, -0.06, 0.06),
			"pelvis": Vector3(-10, 0, 0), "chest": Vector3(-28, 0, 0), "head": Vector3(-14, 0, 0),
			"neck_l": Vector3(-30, 24, -20), "neck_r": Vector3(-30, -24, 20), "grip_r": Vector3(0, 0, 55),
			"foot_l": Vector3(0.66, ANKLE, 0.08), "foot_r": Vector3(-0.66, ANKLE, -0.08)})
	var roar := _with(tear, {"hips": Vector3(0, -0.14, 0.04), "chest": Vector3(-18, 0, 0),
			"neck_l": Vector3(-20, 30, -14), "neck_r": Vector3(-20, -30, 14)})
	var roar_a := _with(roar, {"chest": Vector3(-16, 9, 0), "neck_l": Vector3(-24, 4, -18), "neck_r": Vector3(-12, -36, 8)})
	var roar_b := _with(roar, {"chest": Vector3(-16, -9, 0), "neck_l": Vector3(-12, 36, -8), "neck_r": Vector3(-24, -4, 18)})
	var chop := _with(stand, {"hips": Vector3(0, -0.38, 0.06), "pelvis": Vector3(14, 8, 0), "chest": Vector3(26, 12, 0),
			"head": Vector3(-20, 0, 0), "neck_l": Vector3(-6, 0, -6), "neck_r": Vector3(-6, 0, 6),
			"arm_r": Vector3(-0.42, -0.52, 0.75), "fore_r": Vector3(-0.1, -0.5, 0.86), "grip_r": Vector3(75, 0, 0),
			"arm_l": Vector3(0.86, -0.5, 0.1), "fore_l": Vector3(0.6, -0.5, 0.62),
			"foot_l": Vector3(0.62, ANKLE, 0.34), "foot_r": Vector3(-0.6, ANKLE, -0.26)})
	return [[0.0, stand, Poses.SMOOTH], [0.14, recoil, Poses.SNAP], [0.3, recoil, Poses.SMOOTH], [0.52, kneel, Poses.SNAP],
			[0.68, sag, Poses.SMOOTH], [0.82, daze_a, Poses.SMOOTH], [0.96, daze_b, Poses.SMOOTH], [1.08, sag, Poses.SMOOTH],
			[1.24, strain, Poses.SMOOTH], [1.33, strain_a, Poses.SMOOTH], [1.41, strain_b, Poses.SMOOTH],
			[1.54, tear, Poses.SNAP], [1.66, roar, Poses.SMOOTH], [1.78, roar_a, Poses.SMOOTH], [1.9, roar_b, Poses.SMOOTH],
			[2.04, tear, Poses.SMOOTH], [2.18, chop, Poses.SNAP], [2.3, chop, Poses.SMOOTH], [LENGTH, stand, Poses.SMOOTH]]


## The shield: its guard is knocked wide, it sinks behind the two shields, spreads them and claps
## them together, twice.
static func _shield(stand: Dictionary) -> Array:
	var recoil := _with(stand, {"hips": Vector3(0, -0.06, -0.28), "pelvis": Vector3(-8, 0, 0), "chest": Vector3(-28, 0, 0),
			"head": Vector3(-20, 0, 0), "neck_l": Vector3(-6, 0, -9), "neck_r": Vector3(-6, 0, 9),
			"arm_l": Vector3(0.9, 0.3, -0.3), "fore_l": Vector3(0.68, 0.6, -0.42), "arm_r": Vector3(-0.9, 0.3, -0.3),
			"fore_r": Vector3(-0.68, 0.6, -0.42), "grip_l": Vector3(-20, 70, 0), "grip_r": Vector3(-20, -70, 0),
			"foot_r": Vector3(-0.46, ANKLE, -0.58)})
	var kneel := _arms(stand, Vector3(0.44, -0.48, 0.76), Vector3(-0.1, -0.26, 0.96), {"hips": Vector3(0, -0.52, -0.06),
			"pelvis": Vector3(16, 0, 0), "chest": Vector3(30, 0, 0), "head": Vector3(16, 0, 0),
			"neck_l": Vector3(12, 0, -3), "neck_r": Vector3(12, 0, 3), "grip_l": Vector3(12, -10, 0),
			"grip_r": Vector3(12, 10, 0), "foot_l": Vector3(0.48, ANKLE, 0.4), "foot_r": Vector3(-0.42, ANKLE, -0.62)})
	var sag := _with(kneel, {"hips": Vector3(0, -0.57, -0.06), "chest": Vector3(36, 0, 0), "neck_l": Vector3(16, 0, -4),
			"neck_r": Vector3(16, 0, 4)})
	# Both heads shake it off together.
	var daze_a := _with(sag, {"neck_l": Vector3(8, 9, -3), "neck_r": Vector3(8, 9, 3)})
	var daze_b := _with(sag, {"neck_l": Vector3(8, -9, -3), "neck_r": Vector3(8, -9, 3)})
	var spread := _arms(stand, Vector3(0.98, 0.06, 0.18), Vector3(0.8, 0.18, 0.57), {"hips": Vector3(0, -0.24, -0.1),
			"pelvis": Vector3(-6, 0, 0), "chest": Vector3(-20, 0, 0), "head": Vector3(-6, 0, 0),
			"neck_l": Vector3(-6, 0, -4), "neck_r": Vector3(-6, 0, 4), "grip_l": Vector3(0, -80, 0),
			"grip_r": Vector3(0, 80, 0), "foot_l": Vector3(0.62, ANKLE, 0.1), "foot_r": Vector3(-0.62, ANKLE, -0.12)})
	var poised := _with(spread, {"chest": Vector3(-28, 0, 0), "hips": Vector3(0, -0.18, -0.14)})
	# The two shields meet in front of its breast.
	var clash := _arms(stand, Vector3(0.16, -0.14, 0.98), Vector3(-0.42, 0.06, 0.9), {"hips": Vector3(0, -0.36, 0.08),
			"pelvis": Vector3(10, 0, 0), "chest": Vector3(16, 0, 0), "head": Vector3(-10, 0, 0),
			"neck_l": Vector3(0, 0, -2), "neck_r": Vector3(0, 0, 2), "grip_l": Vector3(0, -86, 0),
			"grip_r": Vector3(0, 86, 0), "foot_l": Vector3(0.62, ANKLE, 0.28), "foot_r": Vector3(-0.62, ANKLE, -0.2)})
	var bounce := _arms(clash, Vector3(0.6, -0.14, 0.79), Vector3(0.02, 0.14, 0.99), {"chest": Vector3(0, 0, 0),
			"neck_l": Vector3(-12, 0, -8), "neck_r": Vector3(-12, 0, 8), "hips": Vector3(0, -0.24, 0.04)})
	var again := _with(clash, {"chest": Vector3(22, 0, 0), "hips": Vector3(0, -0.42, 0.1)})
	var roar := _with(bounce, {"chest": Vector3(-12, 0, 0), "head": Vector3(-20, 0, 0)})
	var roar_a := _with(roar, {"chest": Vector3(-12, 4, 0), "neck_l": Vector3(-14, 6, -8), "neck_r": Vector3(-14, 6, 8)})
	var roar_b := _with(roar, {"chest": Vector3(-12, -4, 0), "neck_l": Vector3(-14, -6, -8), "neck_r": Vector3(-14, -6, 8)})
	return [[0.0, stand, Poses.SMOOTH], [0.14, recoil, Poses.SNAP], [0.32, recoil, Poses.SMOOTH], [0.56, kneel, Poses.SNAP],
			[0.7, sag, Poses.SMOOTH], [0.84, daze_a, Poses.SMOOTH], [0.98, daze_b, Poses.SMOOTH], [1.1, sag, Poses.SMOOTH],
			[1.28, spread, Poses.SMOOTH], [1.37, poised, Poses.SLOW], [1.48, clash, Poses.SNAP], [1.62, bounce, Poses.SMOOTH],
			[1.76, again, Poses.SNAP], [1.9, roar, Poses.SMOOTH], [2.02, roar_a, Poses.SMOOTH], [2.14, roar_b, Poses.SMOOTH],
			[LENGTH, stand, Poses.SMOOTH]]


## The priest: its heads snap back, it hangs on its planted scythe, lifts the scythe high over itself
## and drives the butt into the floor. Its crown spans both heads, so they move less apart.
static func _priest(stand: Dictionary) -> Array:
	var recoil := _with(stand, {"hips": Vector3(0, -0.04, -0.2), "pelvis": Vector3(-10, -10, 0), "chest": Vector3(-30, -16, 0),
			"head": Vector3(-34, -10, 0), "neck_l": Vector3(-6, 0, -5), "neck_r": Vector3(-6, 0, 5),
			"arm_l": Vector3(0.92, 0.2, 0.34), "fore_l": Vector3(0.6, 0.7, 0.38), "arm_r": Vector3(-0.86, -0.16, -0.48),
			"fore_r": Vector3(-0.74, 0.2, -0.64), "grip_r": Vector3(-30, 0, 24), "foot_l": Vector3(0.44, ANKLE, -0.5)})
	# Its weight on the scythe, the other hand to its breast.
	var lean := _with(stand, {"hips": Vector3(0, -0.5, -0.02), "pelvis": Vector3(14, -6, 0), "chest": Vector3(30, -8, -6),
			"head": Vector3(30, -8, -6), "neck_l": Vector3(6, 0, -6), "neck_r": Vector3(6, 0, 6),
			"arm_r": Vector3(-0.84, -0.5, 0.22), "fore_r": Vector3(-0.34, -0.1, 0.93), "grip_r": Vector3(6, 0, -8),
			"arm_l": Vector3(0.44, -0.66, 0.61), "fore_l": Vector3(-0.86, 0.26, 0.44),
			"foot_l": Vector3(0.42, ANKLE, -0.6), "foot_r": Vector3(-0.48, ANKLE, 0.4)})
	var sag := _with(lean, {"hips": Vector3(0, -0.57, -0.02), "chest": Vector3(36, -8, -8), "head": Vector3(38, -8, -8)})
	var breathe := _with(sag, {"hips": Vector3(0, -0.54, -0.02), "chest": Vector3(30, -6, -6), "head": Vector3(30, 0, -6)})
	var wake := _with(breathe, {"head": Vector3(-26, 0, 0), "chest": Vector3(20, -4, -3)})
	var lift := _with(stand, {"hips": Vector3(0, -0.16, -0.02), "chest": Vector3(-6, 0, 0), "head": Vector3(-20, 0, 0),
			"arm_r": Vector3(-0.72, 0.48, 0.5), "fore_r": Vector3(-0.22, 0.93, 0.3), "grip_r": Vector3(0, 0, 0),
			"arm_l": Vector3(0.62, 0.36, 0.7), "fore_l": Vector3(-0.3, 0.86, 0.42),
			"foot_l": Vector3(0.52, ANKLE, 0.02), "foot_r": Vector3(-0.52, ANKLE, 0.04)})
	var high := _with(lift, {"hips": Vector3(0, 0.0, -0.06), "chest": Vector3(-22, 0, 0), "head": Vector3(-34, 0, 0),
			"arm_r": Vector3(-0.78, 0.62, 0.06), "fore_r": Vector3(-0.24, 0.97, -0.06), "grip_r": Vector3(-16, 0, 0),
			"arm_l": Vector3(0.42, 0.9, 0.1), "fore_l": Vector3(-0.3, 0.95, -0.08), "neck_l": Vector3(-8, 6, -6),
			"neck_r": Vector3(-8, -6, 6)})
	var high_a := _with(high, {"chest": Vector3(-24, 5, 0), "arm_r": Vector3(-0.75, 0.66, 0.02)})
	var high_b := _with(high, {"chest": Vector3(-24, -5, 0), "arm_r": Vector3(-0.81, 0.58, 0.04)})
	var strike := _with(stand, {"hips": Vector3(0, -0.4, 0.04), "pelvis": Vector3(12, 0, 0), "chest": Vector3(18, 0, 0),
			"head": Vector3(-30, 0, 0), "arm_r": Vector3(-0.44, -0.42, 0.8), "fore_r": Vector3(-0.08, -0.2, 0.98),
			"grip_r": Vector3(0, 0, 0), "arm_l": Vector3(0.88, 0.44, 0.16), "fore_l": Vector3(0.6, 0.78, 0.18),
			"foot_l": Vector3(0.6, ANKLE, 0.1), "foot_r": Vector3(-0.56, ANKLE, 0.3)})
	var reign := _with(strike, {"hips": Vector3(0, -0.26, 0.0), "chest": Vector3(-14, 0, 0), "head": Vector3(-26, 0, 0),
			"arm_l": Vector3(0.95, 0.28, 0.14), "fore_l": Vector3(0.7, 0.66, 0.26), "neck_l": Vector3(-8, 10, -7),
			"neck_r": Vector3(-8, -10, 7)})
	var reign_a := _with(reign, {"chest": Vector3(-14, 8, 0), "head": Vector3(-26, -14, 0)})
	var reign_b := _with(reign, {"chest": Vector3(-14, -8, 0), "head": Vector3(-26, 14, 0)})
	return [[0.0, stand, Poses.SMOOTH], [0.14, recoil, Poses.SNAP], [0.34, recoil, Poses.SMOOTH], [0.6, lean, Poses.SNAP],
			[0.76, sag, Poses.SMOOTH], [0.94, breathe, Poses.SMOOTH], [1.14, wake, Poses.SMOOTH], [1.34, lift, Poses.SMOOTH],
			[1.52, high, Poses.SMOOTH], [1.58, high_a, Poses.SMOOTH], [1.65, high_b, Poses.SMOOTH],
			[1.76, strike, Poses.SNAP], [1.9, reign, Poses.SMOOTH], [2.04, reign_a, Poses.SMOOTH],
			[2.18, reign_b, Poses.SMOOTH], [LENGTH, stand, Poses.SMOOTH]]


static func _bake(skeleton: Skeleton3D, body: Node3D, keys: Array, necks: Dictionary, slots: Dictionary) -> Animation:
	var animation := Animation.new()
	animation.length = keys[-1][0]
	var path := String(body.get_path_to(skeleton))
	var tracks: Array[int] = []
	for bone in skeleton.get_bone_count():
		var track := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(track, "%s:%s" % [path, skeleton.get_bone_name(bone)])
		tracks.append(track)
	var move := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(move, "%s:hips" % path)
	var heads := {}
	for neck: String in necks:
		heads[neck] = animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(heads[neck], body.get_path_to(necks[neck]))
	var frames := roundi(animation.length * FPS)
	for frame in frames + 1:
		var time := animation.length * frame / frames
		var pose := Poses._sample(keys, time)
		var solved := solve(skeleton, pose, slots)
		for bone in tracks.size():
			animation.rotation_track_insert_key(tracks[bone], time, solved[bone])
		animation.position_track_insert_key(move, time, solved[&"hips"])
		for neck: String in heads:
			animation.rotation_track_insert_key(heads[neck], time, Poses._turn(pose[neck]).get_rotation_quaternion())
	return animation


## Local rotation of every bone, and the hips' position, for one pose.
static func solve(skeleton: Skeleton3D, pose: Dictionary, slots: Dictionary) -> Dictionary:
	var globals: Array[Transform3D] = []
	var result := {}
	for bone in skeleton.get_bone_count():
		var name := skeleton.get_bone_name(bone)
		var parent := skeleton.get_bone_parent(bone)
		var above := globals[parent] if parent >= 0 else Transform3D.IDENTITY
		var rest := skeleton.get_bone_rest(bone)
		var rest_above := skeleton.get_bone_global_rest(parent).basis if parent >= 0 else Basis.IDENTITY
		var global := above * rest
		# How far the parent has turned from rest: a turn given in its frame goes through this.
		var carried := (above.basis * rest_above.inverse()).orthonormalized()
		var side := name.get_slice(".", 1)
		var part := name.get_slice(".", 0)
		match part:
			"hips":
				global.origin += pose["hips"]
				result[&"hips"] = above.affine_inverse() * global.origin
				global.basis = Poses._turn(pose["pelvis"]) * global.basis
			"spine", "chest":
				global.basis = carried * Poses._turn((pose["chest"] as Vector3) * 0.5) * carried.inverse() * global.basis
			"head":
				global.basis = carried * Poses._turn(pose["head"]) * carried.inverse() * global.basis
			"upperarm", "lowerarm":
				var child := skeleton.find_bone("%s.%s" % ["lowerarm" if part == "upperarm" else "wrist", side])
				var key := ("arm_" if part == "upperarm" else "fore_") + side
				var through := Vector3(0.2 if side == "l" else -0.2, -0.35, 0.92)
				global.basis = Poses._aim(global.basis, skeleton.get_bone_rest(child).origin, pose[key], through)
			"wrist":
				# A hand that holds something is turned as the pose turns that thing.
				if slots.has(side):
					var down := skeleton.get_bone_rest(skeleton.find_bone("hand." + side)).basis \
							* skeleton.get_bone_rest(skeleton.find_bone("handslot." + side)).basis
					global.basis = Poses._turn(pose["grip_" + side]) * (slots[side] as Basis) * down.orthonormalized().inverse()
			"upperleg":
				var shin := skeleton.find_bone("lowerleg." + side)
				var knee := _knee(skeleton, side, global.origin, pose["foot_" + side])
				global.basis = Poses._aim(global.basis, skeleton.get_bone_rest(shin).origin, knee - global.origin)
			"lowerleg":
				var foot := skeleton.find_bone("foot." + side)
				global.basis = Poses._aim(global.basis, skeleton.get_bone_rest(foot).origin,
						(pose["foot_" + side] as Vector3) - global.origin)
			"foot":
				# Flat on the floor whatever the leg does.
				global.basis = skeleton.get_bone_global_rest(bone).basis
		globals.append(global)
		result[bone] = (above.basis.inverse() * global.basis).orthonormalized().get_rotation_quaternion()
	return result


## Where the knee goes for the ankle to reach target, bent forward.
static func _knee(skeleton: Skeleton3D, side: String, hip: Vector3, target: Vector3) -> Vector3:
	var thigh := skeleton.get_bone_rest(skeleton.find_bone("lowerleg." + side)).origin.length()
	var shin := skeleton.get_bone_rest(skeleton.find_bone("foot." + side)).origin.length()
	var to := target - hip
	var reach := clampf(to.length(), absf(thigh - shin) + 0.01, thigh + shin - 0.001)
	var along := to.normalized()
	var bend := acos(clampf((thigh * thigh + reach * reach - shin * shin) / (2.0 * thigh * reach), -1.0, 1.0))
	var pole := Vector3(0.0, 0.0, 1.0)
	pole = (pole - along * pole.dot(along)).normalized()
	return hip + (along * cos(bend) + pole * sin(bend)) * thigh
