class_name HierophantPoses
extends RefCounted
## The body language of the Sacrifice Hierophant: one pose a move, each in four keys, so that a move is known by the shape
## of the body before its ground is marked.
##
## A channel is [drawn back, wound up, blow, held after the blow]; fewer keys repeat the last one. Channels:
## - Body, Head, Heap: degrees. Root: metres the whole body is moved. Lean: degrees it leans over.
## - ArmL, ArmR: where the hand is, seen from its shoulder: degrees out to its side from straight ahead (below 0 across
##   the breast), degrees up from level, share of the arm's length.
## - PalmL: the way the palm looks, in the space of the breast. WristL: degrees the hand is bent to its palm.
## - FingersL: degrees the fingers curl (below 0 they are spread back), and the thumb.
## - Scythe: degrees the shaft leans from upright, the side it leans to (0 ahead, 90 its right), degrees it is turned
##   round itself. Lying at 90 its edge leads a cut from the right to the left.
## - Pray: degrees each of the praying arms opens, degrees both are bent back, degrees their fingers part.
## - Ribs: degrees they open. Basin: metres the blood rises, how much it swells, how bright it is.

## How it stands and glides between moves.
const STANCE: Dictionary[String, Vector3] = {
	"Body": Vector3(5, 0, 0), "Head": Vector3(4, 0, 0), "Heap": Vector3.ZERO, "Root": Vector3.ZERO, "Lean": Vector3.ZERO,
	"ArmL": Vector3(38, -48, 0.86), "PalmL": Vector3(0.35, -0.3, 0.9), "WristL": Vector3(14, 0, 0),
	"FingersL": Vector3(22, 10, 0), "ArmR": Vector3(48, -44, 0.84), "Scythe": Vector3(8, 60, 0),
	"Pray": Vector3.ZERO, "Ribs": Vector3.ZERO, "Basin": Vector3(0, 0, 0),
}

