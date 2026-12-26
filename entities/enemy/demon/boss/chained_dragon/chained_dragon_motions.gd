class_name ChainedDragonMotions
extends RefCounted
## How the Chained Dragon moves in each of its poses. A motion is two rows of keys for each part: "wind" by the share of the
## wind-up, 0 to 1, and "blow" by the seconds since the blow fell. A value is degrees about x (nose down), y (to its left)
## and z (roll) on top of how it stands. Before its first key a part is where it was; after the last it stays for "hold"
## seconds and comes back over "ease". From the share "fast" of the wind-up on the body is thrown instead of drawn.
##
## Besides bones: Step moves the body in metres, Lean turns all of it; HandL, HandR, FootL, FootR move a foot from where it
## stands, in metres; PawL, PawR turn a front one; Wings is [open 0 to 1, degrees raised, degrees drawn back]; Stretch.x is
## how much longer the neck is. Neck and Tail stand for all of their parts, each turned by the value.

const NECK_PARTS: Array[String] = ["Neck1", "Neck2", "Neck3", "Neck4"]
const TAIL_PARTS: Array[String] = ["Tail1", "Tail2", "Tail3", "Tail4", "Mace"]

const MOTIONS: Dictionary[StringName, Dictionary] = {
	# The neck drawn back over the shoulders, the front legs pressed down; then all of it is shot ahead, the head past the
	# body, and snatched back as the weight arrives.
	&"lunge": {"fast": 0.84, "hold": 0.12, "ease": 0.55,
		"wind": {
			"Step": [[0.35, Vector3(0, -0.12, -0.15)], [0.8, Vector3(0, -0.42, -0.85)], [1.0, Vector3(0, -0.3, 0.75)]],
			"Lean": [[0.4, Vector3(4, 0, 0)], [0.8, Vector3(-7, 0, 0)], [1.0, Vector3(9, 0, 0)]],
			"Neck": [[0.28, Vector3(8, 0, 0)], [0.78, Vector3(-19, 0, 0)], [1.0, Vector3(5, 0, 0)]],
			"Head": [[0.28, Vector3(16, 0, 0)], [0.78, Vector3(30, 0, 0)], [1.0, Vector3(-14, 0, 0)]],
			"Jaw": [[0.35, Vector3(4, 0, 0)], [0.8, Vector3(40, 0, 0)], [1.0, Vector3(44, 0, 0)]],
			"Stretch": [[0.8, Vector3(-0.08, 0, 0)], [1.0, Vector3(0.25, 0, 0)]],
			"Tail": [[0.8, Vector3(5, 0, 0)], [1.0, Vector3(-5, 0, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0, -0.34, 0.95)], [0.2, Vector3(0, -0.5, 0.5)], [0.5, Vector3(0, -0.2, -0.35)]],
			"Lean": [[0.0, Vector3(11, 0, 0)], [0.25, Vector3(5, 0, 0)], [0.5, Vector3(-4, 0, 0)]],
			"Neck": [[0.0, Vector3(6, 0, 0)], [0.14, Vector3(5, 0, 0)], [0.42, Vector3(-9, 0, 0)]],
			"Head": [[0.0, Vector3(-18, 0, 0)], [0.3, Vector3(12, 0, 0)]],
			"Jaw": [[0.0, Vector3(6, 0, 0)], [0.08, Vector3(-4, 0, 0)]],
			"Stretch": [[0.0, Vector3(0.28, 0, 0)], [0.12, Vector3(0.25, 0, 0)], [0.34, Vector3(-0.05, 0, 0)]],
			"Tail": [[0.05, Vector3(-9, 0, 0)], [0.45, Vector3(5, 0, 0)]]}},
	# Head one way, shoulders and hips the other; round with the chains, then all of it thrown back.
	&"sweep": {"fast": 0.8, "hold": 0.18, "ease": 0.7,
		"wind": {
			"Step": [[0.4, Vector3(0.25, -0.35, 0)], [0.75, Vector3(0.1, -0.45, 0)], [1.0, Vector3(-0.2, -0.3, 0.2)]],
			"Lean": [[0.35, Vector3(4, -22, -5)], [0.76, Vector3(5, -38, -7)], [1.0, Vector3(4, 30, 7)]],
			"Chest": [[0.4, Vector3(0, -10, -4)], [0.76, Vector3(0, -14, -6)], [1.0, Vector3(0, 12, 6)]],
			"Neck": [[0.4, Vector3(5, 10, 0)], [0.76, Vector3(6, 13, 0)], [1.0, Vector3(4, -4, 0)]],
			"Head": [[0.4, Vector3(6, 20, 8)], [0.76, Vector3(8, 24, 10)], [1.0, Vector3(4, -10, -6)]],
			"Tail": [[0.45, Vector3(0, 9, 0)], [0.76, Vector3(-1, 14, 0)], [1.0, Vector3(-1, -4, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(-0.3, -0.42, 0.2)], [0.35, Vector3(-0.1, -0.5, 0)]],
			"Lean": [[0.0, Vector3(5, 44, 9)], [0.16, Vector3(5, 50, 8)], [0.5, Vector3(3, 20, 3)]],
			"Chest": [[0.0, Vector3(0, 14, 7)], [0.3, Vector3(0, 8, 3)]],
			"Neck": [[0.0, Vector3(4, -9, 0)], [0.3, Vector3(5, -12, 0)]],
			"Head": [[0.0, Vector3(4, -22, -8)], [0.35, Vector3(8, -14, -4)]],
			"Tail": [[0.0, Vector3(-2, -10, 0)], [0.2, Vector3(-2, -20, 0)], [0.55, Vector3(0, -7, 0)]]}},
	# The neck back and the breast filled; then the head comes down and holds still while it pours.
	&"breath": {"fast": 0.88, "hold": 0.5, "ease": 0.6,
		"wind": {
			"Step": [[0.7, Vector3(0, 0.05, -0.55)], [1.0, Vector3(0, -0.3, 0.05)]],
			"Lean": [[0.7, Vector3(-9, 0, 0)], [1.0, Vector3(4, 0, 0)]],
			"Chest": [[0.8, Vector3(-6, 0, 0)], [1.0, Vector3(3, 0, 0)]],
			"Neck": [[0.35, Vector3(-9, 0, 0)], [0.82, Vector3(-17, 0, 0)], [1.0, Vector3(4, 0, 0)]],
			"Head": [[0.35, Vector3(-6, 0, 0)], [0.82, Vector3(12, 0, 0)], [1.0, Vector3(6, 0, 0)]],
			"Jaw": [[0.5, Vector3(8, 0, 0)], [0.85, Vector3(16, 0, 0)], [1.0, Vector3(46, 0, 0)]],
			"Tail": [[0.8, Vector3(3, 0, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0, -0.4, 0.1)], [0.45, Vector3(0, -0.42, -0.1)]],
			"Lean": [[0.0, Vector3(6, 0, 0)], [0.45, Vector3(4, 0, 0)]],
			"Neck": [[0.0, Vector3(5, 0, 0)], [0.45, Vector3(5, 0, 0)]],
			"Head": [[0.0, Vector3(4, 0, 0)], [0.45, Vector3(5, 0, 0)], [0.8, Vector3(14, 0, 0)]],
			"Jaw": [[0.0, Vector3(50, 0, 0)], [0.45, Vector3(46, 0, 0)], [0.6, Vector3(8, 0, 0)]],
			"Stretch": [[0.05, Vector3(0.07, 0, 0)], [0.5, Vector3(0.05, 0, 0)], [0.7, Vector3(0, 0, 0)]]}},
	# As it comes: it bellows at whoever looks on with its neck up all the while and its face level.
	&"bellow": {"fast": 0.8, "hold": 0.4, "ease": 0.7, "shakes": 0.7,
		"wind": {
			"Step": [[0.6, Vector3(0, -0.3, -0.4)], [1.0, Vector3(0, 0.05, 0.1)]],
			"Lean": [[0.6, Vector3(-2, 0, 0)], [1.0, Vector3(-7, 0, 0)]],
			"Neck": [[0.6, Vector3(-12, 0, 0)], [1.0, Vector3(-10, 0, 0)]],
			"Head": [[0.6, Vector3(26, 0, 0)], [1.0, Vector3(16, 0, 0)]],
			"Jaw": [[0.6, Vector3(8, 0, 0)], [1.0, Vector3(48, 0, 0)]],
			"Tail": [[0.8, Vector3(3, 0, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0, 0.05, 0.2)]],
			"Lean": [[0.0, Vector3(-8, 0, 0)]],
			"Neck": [[0.0, Vector3(-9, 0, 0)], [0.9, Vector3(-10, 0, 0)]],
			"Head": [[0.0, Vector3(14, 0, 0)], [0.3, Vector3(16, 9, 5)], [0.6, Vector3(16, -9, -5)], [0.9, Vector3(16, 0, 0)]],
			"Jaw": [[0.0, Vector3(52, 0, 0)], [0.9, Vector3(48, 0, 0)]]}},
	# The right paw comes up, is carried ahead and flung out to the side; the chains go where it pointed.
	&"cast_paw": {"fast": 0.36, "hold": 0.1, "ease": 0.5,
		"wind": {
			"Step": [[0.32, Vector3(0.5, -0.1, -0.3)], [0.46, Vector3(0.1, -0.25, 0.3)], [1.0, Vector3(0.2, -0.2, 0.1)]],
			"Lean": [[0.32, Vector3(-9, -16, 9)], [0.46, Vector3(6, 12, -6)], [1.0, Vector3(2, 8, -3)]],
			"Neck": [[0.32, Vector3(-4, -9, 0)], [0.46, Vector3(3, 5, 0)], [1.0, Vector3(1, 2, 0)]],
			"Head": [[0.32, Vector3(4, -14, -16)], [0.46, Vector3(2, 10, 8)], [1.0, Vector3(0, 0, 0)]],
			"HandR": [[0.2, Vector3(-0.2, 1.0, -0.1)], [0.32, Vector3(-0.1, 2.3, -0.4)], [0.44, Vector3(-0.9, 1.7, 1.9)], [0.62, Vector3(-1.5, 1.0, 1.3)], [1.0, Vector3(-0.4, 0.5, 0.5)]],
			"PawR": [[0.32, Vector3(70, 0, 0)], [0.46, Vector3(-46, -30, 0)], [1.0, Vector3(20, 0, 0)]],
			"Tail": [[0.32, Vector3(0, -8, 0)], [0.5, Vector3(0, 10, 0)], [1.0, Vector3(0, 2, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(-0.1, -0.5, 0.2)], [0.3, Vector3(0, -0.2, 0)]],
			"Lean": [[0.0, Vector3(6, 0, -3)], [0.3, Vector3(0, 0, 0)]],
			"HandR": [[0.0, Vector3(0, 0, 0.3)], [0.3, Vector3(0, 0, 0.1)]],
			"PawR": [[0.0, Vector3(0, 0, 0)]]}},
	# Low and drawn back on one chain, the right paw nailed to the ground and the shoulder turned out; then neck and
	# shoulder throw the hook.
	&"cast_hook": {"fast": 0.87, "hold": 0.14, "ease": 0.4,
		"wind": {
			"Step": [[0.4, Vector3(0.1, -0.45, -0.3)], [0.85, Vector3(0.15, -0.6, -0.7)], [1.0, Vector3(0, -0.5, 0.4)]],
			"Lean": [[0.4, Vector3(5, -8, -4)], [0.85, Vector3(6, -15, -8)], [1.0, Vector3(6, 10, 4)]],
			"Chest": [[0.85, Vector3(0, -10, -7)], [1.0, Vector3(0, 8, 4)]],
			"Neck": [[0.4, Vector3(9, -4, 0)], [0.85, Vector3(-6, -10, 0)], [1.0, Vector3(7, 4, 0)]],
			"Head": [[0.4, Vector3(-14, 8, 0)], [0.85, Vector3(14, 26, 10)], [1.0, Vector3(-8, 0, -4)]],
			"Tail": [[0.85, Vector3(-2, 10, 0)], [1.0, Vector3(0, -6, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0, -0.55, 0.45)], [0.2, Vector3(0, -0.4, 0)]],
			"Lean": [[0.0, Vector3(8, 12, 5)], [0.2, Vector3(0, 0, 0)]],
			"Neck": [[0.0, Vector3(8, 5, 0)], [0.2, Vector3(0, 0, 0)]],
			"Tail": [[0.05, Vector3(0, -10, 0)], [0.3, Vector3(0, 0, 0)]]}},
	# Hauls on the hooked one with neck and shoulders, trembling, and lets that pull throw the head at them.
	&"haul_bite": {"fast": 0.86, "hold": 0.16, "ease": 0.6, "shakes": 1.0,
		"wind": {
			"Step": [[0.25, Vector3(0, -0.6, -0.7)], [0.84, Vector3(0, -0.55, -1.05)], [1.0, Vector3(0, -0.35, 0.8)]],
			"Lean": [[0.25, Vector3(-6, 0, 0)], [0.84, Vector3(-11, 0, 0)], [1.0, Vector3(10, 0, 0)]],
			"Neck": [[0.25, Vector3(-13, 0, 0)], [0.84, Vector3(-18, 0, 0)], [1.0, Vector3(9, 0, 0)]],
			"Head": [[0.25, Vector3(14, 0, 0)], [0.6, Vector3(20, 0, 0)], [0.84, Vector3(10, 0, 0)], [1.0, Vector3(0, 0, 0)]],
			"Jaw": [[0.55, Vector3(6, 0, 0)], [0.84, Vector3(46, 0, 0)], [1.0, Vector3(40, 0, 0)]],
			"Stretch": [[0.84, Vector3(-0.06, 0, 0)], [1.0, Vector3(0.14, 0, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0, -0.4, 0.95)], [0.3, Vector3(0, -0.45, 0.3)]],
			"Lean": [[0.0, Vector3(13, 0, 0)], [0.35, Vector3(4, 0, 0)]],
			"Neck": [[0.0, Vector3(12, 0, 0)], [0.35, Vector3(2, 0, 0)]],
			"Head": [[0.0, Vector3(4, 0, 0)], [0.12, Vector3(10, 0, 0)], [0.2, Vector3(2, 14, 12)], [0.32, Vector3(2, -12, -12)], [0.45, Vector3(0, 0, 0)]],
			"Jaw": [[0.0, Vector3(0, 0, 0)], [0.05, Vector3(-5, 0, 0)]],
			"Stretch": [[0.0, Vector3(0.16, 0, 0)], [0.25, Vector3(0, 0, 0)]],
			"Tail": [[0.05, Vector3(-8, 0, 0)], [0.35, Vector3(3, 0, 0)]]}},
	# Reared up on the breath it takes, the head held high while the chains crawl; then it bows.
	&"summon": {"fast": 0.95, "hold": 0.1, "ease": 0.6, "shakes": 0.8,
		"wind": {
			"Step": [[0.3, Vector3(0, 0.12, -0.5)], [1.0, Vector3(0, 0.15, -0.5)]],
			"Lean": [[0.3, Vector3(-13, 0, 0)], [1.0, Vector3(-14, 0, 0)]],
			"Chest": [[0.3, Vector3(-8, 0, 0)], [1.0, Vector3(-8, 0, 0)]],
			"Neck": [[0.3, Vector3(-15, 0, 0)], [1.0, Vector3(-16, 0, 0)]],
			"Head": [[0.2, Vector3(10, 0, 0)], [0.34, Vector3(-10, 0, 0)], [1.0, Vector3(-12, 0, 0)]],
			"Jaw": [[0.2, Vector3(4, 0, 0)], [0.34, Vector3(46, 0, 0)], [0.85, Vector3(42, 0, 0)], [1.0, Vector3(16, 0, 0)]],
			"Tail": [[0.4, Vector3(5, 0, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0, -0.25, 0)], [0.3, Vector3(0, -0.35, 0.1)]],
			"Lean": [[0.0, Vector3(2, 0, 0)], [0.3, Vector3(4, 0, 0)]],
			"Neck": [[0.0, Vector3(4, 0, 0)], [0.3, Vector3(7, 0, 0)]],
			"Head": [[0.0, Vector3(10, 0, 0)], [0.3, Vector3(14, 0, 0)]],
			"Jaw": [[0.0, Vector3(0, 0, 0)]]}},
	# Down on its haunches, hips up, neck drawn in; it hauls its hind legs ahead against the chain, once, twice, and the
	# third time the chain goes: all that pull has nothing to hold it and it stumbles ahead.
	&"tear_legs": {"fast": 0.9, "hold": 0.2, "ease": 0.75, "shakes": 1.2,
		"wind": {
			"Step": [[0.16, Vector3(0, -0.6, 0.1)], [0.28, Vector3(0.35, -0.25, 1.25)], [0.38, Vector3(0.1, -0.7, 0.35)], [0.52, Vector3(-0.4, -0.2, 1.45)], [0.62, Vector3(0, -0.85, 0.2)], [0.9, Vector3(0, -0.8, 0.5)], [1.0, Vector3(0, -0.1, 1.7)]],
			"Lean": [[0.16, Vector3(9, 0, 0)], [0.28, Vector3(2, -11, 9)], [0.38, Vector3(12, -3, 0)], [0.52, Vector3(1, 12, -10)], [0.62, Vector3(17, 0, 0)], [0.9, Vector3(20, 0, 0)], [1.0, Vector3(-9, 0, 0)]],
			"Hips": [[0.28, Vector3(9, 7, 4)], [0.38, Vector3(3, 0, 0)], [0.52, Vector3(10, -8, -4)], [0.9, Vector3(13, 0, 0)], [1.0, Vector3(0, 0, 0)]],
			"Neck": [[0.16, Vector3(6, 0, 0)], [0.28, Vector3(-6, 7, 0)], [0.38, Vector3(8, 0, 0)], [0.52, Vector3(-7, -8, 0)], [0.64, Vector3(12, 0, 0)], [0.9, Vector3(14, 0, 0)], [1.0, Vector3(-12, 0, 0)]],
			"Head": [[0.16, Vector3(10, 0, 0)], [0.28, Vector3(-4, 14, 14)], [0.38, Vector3(12, 0, 0)], [0.52, Vector3(-6, -15, -15)], [0.64, Vector3(16, 0, 0)], [0.9, Vector3(18, 0, 0)], [1.0, Vector3(-10, 0, 0)]],
			"Jaw": [[0.28, Vector3(26, 0, 0)], [0.38, Vector3(0, 0, 0)], [0.52, Vector3(30, 0, 0)], [0.64, Vector3(-3, 0, 0)], [0.9, Vector3(-3, 0, 0)], [1.0, Vector3(46, 0, 0)]],
			"Stretch": [[0.28, Vector3(0.06, 0, 0)], [0.38, Vector3(-0.08, 0, 0)], [0.52, Vector3(0.07, 0, 0)], [0.64, Vector3(-0.13, 0, 0)], [0.9, Vector3(-0.14, 0, 0)], [1.0, Vector3(0.08, 0, 0)]],
			"FootL": [[0.28, Vector3(0, 0.25, 0.75)], [0.38, Vector3(0, 0, 0.1)], [0.52, Vector3(0, 0, 0.2)], [0.62, Vector3(0, 0, 0)], [1.0, Vector3(0, 0.4, 1.4)]],
			"FootR": [[0.28, Vector3(0, 0, 0.1)], [0.38, Vector3(0, 0, 0.1)], [0.52, Vector3(0, 0.3, 0.85)], [0.62, Vector3(0, 0, 0)], [1.0, Vector3(0, 0.3, 1.1)]],
			"HandL": [[0.24, Vector3(0.1, 0.5, 0.5)], [0.32, Vector3(0.2, 0, 0.6)], [0.52, Vector3(0.2, 0, -0.2)], [0.62, Vector3(0.25, 0, 0.3)]],
			"HandR": [[0.32, Vector3(-0.2, 0, -0.2)], [0.46, Vector3(-0.1, 0.5, 0.5)], [0.56, Vector3(-0.2, 0, 0.6)], [0.62, Vector3(-0.25, 0, 0.3)]],
			"Tail": [[0.28, Vector3(3, 13, 0)], [0.38, Vector3(7, 0, 0)], [0.52, Vector3(3, -14, 0)], [0.64, Vector3(9, 0, 0)], [0.9, Vector3(9, 0, 0)], [1.0, Vector3(-5, 0, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0, -0.2, 1.8)], [0.18, Vector3(0.15, -0.85, 1.9)], [0.45, Vector3(0, -0.1, 0.6)], [0.8, Vector3(0, 0.05, 0.1)]],
			"Lean": [[0.0, Vector3(6, 0, 4)], [0.18, Vector3(12, 0, 6)], [0.42, Vector3(-12, 0, -2)], [0.9, Vector3(-9, 0, 0)]],
			"Neck": [[0.0, Vector3(-6, 0, 0)], [0.18, Vector3(4, 0, 0)], [0.42, Vector3(-17, 0, 0)], [0.95, Vector3(-14, 0, 0)]],
			"Head": [[0.0, Vector3(-8, 0, 0)], [0.42, Vector3(-16, 0, 0)], [0.95, Vector3(-12, 0, 0)]],
			"Jaw": [[0.0, Vector3(30, 0, 0)], [0.3, Vector3(48, 0, 0)], [0.95, Vector3(44, 0, 0)], [1.1, Vector3(4, 0, 0)]],
			"FootL": [[0.0, Vector3(0, 0.3, 1.5)], [0.2, Vector3(0.15, 0, 1.3)], [0.5, Vector3(0, 0, 0)]],
			"FootR": [[0.0, Vector3(0, 0.1, 0.9)], [0.3, Vector3(-0.15, 0.25, 0.9)], [0.6, Vector3(0, 0, 0)]],
			"HandL": [[0.05, Vector3(0.1, 0.5, 1.4)], [0.18, Vector3(0.2, 0, 1.7)], [0.5, Vector3(0, 0.1, 0.4)], [0.65, Vector3(0, 0, 0)]],
			"HandR": [[0.12, Vector3(0, 0.6, 1.2)], [0.28, Vector3(-0.2, 0, 1.5)], [0.6, Vector3(0, 0.1, 0.4)], [0.75, Vector3(0, 0, 0)]],
			"Tail": [[0.05, Vector3(-9, 6, 0)], [0.3, Vector3(8, -6, 0)], [0.8, Vector3(4, 0, 0)]]}},
	# Head down, back bent up: the shoulders heave the wings out against the chain until it goes and they fly open; the
	# first stroke of them holds it up.
	&"tear_wings": {"fast": 0.92, "hold": 0.1, "ease": 0.6, "shakes": 1.3,
		"wind": {
			"Step": [[0.25, Vector3(0, -0.45, 0)], [0.5, Vector3(0, -0.1, 0)], [0.9, Vector3(0, 0.15, -0.1)], [1.0, Vector3(0, 0.35, 0)]],
			"Lean": [[0.25, Vector3(7, 0, 0)], [0.45, Vector3(5, 0, 5)], [0.6, Vector3(3, 0, -6)], [0.75, Vector3(2, 0, 4)], [0.92, Vector3(6, 0, 0)], [1.0, Vector3(-16, 0, 0)]],
			"Chest": [[0.4, Vector3(9, 0, 0)], [0.92, Vector3(14, 0, 0)], [1.0, Vector3(-10, 0, 0)]],
			"Hips": [[0.4, Vector3(-7, 0, 0)], [0.92, Vector3(-12, 0, 0)], [1.0, Vector3(0, 0, 0)]],
			"Neck": [[0.3, Vector3(9, 0, 0)], [0.92, Vector3(13, 0, 0)], [1.0, Vector3(-9, 0, 0)]],
			"Head": [[0.3, Vector3(12, 0, 0)], [0.92, Vector3(20, 0, 0)], [1.0, Vector3(-10, 0, 0)]],
			"Jaw": [[0.6, Vector3(14, 0, 0)], [0.92, Vector3(24, 0, 0)], [1.0, Vector3(48, 0, 0)]],
			"Wings": [[0.2, Vector3(0.0, 0, 0)], [0.32, Vector3(0.13, 9, 0)], [0.4, Vector3(0.02, 0, 0)], [0.54, Vector3(0.17, 12, 0)], [0.62, Vector3(0.05, 2, 0)], [0.8, Vector3(0.22, 14, 0)], [0.92, Vector3(0.24, 15, 0)], [1.0, Vector3(1.0, 40, 0)]],
			"Tail": [[0.5, Vector3(5, 5, 0)], [0.75, Vector3(5, -6, 0)], [1.0, Vector3(-6, 0, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0, 0.5, 0)], [0.35, Vector3(0, 0.2, 0)], [0.7, Vector3(0, 0, 0)]],
			"Lean": [[0.0, Vector3(-22, 0, 0)], [0.35, Vector3(-10, 0, 0)], [0.8, Vector3(-4, 0, 0)]],
			"Chest": [[0.0, Vector3(-14, 0, 0)], [0.6, Vector3(-4, 0, 0)]],
			"Neck": [[0.0, Vector3(-14, 0, 0)], [0.6, Vector3(-10, 0, 0)]],
			"Head": [[0.0, Vector3(-14, 0, 0)], [0.6, Vector3(-8, 0, 0)]],
			"Jaw": [[0.0, Vector3(50, 0, 0)], [0.6, Vector3(44, 0, 0)], [0.8, Vector3(6, 0, 0)]],
			"Wings": [[0.0, Vector3(1.0, 52, -8)], [0.18, Vector3(1.0, 56, -4)], [0.38, Vector3(0.95, -46, 6)], [0.62, Vector3(0.95, 10, 0)]],
			"Tail": [[0.1, Vector3(-9, 0, 0)], [0.5, Vector3(5, 0, 0)]]}},
	# Horns down, shoulders up, the front legs pressed under it; the hind legs throw all of it ahead.
	&"rush": {"fast": 0.94, "hold": 0.3, "ease": 0.4,
		"wind": {
			"Step": [[0.4, Vector3(0, -0.3, -0.4)], [0.92, Vector3(0, -0.55, -0.95)], [1.0, Vector3(0, -0.3, 0.6)]],
			"Lean": [[0.4, Vector3(5, 0, 0)], [0.92, Vector3(9, 0, 0)], [1.0, Vector3(4, 0, 0)]],
			"Chest": [[0.92, Vector3(-7, 0, 0)], [1.0, Vector3(0, 0, 0)]],
			"Neck": [[0.4, Vector3(6, 0, 0)], [0.92, Vector3(5, 0, 0)], [1.0, Vector3(9, 0, 0)]],
			"Head": [[0.4, Vector3(20, 0, 0)], [0.92, Vector3(38, 0, 0)], [1.0, Vector3(26, 0, 0)]],
			"Stretch": [[0.92, Vector3(-0.14, 0, 0)], [1.0, Vector3(0.04, 0, 0)]],
			"HandR": [[0.3, Vector3(0, 0.35, 0.5)], [0.4, Vector3(0, 0, -0.5)], [0.56, Vector3(0, 0.3, 0.5)], [0.68, Vector3(0, 0, -0.5)], [0.9, Vector3(0, 0, 0)]],
			"PawR": [[0.3, Vector3(-20, 0, 0)], [0.4, Vector3(18, 0, 0)], [0.56, Vector3(-20, 0, 0)], [0.68, Vector3(18, 0, 0)], [0.9, Vector3(0, 0, 0)]],
			"Tail": [[0.6, Vector3(-3, 6, 0)], [0.92, Vector3(-6, 0, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0, -0.35, 0.8)], [0.4, Vector3(0, -0.3, 0.7)], [0.56, Vector3(0, -0.75, 0.9)]],
			"Lean": [[0.0, Vector3(6, 0, 0)], [0.4, Vector3(8, 0, 0)], [0.56, Vector3(-7, 0, 0)]],
			"Neck": [[0.0, Vector3(9, 0, 0)], [0.5, Vector3(9, 0, 0)], [0.6, Vector3(-3, 0, 0)]],
			"Head": [[0.0, Vector3(24, 0, 0)], [0.48, Vector3(28, 0, 0)], [0.6, Vector3(-16, 0, 0)]],
			"Tail": [[0.0, Vector3(-4, 0, 0)], [0.45, Vector3(-4, 0, 0)], [0.6, Vector3(7, 0, 0)]]}},
	# Out of the rush: the front feet hold, the rest of it swings round behind them and the ball on its tail comes last.
	&"lash": {"fast": 0.78, "hold": 0.14, "ease": 0.65,
		"wind": {
			"Step": [[0.4, Vector3(-0.3, -0.5, 0.3)], [0.74, Vector3(-0.35, -0.55, 0)], [1.0, Vector3(0.3, -0.35, -0.2)]],
			"Lean": [[0.4, Vector3(3, 24, 6)], [0.74, Vector3(4, 34, 8)], [1.0, Vector3(3, -36, -8)]],
			"Hips": [[0.74, Vector3(0, 12, 0)], [1.0, Vector3(0, -18, 0)]],
			"Neck": [[0.74, Vector3(3, -6, 0)], [1.0, Vector3(2, 8, 0)]],
			"Tail": [[0.74, Vector3(0, 15, 0)], [1.0, Vector3(-1, -14, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0.35, -0.45, -0.2)], [0.4, Vector3(0, -0.4, 0)]],
			"Lean": [[0.0, Vector3(3, -46, -9)], [0.2, Vector3(3, -48, -6)], [0.5, Vector3(2, -18, 0)]],
			"Hips": [[0.0, Vector3(0, -20, 0)], [0.45, Vector3(0, -6, 0)]],
			"Neck": [[0.0, Vector3(3, 9, 0)], [0.45, Vector3(2, 3, 0)]],
			"Tail": [[0.0, Vector3(-1, -22, 0)], [0.22, Vector3(-1, -27, 0)], [0.55, Vector3(0, -8, 0)]]}},
	# Wings up for the leap, front paws drawn to its breast; it tips over and comes down on both of them. They give way
	# under it before it gets up.
	&"dive": {"fast": 0.8, "hold": 0.45, "ease": 0.8,
		"wind": {
			"Step": [[0.14, Vector3(0, -0.4, 0)], [0.3, Vector3(0, 0.2, 0)], [0.85, Vector3(0, 0.1, 0)], [1.0, Vector3(0, -0.3, 0.3)]],
			"Lean": [[0.14, Vector3(6, 0, 0)], [0.32, Vector3(-20, 0, 0)], [0.6, Vector3(-14, 0, 0)], [0.84, Vector3(20, 0, 0)], [1.0, Vector3(16, 0, 0)]],
			"Neck": [[0.3, Vector3(-6, 0, 0)], [0.6, Vector3(-9, 0, 0)], [1.0, Vector3(-4, 0, 0)]],
			"Head": [[0.3, Vector3(6, 0, 0)], [0.6, Vector3(20, 0, 0)], [1.0, Vector3(4, 0, 0)]],
			"Jaw": [[0.6, Vector3(8, 0, 0)], [1.0, Vector3(40, 0, 0)]],
			"HandL": [[0.34, Vector3(0, 0.7, 0.4)], [0.62, Vector3(0, 0.9, 0.6)], [0.86, Vector3(0, -0.6, 2.2)], [1.0, Vector3(0, 0, 0.7)]],
			"HandR": [[0.34, Vector3(0, 0.7, 0.4)], [0.62, Vector3(0, 0.9, 0.6)], [0.86, Vector3(0, -0.6, 2.2)], [1.0, Vector3(0, 0, 0.7)]],
			"PawL": [[0.62, Vector3(30, 0, 0)], [0.86, Vector3(-60, 0, 0)], [1.0, Vector3(0, 0, 0)]],
			"PawR": [[0.62, Vector3(30, 0, 0)], [0.86, Vector3(-60, 0, 0)], [1.0, Vector3(0, 0, 0)]],
			"Wings": [[0.1, Vector3(1.0, 58, 0)], [0.26, Vector3(1.0, -52, 0)], [0.45, Vector3(1.0, 42, 4)], [0.66, Vector3(0.62, 48, 26)], [0.88, Vector3(0.5, 40, 34)], [1.0, Vector3(1.0, 56, -6)]],
			"Tail": [[0.3, Vector3(-6, 0, 0)], [0.84, Vector3(8, 0, 0)], [1.0, Vector3(5, 0, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0, -0.8, 0.45)], [0.14, Vector3(0, -1.05, 0.5)], [0.5, Vector3(0, -0.85, 0.35)], [0.9, Vector3(0, -0.2, 0)]],
			"Lean": [[0.0, Vector3(16, 0, 0)], [0.14, Vector3(19, 0, 0)], [0.5, Vector3(13, 0, 0)], [0.9, Vector3(2, 0, 0)]],
			"Neck": [[0.0, Vector3(2, 0, 0)], [0.16, Vector3(9, 0, 0)], [0.6, Vector3(4, 0, 0)], [0.9, Vector3(-3, 0, 0)]],
			"Head": [[0.0, Vector3(-6, 0, 0)], [0.16, Vector3(10, 0, 0)], [0.6, Vector3(-4, 0, 0)]],
			"Jaw": [[0.0, Vector3(30, 0, 0)], [0.2, Vector3(4, 0, 0)]],
			"HandL": [[0.0, Vector3(0.35, 0, 0.7)], [0.6, Vector3(0.25, 0, 0.5)], [0.9, Vector3(0, 0, 0)]],
			"HandR": [[0.0, Vector3(-0.35, 0, 0.7)], [0.6, Vector3(-0.25, 0, 0.5)], [0.9, Vector3(0, 0, 0)]],
			"Wings": [[0.0, Vector3(1.0, 50, -10)], [0.16, Vector3(1.0, -6, -6)], [0.45, Vector3(0.8, 6, 0)], [0.85, Vector3(0.05, 0, 0)]],
			"Tail": [[0.04, Vector3(-9, 0, 0)], [0.3, Vector3(6, 0, 0)], [0.7, Vector3(0, 0, 0)]]}},
	# The free roar: each blow winds up out of the one before.
	&"slam_right": {"fast": 0.84, "hold": 0.05, "ease": 0.4, "wind": {
			"Step": [[0.6, Vector3(0.45, 0.1, -0.4)], [0.82, Vector3(0.5, 0.15, -0.4)], [1.0, Vector3(-0.2, -0.5, 0.5)]],
			"Lean": [[0.7, Vector3(-16, -10, 9)], [1.0, Vector3(11, 6, -7)]],
			"Neck": [[0.7, Vector3(-9, -5, 0)], [1.0, Vector3(6, 2, 0)]], "Head": [[0.7, Vector3(16, -6, 0)], [1.0, Vector3(0, 0, 0)]],
			"Jaw": [[0.7, Vector3(26, 0, 0)], [1.0, Vector3(10, 0, 0)]],
			"HandR": [[0.6, Vector3(0, 2.2, 0.8)], [0.82, Vector3(0, 2.7, 0.9)], [1.0, Vector3(0, 0, 1.0)]],
			"PawR": [[0.7, Vector3(-30, 0, 0)], [1.0, Vector3(0, 0, 0)]], "Tail": [[0.7, Vector3(3, -8, 0)], [1.0, Vector3(-4, 6, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(-0.3, -0.85, 0.55)], [0.2, Vector3(-0.1, -0.6, 0.3)]], "Lean": [[0.0, Vector3(14, 6, -10)], [0.25, Vector3(6, 3, -4)]],
			"Neck": [[0.05, Vector3(9, 0, 0)], [0.3, Vector3(2, 0, 0)]], "HandR": [[0.0, Vector3(0, 0, 1.0)], [0.3, Vector3(0, 0, 0.5)]],
			"Tail": [[0.05, Vector3(-7, 0, 0)], [0.3, Vector3(3, 0, 0)]]}},
	&"snap_out": {"fast": 0.84, "hold": 0.04, "ease": 0.4, "wind": {
			"Step": [[0.75, Vector3(0, -0.4, -0.7)], [1.0, Vector3(0, -0.4, 0.8)]], "Lean": [[0.75, Vector3(-6, 0, 0)], [1.0, Vector3(9, 0, 0)]],
			"Neck": [[0.78, Vector3(-19, 0, 0)], [1.0, Vector3(6, 0, 0)]], "Head": [[0.78, Vector3(26, 0, 0)], [1.0, Vector3(-12, 0, 0)]],
			"Jaw": [[0.78, Vector3(44, 0, 0)], [1.0, Vector3(42, 0, 0)]], "Stretch": [[0.78, Vector3(-0.08, 0, 0)], [1.0, Vector3(0.24, 0, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0, -0.4, 1.0)], [0.3, Vector3(0, -0.4, 0)]], "Lean": [[0.0, Vector3(11, 0, 0)], [0.3, Vector3(0, 0, 0)]],
			"Neck": [[0.0, Vector3(6, 0, 0)], [0.1, Vector3(6, 0, 0)], [0.32, Vector3(-4, 0, 0)]], "Head": [[0.0, Vector3(-14, 0, 0)], [0.3, Vector3(4, 0, 0)]],
			"Jaw": [[0.0, Vector3(-4, 0, 0)]], "Stretch": [[0.0, Vector3(0.26, 0, 0)], [0.1, Vector3(0.2, 0, 0)], [0.3, Vector3(0, 0, 0)]]}},
	&"tail_left": {"fast": 0.76, "hold": 0.06, "ease": 0.45, "wind": {
			"Step": [[0.7, Vector3(0.3, -0.45, 0)], [1.0, Vector3(-0.2, -0.4, 0)]], "Lean": [[0.7, Vector3(3, -34, -8)], [1.0, Vector3(3, 48, 8)]],
			"Hips": [[0.7, Vector3(0, -14, 0)], [1.0, Vector3(0, 22, 0)]], "Neck": [[0.7, Vector3(4, 9, 0)], [1.0, Vector3(4, -9, 0)]],
			"Head": [[0.7, Vector3(0, 14, 0)], [1.0, Vector3(0, -12, 0)]], "Tail": [[0.7, Vector3(0, -16, 0)], [1.0, Vector3(-1, 22, 0)]]},
		"blow": {
			"Lean": [[0.0, Vector3(3, 66, 9)], [0.18, Vector3(3, 70, 5)], [0.45, Vector3(2, 20, 0)]], "Hips": [[0.0, Vector3(0, 26, 0)], [0.4, Vector3(0, 6, 0)]],
			"Step": [[0.0, Vector3(-0.2, -0.5, 0)], [0.4, Vector3(0, -0.3, 0)]], "Neck": [[0.0, Vector3(4, -14, 0)], [0.4, Vector3(2, -4, 0)]],
			"Tail": [[0.0, Vector3(-1, 28, 0)], [0.2, Vector3(-1, 32, 0)], [0.5, Vector3(0, 8, 0)]]}},
	&"slam_left": {"fast": 0.84, "hold": 0.05, "ease": 0.4, "wind": {
			"Step": [[0.6, Vector3(-0.45, 0.1, -0.4)], [0.82, Vector3(-0.5, 0.15, -0.4)], [1.0, Vector3(0.2, -0.5, 0.5)]],
			"Lean": [[0.7, Vector3(-16, 10, -9)], [1.0, Vector3(11, -6, 7)]],
			"Neck": [[0.7, Vector3(-9, 5, 0)], [1.0, Vector3(6, -2, 0)]], "Head": [[0.7, Vector3(16, 6, 0)], [1.0, Vector3(0, 0, 0)]],
			"Jaw": [[0.7, Vector3(26, 0, 0)], [1.0, Vector3(10, 0, 0)]],
			"HandL": [[0.6, Vector3(0, 2.2, 0.8)], [0.82, Vector3(0, 2.9, 0.9)], [1.0, Vector3(0, 0, 1.0)]],
			"PawL": [[0.7, Vector3(-30, 0, 0)], [1.0, Vector3(0, 0, 0)]], "Tail": [[0.7, Vector3(3, 8, 0)], [1.0, Vector3(-4, -6, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0.3, -0.95, 0.55)], [0.2, Vector3(0.1, -0.6, 0.3)]], "Lean": [[0.0, Vector3(16, -6, 11)], [0.25, Vector3(6, -3, 4)]],
			"Neck": [[0.05, Vector3(10, 0, 0)], [0.3, Vector3(2, 0, 0)]], "HandL": [[0.0, Vector3(0, 0, 1.0)], [0.3, Vector3(0, 0, 0.5)]],
			"Tail": [[0.05, Vector3(-7, 0, 0)], [0.3, Vector3(3, 0, 0)]]}},
	&"snap_down": {"fast": 0.84, "hold": 0.04, "ease": 0.4, "wind": {
			"Step": [[0.78, Vector3(0, 0.15, -0.4)], [1.0, Vector3(0, -0.6, 0.6)]], "Lean": [[0.78, Vector3(-13, 0, 0)], [1.0, Vector3(13, 0, 0)]],
			"Neck": [[0.78, Vector3(-17, 0, 0)], [1.0, Vector3(14, 0, 0)]], "Head": [[0.78, Vector3(-16, 0, 0)], [1.0, Vector3(14, 0, 0)]],
			"Jaw": [[0.78, Vector3(48, 0, 0)], [1.0, Vector3(40, 0, 0)]], "Stretch": [[0.78, Vector3(0.05, 0, 0)], [1.0, Vector3(0.16, 0, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0, -0.75, 0.7)], [0.3, Vector3(0, -0.5, 0)]], "Lean": [[0.0, Vector3(15, 0, 0)], [0.3, Vector3(4, 0, 0)]],
			"Neck": [[0.0, Vector3(15, 0, 0)], [0.12, Vector3(14, 0, 0)], [0.34, Vector3(0, 0, 0)]], "Head": [[0.0, Vector3(12, 0, 0)], [0.34, Vector3(0, 0, 0)]],
			"Jaw": [[0.0, Vector3(-4, 0, 0)]], "Stretch": [[0.0, Vector3(0.18, 0, 0)], [0.3, Vector3(0, 0, 0)]]}},
	&"tail_right": {"fast": 0.76, "hold": 0.06, "ease": 0.45, "wind": {
			"Step": [[0.7, Vector3(-0.3, -0.45, 0)], [1.0, Vector3(0.2, -0.4, 0)]], "Lean": [[0.7, Vector3(3, 34, 8)], [1.0, Vector3(3, -54, -8)]],
			"Hips": [[0.7, Vector3(0, 14, 0)], [1.0, Vector3(0, -24, 0)]], "Neck": [[0.7, Vector3(4, -9, 0)], [1.0, Vector3(4, 9, 0)]],
			"Head": [[0.7, Vector3(0, -14, 0)], [1.0, Vector3(0, 12, 0)]], "Tail": [[0.7, Vector3(0, 16, 0)], [1.0, Vector3(-1, -22, 0)]]},
		"blow": {
			"Lean": [[0.0, Vector3(3, -74, -9)], [0.18, Vector3(3, -78, -5)], [0.45, Vector3(2, -20, 0)]], "Hips": [[0.0, Vector3(0, -28, 0)], [0.4, Vector3(0, -6, 0)]],
			"Step": [[0.0, Vector3(0.2, -0.5, 0)], [0.4, Vector3(0, -0.3, 0)]], "Neck": [[0.0, Vector3(4, 14, 0)], [0.4, Vector3(2, 4, 0)]],
			"Tail": [[0.0, Vector3(-1, -28, 0)], [0.2, Vector3(-1, -32, 0)], [0.5, Vector3(0, -8, 0)]]}},
	&"slam_both": {"fast": 0.84, "hold": 0.3, "ease": 0.6, "wind": {
			"Step": [[0.6, Vector3(0, 0.55, -0.9)], [0.82, Vector3(0, 0.7, -0.9)], [1.0, Vector3(0, -0.7, 0.8)]],
			"Lean": [[0.7, Vector3(-34, 0, 0)], [0.82, Vector3(-36, 0, 0)], [1.0, Vector3(17, 0, 0)]],
			"Neck": [[0.7, Vector3(-8, 0, 0)], [1.0, Vector3(9, 0, 0)]], "Head": [[0.7, Vector3(20, 0, 0)], [1.0, Vector3(4, 0, 0)]],
			"Jaw": [[0.7, Vector3(40, 0, 0)], [1.0, Vector3(30, 0, 0)]],
			"HandL": [[0.6, Vector3(0, 2.8, 0.3)], [0.82, Vector3(0, 3.5, 0.6)], [1.0, Vector3(0.2, 0, 1.2)]],
			"HandR": [[0.6, Vector3(0, 2.8, 0.3)], [0.82, Vector3(0, 3.5, 0.6)], [1.0, Vector3(-0.2, 0, 1.2)]],
			"PawL": [[0.7, Vector3(-20, 0, 0)], [1.0, Vector3(0, 0, 0)]], "PawR": [[0.7, Vector3(-20, 0, 0)], [1.0, Vector3(0, 0, 0)]],
			"Tail": [[0.7, Vector3(8, 0, 0)], [1.0, Vector3(-5, 0, 0)]]},
		"blow": {
			"Step": [[0.0, Vector3(0, -1.05, 0.9)], [0.2, Vector3(0, -1.0, 0.8)], [0.6, Vector3(0, -0.8, 0.4)]],
			"Lean": [[0.0, Vector3(20, 0, 0)], [0.3, Vector3(14, 0, 0)]], "Neck": [[0.05, Vector3(13, 0, 0)], [0.4, Vector3(10, 0, 0)]],
			"Head": [[0.05, Vector3(10, 0, 0)]], "Jaw": [[0.0, Vector3(10, 0, 0)]],
			"HandL": [[0.0, Vector3(0.25, 0, 1.2)], [0.6, Vector3(0.2, 0, 0.6)]], "HandR": [[0.0, Vector3(-0.25, 0, 1.2)], [0.6, Vector3(-0.2, 0, 0.6)]],
			"Tail": [[0.05, Vector3(-9, 0, 0)], [0.4, Vector3(4, 0, 0)]]}},
	# Nothing left in it: the neck hangs, the front legs hold it up, the flanks heave.
	&"spent": {"fast": 2.0, "hold": 0.0, "ease": 0.9, "stays": true, "wind": {
			"Step": [[0.6, Vector3(0, -0.75, 0.3)], [1.0, Vector3(0, -0.8, 0.3)]], "Lean": [[0.8, Vector3(8, 0, 0)]],
			"Neck": [[0.7, Vector3(11, 0, 0)], [1.0, Vector3(13, 0, 0)]], "Head": [[0.7, Vector3(2, 0, 0)], [1.0, Vector3(-6, 0, 6)]],
			"Jaw": [[0.8, Vector3(20, 0, 0)]], "HandL": [[0.6, Vector3(0.35, 0, 0.5)]], "HandR": [[0.6, Vector3(-0.35, 0, 0.5)]],
			"Tail": [[0.9, Vector3(3, 2, 0)]]}, "blow": {}},
	# What it does with itself between its moves. In irons it wrenches its neck against the collar and the chains ring;
	&"tug": {"fast": 0.5, "hold": 0.0, "ease": 0.5, "wind": {
			"Step": [[0.3, Vector3(0, -0.2, -0.3)], [0.6, Vector3(0.2, -0.1, 0.2)], [1.0, Vector3(-0.2, -0.1, 0.1)]], "Lean": [[0.3, Vector3(4, 0, 0)], [0.6, Vector3(-3, 6, 6)], [1.0, Vector3(-2, -6, -6)]],
			"Neck": [[0.3, Vector3(7, 0, 0)], [0.6, Vector3(-5, 9, 0)], [1.0, Vector3(-4, -9, 0)]], "Head": [[0.3, Vector3(8, 0, 0)], [0.6, Vector3(4, 16, 26)], [1.0, Vector3(4, -16, -26)]],
			"Jaw": [[0.5, Vector3(18, 0, 0)], [1.0, Vector3(20, 0, 0)]]},
		"blow": {"Neck": [[0.15, Vector3(-2, 6, 0)], [0.35, Vector3(2, 0, 0)]], "Head": [[0.15, Vector3(2, 10, 18)], [0.35, Vector3(4, 0, 0)]], "Jaw": [[0.3, Vector3(2, 0, 0)]]}},
	# with its legs free it rakes the ground, head low, as before a rush;
	&"rake": {"fast": 0.4, "hold": 0.0, "ease": 0.5, "wind": {
			"Step": [[0.4, Vector3(0.15, -0.25, -0.2)], [1.0, Vector3(0.15, -0.3, -0.2)]], "Lean": [[0.4, Vector3(6, 0, 3)]],
			"Neck": [[0.4, Vector3(6, 0, 0)]], "Head": [[0.4, Vector3(10, -6, -6)], [1.0, Vector3(12, 6, 6)]], "Jaw": [[0.6, Vector3(14, 0, 0)]],
			"HandR": [[0.25, Vector3(0, 0.5, 0.7)], [0.45, Vector3(0, 0, -0.5)], [0.7, Vector3(0, 0.45, 0.7)], [0.92, Vector3(0, 0, -0.5)]], "PawR": [[0.25, Vector3(-26, 0, 0)], [0.45, Vector3(20, 0, 0)], [0.7, Vector3(-26, 0, 0)], [0.92, Vector3(20, 0, 0)]],
			"Tail": [[0.4, Vector3(-3, 7, 0)], [1.0, Vector3(-3, -7, 0)]]},
		"blow": {"HandR": [[0.2, Vector3(0, 0.2, 0)], [0.32, Vector3(0, 0, 0)]]}},
	# and with all of it free it rears its neck, shows its wings and shuts them again.
	&"mantle": {"fast": 0.45, "hold": 0.1, "ease": 0.6, "shakes": 0.5, "wind": {
			"Step": [[0.4, Vector3(0, -0.2, -0.2)], [1.0, Vector3(0, 0.15, -0.3)]], "Lean": [[0.4, Vector3(3, 0, 0)], [1.0, Vector3(-9, 0, 0)]],
			"Neck": [[0.4, Vector3(5, 0, 0)], [1.0, Vector3(-9, 0, 0)]], "Head": [[1.0, Vector3(10, 0, 0)]], "Jaw": [[0.5, Vector3(10, 0, 0)], [1.0, Vector3(38, 0, 0)]],
			"Wings": [[0.4, Vector3(0.05, 0, 0)], [1.0, Vector3(0.62, 34, 10)]], "Tail": [[1.0, Vector3(4, 0, 0)]]},
		"blow": {"Wings": [[0.25, Vector3(0.66, 40, 8)], [0.6, Vector3(0.08, 4, 0)]], "Neck": [[0.3, Vector3(-9, 0, 0)], [0.6, Vector3(0, 0, 0)]], "Jaw": [[0.35, Vector3(36, 0, 0)], [0.6, Vector3(4, 0, 0)]]}},
	# Its armour breaks: thrown back on its haunches, then down in front, shaking its head clear.
	&"reel": {"fast": 0.0, "hold": 0.0, "ease": 0.6, "stays": true, "shakes": 0.9, "wind": {
			"Step": [[0.14, Vector3(0.3, 0.25, -1.1)], [0.36, Vector3(0.2, -0.95, -0.2)], [1.0, Vector3(0, -0.7, 0)]], "Lean": [[0.14, Vector3(-24, 8, 10)], [0.36, Vector3(16, 0, -6)], [1.0, Vector3(9, 0, 0)]],
			"Neck": [[0.14, Vector3(-16, 8, 0)], [0.36, Vector3(9, -4, 0)], [1.0, Vector3(6, 0, 0)]],
			"Head": [[0.14, Vector3(-18, 16, 20)], [0.36, Vector3(12, 0, 0)], [0.55, Vector3(8, 18, 24)], [0.7, Vector3(8, -18, -24)], [0.85, Vector3(6, 12, 14)], [1.0, Vector3(4, 0, 0)]],
			"Jaw": [[0.14, Vector3(48, 0, 0)], [0.4, Vector3(16, 0, 0)], [1.0, Vector3(12, 0, 0)]], "HandL": [[0.14, Vector3(0.1, 0.9, 0)], [0.36, Vector3(0.45, 0, 0.7)]], "HandR": [[0.14, Vector3(-0.1, 0.6, 0)], [0.36, Vector3(-0.45, 0, 0.5)]],
			"Tail": [[0.14, Vector3(9, -10, 0)], [0.4, Vector3(-4, 8, 0)], [1.0, Vector3(2, 0, 0)]]}, "blow": {}},
	# Its last. It rears against irons that go one after the other; there is nothing left in its legs when it comes down:
	# front first, then all of its weight, the neck after it along the ground, the ball on the tail last of all.
	&"death": {"fast": 0.27, "hold": 0.0, "ease": 1.0, "stays": true, "shakes": 0.9, "wind": {
			"Step": [[0.07, Vector3(0, -0.5, 0.1)], [0.22, Vector3(0, 0.45, -1.0)], [0.3, Vector3(0, 0.55, -1.1)], [0.42, Vector3(0.1, -0.6, 0.3)], [0.55, Vector3(0.25, -1.7, 0.6)], [0.61, Vector3(0.28, -1.45, 0.6)], [0.68, Vector3(0.3, -1.68, 0.6)]],
			"Lean": [[0.07, Vector3(9, 0, 0)], [0.22, Vector3(-31, 0, 4)], [0.3, Vector3(-36, 5, -6)], [0.42, Vector3(9, 0, 3)], [0.55, Vector3(5, 0, 8)], [0.68, Vector3(2, 0, 13)]],
			"Chest": [[0.22, Vector3(-9, 0, 0)], [0.3, Vector3(-12, 0, 0)], [0.55, Vector3(6, 0, 0)]],
			"Hips": [[0.42, Vector3(-9, 0, 0)], [0.6, Vector3(0, 0, 5)]],
			"Neck": [[0.07, Vector3(8, 0, 0)], [0.22, Vector3(-14, 0, 0)], [0.3, Vector3(-17, 4, 0)], [0.55, Vector3(-9, 3, 0)], [0.76, Vector3(11, 7, 0)], [0.8, Vector3(8, 7, 0)], [0.87, Vector3(11, 8, 0)]],
			"Head": [[0.07, Vector3(12, 0, 0)], [0.22, Vector3(-12, 0, 0)], [0.27, Vector3(-14, 12, 16)], [0.31, Vector3(-16, -14, -18)], [0.55, Vector3(-6, 0, 0)], [0.76, Vector3(-9, 8, 14)], [0.88, Vector3(-13, 12, 26)]],
			"Jaw": [[0.1, Vector3(6, 0, 0)], [0.2, Vector3(50, 0, 0)], [0.36, Vector3(46, 0, 0)], [0.6, Vector3(24, 0, 0)], [0.76, Vector3(12, 0, 0)], [0.95, Vector3(22, 0, 0)]],
			"Stretch": [[0.22, Vector3(0.05, 0, 0)], [0.55, Vector3(0.02, 0, 0)], [0.76, Vector3(0.12, 0, 0)]],
			"HandL": [[0.2, Vector3(0.1, 1.9, 0.3)], [0.32, Vector3(0.2, 2.2, 0.9)], [0.44, Vector3(0.4, 0, 0.6)], [0.56, Vector3(1.1, 0, 1.5)]],
			"HandR": [[0.2, Vector3(-0.1, 2.3, 0.2)], [0.32, Vector3(-0.2, 1.8, 1.0)], [0.42, Vector3(-0.3, 0, 0.3)], [0.56, Vector3(-1.0, 0, 0.7)]],
			"PawL": [[0.2, Vector3(50, 0, 0)], [0.44, Vector3(0, 0, 0)], [0.6, Vector3(0, 30, 0)]], "PawR": [[0.2, Vector3(50, 0, 0)], [0.42, Vector3(0, 0, 0)], [0.6, Vector3(0, -24, 0)]],
			"FootL": [[0.42, Vector3(0, 0, 0)], [0.56, Vector3(0.6, 0, -0.5)]], "FootR": [[0.42, Vector3(0, 0, 0)], [0.56, Vector3(-0.5, 0, 0.3)]],
			"Wings": [[0.1, Vector3(0.0, 0, 0)], [0.27, Vector3(0.18, 12, 0)], [0.33, Vector3(1.0, 52, 0)], [0.5, Vector3(0.95, 34, 4)], [0.62, Vector3(0.85, -16, 8)], [0.8, Vector3(0.8, -27, 12)]],
			"Tail": [[0.2, Vector3(-3, 6, 0)], [0.32, Vector3(5, -8, 0)], [0.56, Vector3(8, 5, 0)], [0.84, Vector3(-3, 8, 0)], [0.88, Vector3(1, 8, 0)], [0.94, Vector3(-3, 9, 0)]]}, "blow": {}},
}


## Motions that are another one the other way round, and how much harder.
const MIRRORED: Dictionary[StringName, StringName] = {&"sweep_back": &"sweep"}
const MIRROR_FORCE := 1.18


static func has(motion: StringName) -> bool:
	return MOTIONS.has(motion) or MIRRORED.has(motion)


static func facts(motion: StringName) -> Dictionary:
	return MOTIONS[MIRRORED.get(motion, motion)]


## The same keys for the other side of the body.
static func _mirror(rows: Dictionary) -> Dictionary:
	var out := {}
	for part: String in rows:
		var other := part
		if part.ends_with("L"):
			other = part.trim_suffix("L") + "R"
		elif part.ends_with("R"):
			other = part.trim_suffix("R") + "L"
		var moves := part == "Step" or part.begins_with("Hand") or part.begins_with("Foot")
		var flip := Vector3(-1.0, 1.0, 1.0) if moves else Vector3(1.0, -1.0, -1.0)
		if part == "Wings" or part == "Stretch":
			flip = Vector3.ONE
		out[other] = (rows[part] as Array).map(func(key: Array) -> Array: return [key[0], (key[1] as Vector3) * flip * MIRROR_FORCE])
	return out


## The keys of a motion with Neck and Tail spelled out to their parts.
static func rows_of(motion: StringName, half: String) -> Dictionary:
	var key := "%s %s" % [motion, half]
	if _spelled.has(key):
		return _spelled[key]
	var out := {}
	var rows: Dictionary = facts(motion)[half]
	if MIRRORED.has(motion):
		rows = _mirror(rows)
	for part: String in rows:
		match part:
			"Neck":
				for bone in NECK_PARTS:
					out[bone] = rows[part]
			"Tail":
				for bone in TAIL_PARTS:
					out[bone] = rows[part]
			_:
				out[part] = rows[part]
	_spelled[key] = out
	return out


static var _spelled: Dictionary[String, Dictionary] = {}


## A row of keys at a time, from a value it had before the first of them.
static func value_at(keys: Array, at: float, before: Vector3) -> Vector3:
	var last_time := 0.0
	var last := before
	for key: Array in keys:
		if at < key[0]:
			return last.lerp(key[1], smoothstep(last_time, key[0], at)) if key[0] > last_time else key[1]
		last_time = key[0]
		last = key[1]
	return last


static func last_blow_key(motion: StringName) -> float:
	var last := 0.0
	var rows: Dictionary = facts(motion)["blow"]
	for part: String in rows:
		last = maxf(last, rows[part][-1][0])
	return last
