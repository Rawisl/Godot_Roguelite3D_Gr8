class_name BroodMotions
extends RefCounted
## What the body of the Brood Queen does in each of her poses, as keys in time.
##     "wind": [[share of the wind-up, keys], ...]    "blow": [[seconds after the blow, keys], ...]
## "hold" is how long she stays in the last key, on top of what the move asks for, "ease" how long she takes to come out.
## Keys: Step metres her body moves, Lean, Chest, Hips, Neck (each of its three parts), Neck1 to Neck3, Head, Jaw,
## Tail (each of its six parts) degrees; Spin degrees she turns on the spot, a whole round being none;
## Wings [0 spread to 1 fingers together, degrees raised, degrees brought forward]; Nest [0 shut to 1 open, eggs shaking];
## HandL and HandR metres a front paw is from where it stands; PawL and PawR degrees it is turned.
## A key that is not named again stays.

const MOTIONS: Dictionary[StringName, Dictionary] = {
	# The right shoulder comes up first, the paw is drawn back over a bent elbow, then all of her goes down behind it.
	&"claw": {
		"wind": [
			[0.3, {"Step": Vector3(0.12, -0.12, -0.2), "Lean": Vector3(-2, 0, 4), "Chest": Vector3(-3, -6, 7), "HandR": Vector3(-0.05, 0.35, -0.15)}],
			[0.75, {"Step": Vector3(0.28, 0.02, -0.55), "Lean": Vector3(-9, -9, 6), "Chest": Vector3(-7, -13, 9), "HandR": Vector3(-0.35, 1.75, 0.05), "PawR": Vector3(-55, -10, 15),
					"Neck1": Vector3(-10, 4, 0), "Neck2": Vector3(-6, 4, 0), "Head": Vector3(10, 5, 6), "Jaw": Vector3(12, 0, 0), "Tail": Vector3(-1, 7, 0), "Wings": Vector3(0.1, 14, -6)}],
			[0.88, {"HandR": Vector3(-0.45, 1.95, -0.1)}],
			[1.0, {"Step": Vector3(0.0, -0.1, 0.35), "Lean": Vector3(4, 3, 0), "Chest": Vector3(4, 5, -2), "HandR": Vector3(0.0, 1.15, 1.35), "PawR": Vector3(-15, 10, 0)}],
		],
		"blow": [
			[0.07, {"Step": Vector3(-0.2, -0.36, 0.85), "Lean": Vector3(10, 11, -6), "Chest": Vector3(6, 13, -5), "HandR": Vector3(0.5, 0.15, 1.75), "PawR": Vector3(14, 25, 0),
					"Neck1": Vector3(12, -4, 0), "Neck2": Vector3(6, -4, 0), "Head": Vector3(4, -4, -5), "Jaw": Vector3(28, 0, 0), "Tail": Vector3(2, -9, 0), "Wings": Vector3(0.0, -10, 4)}],
			[0.15, {"HandR": Vector3(0.62, 0.0, 1.35), "PawR": Vector3(4, 28, 0), "Step": Vector3(-0.22, -0.44, 0.9)}],
			[0.32, {"Step": Vector3(-0.2, -0.34, 0.8), "Jaw": Vector3(8, 0, 0)}],
		],
		"hold": 0.08, "ease": 0.6,
	},
	# She twists against the blow, the hips go first and the club comes round last, all the way.
	&"tail_lash": {
		"wind": [
			[0.45, {"Spin": Vector3(0, -22, 0), "Step": Vector3(0, -0.22, 0.05), "Hips": Vector3(0, -6, 0), "Tail": Vector3(1, -7, 0), "Neck": Vector3(0, 8, 0)}],
			[0.78, {"Spin": Vector3(0, -42, 0), "Step": Vector3(0, -0.36, 0.1), "Lean": Vector3(2, 0, -5), "Hips": Vector3(0, -12, 0), "Tail": Vector3(2, -14, 0), "Neck": Vector3(-2, 15, 0),
					"Head": Vector3(4, 12, 0), "Jaw": Vector3(12, 0, 0), "Wings": Vector3(0.3, 18, -10)}],
			[1.0, {"Spin": Vector3(0, 88, 0), "Lean": Vector3(3, 0, 6), "Hips": Vector3(-3, 12, 0), "Tail": Vector3(-1, -12, 0)}],
		],
		"blow": [
			[0.09, {"Spin": Vector3(0, 172, 0), "Hips": Vector3(-3, 16, 0), "Tail": Vector3(-1, 2, 0), "Neck": Vector3(2, -10, 0), "Jaw": Vector3(26, 0, 0), "Wings": Vector3(0.1, -6, -14)}],
			[0.24, {"Spin": Vector3(0, 285, 0), "Tail": Vector3(0, 13, 0), "Lean": Vector3(2, 0, 4)}],
			[0.46, {"Spin": Vector3(0, 372, 0), "Hips": Vector3(0, 8, 0), "Tail": Vector3(1, 12, 0), "Lean": Vector3(1, 0, -2), "Neck": Vector3(0, 0, 0)}],
			[0.72, {"Spin": Vector3(0, 360, 0), "Hips": Vector3(0, 0, 0), "Tail": Vector3(0, -5, 0), "Lean": Vector3(0, 0, 0), "Jaw": Vector3(4, 0, 0)}],
		],
		"hold": 0.02, "ease": 0.6,
	},
	# Head up and neck drawn tight, the breast fills, then her weight goes forward behind the open mouth.
	&"breath": {
		"wind": [
			[0.35, {"Step": Vector3(0, 0.04, -0.4), "Chest": Vector3(-8, 0, 0), "Neck1": Vector3(-20, 0, 0), "Neck2": Vector3(-16, 0, 0), "Neck3": Vector3(-8, 0, 0), "Head": Vector3(4, 0, 0), "Jaw": Vector3(10, 0, 0)}],
			[0.58, {"Step": Vector3(0, 0.08, -0.6), "Lean": Vector3(-6, 0, 0), "Neck1": Vector3(-26, 0, 0), "Neck2": Vector3(-20, 0, 0), "Head": Vector3(8, 0, 0), "Jaw": Vector3(26, 0, 0),
					"Tail": Vector3(1, 0, 0), "Wings": Vector3(0.0, 20, -10)}],
			[0.84, {"Step": Vector3(0, 0.02, -0.65), "Jaw": Vector3(32, 0, 0)}],
			[1.0, {"Step": Vector3(0, -0.24, 0.45), "Lean": Vector3(5, 0, 0), "Chest": Vector3(3, 0, 0), "Neck1": Vector3(10, 0, 0), "Neck2": Vector3(4, 0, 0), "Neck3": Vector3(2, 0, 0), "Head": Vector3(-6, 0, 0), "Jaw": Vector3(44, 0, 0)}],
		],
		"blow": [
			[0.08, {"Step": Vector3(0, -0.36, 0.75), "Lean": Vector3(8, 0, 0), "Neck1": Vector3(14, 0, 0), "Head": Vector3(-10, 0, 0), "Jaw": Vector3(48, 0, 0), "Tail": Vector3(-1, 0, 0), "Wings": Vector3(0.0, -8, 10)}],
		],
		"release": [0.2, {"Jaw": Vector3(2, 0, 0)}],
		"hold": 0.0, "ease": 0.75,
	},
	# The same breath drawn, but it is held: her head goes round to the nest and the eggs answer.
	&"kindle": {
		"wind": [
			[0.35, {"Step": Vector3(0, 0.04, -0.3), "Chest": Vector3(-7, 0, 0), "Neck1": Vector3(-20, 0, 0), "Neck2": Vector3(-16, 0, 0), "Neck3": Vector3(-8, 0, 0), "Head": Vector3(4, 0, 0), "Jaw": Vector3(12, 0, 0)}],
			[0.75, {"Lean": Vector3(-5, 0, 0), "Neck1": Vector3(-26, 14, 0), "Neck2": Vector3(-24, 18, 0), "Neck3": Vector3(-14, 18, 0), "Head": Vector3(-4, 20, 14), "Jaw": Vector3(30, 0, 0),
					"Nest": Vector3(0.35, 0.6, 0), "Wings": Vector3(0.0, 22, -12), "Tail": Vector3(3, 0, 0)}],
			[1.0, {"Head": Vector3(-10, 22, 14), "Jaw": Vector3(40, 0, 0)}],
		],
		"blow": [
			[0.1, {"Jaw": Vector3(-1, 0, 0), "Nest": Vector3(0.8, 1.0, 0), "Neck1": Vector3(-20, 10, 0), "Step": Vector3(0, -0.2, 0.0)}],
			[0.4, {"Nest": Vector3(0.5, 0.8, 0), "Neck1": Vector3(-12, 8, 0), "Neck2": Vector3(-10, 10, 0)}],
		],
		"hold": 0.15, "ease": 0.7,
	},
	# Weight back on the hind legs, tail up against it, the nest opens and the eggs are thrown one by one.
	&"lay": {
		"wind": [
			[0.35, {"Step": Vector3(0, -0.14, -0.15), "Lean": Vector3(3, 0, 0), "Head": Vector3(10, 0, 0), "Tail": Vector3(4, 0, 0), "Nest": Vector3(0.35, 0.4, 0)}],
			[0.75, {"Step": Vector3(0, 0.1, -0.55), "Lean": Vector3(-9, 0, 0), "Hips": Vector3(-6, 0, 0), "Neck1": Vector3(14, 0, 0), "Neck2": Vector3(8, 0, 0), "Head": Vector3(18, 0, 0), "Jaw": Vector3(8, 0, 0),
					"Tail": Vector3(9, 0, 0), "Wings": Vector3(0.0, 26, -8), "Nest": Vector3(1.0, 1.0, 0)}],
			[1.0, {"Step": Vector3(0, -0.12, -0.25), "Lean": Vector3(-4, 0, 0)}],
		],
		"blow": [
			[0.1, {"Step": Vector3(0, -0.3, 0.05), "Lean": Vector3(3, 0, 0), "Hips": Vector3(2, 0, 0), "Head": Vector3(-6, 0, 0), "Jaw": Vector3(22, 0, 0), "Tail": Vector3(-4, 0, 0), "Wings": Vector3(0.0, -4, 4)}],
			[0.35, {"Jaw": Vector3(6, 0, 0), "Nest": Vector3(0.7, 0.5, 0)}],
		],
		"release": [0.4, {"Nest": Vector3(0.0, 0.1, 0)}],
		"hold": 0.2, "ease": 0.7,
	},
	# As above with all she has left, and a roar as the last of them goes.
	&"clutch": {
		"wind": [
			[0.35, {"Step": Vector3(0, -0.26, -0.1), "Lean": Vector3(5, 0, 0), "Neck1": Vector3(12, 0, 0), "Head": Vector3(14, 0, 0), "Tail": Vector3(6, 0, 0), "Nest": Vector3(0.5, 0.7, 0)}],
			[0.8, {"Step": Vector3(0, 0.22, -0.75), "Lean": Vector3(-14, 0, 0), "Hips": Vector3(-8, 0, 0), "Neck1": Vector3(-22, 0, 0), "Neck2": Vector3(-16, 0, 0), "Head": Vector3(-16, 0, 0), "Jaw": Vector3(24, 0, 0),
					"Tail": Vector3(11, 0, 0), "Wings": Vector3(0.0, 44, -14), "Nest": Vector3(1.25, 1.6, 0)}],
		],
		"blow": [
			[0.12, {"Step": Vector3(0, 0.02, -0.55), "Neck1": Vector3(-14, 0, 0), "Jaw": Vector3(30, 0, 0), "Tail": Vector3(4, 0, 0)}],
		],
		"release": [0.55, {"Neck1": Vector3(8, 0, 0), "Neck2": Vector3(4, 0, 0), "Head": Vector3(-14, 0, 0), "Jaw": Vector3(50, 0, 0), "Step": Vector3(0, -0.3, 0.3), "Lean": Vector3(5, 0, 0), "Wings": Vector3(0.0, 8, 0), "Nest": Vector3(0.2, 0.2, 0)}],
		"hold": 0.1, "ease": 0.9,
	},
	# Down first, then up with neck, wings and both front legs, and she stays there for as long as they come.
	&"call": {
		"wind": [
			[0.4, {"Step": Vector3(0, -0.4, 0.15), "Lean": Vector3(6, 0, 0), "Neck1": Vector3(20, 0, 0), "Neck2": Vector3(16, 0, 0), "Head": Vector3(16, 0, 0), "Wings": Vector3(0.2, -14, 8), "Nest": Vector3(0.3, 0.3, 0)}],
			[0.8, {"Step": Vector3(0, 0.35, -0.7), "Lean": Vector3(-19, 0, 0), "Chest": Vector3(-8, 0, 0), "Neck1": Vector3(-18, 0, 0), "Neck2": Vector3(-14, 0, 0), "Neck3": Vector3(-6, 0, 0), "Head": Vector3(-12, 0, 0), "Jaw": Vector3(30, 0, 0),
					"HandL": Vector3(0.45, 1.5, 0.15), "HandR": Vector3(-0.45, 1.5, 0.15), "PawL": Vector3(-25, 0, -20), "PawR": Vector3(-25, 0, 20), "Tail": Vector3(5, 0, 0), "Wings": Vector3(0.0, 54, -8), "Nest": Vector3(1.0, 1.0, 0)}],
			[1.0, {"Jaw": Vector3(50, 0, 0), "HandL": Vector3(0.65, 1.7, 0.25), "HandR": Vector3(-0.65, 1.7, 0.25)}],
		],
		"blow": [
			[0.15, {"Head": Vector3(-20, 0, 0), "Wings": Vector3(0.0, 60, -10)}],
		],
		"release": [0.3, {"Step": Vector3(0, -0.3, 0.1), "Lean": Vector3(3, 0, 0), "Chest": Vector3(0, 0, 0), "Neck1": Vector3(4, 0, 0), "Neck2": Vector3(0, 0, 0), "Neck3": Vector3(0, 0, 0), "Head": Vector3(0, 0, 0), "Jaw": Vector3(6, 0, 0),
				"HandL": Vector3(0, 0, 0), "HandR": Vector3(0, 0, 0), "PawL": Vector3(0, 0, 0), "PawR": Vector3(0, 0, 0), "Wings": Vector3(0.0, -8, 0), "Nest": Vector3(0.1, 0.1, 0)}],
		"hold": 0.0, "ease": 0.6,
	},
	# Wings up, then round in front of her with her head low under them. The cover itself holds them there: see BroodQueenModel.cover().
	&"shelter": {
		"wind": [
			[0.55, {"Step": Vector3(0, 0.08, -0.2), "Lean": Vector3(-5, 0, 0), "Neck1": Vector3(-8, 0, 0), "Head": Vector3(4, 0, 0), "Wings": Vector3(0.0, 52, -14)}],
			[1.0, {"Step": Vector3(0, -0.2, 0.35), "Lean": Vector3(4, 0, 0), "Neck1": Vector3(14, 0, 0), "Neck2": Vector3(8, 0, 0), "Head": Vector3(6, 0, 0), "Wings": Vector3(0.2, 24, 62)}],
		],
		"blow": [
			[0.12, {"Step": Vector3(0, -0.34, 0.5), "Neck1": Vector3(22, 0, 0), "Neck2": Vector3(12, 0, 0), "Head": Vector3(8, 0, 0), "Wings": Vector3(0.25, 8, 84), "Jaw": Vector3(10, 0, 0)}],
		],
		"hold": 0.35, "ease": 0.6,
	},
	# Low and long as she slides in, up over it, down, and back with it.
	&"devour": {
		"wind": [
			[0.45, {"Step": Vector3(0, -0.46, 0.35), "Lean": Vector3(5, 0, 0), "Neck1": Vector3(12, 0, 0), "Neck2": Vector3(2, 0, 0), "Neck3": Vector3(-6, 0, 0), "Head": Vector3(-14, 0, 0), "Jaw": Vector3(26, 0, 0), "Tail": Vector3(2, 0, 0), "Wings": Vector3(0.4, 6, -18)}],
			[0.86, {"Step": Vector3(0, -0.12, -0.15), "Lean": Vector3(-5, 0, 0), "Neck1": Vector3(-24, 0, 0), "Neck2": Vector3(-18, 0, 0), "Neck3": Vector3(-6, 0, 0), "Head": Vector3(-6, 0, 0), "Jaw": Vector3(50, 0, 0), "Wings": Vector3(0.1, 24, -8)}],
			[1.0, {"Step": Vector3(0, -0.4, 0.8), "Lean": Vector3(8, 0, 0), "Neck1": Vector3(24, 0, 0), "Neck2": Vector3(14, 0, 0), "Neck3": Vector3(4, 0, 0), "Head": Vector3(6, 0, 0)}],
		],
		"blow": [
			[0.05, {"Jaw": Vector3(-3, 0, 0), "Neck1": Vector3(30, 0, 0), "Step": Vector3(0, -0.48, 1.0), "Wings": Vector3(0.0, -6, 8)}],
			[0.2, {"Step": Vector3(0, -0.1, 0.0), "Neck1": Vector3(4, 10, 0), "Neck2": Vector3(-10, 8, 0), "Head": Vector3(-10, 12, 12)}],
			[0.34, {"Neck1": Vector3(-10, -8, 0), "Head": Vector3(-12, -12, -10)}],
			[0.55, {"Step": Vector3(0, 0.05, -0.2), "Lean": Vector3(-3, 0, 0), "Neck1": Vector3(-20, 0, 0), "Neck2": Vector3(-16, 0, 0), "Neck3": Vector3(-10, 0, 0), "Head": Vector3(-16, 0, 0), "Jaw": Vector3(24, 0, 0), "Nest": Vector3(0.5, 0.6, 0)}],
		],
		"hold": 0.25, "ease": 0.7,
	},
	# Down into her legs, off with one hard beat. In the air she flies by herself.
	&"take_wing": {
		"wind": [
			[0.35, {"Step": Vector3(0, -0.62, 0.1), "Lean": Vector3(4, 0, 0), "Neck1": Vector3(10, 0, 0), "Head": Vector3(4, 0, 0), "Wings": Vector3(0.1, 34, 0), "Tail": Vector3(1, 0, 0)}],
			[0.55, {"Step": Vector3(0, -0.5, 0.0), "Wings": Vector3(0.0, 58, -4)}],
			[0.72, {"Step": Vector3(0, 0.5, 0.2), "Lean": Vector3(-14, 0, 0), "Neck1": Vector3(-8, 0, 0), "Head": Vector3(8, 0, 0), "Jaw": Vector3(26, 0, 0), "Wings": Vector3(0.0, -40, 6), "Tail": Vector3(-3, 0, 0)}],
			[1.0, {"Step": Vector3(0, 0.1, 0.0), "Lean": Vector3(-4, 0, 0), "Wings": Vector3(0.0, 30, 0), "Jaw": Vector3(8, 0, 0)}],
		],
		"blow": [[0.05, {}]],
		"hold": 0.0, "ease": 0.35,
	},
	# Thrown back with a roar; the right leg gives way; down on her chest; once more round to her eggs; and down.
	&"death": {
		"wind": [
			[0.04, {"Step": Vector3(0, 0.16, -0.5), "Lean": Vector3(-10, 0, 4), "Neck1": Vector3(-26, 0, 0), "Neck2": Vector3(-20, 0, 0), "Neck3": Vector3(-10, 0, 0), "Head": Vector3(-18, 0, 0), "Jaw": Vector3(52, 0, 0),
					"Wings": Vector3(0.0, 54, -12), "Nest": Vector3(1.2, 1.6, 0), "Tail": Vector3(3, 7, 0)}],
			[0.13, {"Step": Vector3(-0.15, -0.05, -0.3), "Lean": Vector3(-5, -5, -4), "Neck1": Vector3(-20, -12, 0), "Head": Vector3(-14, -14, -10), "HandR": Vector3(-0.35, 0, 0.25), "Wings": Vector3(0.0, 36, -6), "Tail": Vector3(2, -8, 0)}],
			[0.225, {"Step": Vector3(-0.3, -0.52, 0.35), "Lean": Vector3(9, -4, -9), "Hips": Vector3(-6, 0, 5), "Neck1": Vector3(16, -4, 0), "Neck2": Vector3(10, 0, 0), "Neck3": Vector3(0, 0, 0), "Head": Vector3(-8, 0, -6), "Jaw": Vector3(22, 0, 0),
					"HandR": Vector3(-0.75, 0, 0.55), "PawR": Vector3(0, -30, 0), "Wings": Vector3(0.1, -14, 14), "Nest": Vector3(0.7, 1.2, 0), "Tail": Vector3(-1, 4, 0)}],
			[0.37, {"Step": Vector3(-0.22, -0.4, 0.15), "Lean": Vector3(1, 0, -5), "Hips": Vector3(-3, 0, 2), "Neck1": Vector3(-14, 24, 0), "Neck2": Vector3(-16, 28, 0), "Neck3": Vector3(-10, 24, 0), "Head": Vector3(-2, 22, 14), "Jaw": Vector3(12, 0, 0),
					"Wings": Vector3(0.0, 10, 4), "Nest": Vector3(0.8, 0.5, 0)}],
			[0.46, {"Head": Vector3(4, 26, 18), "Jaw": Vector3(16, 0, 0)}],
			[0.53, {"Step": Vector3(0.08, -0.6, 0.3), "Lean": Vector3(3, 0, 4), "Hips": Vector3(2, 0, -3), "HandL": Vector3(0.65, 0, 0.6), "PawL": Vector3(0, 30, 0), "Neck1": Vector3(20, 16, 0), "Neck2": Vector3(18, 12, 0), "Neck3": Vector3(8, 8, 0), "Head": Vector3(-14, 4, 10),
					"Wings": Vector3(0.2, -30, 16), "Nest": Vector3(0.9, 0.1, 0), "Tail": Vector3(-2, 6, 0)}],
			[0.6, {"Neck1": Vector3(26, 16, 0), "Neck2": Vector3(22, 12, 0), "Head": Vector3(-24, 4, 20), "Jaw": Vector3(24, 0, 0), "Wings": Vector3(0.25, -24, 18)}],
			[0.72, {"Step": Vector3(0.08, -0.64, 0.3), "Jaw": Vector3(7, 0, 0), "Wings": Vector3(0.35, -28, 20), "Nest": Vector3(0.8, 0.0, 0)}],
		],
		"blow": [], "hold": 10.0, "ease": 1.0,
	},
}

