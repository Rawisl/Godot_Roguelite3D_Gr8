extends RefCounted
## The ice golem's clips, posed here: the model comes with a rig and no animation. A pose says
## where the torso leans, where each arm points and where the ankles stand; the legs are solved to
## reach them on every frame, so a planted foot stays planted. Directions are in model space:
## +Z ahead, +X its left.

const FPS := 30.0
## Metres a second the walk is built for; the boss paces the clip by how fast it really goes.
const WALK_SPEED := 1.15
const WALK_CYCLE := 1.5
const STANCE := 0.6
const ANKLE := 0.32
## Clip seconds at which each blow lands; the boss times its hits by these.
const SLAM_HIT := 1.3
const SWEEP_HIT := 1.1
const THROW_RELEASE := 1.5
const ERUPT_HITS: Array[float] = [1.4, 2.0, 2.6]
const SLAM_LENGTH := 2.4
const SWEEP_LENGTH := 2.1
const THROW_LENGTH := 2.6
const ERUPT_LENGTH := 3.4
const BREAK_LENGTH := 2.5
## Seconds into each golem's break at which its armour bursts off; the empty variant is the ice golem.
const BREAK_BURST := {&"": 1.42, &"crystal": 1.54, &"abyss": 1.8}
## The lord of the abyss's own clips.
const LASH_HIT := 1.3
const LASH_LENGTH := 2.3
const DIVE_LENGTH := 0.6
const RISE_LENGTH := 1.3
const WAVE_HITS: Array[float] = [1.2, 2.5, 3.8]
const WAVES_LENGTH := 4.8
const ECLIPSE_HIT := 3.2
const ECLIPSE_LENGTH := 4.2

## How a key is reached: SNAP speeds into a blow, LINEAR keeps that speed, SMOOTH and SLOW carry
## through.
enum {SMOOTH, SNAP, SLOW, LINEAR}

## Seconds each part runs behind the pose's own timing, so the mass trails the hips.
const LAG := {"chest": 0.02, "head": 0.07, "arm_l": 0.02, "arm_r": 0.0, "fore_l": 0.06, "fore_r": 0.04,
		"neck_l": 0.08, "neck_r": 0.12}

## Hunched like an ape: the long arms hang forward of the legs.
const STAND := {
	"hips": Vector3(0, -0.1, 0), "pelvis": Vector3(8, 0, 0), "chest": Vector3(18, 0, 0), "head": Vector3(-24, 0, 0),
	"arm_l": Vector3(0.55, -0.82, 0.14), "fore_l": Vector3(0.18, -0.9, 0.4),
	"arm_r": Vector3(-0.55, -0.82, 0.14), "fore_r": Vector3(-0.18, -0.9, 0.4),
	"foot_l": Vector3(0.38, ANKLE, 0.06), "foot_r": Vector3(-0.38, ANKLE, -0.08),
	"fist": Vector3(42, 0, 0), "jaw": Vector3.ZERO,
}
const DIRECTIONS: Array[String] = ["arm_l", "fore_l", "arm_r", "fore_r"]


static func _pose(changes: Dictionary) -> Dictionary:
	var pose := STAND.duplicate()
	pose.merge(changes, true)
	return pose


static func _with(base: Dictionary, changes: Dictionary) -> Dictionary:
	var pose := base.duplicate()
	pose.merge(changes, true)
	return pose


## Both arms the same, mirrored: upper is given for the left one.
static func _arms(upper: Vector3, fore: Vector3, changes: Dictionary = {}) -> Dictionary:
	var pose := _pose({"arm_l": upper, "fore_l": fore, "arm_r": upper * Vector3(-1, 1, 1),
			"fore_r": fore * Vector3(-1, 1, 1)})
	pose.merge(changes, true)
	return pose


static func _walking(p: float, stride: float) -> Dictionary:
	var swing := cos(TAU * (p - 0.05))
	var over := cos(TAU * (p - STANCE * 0.5))
	var dip := cos(TAU * 2.0 * (p - 0.06))
	return _pose({
		"hips": Vector3(-0.08 * over, -0.17 - 0.05 * dip, 0.02),
		"pelvis": Vector3(10.0, 8.0 * cos(TAU * p), 5.0 * over),
		"chest": Vector3(22.0 + 4.0 * cos(TAU * 2.0 * (p - 0.14)), -13.0 * swing, 4.0 * over),
		"head": Vector3(-30.0, 8.0 * swing, -4.0 * over),
		# Each arm goes with the leg of the other side.
		"arm_l": Vector3(0.55, -0.78, 0.14 + 0.5 * swing),
		"fore_l": Vector3(0.18, -0.85, 0.4 + 0.45 * swing),
		"arm_r": Vector3(-0.55, -0.78, 0.14 - 0.5 * swing),
		"fore_r": Vector3(-0.18, -0.85, 0.4 - 0.45 * swing),
		"foot_r": _foot(-0.38, p, stride),
		"foot_l": _foot(0.38, fposmod(p + 0.5, 1.0), stride),
	})


## Down, a foot goes back at the pace of the ground; up, it swings forward.
static func _foot(x: float, p: float, stride: float) -> Vector3:
	if p < STANCE:
		return Vector3(x, ANKLE, stride * (0.5 - p / STANCE))
	var u := (p - STANCE) / (1.0 - STANCE)
	return Vector3(x * 1.05, ANKLE + 0.22 * sin(PI * u), stride * (smoothstep(0.0, 1.0, u) - 0.5))


static func _idling(p: float) -> Dictionary:
	var breath := 0.5 - 0.5 * cos(TAU * p * 2.0)
	return _pose({
		"hips": Vector3(0.02 * sin(TAU * p), -0.1 - 0.04 * breath, 0),
		"chest": Vector3(15.0 + 7.0 * breath, 2.0 * sin(TAU * p), 0),
		"head": Vector3(-22.0 - 5.0 * breath, 16.0 * sin(TAU * (p - 0.1)), 0),
		"arm_l": Vector3(0.55 + 0.07 * breath, -0.82, 0.14), "arm_r": Vector3(-0.55 - 0.07 * breath, -0.82, 0.14),
		"jaw": Vector3(5.0 * breath, 0, 0),
	})


