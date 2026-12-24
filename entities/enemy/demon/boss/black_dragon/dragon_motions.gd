class_name DragonMotions
extends RefCounted
## What the body of the Black Dragon does in each of its poses, as keys in time.
##     "wind": [[share of the wind-up, keys], ...]    "blow": [[seconds after the blow, keys], ...]
## "stays" keeps it in a pose without a blow until it is told to let go. "hold" is how long it stays in the last key, "ease" how long it takes to come out of it.
## Keys: Step metres its body moves, Lean, Chest, Hips, Neck (each of its three parts), Neck1 to Neck3, Head, Jaw,
## Tail (each of its five parts) degrees; Wings [0 folded to 1 open, degrees raised, degrees drawn back]; HandL and HandR
## metres a front paw is from where it stands; PawL and PawR degrees it is turned. A key that is not named again stays.

const MOTIONS: Dictionary[StringName, Dictionary] = {
	# Down on its hind legs, the paw up and open, then across and into the ground with the shoulder behind it.
	&"claw": {
		"wind": [
			[0.35, {"Step": Vector3(0.15, -0.28, -0.35), "Lean": Vector3(-3, 0, 0), "HandR": Vector3(-0.7, 0.9, 0.3), "Neck": Vector3(-4, 0, 0)}],
			[0.8, {"Step": Vector3(0.3, -0.12, -0.7), "Lean": Vector3(-13, -10, 5), "Chest": Vector3(-6, -14, 0), "HandR": Vector3(-1.5, 3.3, 1.1), "PawR": Vector3(-50, -15, 25),
					"Neck": Vector3(-7, 6, 4), "Head": Vector3(8, 6, 8), "Jaw": Vector3(14, 0, 0), "Tail": Vector3(-2, 8, 0), "Wings": Vector3(0.35, 14, 0)}],
			[0.88, {"HandR": Vector3(-1.6, 3.5, 0.9)}],
			[1.0, {"Step": Vector3(0.0, -0.25, 0.4), "Lean": Vector3(4, 4, 0), "Chest": Vector3(4, 6, 0), "HandR": Vector3(0.3, 2.1, 2.5), "PawR": Vector3(-20, 20, 10)}],
		],
		"blow": [
			[0.07, {"Step": Vector3(-0.25, -0.46, 1.0), "Lean": Vector3(12, 14, -6), "Chest": Vector3(6, 16, 0), "HandR": Vector3(1.6, 0.9, 2.6), "PawR": Vector3(15, 35, 0),
					"Neck": Vector3(6, -5, 0), "Head": Vector3(4, -4, -6), "Jaw": Vector3(26, 0, 0), "Tail": Vector3(2, -10, 0), "Wings": Vector3(0.45, -10, 6)}],
			[0.16, {"HandR": Vector3(1.9, 0.0, 1.7), "PawR": Vector3(0, 30, 0), "Step": Vector3(-0.3, -0.56, 1.05)}],
			[0.34, {"Step": Vector3(-0.25, -0.43, 0.9), "Jaw": Vector3(8, 0, 0)}],
		],
		"hold": 0.1, "ease": 0.6,
	},
	# The neck is drawn back into a bow and let go; the head arrives last and shakes what it holds.
	&"bite": {
		"wind": [
			[0.45, {"Step": Vector3(0, -0.12, -0.45), "Neck1": Vector3(-14, 0, 0), "Neck2": Vector3(-14, 0, 0), "Neck3": Vector3(4, 0, 0), "Head": Vector3(14, 0, 0), "Jaw": Vector3(14, 0, 0)}],
			[0.86, {"Step": Vector3(0, -0.28, -0.95), "Lean": Vector3(-5, 0, 0), "Neck1": Vector3(-30, 0, 0), "Neck2": Vector3(-24, 0, 0), "Neck3": Vector3(20, 0, 0),
					"Head": Vector3(26, 0, 0), "Jaw": Vector3(42, 0, 0), "Tail": Vector3(4, 0, 0), "Wings": Vector3(0.2, 12, 8)}],
			[1.0, {"Step": Vector3(0, -0.34, 0.5), "Neck1": Vector3(22, 0, 0), "Neck2": Vector3(8, 0, 0), "Neck3": Vector3(6, 0, 0), "Head": Vector3(-4, 0, 0)}],
		],
		"blow": [
			[0.05, {"Step": Vector3(0, -0.59, 1.5), "Lean": Vector3(9, 0, 0), "Neck1": Vector3(38, 0, 0), "Neck2": Vector3(16, 0, 0), "Neck3": Vector3(-8, 0, 0),
					"Head": Vector3(-24, 0, 0), "Jaw": Vector3(40, 0, 0), "Tail": Vector3(-3, 0, 0), "Wings": Vector3(0.3, -8, 14)}],
			[0.1, {"Jaw": Vector3(-3, 0, 0)}],
			[0.24, {"Neck1": Vector3(30, 0, 0), "Neck2": Vector3(14, 0, 0), "Head": Vector3(-6, 14, 10), "Step": Vector3(0, -0.5, 1.0)}],
			[0.36, {"Head": Vector3(-6, -14, -10)}],
			[0.48, {"Head": Vector3(-4, 6, 4)}],
		],
		"hold": 0.05, "ease": 0.65,
	},
	# With its back turned: the hips swing first and the blade at the end of the tail comes round last.
	&"tail": {
		"wind": [
			[0.5, {"Step": Vector3(0, -0.25, 0.2), "Hips": Vector3(0, 6, 0), "Tail": Vector3(-1, 9, 0), "Neck": Vector3(-3, -14, 0)}],
			[0.84, {"Step": Vector3(-0.25, -0.43, 0.35), "Lean": Vector3(3, 12, 5), "Hips": Vector3(0, 16, 0), "Tail": Vector3(1, 19, 0), "Neck": Vector3(-2, -26, 0),
					"Head": Vector3(6, -20, 0), "Jaw": Vector3(10, 0, 0), "Wings": Vector3(0.3, 16, 0)}],
			[1.0, {"Lean": Vector3(3, -4, 0), "Hips": Vector3(-3, -8, 0), "Tail": Vector3(-5, 4, 0)}],
		],
		"blow": [
			[0.1, {"Step": Vector3(0.3, -0.5, 0.1), "Lean": Vector3(4, -14, -6), "Hips": Vector3(-4, -20, 0), "Tail": Vector3(-5, -17, 0), "Neck": Vector3(2, 14, 0),
					"Head": Vector3(6, 10, 0), "Jaw": Vector3(20, 0, 0), "Wings": Vector3(0.4, -6, 0)}],
			[0.3, {"Tail": Vector3(-3, -23, 0), "Hips": Vector3(-2, -23, 0)}],
			[0.5, {"Tail": Vector3(0, -15, 0), "Hips": Vector3(0, -14, 0), "Jaw": Vector3(6, 0, 0)}],
		],
		"hold": 0.1, "ease": 0.8,
	},
	# Up on its toes under wings drawn tight, down with them, and they spring back a little.
	&"wings": {
		"wind": [
			[0.45, {"Wings": Vector3(1.0, 14, 0), "Step": Vector3(0, -0.19, -0.1), "Neck": Vector3(3, 0, 0)}],
			[0.85, {"Wings": Vector3(1.0, 52, 6), "Step": Vector3(0, 0.2, -0.55), "Lean": Vector3(-14, 0, 0), "Neck": Vector3(-7, 0, 0), "Head": Vector3(14, 0, 0),
					"Jaw": Vector3(12, 0, 0), "Tail": Vector3(2, 0, 0)}],
			[1.0, {"Wings": Vector3(1.0, 20, -4)}],
		],
		"blow": [
			[0.08, {"Wings": Vector3(1.0, -40, -14), "Step": Vector3(0, -0.46, 0.55), "Lean": Vector3(9, 0, 0), "Neck": Vector3(9, 0, 0), "Head": Vector3(-8, 0, 0),
					"Jaw": Vector3(30, 0, 0), "Tail": Vector3(5, 0, 0)}],
			[0.2, {"Wings": Vector3(1.0, -42, -14)}],
			[0.42, {"Wings": Vector3(0.95, -8, 0), "Step": Vector3(0, -0.25, 0.3), "Jaw": Vector3(8, 0, 0)}],
		],
		"hold": 0.1, "ease": 0.8,
	},
	# Its breast fills as the neck goes up and back; it pours with the head low and shaking, and breathes out after.
	&"breath": {
		"wind": [
			[0.5, {"Step": Vector3(0, -0.06, -0.45), "Neck1": Vector3(-14, 0, 0), "Neck2": Vector3(-14, 0, 0), "Neck3": Vector3(-8, 0, 0), "Head": Vector3(6, 0, 0), "Jaw": Vector3(4, 0, 0)}],
			[0.86, {"Step": Vector3(0, 0.05, -0.8), "Lean": Vector3(-8, 0, 0), "Neck1": Vector3(-24, 0, 0), "Neck2": Vector3(-20, 0, 0), "Neck3": Vector3(-14, 0, 0),
					"Head": Vector3(10, 0, 0), "Jaw": Vector3(14, 0, 0), "Wings": Vector3(0.55, 16, 0), "Tail": Vector3(-3, 0, 0)}],
			[1.0, {"Neck1": Vector3(6, 0, 0), "Neck2": Vector3(4, 0, 0), "Neck3": Vector3(4, 0, 0), "Jaw": Vector3(40, 0, 0)}],
		],
		"blow": [
			[0.08, {"Step": Vector3(0, -0.46, 0.6), "Lean": Vector3(7, 0, 0), "Neck1": Vector3(26, 0, 0), "Neck2": Vector3(16, 0, 0), "Neck3": Vector3(4, 0, 0),
					"Head": Vector3(-32, 0, 0), "Jaw": Vector3(46, 0, 0), "Wings": Vector3(0.6, 2, 10), "Tail": Vector3(3, 0, 0)}],
		],
		"release": [0.3, {"Neck1": Vector3(30, 0, 0), "Neck2": Vector3(24, 0, 0), "Neck3": Vector3(14, 0, 0), "Head": Vector3(-6, 0, 0), "Jaw": Vector3(16, 0, 0), "Step": Vector3(0, -0.43, 0.2)}],
		"hold": 0.1, "ease": 0.8,
	},
	# Up on one beat of its wings, the neck bent over until the head hangs straight down.
	&"nova": {
		"wind": [
			[0.14, {"Step": Vector3(0, -0.5, 0), "Wings": Vector3(1.0, 48, 0), "Neck": Vector3(4, 0, 0)}],
			[0.32, {"Step": Vector3(0, 0.3, 0), "Wings": Vector3(1.0, -36, 0), "Lean": Vector3(-14, 0, 0), "Neck1": Vector3(-14, 0, 0), "Neck2": Vector3(-12, 0, 0), "Neck3": Vector3(-8, 0, 0)}],
			[0.8, {"Wings": Vector3(1.0, 34, 0), "Lean": Vector3(-6, 0, 0), "Neck1": Vector3(22, 0, 0), "Neck2": Vector3(38, 0, 0), "Neck3": Vector3(36, 0, 0), "Head": Vector3(22, 0, 0), "Jaw": Vector3(10, 0, 0)}],
			[1.0, {"Jaw": Vector3(44, 0, 0)}],
		],
		"blow": [[0.08, {"Step": Vector3(0, 0.35, -0.3), "Wings": Vector3(1.0, -20, 0), "Neck1": Vector3(26, 0, 0), "Neck2": Vector3(42, 0, 0), "Jaw": Vector3(48, 0, 0)}]],
		"hold": 0.05, "ease": 0.3,
	},
	# Down, then tossed up with the jaws wide.
	&"spit": {
		"wind": [
			[0.75, {"Step": Vector3(0, -0.31, -0.2), "Neck1": Vector3(12, 0, 0), "Neck2": Vector3(18, 0, 0), "Neck3": Vector3(18, 0, 0), "Head": Vector3(16, 0, 0), "Jaw": Vector3(6, 0, 0),
					"Wings": Vector3(0.6, 16, 0)}],
			[1.0, {"Neck1": Vector3(-8, 0, 0), "Neck2": Vector3(-8, 0, 0), "Neck3": Vector3(-6, 0, 0), "Head": Vector3(-14, 0, 0), "Jaw": Vector3(40, 0, 0)}],
		],
		"blow": [
			[0.07, {"Step": Vector3(0, 0.15, 0.2), "Lean": Vector3(-8, 0, 0), "Neck1": Vector3(-18, 0, 0), "Neck2": Vector3(-20, 0, 0), "Neck3": Vector3(-18, 0, 0), "Head": Vector3(-30, 0, 0),
					"Jaw": Vector3(48, 0, 0), "Wings": Vector3(0.7, -10, 0)}],
			[0.5, {"Neck3": Vector3(-14, 0, 0), "Jaw": Vector3(36, 0, 0)}],
		],
		"hold": 0.15, "ease": 0.6,
	},
	# It gathers with the head at the ground, the paws set wide, and throws everything up and open.
	&"roar": {
		"wind": [
			[0.3, {"HandL": Vector3(0.45, 0.35, 0.2), "HandR": Vector3(-0.45, 0.35, 0.2), "Wings": Vector3(0.4, 0, 0), "Neck": Vector3(6, 0, 0)}],
			[0.45, {"HandL": Vector3(0.8, 0, 0.35), "HandR": Vector3(-0.8, 0, 0.35)}],
			[0.86, {"Step": Vector3(0, -0.53, -0.2), "Lean": Vector3(5, 0, 0), "Neck1": Vector3(20, 0, 0), "Neck2": Vector3(24, 0, 0), "Neck3": Vector3(18, 0, 0), "Head": Vector3(-4, 0, 0),
					"Jaw": Vector3(10, 0, 0), "Wings": Vector3(0.9, 6, 0), "Tail": Vector3(2, 0, 0)}],
			[1.0, {"Neck1": Vector3(-6, 0, 0), "Neck2": Vector3(-4, 0, 0), "Neck3": Vector3(-4, 0, 0), "Head": Vector3(-6, 0, 0), "Jaw": Vector3(38, 0, 0)}],
		],
		"blow": [
			[0.1, {"Step": Vector3(0, -0.06, 0.35), "Lean": Vector3(-14, 0, 0), "Neck1": Vector3(-14, 0, 0), "Neck2": Vector3(-14, 0, 0), "Neck3": Vector3(-16, 0, 0), "Head": Vector3(-30, 0, 0),
					"Jaw": Vector3(52, 0, 0), "Wings": Vector3(1.0, 34, -8), "Tail": Vector3(2, 0, 0)}],
		],
		"release": [0.6, {"Neck1": Vector3(8, 0, 0), "Neck2": Vector3(6, 0, 0), "Neck3": Vector3(6, 0, 0), "Head": Vector3(6, 0, 0), "Jaw": Vector3(8, 0, 0), "Wings": Vector3(0.6, 6, 0),
				"Lean": Vector3(0, 0, 0)}],
		"hold": 0.1, "ease": 0.8,
	},
	# Up with one beat, its paws at its breast; then they reach for the ground and all of it is driven down after them.
	&"land": {
		"wind": [
			[0.12, {"Step": Vector3(0, -0.31, 0), "Wings": Vector3(1.0, 50, 0), "Neck": Vector3(4, 0, 0)}],
			[0.3, {"Step": Vector3(0, 0.3, 0), "Wings": Vector3(1.0, -34, 0), "Lean": Vector3(-16, 0, 0), "HandL": Vector3(-0.1, 0.6, -0.3), "HandR": Vector3(0.1, 0.6, -0.3)}],
			[0.75, {"Wings": Vector3(0.7, 44, 12), "Lean": Vector3(-20, 0, 0), "Neck": Vector3(8, 0, 0), "Head": Vector3(12, 0, 0), "Tail": Vector3(2, 0, 0)}],
			[1.0, {"Step": Vector3(0, 0, 0.2), "Wings": Vector3(0.8, 56, 0), "Lean": Vector3(2, 0, 0), "HandL": Vector3(0.2, 0, 0.3), "HandR": Vector3(-0.2, 0, 0.3), "Jaw": Vector3(20, 0, 0)}],
		],
		"blow": [
			[0.07, {"Step": Vector3(0, -0.84, 0.4), "Lean": Vector3(10, 0, 0), "Neck1": Vector3(26, 0, 0), "Neck2": Vector3(20, 0, 0), "Neck3": Vector3(10, 0, 0), "Head": Vector3(-14, 0, 0),
					"Jaw": Vector3(32, 0, 0), "Wings": Vector3(1.0, -30, 0), "Tail": Vector3(2, 0, 0)}],
			[0.4, {"Step": Vector3(0, -0.59, 0.3), "Wings": Vector3(0.8, 0, 0), "Tail": Vector3(1, 0, 0)}],
			[0.75, {"Neck1": Vector3(12, 0, 0), "Neck2": Vector3(8, 0, 0), "Jaw": Vector3(8, 0, 0), "Step": Vector3(0, -0.37, 0.1)}],
		],
		"hold": 0.1, "ease": 0.9,
	},
	# Out of the air without leaping first.
	&"slam": {
		"wind": [
			[0.45, {"Wings": Vector3(0.9, 50, 6), "Lean": Vector3(-12, 0, 0), "Neck": Vector3(4, 0, 0), "HandL": Vector3(0.1, 0.8, 0.3), "HandR": Vector3(-0.1, 0.8, 0.3)}],
			[1.0, {"Wings": Vector3(0.8, 56, 0), "Lean": Vector3(2, 0, 0), "HandL": Vector3(0.2, 0, 0.3), "HandR": Vector3(-0.2, 0, 0.3), "Jaw": Vector3(20, 0, 0)}],
		],
		"blow": [
			[0.07, {"Step": Vector3(0, -0.84, 0.4), "Lean": Vector3(10, 0, 0), "Neck1": Vector3(26, 0, 0), "Neck2": Vector3(20, 0, 0), "Neck3": Vector3(10, 0, 0), "Head": Vector3(-14, 0, 0),
					"Jaw": Vector3(32, 0, 0), "Wings": Vector3(1.0, -30, 0), "Tail": Vector3(2, 0, 0)}],
			[0.4, {"Step": Vector3(0, -0.59, 0.3), "Wings": Vector3(0.8, 0, 0), "Tail": Vector3(1, 0, 0)}],
			[0.75, {"Neck1": Vector3(12, 0, 0), "Neck2": Vector3(8, 0, 0), "Jaw": Vector3(8, 0, 0), "Step": Vector3(0, -0.37, 0.1)}],
		],
		"hold": 0.1, "ease": 0.9,
	},
	# Head down over whoever it circles.
	&"rain": {
		"wind": [[1.0, {"Neck1": Vector3(4, 0, 0), "Neck2": Vector3(12, 0, 0), "Neck3": Vector3(12, 0, 0), "Head": Vector3(10, 0, 0), "Jaw": Vector3(20, 0, 0), "Lean": Vector3(6, 0, 0)}]],
		"blow": [], "stays": true, "hold": 0.0, "ease": 0.6,
	},
	# Drawn up high while its head goes down, then flung ahead behind its own fire.
	&"chase": {
		"wind": [
			[0.3, {"Step": Vector3(0, -0.3, 0), "Wings": Vector3(1.0, 46, 0), "Lean": Vector3(-12, 0, 0), "Neck": Vector3(-8, 0, 0)}],
			[0.8, {"Wings": Vector3(1.0, 30, 0), "Lean": Vector3(-6, 0, 0), "Neck1": Vector3(6, 0, 0), "Neck2": Vector3(22, 0, 0), "Neck3": Vector3(24, 0, 0), "Head": Vector3(18, 0, 0), "Jaw": Vector3(12, 0, 0)}],
			[1.0, {"Wings": Vector3(1.0, -14, 14), "Jaw": Vector3(44, 0, 0)}],
		],
		"blow": [[0.12, {"Lean": Vector3(10, 0, 0), "Step": Vector3(0, 0, 0.6), "Wings": Vector3(0.9, -34, 24), "Neck1": Vector3(6, 0, 0), "Neck2": Vector3(22, 0, 0), "Neck3": Vector3(24, 0, 0),
				"Head": Vector3(16, 0, 0), "Jaw": Vector3(46, 0, 0), "Tail": Vector3(3, 0, 0)}]],
		"hold": 0.1, "ease": 0.3,
	},
	&"glide": {
		"wind": [[1.0, {"Lean": Vector3(8, 0, 0), "Neck1": Vector3(6, 0, 0), "Neck2": Vector3(22, 0, 0), "Neck3": Vector3(24, 0, 0), "Head": Vector3(18, 0, 0), "Jaw": Vector3(44, 0, 0), "Tail": Vector3(3, 0, 0),
				"Wings": Vector3(0.95, 10, 14)}]],
		"blow": [], "stays": true, "hold": 0.0, "ease": 0.5,
	},
	# Wings thrown open against the air.
	&"brake": {
		"wind": [[1.0, {"Lean": Vector3(-18, 0, 0), "Step": Vector3(0, 0.2, -0.3), "Wings": Vector3(1.0, 26, -18), "Neck": Vector3(8, 0, 0), "Tail": Vector3(-7, 0, 0)}]],
		"blow": [], "hold": 0.1, "ease": 0.7,
	},
	# Off the ground: pressed down on its legs, and up under one beat.
	&"rise": {
		"wind": [
			[0.6, {"Step": Vector3(0, -0.59, 0), "Wings": Vector3(1.0, 50, 0), "Neck": Vector3(8, 0, 0), "Lean": Vector3(4, 0, 0)}],
			[1.0, {"Step": Vector3(0, 0.4, 0), "Wings": Vector3(1.0, -40, 0), "Neck": Vector3(-6, 0, 0), "Lean": Vector3(-14, 0, 0)}],
		],
		"blow": [], "hold": 0.05, "ease": 0.5,
	},
	# Thrown back, down on its breast, then it shakes itself and is up again.
	&"broken": {
		"wind": [
			[0.07, {"Step": Vector3(0.1, 0.15, -0.9), "Lean": Vector3(-20, 0, 6), "Neck1": Vector3(-24, 8, 0), "Neck2": Vector3(-18, 8, 0), "Neck3": Vector3(-10, 8, 0), "Head": Vector3(-14, 0, 14), "Jaw": Vector3(44, 0, 0),
					"Wings": Vector3(0.85, 40, 0), "Tail": Vector3(2, 9, 0)}],
			[0.24, {"Step": Vector3(0.25, -0.85, -0.1), "Lean": Vector3(8, 0, -9), "Neck1": Vector3(26, -6, 0), "Neck2": Vector3(22, -8, 0), "Neck3": Vector3(14, -6, 0), "Head": Vector3(-6, 0, -16), "Jaw": Vector3(26, 0, 0),
					"Wings": Vector3(0.7, -18, 8), "Tail": Vector3(0, -7, 0)}],
			[0.5, {"Step": Vector3(0.15, -0.8, 0.0), "Lean": Vector3(6, 0, -5), "Jaw": Vector3(14, 0, 0), "Wings": Vector3(0.55, -8, 4)}],
			[0.6, {"Neck2": Vector3(16, 14, 0), "Head": Vector3(-4, 16, 20)}],
			[0.7, {"Neck2": Vector3(12, -14, 0), "Head": Vector3(-6, -16, -20)}],
			[0.8, {"Step": Vector3(0, -0.3, 0), "Lean": Vector3(-4, 0, 0), "Neck1": Vector3(-4, 0, 0), "Neck2": Vector3(-6, 6, 0), "Neck3": Vector3(-6, 0, 0), "Head": Vector3(-8, 6, 8), "Jaw": Vector3(40, 0, 0), "Wings": Vector3(0.8, 26, 0)}],
			[1.0, {"Jaw": Vector3(10, 0, 0), "Head": Vector3(0, 0, 0), "Neck2": Vector3(0, 0, 0), "Wings": Vector3(0.4, 4, 0)}],
		],
		"blow": [], "hold": 0.0, "ease": 0.5,
	},
	# It rears with fire in its throat, hangs there, then all of it comes down at once, the neck last.
	&"death": {
		"wind": [
			[0.1, {"Step": Vector3(0, -0.4, -0.4), "Neck": Vector3(10, 0, 0), "Wings": Vector3(0.5, 10, 0)}],
			[0.36, {"Step": Vector3(0, 0.5, -0.9), "Lean": Vector3(-30, 0, 5), "HandL": Vector3(0.6, 2.3, 0.5), "HandR": Vector3(-0.6, 2.0, 0.7), "PawL": Vector3(-30, 0, 0), "PawR": Vector3(-20, 0, 0),
					"Neck1": Vector3(-16, 0, 0), "Neck2": Vector3(-16, 0, 0), "Neck3": Vector3(-14, 0, 0), "Head": Vector3(-24, 0, 8), "Jaw": Vector3(52, 0, 0), "Wings": Vector3(1.0, 46, -8), "Tail": Vector3(3, 6, 0)}],
			[0.72, {"Lean": Vector3(-34, 0, -6), "Neck2": Vector3(-20, 10, 0), "Head": Vector3(-28, -10, -10), "Wings": Vector3(1.0, 54, -4), "Tail": Vector3(3, -6, 0)}],
			[0.96, {"Step": Vector3(0.4, -1.15, 0.6), "Lean": Vector3(8, 0, -12), "HandL": Vector3(1.1, 0, 0.9), "HandR": Vector3(-0.7, 0, 1.2), "PawL": Vector3(0, 30, 0), "PawR": Vector3(0, -20, 0),
					"Neck1": Vector3(10, 6, 0), "Neck2": Vector3(6, 8, 0), "Neck3": Vector3(0, 8, 0), "Head": Vector3(-14, 0, 6), "Wings": Vector3(0.95, 10, 0), "Tail": Vector3(1, 4, 0)}],
			[1.0, {"Step": Vector3(0.45, -1.3, 0.6)}],
			[1.18, {"Neck1": Vector3(34, 10, 0), "Neck2": Vector3(26, 12, 0), "Neck3": Vector3(12, 10, 0), "Head": Vector3(-30, 0, 24), "Jaw": Vector3(22, 0, 0), "Wings": Vector3(0.9, -26, 10)}],
			[1.5, {"Jaw": Vector3(12, 0, 0), "Wings": Vector3(0.85, -30, 12), "Tail": Vector3(0, 6, 0)}],
		],
		"blow": [], "stays": true, "hold": 0.0, "ease": 1.0,
	},
}