const POSES: Dictionary[StringName, Dictionary] = {
	# The scythe is dragged round behind it and comes back flat.
	&"reap": {
		"ArmR": [Vector3(70, -20, 0.8), Vector3(128, 6, 0.97), Vector3(-58, -12, 1.0), Vector3(-82, -16, 0.86)],
		"Scythe": [Vector3(40, 90, 0), Vector3(86, 150, 0), Vector3(94, -48, 0), Vector3(92, -92, 0)],
		"ArmL": [Vector3(10, -20, 0.7), Vector3(-34, -6, 0.7), Vector3(82, 4, 0.95), Vector3(96, -10, 0.85)],
		"PalmL": [Vector3(0, -1, 0.2), Vector3(0, -0.6, 0.8), Vector3(0, -0.4, 1)], "FingersL": [Vector3(30, 10, 0), Vector3(40, 20, 0), Vector3(-6, -10, 0)],
		"Body": [Vector3(4, 14, 0), Vector3(-6, 58, -8), Vector3(20, -52, 10), Vector3(14, -58, 6)],
		"Head": [Vector3(0, -8, 0), Vector3(4, -44, 0), Vector3(-8, 40, 0), Vector3(-2, 40, 0)],
		"Heap": [Vector3(0, 4, 0), Vector3(-4, 18, 0), Vector3(8, -16, 0), Vector3(4, -14, 0)],
		"Root": [Vector3(0, -0.1, -0.2), Vector3(0.1, 0.1, -0.5), Vector3(0, -0.3, 0.8), Vector3(0, -0.2, 0.6)],
		"Pray": [Vector3(0, -4, 0), Vector3(0, -10, 0), Vector3(0, 10, 0)],
	},
	# Both hands go up under the three orbs, palms to them, then throw.
	&"orbs": {
		"ArmL": [Vector3(24, -50, 0.6), Vector3(60, 46, 0.99), Vector3(8, 14, 1.0), Vector3(52, 40, 0.92)],
		"PalmL": [Vector3(0, 0.4, 1), Vector3(0.2, 1, 0.1), Vector3(0, -0.5, 1), Vector3(0, 0.9, 0.5)],
		"WristL": [Vector3(0, 0, 0), Vector3(-34, 0, 0), Vector3(26, 0, 0), Vector3(-20, 0, 0)],
		"FingersL": [Vector3(46, 20, 0), Vector3(16, -14, 0), Vector3(-12, -10, 0), Vector3(18, 0, 0)],
		"ArmR": [Vector3(34, -46, 0.6), Vector3(66, 42, 0.98), Vector3(24, 24, 1.0), Vector3(58, 38, 0.92)],
		"Scythe": [Vector3(14, 60, 0), Vector3(6, 90, 0), Vector3(52, 12, 0), Vector3(16, 60, 0)],
		"Body": [Vector3(16, 0, 0), Vector3(-16, 0, 0), Vector3(14, -8, 0), Vector3(-6, 0, 0)],
		"Head": [Vector3(14, 0, 0), Vector3(-30, 0, 0), Vector3(6, 4, 0), Vector3(-12, 0, 0)],
		"Root": [Vector3(0, -0.3, 0), Vector3(0, 0.35, -0.2), Vector3(0, 0.05, 0.4), Vector3(0, 0.2, 0)],
		"Basin": [Vector3(-0.05, 0, 0.2), Vector3(0.12, 0.05, 1), Vector3(0.02, 0, 0.6), Vector3(0.02, 0, 0.4)],
	},
	# Arms wide over the field, palms turned down: what is over there will fall.
	&"rain": {
		"ArmL": [Vector3(20, 40, 0.7), Vector3(66, 34, 1.0), Vector3(58, -10, 1.0), Vector3(62, 6, 0.98)],
		"PalmL": [Vector3(0, 0.6, 0.8), Vector3(0, -1, 0.15), Vector3(0, -1, 0.1)],
		"WristL": [Vector3(-10, 0, 0), Vector3(-4, 0, 0), Vector3(30, 0, 0), Vector3(12, 0, 0)],
		"FingersL": [Vector3(30, 10, 0), Vector3(-12, -20, 0), Vector3(24, 0, 0), Vector3(8, -10, 0)],
		"ArmR": [Vector3(26, 36, 0.7), Vector3(72, 32, 1.0), Vector3(62, -8, 1.0), Vector3(66, 6, 0.98)],
		"Scythe": [Vector3(20, 60, 0), Vector3(76, 90, 40), Vector3(88, 80, 40), Vector3(84, 84, 40)],
		"Body": [Vector3(8, 0, 0), Vector3(-22, 0, 0), Vector3(20, 0, 0), Vector3(8, 0, 0)],
		"Head": [Vector3(6, 0, 0), Vector3(-34, 0, 0), Vector3(12, 0, 0), Vector3(4, 0, 0)],
		"Root": [Vector3(0, -0.2, 0), Vector3(0, 0.6, 0), Vector3(0, -0.1, 0.1), Vector3(0, 0.1, 0)],
		"Basin": [Vector3.ZERO, Vector3(0.14, 0.06, 1), Vector3(0, 0, 0.7), Vector3(0.04, 0, 0.5)],
	},
	# It points the victim out; the praying hands let go of its eyes and open, the breast with them. Then the hand shuts.
	&"offer": {
		"ArmL": [Vector3(20, -10, 0.55), Vector3(6, 4, 1.0), Vector3(-8, -8, 0.6), Vector3(-22, -26, 0.5)],
		"PalmL": [Vector3(0, -0.4, 1), Vector3(0.2, -1, 0.2), Vector3(0.2, 1, -0.2), Vector3(0.2, 0.8, -0.6)],
		"WristL": [Vector3(20, 0, 0), Vector3(-6, 0, 0), Vector3(30, 0, 0)],
		"FingersL": [Vector3(50, 20, 0), Vector3(4, -16, 0), Vector3(78, 40, 0)],
		"ArmR": [Vector3(56, -44, 0.8), Vector3(66, -30, 0.9), Vector3(52, -40, 0.8)], "Scythe": [Vector3(10, 60, 0), Vector3(24, 100, 0), Vector3(12, 70, 0)],
		"Body": [Vector3(-4, 12, 0), Vector3(-8, 16, 0), Vector3(12, -10, 0), Vector3(-10, 0, 0)],
		"Head": [Vector3(0, -8, 0), Vector3(-4, -14, 0), Vector3(10, 6, 0), Vector3(-26, 0, 0)],
		"Pray": [Vector3(4, 0, 4), Vector3(34, 6, 14), Vector3(46, 14, 20), Vector3(26, 0, 8)],
		"Ribs": [Vector3(6, 0, 0), Vector3(26, 0, 0), Vector3(34, 0, 0), Vector3(20, 0, 0)],
		"Basin": [Vector3.ZERO, Vector3(-0.04, 0.02, 0.6), Vector3(0.2, 0.1, 1.4), Vector3(0.1, 0.05, 1)],
		"Root": [Vector3(0, 0, -0.1), Vector3(0, 0.15, 0.1), Vector3(0, 0, -0.3)],
	},
	# A thrown open hand that shuts on the thread and hauls it in to the breast.
	&"chain": {
		"ArmL": [Vector3(60, -20, 0.6), Vector3(4, 10, 1.0), Vector3(-26, -22, 0.46), Vector3(-20, -18, 0.5)],
		"PalmL": [Vector3(0, 0, 1), Vector3(0.1, -0.7, 0.7), Vector3(0.4, 0.6, -0.7)],
		"WristL": [Vector3(-20, 0, 0), Vector3(-24, 0, 0), Vector3(26, 0, 0)],
		"FingersL": [Vector3(70, 30, 0), Vector3(-14, -20, 0), Vector3(96, 50, 0)],
		"ArmR": [Vector3(60, -40, 0.8), Vector3(80, -26, 0.92), Vector3(58, -44, 0.8)], "Scythe": [Vector3(14, 80, 0), Vector3(36, 120, 0), Vector3(12, 70, 0)],
		"Body": [Vector3(0, -22, 0), Vector3(14, 26, 0), Vector3(-18, -26, 0), Vector3(-10, -18, 0)],
		"Head": [Vector3(0, 16, 0), Vector3(-6, -22, 0), Vector3(12, 20, 0), Vector3(6, 14, 0)],
		"Lean": [Vector3.ZERO, Vector3(6, 0, 0), Vector3(-10, 0, 0), Vector3(-6, 0, 0)],
		"Root": [Vector3(0, 0, -0.2), Vector3(0, -0.1, 0.4), Vector3(0, -0.15, -0.4), Vector3(0, -0.1, -0.25)],
		"Basin": [Vector3.ZERO, Vector3(0.02, 0, 0.5), Vector3(0.05, 0.04, 0.9), Vector3(0.02, 0.02, 0.6)],
	},
	# Upright and still: one finger out at whoever is judged, the other hand with the scythe over its heart.
	&"seal": {
		"ArmL": [Vector3(30, 30, 0.6), Vector3(2, 8, 1.0), Vector3(2, -4, 1.0), Vector3(16, -20, 0.8)],
		"PalmL": [Vector3(0.6, 0, 0.6), Vector3(1, -0.2, 0.1), Vector3(0, -1, 0.1)],
		"WristL": [Vector3(-20, 0, 0), Vector3(-4, 0, 0), Vector3(16, 0, 0)],
		"FingersL": [Vector3(20, 0, 0), Vector3(2, 40, 0), Vector3(60, 40, 0)],
		"ArmR": [Vector3(20, -30, 0.6), Vector3(-34, -14, 0.52), Vector3(-34, -16, 0.52), Vector3(10, -34, 0.7)],
		"Scythe": [Vector3(4, 0, -40), Vector3(2, 0, -60), Vector3(8, 0, -60), Vector3(8, 40, -20)],
		"Body": [Vector3(-6, 0, 0), Vector3(-10, 10, 0), Vector3(8, 6, 0), Vector3(2, 0, 0)],
		"Head": [Vector3(-8, 0, 0), Vector3(10, -10, 0), Vector3(20, -6, 0), Vector3(8, 0, 0)],
		"Pray": [Vector3.ZERO, Vector3(0, -8, 0), Vector3(0, 8, 0), Vector3.ZERO],
		"Root": [Vector3(0, 0.1, -0.1), Vector3(0, 0.45, 0), Vector3(0, 0, 0.1)],
	},
	# Bowed down with both hands over the ground, then pulled up by the hair.
	&"call": {
		"ArmL": [Vector3(30, 0, 0.8), Vector3(16, -56, 1.0), Vector3(34, -4, 0.9), Vector3(38, 16, 0.86)],
		"PalmL": [Vector3(0, -1, 0.2), Vector3(0, -1, -0.2), Vector3(0, 0.9, 0.4)],
		"WristL": [Vector3(-10, 0, 0), Vector3(-46, 0, 0), Vector3(20, 0, 0)],
		"FingersL": [Vector3(0, -10, 0), Vector3(-8, -20, 0), Vector3(66, 30, 0), Vector3(48, 20, 0)],
		"ArmR": [Vector3(36, 0, 0.8), Vector3(24, -56, 1.0), Vector3(44, 0, 0.9), Vector3(48, 14, 0.86)],
		"Scythe": [Vector3(20, 60, 0), Vector3(82, 72, 40), Vector3(24, 70, 0), Vector3(12, 70, 0)],
		"Body": [Vector3(-6, 0, 0), Vector3(48, 0, 0), Vector3(-10, 0, 0), Vector3(-6, 0, 0)],
		"Head": [Vector3(-4, 0, 0), Vector3(22, 0, 0), Vector3(-22, 0, 0), Vector3(-14, 0, 0)],
		"Heap": [Vector3.ZERO, Vector3(8, 0, 0), Vector3(-6, 0, 0)],
		"Root": [Vector3(0, 0.2, 0), Vector3(0, -0.55, 0.1), Vector3(0, 0.3, -0.1), Vector3(0, 0.15, 0)],
		"Pray": [Vector3.ZERO, Vector3(0, 12, 0), Vector3(0, -8, 0)],
		"Basin": [Vector3.ZERO, Vector3(-0.06, 0, 0.6), Vector3(0.1, 0.05, 1), Vector3(0.02, 0, 0.5)],
	},
	# Hands under a weight it drags up out of the ground, slowly, to over its head.
	&"lift": {
		"ArmL": [Vector3(20, -60, 0.95), Vector3(30, -16, 0.8), Vector3(64, 42, 1.0), Vector3(62, 34, 0.96)],
		"PalmL": [Vector3(0, 1, 0.4), Vector3(0, 1, 0.1), Vector3(0, 1, 0)],
		"WristL": [Vector3(20, 0, 0), Vector3(-30, 0, 0), Vector3(-54, 0, 0)],
		"FingersL": [Vector3(56, 20, 0), Vector3(46, 14, 0), Vector3(20, 0, 0)],
		"ArmR": [Vector3(28, -58, 0.95), Vector3(40, -18, 0.8), Vector3(70, 38, 1.0), Vector3(68, 32, 0.96)],
		"Scythe": [Vector3(70, 80, 30), Vector3(40, 84, 20), Vector3(10, 90, 0), Vector3(8, 90, 0)],
		"Body": [Vector3(36, 0, 0), Vector3(20, 0, 0), Vector3(-18, 0, 0), Vector3(-10, 0, 0)],
		"Head": [Vector3(18, 0, 0), Vector3(4, 0, 0), Vector3(-26, 0, 0), Vector3(-14, 0, 0)],
		"Root": [Vector3(0, -0.5, 0.1), Vector3(0, -0.35, 0), Vector3(0, 0.5, -0.1), Vector3(0, 0.3, 0)],
		"Basin": [Vector3(-0.05, 0, 0.4), Vector3(0.02, 0, 0.8), Vector3(0.16, 0.08, 1.2), Vector3(0.05, 0, 0.6)],
	},
	# Palm to palm before the breast, like the hands over its head, and all four torn apart at once.
	&"grasp": {
		"ArmL": [Vector3(40, -10, 0.7), Vector3(-30, -4, 0.62), Vector3(84, -14, 1.0), Vector3(70, -30, 0.9)],
		"PalmL": [Vector3(1, 0, 0.2), Vector3(1, 0, 0), Vector3(0, -0.8, 0.6)],
		"WristL": [Vector3(-10, 0, 0), Vector3(-20, 0, 0), Vector3(20, 0, 0)],
		"FingersL": [Vector3(0, -10, 0), Vector3(4, 10, 0), Vector3(58, 20, 0)],
		"ArmR": [Vector3(46, -12, 0.7), Vector3(-26, -10, 0.62), Vector3(88, -14, 1.0), Vector3(74, -30, 0.9)],
		"Scythe": [Vector3(6, 0, -30), Vector3(4, 0, -50), Vector3(70, 90, 30), Vector3(40, 90, 20)],
		"Body": [Vector3(4, 0, 0), Vector3(26, 0, 0), Vector3(-12, 0, 0), Vector3(4, 0, 0)],
		"Head": [Vector3(0, 0, 0), Vector3(18, 0, 0), Vector3(-18, 0, 0), Vector3(-4, 0, 0)],
		"Pray": [Vector3(0, -6, 0), Vector3(-2, 16, 0), Vector3(58, -10, 26), Vector3(30, 0, 12)],
		"Root": [Vector3(0, 0.1, 0), Vector3(0, -0.3, 0), Vector3(0, 0.2, 0), Vector3.ZERO],
	},
	# One hand here, the other there, and the body wrung between them.
	&"trade": {
		"ArmL": [Vector3(10, -20, 0.6), Vector3(74, 48, 1.0), Vector3(-26, 10, 0.7), Vector3(-10, -20, 0.6)],
		"PalmL": [Vector3(0, 0, 1), Vector3(-0.6, 0.6, 0.4), Vector3(1, 0, 0)],
		"WristL": [Vector3(10, 0, 0), Vector3(-30, 0, 0), Vector3(20, 0, 0)],
		"FingersL": [Vector3(40, 10, 0), Vector3(-10, -20, 0), Vector3(50, 20, 0)],
		"ArmR": [Vector3(10, -20, 0.6), Vector3(84, -42, 1.0), Vector3(-20, -14, 0.7), Vector3(10, -30, 0.7)],
		"Scythe": [Vector3(10, 60, 0), Vector3(110, 100, 0), Vector3(20, 0, -40), Vector3(10, 40, 0)],
		"Body": [Vector3(6, -20, 0), Vector3(-4, 46, 20), Vector3(14, -40, -10), Vector3(8, 0, 0)],
		"Head": [Vector3(0, 14, 0), Vector3(-10, -34, -10), Vector3(10, 26, 0), Vector3(6, 0, 0)],
		"Heap": [Vector3.ZERO, Vector3(0, -14, 0), Vector3(0, 12, 0), Vector3.ZERO],
		"Root": [Vector3(0, -0.2, 0), Vector3(0, 0.35, 0), Vector3(0, -0.2, 0), Vector3.ZERO],
		"Basin": [Vector3.ZERO, Vector3(0.08, 0.05, 1), Vector3(0.2, 0.15, 1.5), Vector3(0, 0, 0.6)],
	},
	# The rite it is held in: arms out level, head back, the basin open to the sky.
	&"wide": {
		"ArmL": [Vector3(0, -30, 0.55), Vector3(86, 8, 1.0), Vector3(90, 14, 1.0), Vector3(88, 10, 1.0)],
		"PalmL": [Vector3(0, 0.4, 1), Vector3(0, 1, 0.3)], "WristL": [Vector3(20, 0, 0), Vector3(-10, 0, 0)],
		"FingersL": [Vector3(60, 20, 0), Vector3(12, -10, 0), Vector3(-6, -16, 0), Vector3(18, -4, 0)],
		"ArmR": [Vector3(4, -30, 0.55), Vector3(90, 6, 1.0), Vector3(94, 12, 1.0), Vector3(92, 8, 1.0)],
		"Scythe": [Vector3(6, 0, -30), Vector3(4, 90, 0), Vector3(2, 90, 0)],
		"Body": [Vector3(26, 0, 0), Vector3(-14, 0, 0), Vector3(-24, 0, 0), Vector3(-18, 0, 0)],
		"Head": [Vector3(20, 0, 0), Vector3(-34, 0, 0), Vector3(-44, 0, 0), Vector3(-40, 0, 0)],
		"Pray": [Vector3.ZERO, Vector3(18, -10, 8), Vector3(26, -16, 14), Vector3(22, -14, 10)],
		"Ribs": [Vector3.ZERO, Vector3(34, 0, 0), Vector3(46, 0, 0), Vector3(40, 0, 0)],
		"Basin": [Vector3(-0.05, 0, 0.4), Vector3(0.05, 0.06, 1), Vector3(0.2, 0.14, 1.6), Vector3(0.12, 0.1, 1.2)],
		"Root": [Vector3(0, -0.3, 0), Vector3(0, 0.4, 0), Vector3(0, 0.6, 0), Vector3(0, 0.5, 0)],
	},
	# Folded over its own heart until it breaks open.
	&"bleed": {
		"ArmL": [Vector3(30, -30, 0.7), Vector3(-44, -26, 0.5), Vector3(88, 26, 1.0), Vector3(80, 18, 0.98)],
		"PalmL": [Vector3(0, 0, -1), Vector3(0.6, 0.2, -1), Vector3(0, 0.4, 1)],
		"WristL": [Vector3(20, 0, 0), Vector3(50, 0, 0), Vector3(-30, 0, 0)],
		"FingersL": [Vector3(40, 10, 0), Vector3(64, 40, 0), Vector3(-16, -26, 0), Vector3(-10, -20, 0)],
		"ArmR": [Vector3(34, -30, 0.7), Vector3(-36, -34, 0.52), Vector3(92, 24, 1.0), Vector3(84, 16, 0.98)],
		"Scythe": [Vector3(20, 40, 0), Vector3(38, -40, -40), Vector3(24, 90, 0), Vector3(20, 90, 0)],
		"Body": [Vector3(10, 0, 0), Vector3(48, 0, 0), Vector3(-30, 0, 0), Vector3(-20, 0, 0)],
		"Head": [Vector3(10, 0, 0), Vector3(40, 0, 0), Vector3(-44, 0, 0), Vector3(-34, 0, 0)],
		"Heap": [Vector3.ZERO, Vector3(10, 0, 0), Vector3(-10, 0, 0), Vector3(-6, 0, 0)],
		"Pray": [Vector3(-2, 6, 0), Vector3(-4, 34, 0), Vector3(62, -26, 30), Vector3(50, -20, 24)],
		"Ribs": [Vector3(-4, 0, 0), Vector3(-14, 0, 0), Vector3(56, 0, 0), Vector3(48, 0, 0)],
		"Basin": [Vector3(-0.04, -0.05, 0.6), Vector3(-0.1, -0.2, 0.2), Vector3(0.36, 0.2, 2), Vector3(0.22, 0.12, 1.4)],
		"Root": [Vector3(0, -0.1, 0), Vector3(0, -0.75, 0), Vector3(0, 0.8, 0), Vector3(0, 0.6, 0)],
	},
}