static func _clips() -> Dictionary:
	var raise := _arms(Vector3(0.45, 0.85, 0.28), Vector3(-0.05, 0.99, -0.1), {"hips": Vector3(0, -0.06, -0.1),
			"pelvis": Vector3(-4, 0, 0), "chest": Vector3(-10, 0, 0), "head": Vector3(8, 0, 0), "jaw": Vector3(18, 0, 0)})
	var peak := _arms(Vector3(0.36, 0.88, -0.3), Vector3(-0.18, 0.55, -0.82), {"hips": Vector3(0, 0.0, -0.16),
			"pelvis": Vector3(-8, 0, 0), "chest": Vector3(-24, 0, 0), "head": Vector3(14, 0, 0), "jaw": Vector3(30, 0, 0)})
	var over := _arms(Vector3(0.3, 0.45, 0.84), Vector3(0.0, 0.35, 0.94), {"hips": Vector3(0, -0.14, 0.02),
			"chest": Vector3(6, 0, 0)})
	var slam := _arms(Vector3(0.22, -0.86, 0.46), Vector3(-0.04, -0.92, 0.39), {"hips": Vector3(0, -0.52, 0.12),
			"pelvis": Vector3(24, 0, 0), "chest": Vector3(40, 0, 0), "head": Vector3(-48, 0, 0),
			"foot_l": Vector3(0.5, ANKLE, 0.34), "foot_r": Vector3(-0.5, ANKLE, -0.24), "fist": Vector3(75, 0, 0)})
	var sink := _with(slam, {"hips": Vector3(0, -0.57, 0.14), "chest": Vector3(45, 0, 0), "head": Vector3(-52, 0, 0)})

	# Wound back on its right, dragged across the front.
	var draw := _pose({"hips": Vector3(-0.1, -0.26, -0.08), "pelvis": Vector3(8, -18, 0), "chest": Vector3(16, -34, -8),
			"head": Vector3(-20, 46, 0), "arm_r": Vector3(-0.85, 0.12, -0.5), "fore_r": Vector3(-0.62, 0.18, -0.76),
			"arm_l": Vector3(0.35, -0.3, 0.89), "fore_l": Vector3(0.05, -0.1, 0.99),
			"foot_l": Vector3(0.44, ANKLE, 0.34), "jaw": Vector3(16, 0, 0)})
	var across := _pose({"hips": Vector3(0.04, -0.3, 0.12), "pelvis": Vector3(14, 14, 0), "chest": Vector3(22, 18, 4),
			"head": Vector3(-28, -14, 0), "arm_r": Vector3(-0.3, -0.3, 0.9), "fore_r": Vector3(0.3, -0.3, 0.9),
			"arm_l": Vector3(0.9, -0.35, -0.28), "fore_l": Vector3(0.75, -0.6, 0.0),
			"foot_r": Vector3(-0.46, ANKLE, -0.18), "foot_l": Vector3(0.44, ANKLE, 0.4), "jaw": Vector3(24, 0, 0)})
	var follow := _with(across, {"pelvis": Vector3(14, 26, 0), "chest": Vector3(20, 36, 8), "head": Vector3(-24, -34, 0),
			"arm_r": Vector3(0.34, -0.4, 0.85), "fore_r": Vector3(0.86, -0.3, 0.4)})

	# Both hands into the floor, the ice torn up over its head and heaved.
	var grab := _arms(Vector3(0.2, -0.72, 0.66), Vector3(-0.12, -0.82, 0.56), {"hips": Vector3(0, -0.46, 0.0),
			"pelvis": Vector3(22, 0, 0), "chest": Vector3(36, 0, 0), "head": Vector3(-38, 0, 0), "fist": Vector3(20, 0, 0),
			"foot_l": Vector3(0.48, ANKLE, 0.2), "foot_r": Vector3(-0.48, ANKLE, -0.16)})
	var heft := _arms(Vector3(0.36, 0.86, 0.34), Vector3(-0.16, 0.98, -0.05), {"hips": Vector3(0, -0.14, -0.06),
			"pelvis": Vector3(0, 0, 0), "chest": Vector3(-12, 0, 0), "head": Vector3(2, 0, 0)})
	var cock := _arms(Vector3(0.34, 0.76, -0.55), Vector3(-0.16, 0.66, -0.73), {"hips": Vector3(0, -0.12, -0.18),
			"pelvis": Vector3(-8, 0, 0), "chest": Vector3(-26, 0, 0), "head": Vector3(14, 0, 0), "jaw": Vector3(30, 0, 0),
			"foot_l": Vector3(0.44, ANKLE, 0.36)})
	var hurl := _arms(Vector3(0.28, 0.2, 0.94), Vector3(0.02, 0.05, 1.0), {"hips": Vector3(0, -0.24, 0.16),
			"pelvis": Vector3(16, 0, 0), "chest": Vector3(28, 0, 0), "head": Vector3(-30, 0, 0), "fist": Vector3(5, 0, 0),
			"foot_l": Vector3(0.44, ANKLE, 0.42), "foot_r": Vector3(-0.44, ANKLE, -0.22)})
	var spent := _with(hurl, {"chest": Vector3(40, 0, 0), "arm_l": Vector3(0.35, -0.55, 0.75),
			"arm_r": Vector3(-0.35, -0.55, 0.75), "fore_l": Vector3(0.1, -0.7, 0.7), "fore_r": Vector3(-0.1, -0.7, 0.7)})

	# The gather before a blow, the jolt after it, and the push back up.
	var gather := _arms(Vector3(0.6, -0.74, -0.3), Vector3(0.22, -0.92, -0.06), {"hips": Vector3(0, -0.34, -0.08),
			"pelvis": Vector3(14, 0, 0), "chest": Vector3(30, 0, 0), "head": Vector3(-30, 0, 0)})
	var step := _with(raise, {"hips": Vector3(0, -0.12, 0.0), "foot_l": Vector3(0.46, ANKLE + 0.3, 0.24)})
	var strain := _with(peak, {"chest": Vector3(-28, 3, 0), "head": Vector3(18, -3, 0), "hips": Vector3(0, 0.03, -0.18),
			"foot_l": Vector3(0.48, ANKLE, 0.32)})
	var rebound := _with(slam, {"hips": Vector3(0, -0.36, 0.1), "chest": Vector3(28, 0, 0), "head": Vector3(-36, 0, 0),
			"arm_l": Vector3(0.3, -0.7, 0.65), "arm_r": Vector3(-0.3, -0.7, 0.65)})
	var rise := _with(slam, {"hips": Vector3(0, -0.28, 0.04), "pelvis": Vector3(12, 0, 0), "chest": Vector3(24, 6, 0),
			"head": Vector3(-30, -8, 0), "arm_l": Vector3(0.55, -0.82, 0.3), "arm_r": Vector3(-0.55, -0.82, 0.3),
			"fist": Vector3(50, 0, 0)})

	var coil := _with(draw, {"hips": Vector3(-0.14, -0.32, -0.12), "chest": Vector3(18, -44, -10),
			"head": Vector3(-20, 56, 0), "arm_r": Vector3(-0.8, 0.24, -0.66), "foot_l": Vector3(0.46, ANKLE + 0.26, 0.4)})
	var carry_on := _with(follow, {"hips": Vector3(0.14, -0.34, 0.14), "pelvis": Vector3(14, 36, 0),
			"chest": Vector3(22, 46, 10), "head": Vector3(-24, -46, 0), "arm_r": Vector3(0.8, -0.35, 0.48),
			"fore_r": Vector3(0.95, -0.1, -0.2), "arm_l": Vector3(0.8, -0.3, -0.52)})
	var unwind := _pose({"hips": Vector3(0.04, -0.2, 0.04), "pelvis": Vector3(9, 10, 0), "chest": Vector3(20, 14, 3),
			"head": Vector3(-24, -10, 0)})

	# The boulder's weight: it hangs low, comes up slowly and drives the knees down once it is up.
	var wrench := _with(grab, {"hips": Vector3(0, -0.52, -0.06), "chest": Vector3(30, 4, 0), "head": Vector3(-30, -5, 0),
			"jaw": Vector3(20, 0, 0)})
	var haul := _arms(Vector3(0.3, -0.38, 0.88), Vector3(-0.2, 0.12, 0.97), {"hips": Vector3(0, -0.4, -0.08),
			"pelvis": Vector3(8, 0, 0), "chest": Vector3(12, 0, 0), "head": Vector3(-22, 0, 0),
			"foot_l": Vector3(0.48, ANKLE, 0.2), "foot_r": Vector3(-0.48, ANKLE, -0.16)})
	var buckle := _with(heft, {"hips": Vector3(0, -0.34, -0.08), "chest": Vector3(-8, 0, 0), "head": Vector3(-4, 0, 0),
			"foot_l": Vector3(0.46, ANKLE + 0.28, 0.3), "jaw": Vector3(22, 0, 0)})
	var lunge := _with(spent, {"hips": Vector3(0, -0.46, 0.26), "pelvis": Vector3(26, 0, 0), "chest": Vector3(46, 0, 0),
			"head": Vector3(-46, 0, 0), "arm_l": Vector3(0.3, -0.75, 0.58), "arm_r": Vector3(-0.3, -0.75, 0.58),
			"foot_l": Vector3(0.46, ANKLE, 0.56)})

	var roar := _arms(Vector3(0.93, 0.24, -0.27), Vector3(0.52, 0.85, 0.08), {"hips": Vector3(0, -0.22, -0.08),
			"pelvis": Vector3(-6, 0, 0), "chest": Vector3(-20, 0, 0), "head": Vector3(-20, 0, 0), "jaw": Vector3(38, 0, 0),
			"foot_l": Vector3(0.52, ANKLE, 0.1), "foot_r": Vector3(-0.52, ANKLE, -0.06)})
	var shake := _with(roar, {"chest": Vector3(-14, 9, 0), "head": Vector3(-26, -14, 6)})
	var lift := _with(slam, {"hips": Vector3(0, -0.2, 0.0), "pelvis": Vector3(4, 0, 0), "chest": Vector3(0, 0, 0),
			"head": Vector3(-8, 0, 0), "arm_l": Vector3(0.45, 0.5, 0.74), "fore_l": Vector3(0.0, 0.85, 0.52),
			"arm_r": Vector3(-0.45, 0.5, 0.74), "fore_r": Vector3(0.0, 0.85, 0.52), "jaw": Vector3(30, 0, 0)})
	var pound := _with(slam, {"jaw": Vector3(36, 0, 0)})

	var flinch := _pose({"chest": Vector3(2, 14, 8), "head": Vector3(-34, 10, 12), "arm_l": Vector3(0.82, -0.5, 0.2),
			"jaw": Vector3(14, 0, 0)})
	var reel := _with(roar, {"hips": Vector3(0, -0.1, -0.24), "chest": Vector3(-30, 14, 9), "head": Vector3(-30, 12, 0),
			"foot_r": Vector3(-0.46, ANKLE, -0.42)})
	var knees := _arms(Vector3(0.62, -0.78, 0.1), Vector3(0.3, -0.92, 0.26), {"hips": Vector3(0, -0.62, -0.08),
			"pelvis": Vector3(14, 0, 0), "chest": Vector3(20, -6, 0), "head": Vector3(6, 0, 10), "fist": Vector3(10, 0, 0),
			"foot_l": Vector3(0.4, 0.26, -0.5), "foot_r": Vector3(-0.4, 0.26, -0.55)})
	var prone := _arms(Vector3(0.8, -0.1, 0.59), Vector3(0.35, -0.2, 0.92), {"hips": Vector3(0, -0.92, 0.3),
			"pelvis": Vector3(76, 0, 0), "chest": Vector3(8, -4, 3), "head": Vector3(-60, 30, 0), "jaw": Vector3(24, 0, 0),
			"foot_l": Vector3(0.5, 0.24, -0.8), "foot_r": Vector3(-0.5, 0.24, -0.84)})
	var bounce := _with(prone, {"hips": Vector3(0, -0.84, 0.3), "pelvis": Vector3(70, 0, 0)})
	var slumped := _with(knees, {"head": Vector3(24, 0, 14), "chest": Vector3(34, -8, 0)})
	var sway := _with(slumped, {"head": Vector3(14, 12, -10), "chest": Vector3(28, 8, 0)})

	return {
		# name: [[time, pose, ease]...]
		&"Slam": [[0.0, STAND, SMOOTH], [0.22, gather, SMOOTH], [0.62, step, SMOOTH], [0.94, peak, SLOW],
				[1.12, strain, SMOOTH], [1.2, over, SNAP], [SLAM_HIT, slam, LINEAR], [1.37, sink, SLOW],
				[1.5, rebound, SMOOTH], [1.64, sink, SNAP], [1.9, sink, SMOOTH], [2.14, rise, SMOOTH],
				[SLAM_LENGTH, STAND, SMOOTH]],
		&"Sweep": [[0.0, STAND, SMOOTH], [0.2, gather, SMOOTH], [0.62, draw, SLOW], [0.93, coil, SMOOTH],
				[SWEEP_HIT, across, SNAP], [1.19, follow, LINEAR], [1.34, carry_on, SLOW], [1.52, follow, SMOOTH],
				[1.78, unwind, SMOOTH], [SWEEP_LENGTH, STAND, SMOOTH]],
		&"Throw": [[0.0, STAND, SMOOTH], [0.3, grab, SNAP], [0.56, wrench, SMOOTH], [0.82, haul, SMOOTH],
				[1.06, heft, SMOOTH], [1.18, buckle, SMOOTH], [1.36, cock, SLOW], [THROW_RELEASE, hurl, SNAP],
				[1.64, lunge, SLOW], [1.96, spent, SMOOTH], [2.26, rise, SMOOTH], [THROW_LENGTH, STAND, SMOOTH]],
		&"Erupt": [[0.0, STAND, SMOOTH], [0.35, roar, SNAP], [0.65, shake, SMOOTH], [1.1, raise, SMOOTH],
				[1.28, peak, SLOW], [ERUPT_HITS[0], pound, SNAP], [1.62, pound, SMOOTH], [1.86, lift, SMOOTH],
				[ERUPT_HITS[1], pound, SNAP], [2.22, pound, SMOOTH], [2.46, lift, SMOOTH], [ERUPT_HITS[2], pound, SNAP],
				[2.95, sink, SMOOTH], [ERUPT_LENGTH, STAND, SMOOTH]],
		&"Break": _break_keys(&""),
		&"Hit": [[0.0, STAND, SMOOTH], [0.1, flinch, SNAP], [0.45, STAND, SMOOTH]],
		&"Death": [[0.0, STAND, SMOOTH], [0.35, reel, SLOW], [0.95, knees, SNAP], [1.25, slumped, SMOOTH],
				[1.72, prone, SNAP], [1.9, bounce, SLOW], [2.08, prone, SNAP], [2.6, prone, SMOOTH]],
		&"Stun": [[0.0, slumped, SMOOTH], [0.8, sway, SMOOTH], [1.6, slumped, SMOOTH]],
	}