## Pose -> name -> [[true once it is after the blow, share or seconds, value], ...].
static var _tracks: Dictionary[StringName, Dictionary] = {}


static func tracks_of(pose: StringName) -> Dictionary:
	if _tracks.has(pose):
		return _tracks[pose]
	var tracks := {}
	var motion: Dictionary = MOTIONS.get(pose, {})
	for part: String in ["wind", "blow"]:
		for key: Array in motion.get(part, []):
			for bone: String in _spelled_out(key[1]):
				(tracks.get_or_add(bone, []) as Array).append([part == "blow", key[0], _spelled_out(key[1])[bone]])
	_tracks[pose] = tracks
	return tracks


## Neck and Tail stand for each of their parts.
static func _spelled_out(keys: Dictionary) -> Dictionary:
	var out := {}
	for bone: String in keys:
		match bone:
			"Neck":
				for i in 3:
					out["Neck%d" % (i + 1)] = keys[bone]
			"Tail":
				for i in 5:
					out["Tail%d" % (i + 1)] = keys[bone]
			_:
				out[bone] = keys[bone]
	return out


## The value of a track at so many seconds: wind is how long the wind-up takes, blown the second the blow fell, INF while it has not.
static func value_at(track: Array, seconds: float, wind: float, blown: float, rest: Vector3) -> Vector3:
	var before := 0.0
	var value := rest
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
	var motion: Dictionary = MOTIONS.get(pose, {})
	var blows: Array = motion.get("blow", [])
	if blows.is_empty():
		return wind
	return blown + (blows[-1][0] as float)
