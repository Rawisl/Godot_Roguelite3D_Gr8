class_name ShadowDragonMotions
extends RefCounted
## What the body of the Shadow Dragon does in each of its poses, as keys in time.
##     "wind": [[share of the wind-up, keys], ...]    "blow": [[seconds after the blow, keys], ...]
## "stays" keeps it in a pose without a blow until it is told to let go. "hold" is how long it stays in the last key, "ease"
## how long it takes to come out of it, "release" what it goes to once a blow that lasts is over.
## Keys: Step metres its body moves, Lean, Chest, Hips, Neck (each of its four parts), Neck1 to Neck4, Head, Jaw, Tail (each
## of its six parts) degrees; Wings [0 folded to 1 open, degrees raised, degrees drawn back]; HandL to FootR metres a foot
## is from where it stands; PawL and PawR degrees a front paw is turned; Curl.x how straight the tail is drawn, 1 for
## wholly. A key that is not named again stays.

const MOTIONS: Dictionary[StringName, Dictionary] = {
	# The neck is drawn back into a bow and let go: the head arrives first and holds on while the neck comes back.
	&"bite": {
		"wind": [
			[0.4, {"Step": Vector3(0, -0.15, -0.4), "Neck1": Vector3(-24, 0, 0), "Neck2": Vector3(-20, 0, 0), "Neck3": Vector3(12, 0, 0), "Neck4": Vector3(20, 0, 0), "Head": Vector3(6, 0, 0),
					"Jaw": Vector3(16, 0, 0)}],
			[0.84, {"Step": Vector3(0, -0.35, -0.95), "Lean": Vector3(-5, 0, 0), "Neck1": Vector3(-44, 0, 0), "Neck2": Vector3(-34, 0, 0), "Neck3": Vector3(30, 0, 0), "Neck4": Vector3(36, 0, 0),
					"Head": Vector3(2, 0, 0), "Jaw": Vector3(40, 0, 0), "Tail": Vector3(2, 4, 0), "Wings": Vector3(0.12, 8, 6)}],
			[1.0, {"Step": Vector3(0, -0.4, 0.3), "Neck1": Vector3(-6, 0, 0), "Neck2": Vector3(0, 0, 0), "Neck3": Vector3(8, 0, 0), "Neck4": Vector3(4, 0, 0), "Head": Vector3(-14, 0, 0)}],
		],
		"blow": [
			[0.05, {"Step": Vector3(0, -0.6, 1.5), "Lean": Vector3(8, 0, 0), "Neck1": Vector3(32, 0, 0), "Neck2": Vector3(14, 0, 0), "Neck3": Vector3(-8, 0, 0), "Neck4": Vector3(-16, 0, 0),
					"Head": Vector3(-24, 0, 0), "Jaw": Vector3(40, 0, 0), "Tail": Vector3(-1, 0, 0), "Curl": Vector3(0.6, 0, 0)}],
			[0.1, {"Jaw": Vector3(-3, 0, 0)}],
			[0.24, {"Step": Vector3(0, -0.5, 0.95), "Neck1": Vector3(14, 0, 0), "Neck2": Vector3(22, 0, 0), "Neck3": Vector3(10, 0, 0), "Neck4": Vector3(-8, 0, 0), "Head": Vector3(-12, 8, 8)}],
			[0.42, {"Neck1": Vector3(2, 0, 0), "Neck2": Vector3(12, 0, 0), "Neck3": Vector3(16, 0, 0), "Head": Vector3(-10, -6, -6)}],
		],
		"hold": 0.05, "ease": 0.6,
	},
	# The breast fills as the head goes up and back; it pours with the head held still.
	&"breath": {
		"wind": [
			[0.45, {"Step": Vector3(0, -0.05, -0.4), "Neck1": Vector3(-22, 0, 0), "Neck2": Vector3(-16, 0, 0), "Neck3": Vector3(-4, 0, 0), "Neck4": Vector3(4, 0, 0), "Head": Vector3(-4, 0, 0),
					"Jaw": Vector3(4, 0, 0)}],
			[0.86, {"Step": Vector3(0, 0.1, -0.75), "Lean": Vector3(-8, 0, 0), "Neck1": Vector3(-36, 0, 0), "Neck2": Vector3(-26, 0, 0), "Neck3": Vector3(-8, 0, 0), "Neck4": Vector3(8, 0, 0),
					"Head": Vector3(-10, 0, 0), "Jaw": Vector3(12, 0, 0), "Wings": Vector3(0.2, 10, 0), "Tail": Vector3(2, 0, 0)}],
			[1.0, {"Neck1": Vector3(0, 0, 0), "Neck2": Vector3(4, 0, 0), "Neck3": Vector3(8, 0, 0), "Neck4": Vector3(6, 0, 0), "Head": Vector3(4, 0, 0), "Jaw": Vector3(40, 0, 0)}],
		],
		"blow": [
			[0.08, {"Step": Vector3(0, -0.45, 0.65), "Lean": Vector3(6, 0, 0), "Neck1": Vector3(18, 0, 0), "Neck2": Vector3(14, 0, 0), "Neck3": Vector3(2, 0, 0), "Neck4": Vector3(-2, 0, 0),
					"Head": Vector3(-2, 0, 0), "Jaw": Vector3(44, 0, 0)}],
		],
		"release": [0.35, {"Step": Vector3(0, -0.3, 0.1), "Neck1": Vector3(6, 0, 0), "Neck2": Vector3(18, 0, 0), "Neck3": Vector3(14, 0, 0), "Neck4": Vector3(4, 0, 0), "Head": Vector3(4, 0, 0), "Jaw": Vector3(12, 0, 0)}],
		"hold": 0.1, "ease": 0.8,
	},
	# Into the ground as into water: the head goes in, the rest runs after it. ShadowDragonModel.dive() lets the bones down.
	&"dive": {
		"wind": [
			[0.35, {"Step": Vector3(0, -0.2, 0.2), "Neck1": Vector3(20, 0, 0), "Neck2": Vector3(26, 0, 0), "Neck3": Vector3(20, 0, 0), "Neck4": Vector3(10, 0, 0), "Head": Vector3(10, 0, 0),
					"Wings": Vector3(0.0, -6, 6), "Curl": Vector3(0.5, 0, 0)}],
			[1.0, {"Step": Vector3(0, -0.5, 1.4), "Lean": Vector3(10, 0, 0), "Neck1": Vector3(34, 0, 0), "Neck2": Vector3(22, 0, 0), "Neck3": Vector3(8, 0, 0), "Neck4": Vector3(0, 0, 0),
					"Head": Vector3(0, 0, 0), "HandL": Vector3(0, 0, 0.7), "HandR": Vector3(0, 0, 0.3), "Tail": Vector3(4, 0, 0), "Curl": Vector3(1, 0, 0)}],
		],
		"blow": [], "stays": true, "hold": 0.0, "ease": 0.2,
	},
	# Out of the ground with its back arched, then the neck shoots up and the wings are thrown open.
	&"emerge": {
		"wind": [
			[0.3, {"Step": Vector3(0, -0.1, -0.3), "Lean": Vector3(8, 0, 0), "Chest": Vector3(12, 0, 0), "Hips": Vector3(-14, 0, 0), "Neck1": Vector3(36, 0, 0), "Neck2": Vector3(30, 0, 0),
					"Neck3": Vector3(18, 0, 0), "Head": Vector3(14, 0, 0), "Wings": Vector3(0.0, 0, 0)}],
			[0.62, {"Neck1": Vector3(-12, 0, 0), "Neck2": Vector3(8, 0, 0), "Neck3": Vector3(12, 0, 0), "Jaw": Vector3(16, 0, 0)}],
			[1.0, {"Step": Vector3(0, 0.3, 0.2), "Lean": Vector3(-14, 0, 0), "Chest": Vector3(-4, 0, 0), "Hips": Vector3(4, 0, 0), "Neck1": Vector3(-34, 0, 0), "Neck2": Vector3(-18, 0, 0),
					"Neck3": Vector3(-8, 0, 0), "Neck4": Vector3(-4, 0, 0), "Head": Vector3(-18, 0, 0), "Jaw": Vector3(50, 0, 0), "Wings": Vector3(1.0, 38, -8), "Tail": Vector3(2, 0, 0)}],
		],
		"blow": [
			[0.25, {"Step": Vector3(0, 0.1, 0.2), "Neck1": Vector3(-30, 0, 0), "Head": Vector3(-14, 0, 0)}],
			[0.55, {"Step": Vector3(0, -0.35, 0.1), "Lean": Vector3(0, 0, 0), "Neck1": Vector3(-6, 0, 0), "Neck2": Vector3(0, 0, 0), "Neck3": Vector3(4, 0, 0), "Head": Vector3(0, 0, 0), "Jaw": Vector3(8, 0, 0),
					"Wings": Vector3(0.6, 6, 6)}],
		],
		"hold": 0.05, "ease": 0.6,
	},
	# Down on its hind legs, both paws up, and into the ground with the whole breast behind them.
	&"plant": {
		"wind": [
			[0.32, {"Step": Vector3(0, -0.55, -0.4), "Neck1": Vector3(10, 0, 0), "Neck2": Vector3(6, 0, 0), "Lean": Vector3(3, 0, 0)}],
			[0.82, {"Step": Vector3(0, 0.75, -1.0), "Lean": Vector3(-36, 0, 0), "HandL": Vector3(0.25, 3.3, 0.9), "HandR": Vector3(-0.25, 3.3, 0.9), "PawL": Vector3(-35, 0, -10), "PawR": Vector3(-35, 0, 10),
					"Neck1": Vector3(-10, 0, 0), "Neck2": Vector3(6, 0, 0), "Neck3": Vector3(12, 0, 0), "Neck4": Vector3(8, 0, 0), "Head": Vector3(8, 0, 0), "Jaw": Vector3(14, 0, 0), "Wings": Vector3(0.3, 18, 0), "Tail": Vector3(-1, 0, 0)}],
			[1.0, {"Step": Vector3(0, 0.0, 0.1), "Lean": Vector3(-4, 0, 0), "HandL": Vector3(0.2, 1.8, 1.4), "HandR": Vector3(-0.2, 1.8, 1.4), "PawL": Vector3(0, 0, 0), "PawR": Vector3(0, 0, 0)}],
		],
		"blow": [
			[0.06, {"Step": Vector3(0, -0.85, 0.7), "Lean": Vector3(10, 0, 0), "HandL": Vector3(0.3, 0, 1.1), "HandR": Vector3(-0.3, 0, 1.1), "Neck1": Vector3(12, 0, 0), "Neck2": Vector3(2, 0, 0),
					"Neck3": Vector3(-6, 0, 0), "Neck4": Vector3(-6, 0, 0), "Head": Vector3(-12, 0, 0), "Jaw": Vector3(26, 0, 0), "Wings": Vector3(0.3, -4, 8), "Tail": Vector3(3, 0, 0)}],
			[0.5, {"Step": Vector3(0, -0.75, 0.6), "Jaw": Vector3(8, 0, 0)}],
		],
		"hold": 0.35, "ease": 0.7,
	},
	# The right paw goes up with the breast turned away; shoulder, breast and head follow it down, the tail is flung the other way.
	&"rake": {
		"wind": [
			[0.35, {"Step": Vector3(0.12, -0.3, -0.35), "HandR": Vector3(-0.4, 1.0, 0.1), "Neck1": Vector3(-10, 0, 0), "Neck2": Vector3(-6, 0, 0)}],
			[0.84, {"Step": Vector3(0.25, -0.1, -0.8), "Lean": Vector3(-14, -10, 6), "Chest": Vector3(-4, -16, 0), "HandR": Vector3(-0.9, 3.7, 0.7), "PawR": Vector3(-50, -10, 20),
					"Neck1": Vector3(-24, 6, 0), "Neck2": Vector3(-14, 4, 0), "Neck3": Vector3(10, 4, 0), "Neck4": Vector3(14, 0, 0), "Head": Vector3(6, 6, 6), "Jaw": Vector3(12, 0, 0),
					"Tail": Vector3(0, 6, 0), "Wings": Vector3(0.25, 12, 0)}],
			[1.0, {"Step": Vector3(0.05, -0.25, 0.4), "Lean": Vector3(2, 4, 0), "Chest": Vector3(4, 6, 0), "HandR": Vector3(0.1, 2.2, 2.4), "PawR": Vector3(-20, 15, 10)}],
		],
		"blow": [
			[0.07, {"Step": Vector3(-0.2, -0.65, 1.1), "Lean": Vector3(12, 14, -6), "Chest": Vector3(6, 16, 0), "HandR": Vector3(1.3, 0.5, 2.4), "PawR": Vector3(15, 30, 0),
					"Neck1": Vector3(14, -4, 0), "Neck2": Vector3(4, -4, 0), "Neck3": Vector3(-6, 0, 0), "Neck4": Vector3(-8, 0, 0), "Head": Vector3(-4, -4, -6), "Jaw": Vector3(26, 0, 0),
					"Tail": Vector3(1, -13, 0), "Curl": Vector3(1, 0, 0), "Wings": Vector3(0.35, -8, 8)}],
			[0.16, {"HandR": Vector3(1.6, 0, 1.6), "PawR": Vector3(0, 25, 0)}],
			[0.5, {"Step": Vector3(-0.2, -0.5, 0.9), "Tail": Vector3(0, -6, 0), "Jaw": Vector3(8, 0, 0)}],
		],
		"hold": 0.25, "ease": 0.7,
	},
	# Flat to the ground, then one line from the snout to the end of the tail; the front paws take the ground first.
	&"dash": {
		"wind": [
			[0.45, {"Step": Vector3(0, -0.6, -0.4), "Neck1": Vector3(24, 0, 0), "Neck2": Vector3(10, 0, 0), "Neck3": Vector3(-8, 0, 0), "Neck4": Vector3(-10, 0, 0), "Head": Vector3(-14, 0, 0),
					"Wings": Vector3(0.0, -8, 10)}],
			[0.9, {"Step": Vector3(0, -1.0, -0.95), "Lean": Vector3(2, 0, 0), "Neck1": Vector3(32, 0, 0), "Neck2": Vector3(8, 0, 0), "Neck3": Vector3(-14, 0, 0), "Neck4": Vector3(-14, 0, 0),
					"HandL": Vector3(0.1, 0, -0.5), "HandR": Vector3(-0.1, 0, -0.2), "Jaw": Vector3(10, 0, 0), "Tail": Vector3(5, 0, 0), "Curl": Vector3(0.7, 0, 0)}],
			[1.0, {"Step": Vector3(0, -0.95, -0.2)}],
		],
		"blow": [
			[0.05, {"Step": Vector3(0, -0.6, 0.9), "Lean": Vector3(0, 0, 0), "Neck1": Vector3(26, 0, 0), "Neck2": Vector3(6, 0, 0), "Neck3": Vector3(-8, 0, 0), "Neck4": Vector3(-10, 0, 0),
					"Head": Vector3(-14, 0, 0), "Jaw": Vector3(24, 0, 0), "HandL": Vector3(-0.2, 0.75, -2.5), "HandR": Vector3(0.2, 0.75, -2.3), "PawL": Vector3(80, 0, 0), "PawR": Vector3(80, 0, 0),
					"FootL": Vector3(-0.1, 0.6, -2.0), "FootR": Vector3(0.1, 0.6, -2.2), "Tail": Vector3(2, 0, 0), "Curl": Vector3(1, 0, 0), "Wings": Vector3(0.0, -10, 14)}],
			[0.36, {"HandL": Vector3(-0.1, 0.9, 0.2), "PawL": Vector3(0, 0, 0), "PawR": Vector3(0, 0, 0)}],
			[0.46, {"Step": Vector3(0, -1.0, 0.4), "HandL": Vector3(0.1, 0, 1.1), "HandR": Vector3(-0.1, 0, 0.8), "FootL": Vector3(0, 0, 0), "FootR": Vector3(0, 0, 0.3), "Lean": Vector3(6, 0, 0),
					"Neck1": Vector3(10, 0, 0), "Neck2": Vector3(8, 0, 0), "Neck3": Vector3(0, 0, 0)}],
			[0.8, {"Step": Vector3(0, -0.6, 0.2), "Jaw": Vector3(8, 0, 0), "Tail": Vector3(0, 5, 0), "Curl": Vector3(0.2, 0, 0)}],
		],
		"hold": 0.1, "ease": 0.7,
	},
	# Low over the ground, the wings flat out to both sides, the neck bent up and the howl thrown ahead.
	&"howl_night": {
		"wind": [
			[0.4, {"Step": Vector3(0, -0.4, -0.3), "Neck1": Vector3(14, 0, 0), "Neck2": Vector3(16, 0, 0), "Neck3": Vector3(6, 0, 0), "Head": Vector3(0, 0, 0), "Wings": Vector3(0.2, 0, 0)}],
			[0.86, {"Step": Vector3(0, -0.8, -0.5), "Neck1": Vector3(22, 0, 0), "Neck2": Vector3(20, 0, 0), "Neck3": Vector3(6, 0, 0), "Neck4": Vector3(-4, 0, 0), "Head": Vector3(-6, 0, 0),
					"Wings": Vector3(0.75, -4, 0), "Jaw": Vector3(8, 0, 0), "HandL": Vector3(0.4, 0, 0.4), "HandR": Vector3(-0.4, 0, 0.4)}],
			[1.0, {"Neck1": Vector3(-8, 0, 0), "Neck2": Vector3(-8, 0, 0), "Neck3": Vector3(6, 0, 0), "Jaw": Vector3(36, 0, 0)}],
		],
		"blow": [
			[0.1, {"Step": Vector3(0, -0.85, 0.3), "Lean": Vector3(3, 0, 0), "Neck1": Vector3(-30, 0, 0), "Neck2": Vector3(-14, 0, 0), "Neck3": Vector3(16, 0, 0), "Neck4": Vector3(20, 0, 0),
					"Head": Vector3(-2, 0, 0), "Jaw": Vector3(48, 0, 0), "Wings": Vector3(1.0, -8, -10), "Tail": Vector3(1, 0, 0)}],
		],
		"release": [0.5, {"Step": Vector3(0, -0.5, 0.1), "Neck1": Vector3(-8, 0, 0), "Neck2": Vector3(0, 0, 0), "Neck3": Vector3(8, 0, 0), "Neck4": Vector3(6, 0, 0), "Jaw": Vector3(8, 0, 0), "Wings": Vector3(0.7, -10, 4)}],
		"hold": 0.1, "ease": 0.8,
	},
	# Drawn together slowly, then as tall as it can be made: the neck straight up, the wings as wide as they go.
	&"howl_eclipse": {
		"wind": [
			[0.45, {"Step": Vector3(0, -0.6, -0.5), "Neck1": Vector3(26, 0, 0), "Neck2": Vector3(24, 0, 0), "Neck3": Vector3(10, 0, 0), "Neck4": Vector3(0, 0, 0), "Head": Vector3(-4, 0, 0), "Wings": Vector3(0.45, -4, 0)}],
			[0.88, {"Step": Vector3(0, -0.8, -0.6), "Lean": Vector3(4, 0, 0), "Wings": Vector3(0.8, 6, 0), "HandL": Vector3(0.3, 0, 0.2), "HandR": Vector3(-0.3, 0, 0.2)}],
			[1.0, {"Neck1": Vector3(-10, 0, 0), "Neck2": Vector3(-6, 0, 0), "Neck3": Vector3(-2, 0, 0), "Neck4": Vector3(0, 0, 0), "Head": Vector3(-6, 0, 0), "Jaw": Vector3(30, 0, 0)}],
		],
		"blow": [
			[0.14, {"Step": Vector3(0, 0.45, 0.1), "Lean": Vector3(-12, 0, 0), "Neck1": Vector3(-34, 0, 0), "Neck2": Vector3(-20, 0, 0), "Neck3": Vector3(-10, 0, 0), "Neck4": Vector3(-6, 0, 0),
					"Head": Vector3(-20, 0, 0), "Jaw": Vector3(54, 0, 0), "Wings": Vector3(1.0, 40, -14), "Tail": Vector3(3, 0, 0)}],
		],
		"release": [0.7, {"Step": Vector3(0, 0.1, 0), "Lean": Vector3(-6, 0, 0), "Neck1": Vector3(-26, 0, 0), "Neck2": Vector3(-12, 0, 0), "Neck3": Vector3(0, 0, 0), "Neck4": Vector3(8, 0, 0), "Head": Vector3(8, 0, 0),
				"Jaw": Vector3(8, 0, 0), "Wings": Vector3(1.0, 22, -4)}],
		"hold": 0.15, "ease": 1.0,
	},
	# Pressed to the ground under raised wings, then off it with one beat.
	&"rise": {
		"wind": [
			[0.4, {"Step": Vector3(0, -0.95, -0.2), "Neck1": Vector3(12, 0, 0), "Neck2": Vector3(6, 0, 0), "Head": Vector3(-6, 0, 0), "Wings": Vector3(1.0, 48, 0)}],
			[0.8, {"Step": Vector3(0, 0.35, 0), "Lean": Vector3(-12, 0, 0), "Neck1": Vector3(-6, 0, 0), "Wings": Vector3(1.0, -36, -6), "Curl": Vector3(0.7, 0, 0)}],
		],
		"blow": [], "hold": 0.0, "ease": 0.3,
	},
	# Hanging over the place, its neck bent down under it. The wings beat by themselves.
	&"rain": {
		"wind": [
			[0.75, {"Lean": Vector3(-14, 0, 0), "Neck1": Vector3(-16, 0, 0), "Neck2": Vector3(-8, 0, 0), "Neck3": Vector3(12, 0, 0), "Neck4": Vector3(18, 0, 0), "Head": Vector3(14, 0, 0), "Jaw": Vector3(14, 0, 0)}],
			[1.0, {"Neck1": Vector3(20, 0, 0), "Neck2": Vector3(26, 0, 0), "Neck3": Vector3(26, 0, 0), "Neck4": Vector3(16, 0, 0), "Head": Vector3(6, 0, 0), "Jaw": Vector3(42, 0, 0)}],
		],
		"blow": [
			[0.08, {"Lean": Vector3(-6, 0, 0), "Neck1": Vector3(26, 0, 0), "Neck2": Vector3(32, 0, 0), "Neck3": Vector3(28, 0, 0), "Neck4": Vector3(18, 0, 0), "Head": Vector3(6, 0, 0), "Jaw": Vector3(48, 0, 0)}],
		],
		"hold": 0.1, "ease": 0.3,
	},
	# Drawn up once more, then all of it comes down on its front paws.
	&"land": {
		"wind": [
			[0.45, {"Step": Vector3(0, 0.4, -0.2), "Lean": Vector3(-20, 0, 0), "Neck1": Vector3(-14, 0, 0), "Neck3": Vector3(10, 0, 0), "Head": Vector3(10, 0, 0), "Wings": Vector3(1.0, 52, 6), "Tail": Vector3(3, 0, 0)}],
			[0.95, {"Step": Vector3(0, 0, 0.2), "Lean": Vector3(4, 0, 0), "Wings": Vector3(0.9, 30, 10), "Jaw": Vector3(20, 0, 0), "HandL": Vector3(0.25, 0, 0.4), "HandR": Vector3(-0.25, 0, 0.4)}],
		],
		"blow": [
			[0.07, {"Step": Vector3(0, -1.1, 0.5), "Lean": Vector3(10, 0, 0), "Neck1": Vector3(20, 0, 0), "Neck2": Vector3(10, 0, 0), "Neck3": Vector3(-6, 0, 0), "Neck4": Vector3(-8, 0, 0), "Head": Vector3(-14, 0, 0),
					"Jaw": Vector3(34, 0, 0), "Wings": Vector3(1.0, -22, 4), "Tail": Vector3(5, 0, 0)}],
			[0.45, {"Step": Vector3(0, -0.7, 0.3), "Wings": Vector3(0.6, 4, 6), "Tail": Vector3(1, 0, 0), "Jaw": Vector3(8, 0, 0)}],
		],
		"hold": 0.1, "ease": 0.8,
	},
	# Struck to the heart: it rears with the wings flung open, staggers to one side, its front legs give way, and the neck comes
	# down last and lies along the ground.
	&"death": {
		"wind": [
			[0.13, {"Step": Vector3(0, 0.35, -0.7), "Lean": Vector3(-20, 0, 6), "Chest": Vector3(-6, 0, 0), "Neck1": Vector3(-34, 8, 0), "Neck2": Vector3(-24, 8, 0), "Neck3": Vector3(-10, 6, 0), "Neck4": Vector3(-6, 0, 0),
					"Head": Vector3(-22, 0, 14), "Jaw": Vector3(54, 0, 0), "Wings": Vector3(1.0, 46, -10), "HandL": Vector3(0.1, 1.6, 0.5), "HandR": Vector3(-0.2, 0.7, 0.3), "Tail": Vector3(3, 10, 0)}],
			[0.36, {"Step": Vector3(-0.5, 0.1, -0.4), "Lean": Vector3(-14, 0, -10), "Neck1": Vector3(-28, -14, 0), "Neck2": Vector3(-18, -14, 0), "Neck3": Vector3(-6, -10, 0), "Head": Vector3(-14, -8, -16), "Wings": Vector3(0.95, 18, 0),
					"HandL": Vector3(-0.1, 0.0, 0.7), "HandR": Vector3(-0.7, 0.0, 0.2), "Tail": Vector3(2, -12, 0)}],
			[0.55, {"Step": Vector3(0.45, -0.35, 0.1), "Lean": Vector3(2, 0, 12), "Neck1": Vector3(0, 14, 0), "Neck2": Vector3(6, 14, 0), "Neck3": Vector3(6, 10, 0), "Neck4": Vector3(4, 0, 0), "Head": Vector3(6, 6, 18), "Jaw": Vector3(24, 0, 0),
					"Wings": Vector3(0.85, 30, 0), "HandL": Vector3(0.6, 0.0, 0.3), "Tail": Vector3(0, 8, 0)}],
			[0.74, {"Step": Vector3(0.3, -1.45, 0.6), "Lean": Vector3(12, 0, 8), "Hips": Vector3(-8, 0, 0), "Neck1": Vector3(-14, 8, 0), "Neck2": Vector3(-6, 8, 0), "Neck3": Vector3(6, 0, 0), "Head": Vector3(-10, 0, 10), "Jaw": Vector3(40, 0, 0),
					"Wings": Vector3(0.95, -12, 6), "HandL": Vector3(0.9, 0.0, -0.5), "HandR": Vector3(-0.8, 0.0, -0.7)}],
			[0.92, {"Step": Vector3(0.35, -2.05, 0.6), "Lean": Vector3(3, 0, 16), "Hips": Vector3(-2, 0, -4), "Neck1": Vector3(24, 6, 0), "Neck2": Vector3(16, 8, 0), "Neck3": Vector3(-6, 8, 0), "Neck4": Vector3(-14, 6, 0), "Head": Vector3(-20, 0, 26),
					"Jaw": Vector3(30, 0, 0), "Wings": Vector3(0.9, -26, 10), "Tail": Vector3(-1, 7, 0)}],
			[1.0, {"Neck1": Vector3(20, 6, 0), "Jaw": Vector3(14, 0, 0), "Wings": Vector3(0.88, -22, 10)}],
		],
		"blow": [], "stays": true, "hold": 0.0, "ease": 1.0,
	},
	# It keeps looking where it looked while it comes apart.
	&"shatter": {
		"wind": [[0.7, {"Step": Vector3(0, -0.3, -0.2), "Neck1": Vector3(-12, 0, 0), "Neck2": Vector3(-8, 0, 0), "Neck3": Vector3(10, 0, 0), "Neck4": Vector3(10, 0, 0), "Jaw": Vector3(10, 0, 0), "Wings": Vector3(0.0, -4, 4)}]],
		"blow": [], "stays": true, "hold": 0.0, "ease": 0.45,
	},
	# Gone in a blink, the head bent the way it goes.
	&"slip": {
		"wind": [[0.6, {"Step": Vector3(0, -0.55, 0.3), "Lean": Vector3(4, 0, 0), "Neck1": Vector3(24, 0, 0), "Neck2": Vector3(20, 0, 0), "Neck3": Vector3(6, 0, 0), "Head": Vector3(10, 0, 0), "Wings": Vector3(0.0, -6, 8),
				"Curl": Vector3(0.6, 0, 0)}]],
		"blow": [], "stays": true, "hold": 0.0, "ease": 0.35,
	},
}

const NECKS := 4
const TAILS := 6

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
		var parts := NECKS if bone == "Neck" else TAILS if bone == "Tail" else 0
		for i in parts:
			out["%s%d" % [bone, i + 1]] = keys[bone]
		if parts == 0:
			out[bone] = keys[bone]
	return out


## The value of a track at so many seconds: wind is how long the wind-up takes, blown the second the blow fell, INF while it
## has not.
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