## The keys of a golem's armour break. All three stagger, go down, gather and burst, each its own way:
## the ice golem drops on a fist and comes up beating its chest, the crystal one curls round what is
## growing in it and throws itself open, the lord of the abyss kneels, looks up and calls the dark down.
static func _break_keys(variant: StringName) -> Array:
	match variant:
		&"crystal":
			return _crystal_break()
		&"abyss":
			return _abyss_break()
	return _ice_break()


static func _ice_break() -> Array:
	var recoil := _pose({"hips": Vector3(0.04, -0.08, -0.26), "pelvis": Vector3(-6, 14, 0), "chest": Vector3(-30, 24, 10),
			"head": Vector3(-44, 18, 8), "arm_l": Vector3(0.92, 0.12, -0.38), "fore_l": Vector3(0.72, 0.5, -0.48),
			"arm_r": Vector3(-0.5, -0.45, 0.74), "fore_r": Vector3(0.1, -0.2, 0.97), "jaw": Vector3(32, 0, 0),
			"foot_r": Vector3(-0.46, ANKLE, -0.5), "fist": Vector3(10, 0, 0)})
	# Down on the right knee, that fist in the floor, the other hand at its breast.
	var drop := _pose({"hips": Vector3(-0.04, -0.66, -0.04), "pelvis": Vector3(20, -6, 0), "chest": Vector3(36, -10, -4),
			"head": Vector3(22, -8, 6), "arm_r": Vector3(-0.3, -0.84, 0.45), "fore_r": Vector3(-0.04, -0.98, 0.2),
			"arm_l": Vector3(0.55, -0.66, 0.52), "fore_l": Vector3(-0.82, 0.14, 0.55), "jaw": Vector3(16, 0, 0),
			"foot_l": Vector3(0.46, ANKLE, 0.42), "foot_r": Vector3(-0.42, 0.26, -0.58), "fist": Vector3(70, 0, 0)})
	var sag := _with(drop, {"hips": Vector3(-0.04, -0.71, -0.04), "chest": Vector3(42, -10, -4), "head": Vector3(30, -6, 8)})
	var strain_a := _with(sag, {"chest": Vector3(38, -2, -2), "head": Vector3(22, 6, 0), "hips": Vector3(-0.02, -0.68, -0.04)})
	var strain_b := _with(sag, {"chest": Vector3(40, -18, -6), "head": Vector3(24, -18, 8), "hips": Vector3(-0.06, -0.69, -0.04)})
	# Folded tight over its own arms before it opens.
	var coil := _arms(Vector3(0.36, -0.62, 0.7), Vector3(-0.84, 0.14, 0.52), {"hips": Vector3(0, -0.56, -0.06),
			"pelvis": Vector3(20, 0, 0), "chest": Vector3(48, 0, 0), "head": Vector3(14, 0, 0), "fist": Vector3(85, 0, 0),
			"foot_l": Vector3(0.54, ANKLE, 0.14), "foot_r": Vector3(-0.54, ANKLE, -0.14)})
	var tight := _with(coil, {"hips": Vector3(0, -0.62, -0.08), "chest": Vector3(54, 0, 0), "head": Vector3(20, 0, 0)})
	var burst := _arms(Vector3(0.93, 0.18, -0.32), Vector3(0.7, 0.68, -0.2), {"hips": Vector3(0, -0.04, -0.04),
			"pelvis": Vector3(-12, 0, 0), "chest": Vector3(-34, 0, 0), "head": Vector3(-42, 0, 0), "jaw": Vector3(46, 0, 0),
			"fist": Vector3(15, 0, 0), "foot_l": Vector3(0.64, ANKLE, 0.12), "foot_r": Vector3(-0.64, ANKLE, -0.1)})
	var roar := _with(burst, {"hips": Vector3(0, -0.2, -0.02), "chest": Vector3(-22, 0, 0), "head": Vector3(-28, 0, 0)})
	var roar_a := _with(roar, {"chest": Vector3(-18, 10, 0), "head": Vector3(-30, -16, 6)})
	var roar_b := _with(roar, {"chest": Vector3(-18, -10, 0), "head": Vector3(-30, 16, -6)})
	# It beats its chest, one fist then the other.
	var open := Vector3(0.86, -0.06, 0.5)
	var up := Vector3(0.35, 0.82, 0.45)
	var strike := Vector3(0.5, -0.42, 0.76)
	var inward := Vector3(-0.94, 0.3, -0.16)
	var beat_l := _with(roar, {"chest": Vector3(-10, -12, 0), "head": Vector3(-22, 8, 0), "arm_l": strike, "fore_l": inward,
			"arm_r": open * Vector3(-1, 1, 1), "fore_r": up * Vector3(-1, 1, 1), "fist": Vector3(85, 0, 0)})
	var beat_r := _with(roar, {"chest": Vector3(-10, 12, 0), "head": Vector3(-22, -8, 0), "arm_l": open, "fore_l": up,
			"arm_r": strike * Vector3(-1, 1, 1), "fore_r": inward * Vector3(-1, 1, 1), "fist": Vector3(85, 0, 0)})
	return [[0.0, STAND, SMOOTH], [0.14, recoil, SNAP], [0.3, recoil, SMOOTH], [0.5, drop, SNAP], [0.66, sag, SMOOTH],
			[0.78, strain_a, SMOOTH], [0.9, strain_b, SMOOTH], [1.02, strain_a, SMOOTH], [1.16, coil, SMOOTH],
			[1.28, tight, SLOW], [1.4, burst, SNAP], [1.52, roar, SMOOTH], [1.62, roar_a, SMOOTH], [1.72, roar_b, SMOOTH],
			[1.86, beat_l, SNAP], [1.98, beat_r, SNAP], [2.1, beat_l, SNAP], [BREAK_LENGTH, STAND, SMOOTH]]