## How it dies: [seconds after its last HP, what the channels go to]. A channel that is not named stays where it is. Its heart
## misses, it holds its breast, then what it stands on takes it down, pull by pull; the praying hands go last.
const DEATH: Array[Array] = [
	[0.0, {"Body": Vector3(-28, 12, 8), "Head": Vector3(-40, 14, 0), "ArmL": Vector3(76, 22, 0.92), "PalmL": Vector3(0, 0.2, 1),
			"WristL": Vector3(-30, 0, 0), "FingersL": Vector3(-14, -20, 0), "ArmR": Vector3(88, -22, 0.95), "Scythe": Vector3(40, 90, 0),
			"Ribs": Vector3(44, 0, 0), "Basin": Vector3(0.32, 0.18, 2.0), "Pray": Vector3(22, -14, 14), "Root": Vector3(0, 0.4, -0.45), "Lean": Vector3(-9, 0, 0)}],
	[0.55, {"Body": Vector3(34, -8, 0), "Head": Vector3(30, 6, 0), "ArmL": Vector3(-42, -24, 0.5), "PalmL": Vector3(0.6, 0.2, -1),
			"WristL": Vector3(40, 0, 0), "FingersL": Vector3(84, 44, 0), "ArmR": Vector3(-30, -30, 0.55), "Ribs": Vector3(-12, 0, 0),
			"Basin": Vector3(-0.06, -0.12, 0.5), "Pray": Vector3(2, 24, 0), "Root": Vector3(0, -0.45, 0.1), "Lean": Vector3(5, 0, 0)}],
	[1.05, {"Body": Vector3(6, 18, -14), "Head": Vector3(-24, -24, 0), "ArmL": Vector3(84, 34, 1.0), "PalmL": Vector3(0, -0.4, 1),
			"WristL": Vector3(-10, 0, 0), "FingersL": Vector3(-12, -20, 0), "Pray": Vector3(36, -8, 22), "Root": Vector3(0.15, -1.3, 0.1), "Lean": Vector3(2, 0, 7)}],
	[1.5, {"Body": Vector3(-10, -20, 14), "Head": Vector3(-44, 12, 0), "ArmL": Vector3(66, 58, 1.0), "ArmR": Vector3(80, 46, 1.0),
			"Ribs": Vector3(30, 0, 0), "Basin": Vector3(0.2, 0.1, 1.2), "Pray": Vector3(20, 4, 14), "Root": Vector3(-0.15, -2.5, 0), "Lean": Vector3(-4, 0, -8)}],
	[1.95, {"Body": Vector3(-6, 8, 0), "Head": Vector3(-56, 0, 0), "ArmL": Vector3(34, 80, 1.0), "PalmL": Vector3(0, 0.2, 1), "FingersL": Vector3(-16, -24, 0),
			"ArmR": Vector3(44, 76, 1.0), "Pray": Vector3(0, 0, 0), "Root": Vector3(0, -3.9, 0), "Lean": Vector3(2, 0, 3)}],
	[2.45, {"FingersL": Vector3(70, 30, 0), "Pray": Vector3(6, 0, 26), "Root": Vector3(0, -5.2, 0), "Lean": Vector3(0, 0, -4)}],
	[2.85, {"Pray": Vector3(0, 0, -4), "Root": Vector3(0, -8.2, 0), "Lean": Vector3.ZERO}],
]
## The seconds the ones below pull it down at, and when the last of it is gone.
const DEATH_PULLS: Array[float] = [1.05, 1.5, 1.95]
const DEATH_GONE := 3.05


## What a channel wants at a key: 0 drawn back, 1 wound up, 2 the blow, 3 after it.
static func key_of(pose: StringName, channel: String, key: int) -> Vector3:
	var keys: Array = (POSES.get(pose, {}) as Dictionary).get(channel, [])
	if keys.is_empty():
		return STANCE[channel]
	return keys[mini(key, keys.size() - 1)]