const NECK_PARTS := 3
const TAIL_PARTS := 6

## Pose -> name -> [[true once it is after the blow, share or seconds, value], ...].
static var _tracks: Dictionary[StringName, Dictionary] = {}


static func tracks_of(pose: StringName) -> Dictionary:
	if _tracks.has(pose):
		return _tracks[pose]
	var tracks := {}
	var motion: Dictionary = MOTIONS.get(pose, {})
	for part: String in ["wind", "blow"]:
		for key: Array in motion.get(part, []):
			var keys := spelled_out(key[1])
			for bone: String in keys:
				(tracks.get_or_add(bone, []) as Array).append([part == "blow", key[0], keys[bone]])
	_tracks[pose] = tracks
	return tracks


## Neck and Tail stand for each of their parts.
static func spelled_out(keys: Dictionary) -> Dictionary:
	var out := {}
	for bone: String in keys:
		if bone == "Neck" or bone == "Tail":
			for i in (NECK_PARTS if bone == "Neck" else TAIL_PARTS):
				out["%s%d" % [bone, i + 1]] = keys[bone]
		else:
			out[bone] = keys[bone]
	return out


## The value of a track at so many seconds: wind is how long the wind-up takes, blown the second the blow fell, INF while
## it has not.
static func value_at(track: Array, seconds: float, wind: float, blown: float) -> Vector3:
	var before := 0.0
	var value := Vector3.ZERO
	for key: Array in track:
		var at: float = blown + key[1] if key[0] else minf(key[1] * wind, blown)
		if at == INF:
			break
		if seconds < at:
			return value.lerp(key[2], smoothstep(0.0, 1.0, (seconds - before) / maxf(at - before, 0.001)))
		before = at
		value = key[2]
	return value


## The second the last key of a pose falls at.
static func last_key(pose: StringName, wind: float, blown: float) -> float:
	var blows: Array = (MOTIONS.get(pose, {}) as Dictionary).get("blow", [])
	return wind if blows.is_empty() else blown + (blows[-1][0] as float)