static func _crystal_break() -> Array:
	var recoil := _arms(Vector3(0.82, 0.24, 0.3), Vector3(0.36, 0.93, 0.05), {"hips": Vector3(0, -0.06, -0.24),
			"pelvis": Vector3(-8, -10, 0), "chest": Vector3(-28, -16, -8), "head": Vector3(-36, -14, -8),
			"jaw": Vector3(30, 0, 0), "fist": Vector3(5, 0, 0), "foot_l": Vector3(0.46, ANKLE, -0.42)})
	# Both hands to its head.
	var clutch := _arms(Vector3(0.62, 0.22, 0.75), Vector3(-0.78, 0.6, -0.1), {"hips": Vector3(0, -0.34, -0.12),
			"pelvis": Vector3(10, 0, 0), "chest": Vector3(20, 8, 0), "head": Vector3(20, -10, 0), "jaw": Vector3(26, 0, 0),
			"fist": Vector3(25, 0, 0), "foot_l": Vector3(0.48, ANKLE, -0.3), "foot_r": Vector3(-0.48, ANKLE, 0.14)})
	var curl := _arms(Vector3(0.36, -0.46, 0.81), Vector3(-0.74, 0.34, 0.58), {"hips": Vector3(0, -0.7, -0.06),
			"pelvis": Vector3(24, 0, 0), "chest": Vector3(46, 0, 0), "head": Vector3(30, 0, 0), "fist": Vector3(80, 0, 0),
			"foot_l": Vector3(0.44, 0.26, -0.52), "foot_r": Vector3(-0.44, 0.26, -0.56)})
	var shake_a := _with(curl, {"chest": Vector3(44, 9, 3), "head": Vector3(26, 12, 0)})
	var shake_b := _with(curl, {"chest": Vector3(44, -9, -3), "head": Vector3(26, -12, 0)})
	var gather := _with(curl, {"hips": Vector3(0, -0.46, -0.04), "chest": Vector3(38, 0, 0), "head": Vector3(22, 0, 0),
			"foot_l": Vector3(0.52, ANKLE, 0.06), "foot_r": Vector3(-0.52, ANKLE, -0.08)})
	var wound := _with(gather, {"hips": Vector3(0, -0.58, -0.08), "chest": Vector3(52, 0, 0), "head": Vector3(30, 0, 0)})
	# Flung open, the arms down and back, the breast to the roof.
	var surge := _arms(Vector3(0.82, -0.4, -0.42), Vector3(0.74, -0.56, -0.36), {"hips": Vector3(0, 0.03, 0.1),
			"pelvis": Vector3(-16, 0, 0), "chest": Vector3(-42, 0, 0), "head": Vector3(-46, 0, 0), "jaw": Vector3(46, 0, 0),
			"fist": Vector3(90, 0, 0), "foot_l": Vector3(0.56, ANKLE, 0.04), "foot_r": Vector3(-0.56, ANKLE, -0.04)})
	var held := _with(surge, {"hips": Vector3(0, -0.02, 0.08), "chest": Vector3(-34, 0, 0), "head": Vector3(-38, 0, 0)})
	var held_a := _with(held, {"chest": Vector3(-32, 8, 0), "head": Vector3(-36, -14, 6)})
	var held_b := _with(held, {"chest": Vector3(-32, -8, 0), "head": Vector3(-36, 14, -6)})
	var cock := _arms(Vector3(0.7, 0.62, 0.34), Vector3(-0.2, 0.96, 0.2), {"hips": Vector3(0.14, -0.1, 0),
			"chest": Vector3(-8, 0, -6), "head": Vector3(-12, 0, 0), "jaw": Vector3(20, 0, 0), "fist": Vector3(90, 0, 0),
			"foot_l": Vector3(0.5, ANKLE, 0.0), "foot_r": Vector3(-0.54, ANKLE + 0.42, 0.2)})
	var stomp := _arms(Vector3(0.72, -0.68, 0.14), Vector3(0.14, -0.82, 0.56), {"hips": Vector3(0, -0.4, 0.04),
			"pelvis": Vector3(14, 0, 0), "chest": Vector3(28, 0, 0), "head": Vector3(-36, 0, 0), "jaw": Vector3(30, 0, 0),
			"fist": Vector3(90, 0, 0), "foot_l": Vector3(0.6, ANKLE, 0.1), "foot_r": Vector3(-0.64, ANKLE, 0.2)})
	return [[0.0, STAND, SMOOTH], [0.14, recoil, SNAP], [0.28, recoil, SMOOTH], [0.48, clutch, SMOOTH], [0.74, curl, SNAP],
			[0.86, shake_a, SMOOTH], [0.97, shake_b, SMOOTH], [1.08, shake_a, SMOOTH], [1.24, gather, SMOOTH],
			[1.38, wound, SLOW], [1.52, surge, SNAP], [1.66, held, SMOOTH], [1.76, held_a, SMOOTH], [1.86, held_b, SMOOTH],
			[2.04, cock, SMOOTH], [2.18, stomp, SNAP], [2.32, stomp, SMOOTH], [BREAK_LENGTH, STAND, SMOOTH]]


static func _abyss_break() -> Array:
	var recoil := _pose({"hips": Vector3(-0.04, -0.08, -0.22), "pelvis": Vector3(-4, -12, 0), "chest": Vector3(-22, -22, -8),
			"head": Vector3(-24, -30, -6), "arm_r": Vector3(-0.9, -0.05, -0.43), "fore_r": Vector3(-0.72, 0.2, -0.66),
			"arm_l": Vector3(0.5, -0.5, 0.7), "fore_l": Vector3(-0.4, 0.1, 0.9), "jaw": Vector3(16, 0, 0),
			"foot_r": Vector3(-0.46, ANKLE, -0.44)})
	# Brought to a knee like a king: the left fist down, the right arm across the raised thigh.
	var kneel := _pose({"hips": Vector3(0.04, -0.68, -0.02), "pelvis": Vector3(14, 6, 0), "chest": Vector3(30, 8, 3),
			"head": Vector3(34, 0, 0), "arm_l": Vector3(0.36, -0.86, 0.36), "fore_l": Vector3(0.04, -0.99, 0.12),
			"arm_r": Vector3(-0.56, -0.6, 0.57), "fore_r": Vector3(0.62, -0.22, 0.75), "fist": Vector3(75, 0, 0),
			"foot_r": Vector3(-0.46, ANKLE, 0.44), "foot_l": Vector3(0.42, 0.26, -0.58)})
	var still := _with(kneel, {"hips": Vector3(0.04, -0.71, -0.02), "chest": Vector3(33, 8, 3), "head": Vector3(38, 0, 0)})
	# Only the head moves: it finds you.
	var stare := _with(still, {"head": Vector3(-40, -6, 0), "chest": Vector3(26, 8, 3), "jaw": Vector3(8, 0, 0)})
	var rise := _arms(Vector3(0.78, -0.62, 0.06), Vector3(0.52, -0.84, 0.16), {"hips": Vector3(0, -0.14, -0.04),
			"chest": Vector3(2, 0, 0), "head": Vector3(-14, 0, 0), "fist": Vector3(10, 0, 0),
			"foot_l": Vector3(0.5, ANKLE, -0.06), "foot_r": Vector3(-0.5, ANKLE, 0.1)})
	var draw := _arms(Vector3(0.24, -0.72, 0.65), Vector3(-0.5, -0.42, 0.76), {"hips": Vector3(0, -0.34, -0.04),
			"pelvis": Vector3(10, 0, 0), "chest": Vector3(28, 0, 0), "head": Vector3(16, 0, 0), "fist": Vector3(20, 0, 0),
			"foot_l": Vector3(0.52, ANKLE, -0.04), "foot_r": Vector3(-0.52, ANKLE, 0.1)})
	# Both arms to the roof, hands open.
	var call := _arms(Vector3(0.62, 0.76, 0.18), Vector3(0.2, 0.97, 0.06), {"hips": Vector3(0, 0.02, -0.02),
			"pelvis": Vector3(-8, 0, 0), "chest": Vector3(-24, 0, 0), "head": Vector3(-36, 0, 0), "jaw": Vector3(36, 0, 0),
			"fist": Vector3(0, 0, 0), "foot_l": Vector3(0.56, ANKLE, 0.02), "foot_r": Vector3(-0.56, ANKLE, 0.02)})
	var hold := _with(call, {"hips": Vector3(0, -0.04, 0.0), "chest": Vector3(-17, 0, 0), "head": Vector3(-28, 0, 0),
			"arm_l": Vector3(0.72, 0.67, 0.16), "arm_r": Vector3(-0.72, 0.67, 0.16)})
	# And brings it down with them.
	var reign := _arms(Vector3(0.93, -0.34, 0.14), Vector3(0.8, -0.3, 0.52), {"hips": Vector3(0, -0.22, 0.02),
			"pelvis": Vector3(6, 0, 0), "chest": Vector3(8, 0, 0), "head": Vector3(-10, 0, 0), "jaw": Vector3(14, 0, 0),
			"fist": Vector3(35, 0, 0), "foot_l": Vector3(0.56, ANKLE, 0.06), "foot_r": Vector3(-0.56, ANKLE, 0.06)})
	return [[0.0, STAND, SMOOTH], [0.16, recoil, SNAP], [0.32, recoil, SMOOTH], [0.62, kneel, SNAP], [0.92, still, SMOOTH],
			[1.04, still, SMOOTH], [1.22, stare, SMOOTH], [1.42, rise, SMOOTH], [1.62, draw, SLOW],
			[1.78, call, SNAP], [1.98, hold, SMOOTH], [2.18, reign, SMOOTH], [BREAK_LENGTH, STAND, SMOOTH]]


## The break of the crystal golem or the lord of the abyss, to go in place of the ice golem's.
static func break_clip(skeleton: Skeleton3D, path: String, variant: StringName) -> Animation:
	var keys := _break_keys(variant)
	return _bake(skeleton, path, keys[-1][0], false, func(t: float) -> Dictionary: return _sample(keys, t))


## The lord of the abyss's clips: the anchor whirled overhead in both hands and let fly, the dive into
## the floor and the leap back out, the pounding that sends out waves, and the eclipse it calls down.
static func _own_abyss_clips() -> Dictionary:
	# Both hands on the chain over its head; the trunk rolls with the anchor's round.
	var hoist := _arms(Vector3(0.12, 0.9, 0.42), Vector3(-0.62, 0.76, 0.2), {"hips": Vector3(0, -0.2, 0),
			"pelvis": Vector3(0, 0, 0), "chest": Vector3(2, 0, 0), "head": Vector3(-8, 0, 0), "fist": Vector3(70, 0, 0),
			"foot_l": Vector3(0.5, ANKLE, 0.16), "foot_r": Vector3(-0.5, ANKLE, -0.14), "jaw": Vector3(14, 0, 0)})
	var roll: Array[Dictionary] = []
	for i in 4:
		var turn := TAU * i / 4.0
		roll.append(_with(hoist, {"chest": Vector3(2.0 + 11.0 * cos(turn), 0, 11.0 * sin(turn)),
				"hips": Vector3(-0.09 * sin(turn), -0.2, 0.08 * cos(turn))}))
	# Leaning back against the anchor's weight, arms straight out along the chain.
	var heave := _arms(Vector3(-0.02, 0.02, 1.0), Vector3(-0.38, 0.02, 0.92), {"hips": Vector3(0, -0.34, -0.16),
			"pelvis": Vector3(-6, 0, 0), "chest": Vector3(-14, 0, 0), "head": Vector3(6, 0, 0), "fist": Vector3(75, 0, 0),
			"foot_l": Vector3(0.52, ANKLE, 0.3), "foot_r": Vector3(-0.52, ANKLE, -0.1), "jaw": Vector3(26, 0, 0)})
	var spent := _with(heave, {"hips": Vector3(0, -0.4, 0.06), "chest": Vector3(24, 0, 0), "head": Vector3(-26, 0, 0),
			"arm_l": Vector3(0.12, -0.55, 0.83), "arm_r": Vector3(-0.12, -0.55, 0.83)})

	var crouch := _arms(Vector3(0.5, 0.1, -0.86), Vector3(0.2, 0.3, -0.93), {"hips": Vector3(0, -0.42, 0),
			"pelvis": Vector3(20, 0, 0), "chest": Vector3(30, 0, 0), "head": Vector3(-30, 0, 0)})
	var plunge := _arms(Vector3(0.12, 0.2, 0.97), Vector3(-0.2, -0.3, 0.93), {"hips": Vector3(0, -0.6, 0.2),
			"pelvis": Vector3(36, 0, 0), "chest": Vector3(48, 0, 0), "head": Vector3(-10, 0, 0)})
	var burst := _arms(Vector3(0.42, 0.88, 0.2), Vector3(0.12, 0.98, 0.1), {"hips": Vector3(0, 0.05, 0),
			"pelvis": Vector3(-6, 0, 0), "chest": Vector3(-22, 0, 0), "head": Vector3(-6, 0, 0), "jaw": Vector3(38, 0, 0)})
	var landed := _arms(Vector3(0.7, -0.6, 0.38), Vector3(0.25, -0.9, 0.35), {"hips": Vector3(0, -0.46, 0.04),
			"pelvis": Vector3(18, 0, 0), "chest": Vector3(28, 0, 0), "head": Vector3(-34, 0, 0),
			"foot_l": Vector3(0.52, ANKLE, 0.24), "foot_r": Vector3(-0.52, ANKLE, -0.2), "jaw": Vector3(20, 0, 0)})

	var raise := _arms(Vector3(0.4, 0.9, -0.15), Vector3(-0.1, 0.9, -0.4), {"hips": Vector3(0, -0.02, -0.14),
			"pelvis": Vector3(-8, 0, 0), "chest": Vector3(-22, 0, 0), "head": Vector3(12, 0, 0), "jaw": Vector3(30, 0, 0)})
	var pound := _arms(Vector3(0.3, -0.86, 0.42), Vector3(0.02, -0.94, 0.34), {"hips": Vector3(0, -0.54, 0.12),
			"pelvis": Vector3(24, 0, 0), "chest": Vector3(42, 0, 0), "head": Vector3(-48, 0, 0), "fist": Vector3(75, 0, 0),
			"foot_l": Vector3(0.5, ANKLE, 0.32), "foot_r": Vector3(-0.5, ANKLE, -0.24), "jaw": Vector3(34, 0, 0)})

	# Arms spread wide and up, drawing the light in; then clapped down.
	var call := _arms(Vector3(0.86, 0.46, 0.2), Vector3(0.3, 0.94, 0.16), {"hips": Vector3(0, -0.08, -0.06),
			"pelvis": Vector3(-4, 0, 0), "chest": Vector3(-14, 0, 0), "head": Vector3(-16, 0, 0), "jaw": Vector3(30, 0, 0)})
	var call_more := _with(call, {"chest": Vector3(-20, 5, 0), "head": Vector3(-22, -8, 4), "hips": Vector3(0, -0.02, -0.1),
			"arm_l": Vector3(0.74, 0.64, 0.2), "arm_r": Vector3(-0.74, 0.64, 0.2), "jaw": Vector3(38, 0, 0)})

	return {
		&"Lash": [[0.0, STAND, SMOOTH], [0.3, hoist, SMOOTH], [0.5, roll[0], SMOOTH], [0.65, roll[1], SMOOTH],
				[0.79, roll[2], SMOOTH], [0.91, roll[3], SMOOTH], [1.02, roll[0], SMOOTH], [1.12, roll[1], SMOOTH],
				[1.2, roll[2], SMOOTH], [LASH_HIT, heave, SNAP], [1.72, heave, SMOOTH], [1.95, spent, SMOOTH],
				[LASH_LENGTH, STAND, SMOOTH]],
		&"Dive": [[0.0, STAND, SMOOTH], [0.26, crouch, SMOOTH], [DIVE_LENGTH, plunge, SNAP]],
		&"Rise": [[0.0, plunge, SMOOTH], [0.16, burst, SNAP], [0.42, burst, SMOOTH], [0.58, landed, SNAP],
				[0.9, landed, SMOOTH], [RISE_LENGTH, STAND, SMOOTH]],
		&"Waves": [[0.0, STAND, SMOOTH], [0.7, raise, SMOOTH], [1.04, raise, SMOOTH], [WAVE_HITS[0], pound, SNAP],
				[1.6, pound, SMOOTH], [2.1, raise, SMOOTH], [2.34, raise, SMOOTH], [WAVE_HITS[1], pound, SNAP],
				[2.9, pound, SMOOTH], [3.4, raise, SMOOTH], [3.64, raise, SMOOTH], [WAVE_HITS[2], pound, SNAP],
				[4.25, pound, SMOOTH], [WAVES_LENGTH, STAND, SMOOTH]],
		&"Eclipse": [[0.0, STAND, SMOOTH], [0.5, call, SMOOTH], [1.1, call_more, SMOOTH], [1.7, call, SMOOTH],
				[2.3, call_more, SMOOTH], [2.8, raise, SMOOTH], [3.02, raise, SMOOTH], [ECLIPSE_HIT, pound, SNAP],
				[3.7, pound, SMOOTH], [ECLIPSE_LENGTH, STAND, SMOOTH]],
	}


## The library "abyss", for the lord of the abyss alone: the other golems do not pay for baking it.
static func abyss_library(skeleton: Skeleton3D, path: String) -> AnimationLibrary:
	var library := AnimationLibrary.new()
	var clips := _own_abyss_clips()
	for name: StringName in clips:
		var keys: Array = clips[name]
		library.add_animation(name, _bake(skeleton, path, keys[-1][0], false,
				func(t: float) -> Dictionary: return _sample(keys, t)))
	return library


## Every clip for this skeleton, in the libraries Enemy plays from ("general", "move") and the
## boss's own ("golem"). path is the skeleton as the tracks name it; scale the size drawn at.
static func libraries(skeleton: Skeleton3D, path: String, scale: float) -> Dictionary:
	var stride := WALK_SPEED / scale * WALK_CYCLE * STANCE
	var walk := _bake(skeleton, path, WALK_CYCLE, true,
			func(t: float) -> Dictionary: return _walking(fposmod(t / WALK_CYCLE, 1.0), stride))
	var idle := _bake(skeleton, path, 3.6, true, func(t: float) -> Dictionary: return _idling(fposmod(t / 3.6, 1.0)))
	var clips := _clips()
	var baked := {}
	for name: StringName in clips:
		var keys: Array = clips[name]
		baked[name] = _bake(skeleton, path, keys[-1][0], name == &"Stun",
				func(t: float) -> Dictionary: return _sample(keys, t))
	var general := AnimationLibrary.new()
	general.add_animation(&"Idle_A", idle)
	general.add_animation(&"Idle_B", idle)
	general.add_animation(&"Hit_B", baked[&"Hit"])
	general.add_animation(&"Death_A", baked[&"Death"])
	var move := AnimationLibrary.new()
	move.add_animation(&"Walking_A", walk)
	var own := AnimationLibrary.new()
	for name: StringName in [&"Slam", &"Sweep", &"Throw", &"Erupt", &"Break", &"Stun"]:
		own.add_animation(name, baked[name])
	return {&"general": general, &"move": move, &"golem": own}


## The pose of a keyed clip at time, every part on its own lag.
static func _sample(keys: Array, time: float) -> Dictionary:
	var pose := {}
	for part: String in keys[0][1]:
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
			pose[part] = a.normalized().slerp(b.normalized(), v) if DIRECTIONS.has(part) else a.lerp(b, v)
			continue
		var u2 := u * u
		var u3 := u2 * u
		pose[part] = (2.0 * u3 - 3.0 * u2 + 1.0) * a + (u3 - 2.0 * u2 + u) * (t1 - t0) * _slope(keys, i, part) \
				+ (-2.0 * u3 + 3.0 * u2) * b + (u3 - u2) * (t1 - t0) * _slope(keys, i + 1, part)
	return pose


## How fast a part passes through key i: it stops at the ends, around a blow and where it is held.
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
	animation.track_set_path(move, "%s:B-hips" % path)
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


## Turns a bone so its child lies towards to. An arm goes from the T pose to a fixed forward-down
## direction first: straight from the T pose it could flip when it reaches across the body.
static func _aim(global: Basis, child_offset: Vector3, to: Vector3, through: Vector3 = Vector3.ZERO) -> Basis:
	var from := (global * child_offset).normalized()
	if through != Vector3.ZERO:
		var first := Basis(Quaternion(from, through.normalized()))
		return Basis(Quaternion(through.normalized(), to.normalized())) * first * global
	return Basis(Quaternion(from, to.normalized())) * global


## Local rotation of every bone, and the hips' position, for one pose.
static func solve(skeleton: Skeleton3D, pose: Dictionary) -> Dictionary:
	var globals: Array[Transform3D] = []
	var result := {}
	var knees := {}
	for bone in skeleton.get_bone_count():
		var name := skeleton.get_bone_name(bone).trim_prefix("B-")
		var parent := skeleton.get_bone_parent(bone)
		var above := globals[parent] if parent >= 0 else Transform3D.IDENTITY
		var rest := skeleton.get_bone_rest(bone)
		var rest_above := skeleton.get_bone_global_rest(parent).basis if parent >= 0 else Basis.IDENTITY
		var global := above * rest
		# How far the parent has turned from rest: a turn given in its frame goes through this.
		var carried := (above.basis * rest_above.inverse()).orthonormalized()
		var side := name.right(2)
		var part := name.trim_suffix(side) if side == ".L" or side == ".R" else name
		var letter := side.right(1).to_lower() if side.begins_with(".") else ""
		if part == "hips":
			global.origin += pose["hips"]
			result[&"hips"] = above.affine_inverse() * global.origin
			global.basis = _turn(pose["pelvis"]) * global.basis
		elif part == "spine" or part == "chest":
			global.basis = carried * _turn((pose["chest"] as Vector3) * 0.5) * carried.inverse() * global.basis
		elif part == "head":
			global.basis = carried * _turn(pose["head"]) * carried.inverse() * global.basis
		elif part == "jaw":
			global.basis = carried * _turn(Vector3((pose["jaw"] as Vector3).x, 0, 0)) * carried.inverse() * global.basis
		elif part == "upperArm" or part == "forearm":
			var child := skeleton.find_bone("B-%s%s" % ["forearm" if part == "upperArm" else "hand", side])
			var key := ("arm_" if part == "upperArm" else "fore_") + letter
			var through := Vector3(0.2 if letter == "l" else -0.2, -0.35, 0.92)
			global.basis = _aim(global.basis, skeleton.get_bone_rest(child).origin, pose[key], through)
		elif part == "thigh":
			var shin := skeleton.find_bone("B-shin" + side)
			knees[side] = _knee(skeleton, side, global.origin, pose["foot_" + letter])
			global.basis = _aim(global.basis, skeleton.get_bone_rest(shin).origin, knees[side] - global.origin)
		elif part == "shin":
			var foot := skeleton.find_bone("B-foot" + side)
			global.basis = _aim(global.basis, skeleton.get_bone_rest(foot).origin,
					(pose["foot_" + letter] as Vector3) - global.origin)
		elif part == "foot":
			# Flat on the floor whatever the leg does.
			global.basis = skeleton.get_bone_global_rest(bone).basis
		elif part.ends_with("01") or part.ends_with("02") or part.ends_with("03"):
			if not part.begins_with("thumb"):
				# The palms face down in the T pose, so the fingers close about the model's Z.
				var axis := carried * Vector3(0, 0, -1.0 if letter == "l" else 1.0)
				global.basis = Basis(axis.normalized(), deg_to_rad((pose["fist"] as Vector3).x)) * global.basis
		globals.append(global)
		result[bone] = (above.basis.inverse() * global.basis).orthonormalized().get_rotation_quaternion()
	return result


## Where the knee goes for the ankle to reach target, bent forward.
static func _knee(skeleton: Skeleton3D, side: String, hip: Vector3, target: Vector3) -> Vector3:
	var thigh := skeleton.get_bone_rest(skeleton.find_bone("B-shin" + side)).origin.length()
	var shin := skeleton.get_bone_rest(skeleton.find_bone("B-foot" + side)).origin.length()
	var to := target - hip
	var reach := clampf(to.length(), absf(thigh - shin) + 0.01, thigh + shin - 0.001)
	var along := to.normalized()
	var bend := acos(clampf((thigh * thigh + reach * reach - shin * shin) / (2.0 * thigh * reach), -1.0, 1.0))
	var pole := Vector3(0.0, 0.0, 1.0)
	pole = (pole - along * pole.dot(along)).normalized()
	return hip + (along * cos(bend) + pole * sin(bend)) * thigh
