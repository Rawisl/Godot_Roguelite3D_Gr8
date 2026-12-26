extends "res://tools/anim/fox_key_baker.gd"
## Makes the clips of the fox pulling a sword out of the ground, for SwordDrawScene:
## - Sword_Draw: a greatsword is almost too much for it. It takes the grip with both hands and pulls in vain, gets its
##   breath, pulls again, digs its heels in and pulls once more with its whole weight; the blade comes out all at once
##   and throws it over backwards, it sits there dazed, gets up and heaves the blade on its shoulder;
## - Twin_Draw: two light blades, a hand on each: it plucks out the right one, twirls it and puts it behind its back,
##   tip down, then the left one the same way;
## - Draw_burn, Draw_chain_lightning and Draw_rampage: once the fox has walked up to the sword it draws it with its right hand
##   alone, slowly and without a fight, holds it level across its body and looks along the blade, then raises it to the
##   sky and looks up at it. One for each, as their blades are not of one length.
## Saved in the fox "combo" library. Metas of a clip: grip_time, from when on the blade is in the hands; pull_times,
## when it starts to pull; out_time, when the (last) blade comes out of the ground; up_time, when it stands as it stays;
## weight, 0 to 1: how hard all that is on the ground and the view; held and, of two blades, held_left: how the blade
## stands in the ground in the hands at grip_time, in the fox's own space, with the size it has in the hand.
## Of the greatsword too: land_time, when it sits down, and thrown: metres it is thrown back until still_time.
## Of the twins too: pluck_time, when the first blade comes out.
## Of the quiet ones too: walk_speed, metres of the fox's own space a second it walks up to the sword; look_time, when
## the blade lies level before it; rise_time, when it starts to raise it; tall, how high up its tip and the glow round that are in the end.
## Run: godot --headless --path . -s res://tools/anim/bake_sword_draw.gd

const IDLE := "res://contents/assets/characters/fox_commander/animations/fox_general.res"
const OUTPUT := "res://contents/assets/characters/fox_commander/animations/fox_combo.res"
## Seconds the fox takes to leave the pose it stood in.
const LEAVE := 0.3
## Height of the foot bone of a foot flat on the ground.
const STANDS := 0.07
## Where the right hand holds a single sword that stands in the ground, and each hand of two.
const GRIP := Vector3(-0.03, 0.98, 0.50)
const TWIN_GRIP := Vector3(-0.31, 0.70, 0.44)
const TWIN_WAY := Vector3(0.40, -0.90, 0.10)
const TWIN_EDGE := Vector3(0.90, 0.40, 0.0)
## A blade that is put behind the back as into a sheath there, its tip down to the ground and across to the other side:
## the hand, its way and its edge.
const BACK_AT := Vector3(-0.42, 0.88, -0.17)
const BACK_WAY := Vector3(0.74, -0.66, -0.13)
const BACK_EDGE := Vector3(-0.66, -0.74, 0.0)

const HEAVY := {length = 5.2, grip_time = 0.40, pull_times = [0.52, 1.10, 1.98], out_time = 2.50, land_time = 2.96,
		still_time = 3.30, up_time = 4.20, thrown = 1.5, weight = 1.0}
const LIGHT := {length = 3.0, grip_time = 0.36, pull_times = [], pluck_time = 0.52, out_time = 1.22, up_time = 1.90, weight = 0.25}
const QUIET := {length = 5.4, grip_time = 0.42, pull_times = [0.78], out_time = 1.86, look_time = 2.62, rise_time = 3.70, up_time = 4.24,
		walk_speed = 0.62, weight = 0.35}
## Of the blades that are drawn like that: metres from the hand to the tip, and what burns or glows over that.
const BLADES: Dictionary[StringName, Vector2] = {&"burn": Vector2(1.64, 0.25), &"chain_lightning": Vector2(1.56, 0.32), &"rampage": Vector2(1.47, 0.42)}
## The way such a blade stands in the ground: its grip leans to the fox and out to its right, so the long hilt ends
## beside the face and not in it.
const LEANS := Vector3(0.25, -0.91, 0.33)
## The hand that has it out of the ground, and degrees the blade is swept across before the body by then: that keeps
## the hilt clear of the head too.
const OUT := Vector3(-0.35, 0.92, 0.32)
const SWEPT := 28.0
## The hand that holds it up to the sky.
const RAISED := Vector3(-0.45, 1.12, 0.32)


## Each step: a clip second and what is new in the pose. hold (0 to 1): how firmly the left hand is on the grip with
## the right one; left_free: where it is when it is not.
var _heavy: Array[Array] = [
	[0.34, {up = 0.0, hips = Vector3(0, 0.30, 0.10), hip = Vector3(2, 0, 0), back = Vector3(4, 0, 0), head = Vector3(-12, 0, 0), hand = GRIP,
			blade = Vector3.DOWN, left = Vector3(0.19, 0.07, 0.26), right = Vector3(-0.19, 0.07, 0.02), tail = Vector2(-6, 0), hold = 0.9}],
	[0.46, {hips = Vector3(0, 0.23, 0.10), hip = Vector3(8, 0, 0), back = Vector3(10, 0, 0), head = Vector3(-8, 0, 0),
			left = Vector3(0.21, 0.07, 0.28), right = Vector3(-0.21, 0.07, 0.0), tail = Vector2(14, 0), hold = 1.0}],
	# The first pull: nothing moves.
	[0.60, {hips = Vector3(0, 0.23, 0.0), hip = Vector3(-7, 0, 0), back = Vector3(-12, 0, 3), head = Vector3(14, 0, 0), hand = GRIP + Vector3(0, 0.008, 0),
			blade = Vector3(0, -1, 0.02), tail = Vector2(-24, 0)}],
	[0.68, {back = Vector3(-13, 3, -3), head = Vector3(16, 0, 3), hand = GRIP + Vector3(0.006, 0.01, 0), blade = Vector3(-0.012, -1, 0.02), tail = Vector2(-20, 8)}],
	[0.76, {back = Vector3(-13, -3, 3), head = Vector3(16, 0, -3), hand = GRIP + Vector3(-0.006, 0.01, 0), blade = Vector3(0.012, -1, 0.02), tail = Vector2(-24, -8)}],
	[0.92, {hips = Vector3(0, 0.28, 0.10), hip = Vector3(6, 0, 0), back = Vector3(10, 0, 0), head = Vector3(12, 0, 0), hand = GRIP, blade = Vector3.DOWN, tail = Vector2(10, 0)}],
	# The second: wider, lower and longer, and the blade gives a little.
	[1.06, {hips = Vector3(0, 0.20, 0.09), hip = Vector3(13, 0, 0), back = Vector3(13, 0, 0), head = Vector3(2, 0, 0), left = Vector3(0.24, 0.07, 0.30),
			right = Vector3(-0.24, 0.07, -0.02), tail = Vector2(18, 0)}],
	[1.18, {hips = Vector3(0, 0.21, -0.04), hip = Vector3(-12, 0, 0), back = Vector3(-18, 0, -4), head = Vector3(22, 0, 0), hand = GRIP + Vector3(0, 0.02, -0.005),
			blade = Vector3(0, -1, 0.04), tail = Vector2(-32, 0)}],
	[1.27, {back = Vector3(-19, -4, 4), head = Vector3(23, 0, -4), hand = GRIP + Vector3(-0.010, 0.025, -0.005), blade = Vector3(0.02, -1, 0.04), tail = Vector2(-28, 10)}],
	[1.36, {back = Vector3(-19, 4, -4), head = Vector3(23, 0, 4), hand = GRIP + Vector3(0.010, 0.03, -0.005), blade = Vector3(-0.02, -1, 0.04), tail = Vector2(-32, -10)}],
	[1.45, {back = Vector3(-19, -3, 4), head = Vector3(23, 0, -4), hand = GRIP + Vector3(-0.008, 0.03, -0.005), blade = Vector3(0.015, -1, 0.04), tail = Vector2(-28, 8)}],
	# Out of breath, hanging on the grip.
	[1.60, {hips = Vector3(0, 0.25, 0.12), hip = Vector3(10, 0, 0), back = Vector3(17, 0, 0), head = Vector3(20, 0, 0), hand = GRIP, blade = Vector3.DOWN, tail = Vector2(4, 0)}],
	[1.76, {hips = Vector3(0, 0.28, 0.12), back = Vector3(12, 0, 0), head = Vector3(12, 0, 0), tail = Vector2(-2, 0)}],
	# The last: the heels dug in ahead of it, all its weight behind it.
	[1.94, {hips = Vector3(0, 0.17, 0.10), hip = Vector3(16, 0, 0), back = Vector3(16, 0, 0), head = Vector3(0, 0, 0), left = Vector3(0.25, 0.07, 0.38),
			right = Vector3(-0.25, 0.07, 0.10), tail = Vector2(24, 0)}],
	[2.06, {hips = Vector3(0, 0.18, -0.08), hip = Vector3(-18, 0, 0), back = Vector3(-24, 0, -4), head = Vector3(28, 0, 0), hand = GRIP + Vector3(0, 0.04, -0.01),
			blade = Vector3(0, -1, 0.06), tail = Vector2(-38, 0)}],
	[2.14, {hips = Vector3(0, 0.18, -0.10), back = Vector3(-26, -5, 5), head = Vector3(30, 0, -5), hand = GRIP + Vector3(-0.015, 0.06, -0.015), blade = Vector3(0.025, -1, 0.07), tail = Vector2(-34, 12)}],
	[2.22, {hips = Vector3(0, 0.18, -0.11), back = Vector3(-27, 5, -5), head = Vector3(30, 0, 5), hand = GRIP + Vector3(0.015, 0.09, -0.02), blade = Vector3(-0.025, -1, 0.08), tail = Vector2(-40, -12)}],
	[2.30, {hips = Vector3(0, 0.18, -0.12), back = Vector3(-28, -5, 5), head = Vector3(31, 0, -5), hand = GRIP + Vector3(-0.015, 0.12, -0.025), blade = Vector3(0.025, -1, 0.09), tail = Vector2(-34, 12)}],
	[2.38, {hips = Vector3(0, 0.18, -0.13), hip = Vector3(-20, 0, 0), back = Vector3(-29, 5, -5), head = Vector3(31, 0, 5), hand = GRIP + Vector3(0.015, 0.16, -0.03), blade = Vector3(-0.02, -1, 0.11), tail = Vector2(-42, -12)}],
	# Out it comes, and the fox goes over with it: the blade whirls past its right ear.
	[2.50, {up = 0.10, hips = Vector3(0, 0.24, -0.12), hip = Vector3(-26, 0, 0), back = Vector3(-26, 0, 0), head = Vector3(6, 0, 0), hand = Vector3(-0.06, 1.18, 0.36),
			blade = Vector3(0, -0.92, 0.40), left = Vector3(0.22, 0.12, 0.36), right = Vector3(-0.22, 0.10, 0.20), left_free = Vector3(0.40, 1.00, 0.30), tail = Vector2(-40, 0), hold = 0.9}],
	[2.60, {up = 0.32, hips = Vector3(0, 0.29, -0.06), hip = Vector3(-40, 0, 0), back = Vector3(-14, -6, 0), head = Vector3(12, 0, 0), hand = Vector3(-0.22, 1.10, 0.40),
			blade = Vector3(-0.12, 0.05, 1.0), left = Vector3(0.22, 0.28, 0.32), right = Vector3(-0.20, 0.22, 0.28), left_free = Vector3(0.50, 1.02, 0.12), tail = Vector2(-10, 0), hold = 0.2}],
	[2.71, {up = 0.42, hips = Vector3(0, 0.28, -0.02), hip = Vector3(-44, 0, 0), back = Vector3(-8, -12, 0), head = Vector3(14, 0, 0), hand = Vector3(-0.36, 1.14, 0.18),
			blade = Vector3(-0.18, 0.95, 0.35), left = Vector3(0.24, 0.30, 0.32), right = Vector3(-0.22, 0.36, 0.30), left_free = Vector3(0.56, 0.92, 0.0), tail = Vector2(10, 0), hold = 0.0}],
	[2.83, {up = 0.24, hips = Vector3(0, 0.22, 0.0), hip = Vector3(-36, 0, 0), back = Vector3(-8, -14, 0), hand = Vector3(-0.42, 1.02, -0.02), blade = Vector3(-0.16, 0.62, -0.78),
			left = Vector3(0.24, 0.24, 0.33), right = Vector3(-0.22, 0.30, 0.31), left_free = Vector3(0.52, 0.62, -0.18), tail = Vector2(24, 0)}],
	[2.96, {up = 0.0, hips = Vector3(0, 0.13, 0.0), hip = Vector3(-18, 0, 0), back = Vector3(-14, -10, 0), head = Vector3(-14, 0, 0), hand = Vector3(-0.44, 0.74, -0.10),
			blade = Vector3(-0.12, -0.30, -0.95), left = Vector3(0.23, 0.18, 0.32), right = Vector3(-0.23, 0.16, 0.31), left_free = Vector3(0.40, 0.20, -0.24), tail = Vector2(40, 0)}],
	[3.04, {hips = Vector3(0, 0.115, 0.0), hip = Vector3(-8, 0, 0), back = Vector3(-4, -8, 0), head = Vector3(20, 0, 0), hand = Vector3(-0.43, 0.66, -0.10), blade = Vector3(-0.12, -0.39, -0.91),
			left = Vector3(0.24, 0.07, 0.32), right = Vector3(-0.24, 0.07, 0.31), left_free = Vector3(0.40, 0.10, -0.20), tail = Vector2(34, 10)}],
	[3.16, {hips = Vector3(0, 0.14, 0.0), hip = Vector3(-12, 0, 0), back = Vector3(-6, -8, 0), head = Vector3(-8, 0, 0), hand = Vector3(-0.43, 0.69, -0.10), blade = Vector3(-0.12, -0.41, -0.91)}],
	# Dazed.
	[3.32, {hips = Vector3(0, 0.12, 0.0), head = Vector3(4, 14, 10), hand = Vector3(-0.43, 0.67, -0.10), tail = Vector2(30, -10)}],
	[3.48, {head = Vector3(4, -14, -10), tail = Vector2(32, 10)}],
	# Up again, and the blade with it: on the shoulder, which gives under it.
	[3.66, {hips = Vector3(0, 0.16, 0.10), hip = Vector3(14, 0, 0), back = Vector3(20, -10, 0), head = Vector3(-6, 0, 0), hand = Vector3(-0.42, 0.66, -0.06), blade = Vector3(-0.12, -0.38, -0.92),
			left = Vector3(0.23, 0.07, 0.24), right = Vector3(-0.23, 0.07, 0.04), left_free = Vector3(0.36, 0.36, 0.16), tail = Vector2(10, 0)}],
	[3.86, {hips = Vector3(0, 0.23, 0.12), hip = Vector3(14, 0, 0), back = Vector3(20, -14, 0), head = Vector3(-10, 0, 0), hand = Vector3(-0.42, 0.78, 0.02), blade = Vector3(-0.14, -0.22, -0.97), left_free = Vector3(0.44, 0.60, 0.20)}],
	[4.04, {hips = Vector3(0, 0.29, 0.06), hip = Vector3(-4, 0, 0), back = Vector3(-8, -4, 0), head = Vector3(-6, 0, 0), hand = Vector3(-0.38, 0.88, 0.20), blade = Vector3(-0.26, 0.80, -0.54), left_free = Vector3(0.48, 0.66, 0.10), tail = Vector2(-20, 0)}],
	[4.20, {hips = Vector3(0, 0.20, 0.08), hip = Vector3(6, 0, 0), back = Vector3(6, -2, -5), head = Vector3(-6, 0, 6), hand = Vector3(-0.35, 0.66, 0.24), blade = Vector3(-0.28, 0.58, -0.77), left_free = Vector3(0.44, 0.48, 0.10), tail = Vector2(22, 0)}],
	[4.36, {hips = Vector3(0, 0.27, 0.07), hip = Vector3(-2, 0, 0), back = Vector3(-6, -4, -2), head = Vector3(-10, 0, 3), hand = Vector3(-0.35, 0.76, 0.24), blade = Vector3(-0.28, 0.66, -0.70), left_free = Vector3(0.37, 0.42, 0.10), tail = Vector2(-10, 8)}],
	[4.56, {hips = Vector3(0, 0.26, 0.07), back = Vector3(-4, -4, -2), head = Vector3(-10, 6, 2), hand = Vector3(-0.35, 0.74, 0.24), blade = Vector3(-0.28, 0.63, -0.72), left_free = Vector3(0.34, 0.40, 0.10), tail = Vector2(4, -8)}],
	[4.90, {hips = Vector3(0, 0.272, 0.07), back = Vector3(-6, -4, -2), head = Vector3(-12, 7, 2), hand = Vector3(-0.35, 0.755, 0.24), tail = Vector2(-4, 8)}],
	[5.20, {hips = Vector3(0, 0.265, 0.07), back = Vector3(-5, -4, -2), head = Vector3(-11, 7, 2), hand = Vector3(-0.35, 0.745, 0.24), tail = Vector2(4, -6)}],
]

var _light: Array[Array] = [
	[0.30, {up = 0.0, hips = Vector3(0, 0.29, 0.08), hip = Vector3(4, 0, 0), back = Vector3(8, 0, 0), head = Vector3(4, 0, 0), left = Vector3(0.18, 0.07, 0.14), right = Vector3(-0.18, 0.07, 0.04),
			tail = Vector2(4, 0), right_at = TWIN_GRIP, right_way = TWIN_WAY, right_edge = TWIN_EDGE, left_at = TWIN_GRIP, left_way = TWIN_WAY, left_edge = TWIN_EDGE}],
	[0.42, {hips = Vector3(0, 0.26, 0.08), back = Vector3(10, 0, 0), tail = Vector2(10, 0)}],
	# The right one: a flick, a twirl, and behind the back.
	[0.52, {hips = Vector3(-0.02, 0.29, 0.06), hip = Vector3(0, -5, 0), back = Vector3(2, -12, 0), head = Vector3(4, -8, 0), right_at = Vector3(-0.42, 0.92, 0.36), right_way = Vector3(0.05, -0.80, 0.60),
			right_edge = Vector3(0.3, 0.6, 0.7), tail = Vector2(-8, 8)}],
	[0.61, {hips = Vector3(-0.03, 0.30, 0.05), back = Vector3(-1, -18, 0), head = Vector3(2, -14, 0), right_at = Vector3(-0.50, 1.00, 0.26), right_way = Vector3(-0.12, 0.15, 0.98), right_edge = Vector3(0, 1, -0.15)}],
	[0.69, {right_at = Vector3(-0.52, 1.00, 0.20), right_way = Vector3(-0.15, 0.98, 0.10), right_edge = Vector3(0, 0.1, -1)}],
	[0.79, {hips = Vector3(-0.02, 0.30, 0.05), back = Vector3(0, -12, 0), right_at = Vector3(-0.52, 1.02, 0.02), right_way = Vector3(-0.10, 0.10, -0.98), right_edge = Vector3(-0.2, -1, 0), tail = Vector2(2, -6)}],
	[0.96, {hips = Vector3(0, 0.28, 0.06), hip = Vector3(4, 0, 0), back = Vector3(6, 4, 0), head = Vector3(4, 6, 0), right_at = BACK_AT, right_way = BACK_WAY, right_edge = BACK_EDGE, tail = Vector2(6, 4)}],
	[1.12, {hips = Vector3(0.01, 0.26, 0.07), back = Vector3(9, 6, 0), head = Vector3(4, 8, 0)}],
	# The left one the same.
	[1.22, {hips = Vector3(0.02, 0.29, 0.06), hip = Vector3(0, 5, 0), back = Vector3(2, 12, 0), head = Vector3(4, 8, 0), left_at = Vector3(-0.42, 0.92, 0.36), left_way = Vector3(0.05, -0.80, 0.60),
			left_edge = Vector3(0.3, 0.6, 0.7), tail = Vector2(-8, -8)}],
	[1.31, {hips = Vector3(0.03, 0.30, 0.05), back = Vector3(-1, 18, 0), head = Vector3(2, 14, 0), left_at = Vector3(-0.50, 1.00, 0.26), left_way = Vector3(-0.12, 0.15, 0.98), left_edge = Vector3(0, 1, -0.15)}],
	[1.39, {left_at = Vector3(-0.52, 1.00, 0.20), left_way = Vector3(-0.15, 0.98, 0.10), left_edge = Vector3(0, 0.1, -1)}],
	[1.49, {hips = Vector3(0.02, 0.30, 0.05), back = Vector3(0, 12, 0), left_at = Vector3(-0.52, 1.02, 0.02), left_way = Vector3(-0.10, 0.10, -0.98), left_edge = Vector3(-0.2, -1, 0), tail = Vector2(2, 6)}],
	[1.68, {hips = Vector3(0, 0.25, 0.07), hip = Vector3(4, 0, 0), back = Vector3(8, 0, 0), head = Vector3(8, 0, 0), left_at = BACK_AT, left_way = BACK_WAY, left_edge = BACK_EDGE,
			left = Vector3(0.21, 0.07, 0.16), right = Vector3(-0.21, 0.07, 0.02), tail = Vector2(12, 0)}],
	# Both on its back, and up it stands.
	[1.90, {hips = Vector3(0, 0.30, 0.05), hip = Vector3(-3, -6, 0), back = Vector3(-8, -6, 0), head = Vector3(-10, 6, 0), tail = Vector2(-14, 0)}],
	[2.10, {hips = Vector3(0, 0.285, 0.05), back = Vector3(-6, -6, 0), head = Vector3(-8, 8, 0), tail = Vector2(4, 8)}],
	[2.55, {hips = Vector3(0, 0.295, 0.05), back = Vector3(-7, -6, 0), head = Vector3(-9, 9, 0), tail = Vector2(-2, -10)}],
	[3.00, {hips = Vector3(0, 0.288, 0.05), back = Vector3(-6, -6, 0), head = Vector3(-8, 8, 0), tail = Vector2(4, 8)}],
]


## The steps of the quiet draw, for a blade so long.
func _quiet(blade: float) -> Array[Array]:
	var stands := LEANS.normalized()
	# A long blade is taken higher up, so that about as much of each stands in the ground.
	var grip := Vector3(-0.36, clampf(blade * 0.49, 0.68, 0.8), 0.48)
	# Out of the ground its tip is just clear of it.
	var drop := minf((OUT.y - 0.06) / blade, 0.90)
	var hangs := Vector3(0.0, -drop, sqrt(1.0 - drop * drop)).rotated(Vector3.UP, deg_to_rad(SWEPT))
	return [
		# The right hand comes up to the grip and closes on it.
		[0.36, {up = 0.0, hips = Vector3(0, 0.29, 0.12), hip = Vector3(3, 0, 0), back = Vector3(4, 4, -4), head = Vector3(6, -2, -10), hand = grip, blade = stands,
				edge = Vector3.RIGHT, left = Vector3(0.17, 0.07, 0.25), right = Vector3(-0.17, 0.07, 0.03), left_free = Vector3(0.37, 0.44, 0.06), tail = Vector2(-4, 0)}],
		[0.60, {hips = Vector3(0, 0.265, 0.12), hip = Vector3(5, 0, 0), back = Vector3(6, 4, -5), head = Vector3(2, -2, -11), left_free = Vector3(0.38, 0.42, 0.02), tail = Vector2(6, 4)}],
		# It gives without a fight, a little at first.
		[0.84, {hips = Vector3(0, 0.27, 0.10), back = Vector3(4, 3, -4), hand = grip + Vector3(-0.004, 0.02, -0.01), tail = Vector2(0, 6)}],
		[1.20, {hips = Vector3(0, 0.285, 0.07), hip = Vector3(0, 0, 0), back = Vector3(0, -1, -4), head = Vector3(8, 0, -10), hand = grip.lerp(OUT, 0.34), blade = stands.lerp(hangs, 0.12),
				left_free = Vector3(0.40, 0.44, 0.0), tail = Vector2(-8, 0)}],
		[1.56, {hips = Vector3(0, 0.30, 0.04), hip = Vector3(-3, 0, 0), back = Vector3(-6, -8, -4), head = Vector3(12, 5, -10), hand = grip.lerp(OUT, 0.76), blade = stands.lerp(hangs, 0.5),
				tail = Vector2(-14, -6)}],
		[1.86, {hips = Vector3(0, 0.305, 0.03), back = Vector3(-8, -12, -4), head = Vector3(12, 8, -10), hand = OUT, blade = hangs, edge = Vector3(0.9, 0.3, -0.1), left_free = Vector3(0.42, 0.48, 0.02), tail = Vector2(-16, 0)}],
		# Round before the body until it lies level, the fox turning with it, a step with each foot.
		[2.02, {left = Vector3(0.18, 0.17, 0.20), tail = Vector2(-10, 5)}],
		[2.24, {left = Vector3(0.18, 0.07, 0.16), right = Vector3(-0.17, 0.15, 0.10), hips = Vector3(0, 0.295, 0.05), hip = Vector3(0, 0, 0), back = Vector3(-2, -6, 0), head = Vector3(10, 10, 0), hand = Vector3(-0.35, 0.90, 0.42), blade = Vector3(0.62, -0.22, 0.74),
				edge = Vector3(0.75, 0.62, -0.2), left_free = Vector3(0.40, 0.44, 0.04), tail = Vector2(-4, 8)}],
		[2.44, {right = Vector3(-0.18, 0.07, 0.07), hand = Vector3(-0.36, 0.72, 0.47), blade = Vector3(0.90, -0.08, 0.42)}],
		[2.62, {hips = Vector3(0, 0.28, 0.06), hip = Vector3(2, 0, 0), back = Vector3(2, 2, 0), head = Vector3(18, -14, -3), hand = Vector3(-0.35, 0.62, 0.48), blade = Vector3(0.985, 0.07, 0.12),
				edge = Vector3(-0.05, 1, 0.50), left_free = Vector3(0.38, 0.42, 0.04), tail = Vector2(6, 6)}],
		# Its look goes along the blade from the grip to the tip, the hand turning it in the light.
		[2.95, {hips = Vector3(0, 0.285, 0.06), head = Vector3(18, 4, 0), hand = Vector3(-0.35, 0.635, 0.48), edge = Vector3(-0.05, 1, 0.30), tail = Vector2(0, -6)}],
		[3.40, {hips = Vector3(0, 0.28, 0.06), back = Vector3(2, 5, 0), head = Vector3(15, 30, 5), hand = Vector3(-0.35, 0.625, 0.48), edge = Vector3(-0.05, 1, 0.55), tail = Vector2(4, 6)}],
		# Down a little to gather way, and up to the sky.
		[3.72, {hips = Vector3(0, 0.255, 0.07), hip = Vector3(4, 0, 0), back = Vector3(6, 6, 0), head = Vector3(12, 18, 0), hand = Vector3(-0.35, 0.57, 0.46), blade = Vector3(0.98, -0.04, 0.18),
				edge = Vector3(0.04, 1, 0.1), tail = Vector2(12, 0)}],
		[3.98, {hips = Vector3(0, 0.295, 0.06), hip = Vector3(0, 0, 0), back = Vector3(-4, -4, 0), head = Vector3(-10, 0, 0), hand = Vector3(-0.42, 0.92, 0.42), blade = Vector3(0.52, 0.80, 0.30),
				edge = Vector3(-0.8, 0.55, 0), left_free = Vector3(0.40, 0.46, 0.02), tail = Vector2(-10, 0)}],
		[4.24, {hips = Vector3(0, 0.32, 0.05), hip = Vector3(-3, 0, 0), back = Vector3(-9, -10, 0), head = Vector3(-26, -20, 0), hand = RAISED + Vector3(0, 0.02, 0), blade = Vector3(-0.22, 0.95, 0.18),
				edge = Vector3(-1, -0.14, 0), left_free = Vector3(0.41, 0.47, -0.02), tail = Vector2(-24, 0)}],
		[4.50, {hips = Vector3(0, 0.31, 0.05), back = Vector3(-7, -9, 0), head = Vector3(-30, -28, 0), hand = RAISED, blade = Vector3(-0.17, 0.965, 0.19), tail = Vector2(-12, 6)}],
		[4.95, {hips = Vector3(0, 0.316, 0.05), back = Vector3(-8, -9, 0), head = Vector3(-32, -29, 0), hand = RAISED + Vector3(0, 0.01, 0), blade = Vector3(-0.18, 0.965, 0.18), tail = Vector2(-16, -6)}],
		[5.40, {hips = Vector3(0, 0.31, 0.05), back = Vector3(-7, -9, 0), head = Vector3(-31, -28, 0), hand = RAISED, tail = Vector2(-12, 6)}],
	]


func _bake() -> void:
	_flowing = true
	var start := _read_pose(IDLE, &"Idle_A")
	start.hold = 0.0
	start.left_free = start.left_hand
	var one := _make_clip(_chain(_heavy, {left_free = start.left_hand}), HEAVY.length, start, LEAVE)
	_describe(one, HEAVY)
	var twins := _make_clip(_chain(_light, {hand = start.hand, blade = start.blade}), LIGHT.length, _in_two_hands(start), LEAVE)
	_describe(twins, LIGHT)
	var clips: Dictionary[StringName, Animation] = {&"Sword_Draw": one, &"Twin_Draw": twins}
	start.edge = Vector3.RIGHT
	for weapon in BLADES:
		var quiet := _make_clip(_chain(_quiet(BLADES[weapon].x), {hold = 0.0}), QUIET.length, start, LEAVE)
		_describe(quiet, QUIET.merged({tall = RAISED.y + BLADES[weapon].x + BLADES[weapon].y}))
		clips[StringName("Draw_" + weapon)] = quiet
	quit(_save_clips(OUTPUT, clips))


## The keys of the steps, each with all that the ones before it left as it is.
func _chain(steps: Array[Array], first: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pose := first
	for step in steps:
		pose = pose.merged(step[1], true)
		pose.t = step[0]
		out.append(_for_two(pose) if pose.has("right_at") else pose)
	return out


## What the base has to find in a key with a blade in each hand; the blades are worked out anew for each frame.
static func _for_two(pose: Dictionary) -> Dictionary:
	return pose.merged({hand_in = Vector3.ZERO, left_hand_in = Vector3.ZERO, plant = 1.0, blade_in = Vector3.UP, edge_in = Vector3.UP,
			left_blade_in = Vector3.UP, left_edge_in = Vector3.UP})


func _in_two_hands(start: Dictionary) -> Dictionary:
	return _for_two(start.merged({right_at = start.hand, right_way = start.blade, right_edge = Vector3.RIGHT,
			left_at = start.hand, left_way = start.blade, left_edge = Vector3.RIGHT}))


func _pose_at(time: float) -> Dictionary:
	var pose := super(time)
	pose.up = maxf(pose.up, 0.0)
	pose.grip = clampf(pose.get("hold", 1.0), 0.0, 1.0)
	for foot: StringName in [&"left", &"right"]:
		pose[foot].y = maxf(pose[foot].y, STANDS)
	if pose.has("right_at"):
		# The keys of two blades are in the fox's own space, the left one's the other way round; the base wants the
		# blades from the back.
		var lift := Vector3.UP * float(pose.up)
		var back := (_turn(pose.hip) * _turn(pose.back)).inverse()
		pose.hand_on = pose.right_at + lift
		pose.left_hand_on = _mirrored(pose.left_at) + lift
		pose.blade_in = back * (pose.right_way as Vector3).normalized()
		pose.edge_in = back * (pose.right_edge as Vector3)
		pose.left_blade_in = back * _mirrored(pose.left_way).normalized()
		pose.left_edge_in = back * _mirrored(pose.left_edge)
	return pose


static func _mirrored(way: Vector3) -> Vector3:
	return Vector3(-way.x, way.y, way.z)


func _describe(clip: Animation, about: Dictionary) -> void:
	for meta: String in about:
		if meta != "length":
			clip.set_meta(meta, about[meta])
	var pose := _pose_at(about.grip_time)
	var global_poses := _solve(pose)
	clip.set_meta(&"held", global_poses[_skeleton.find_bone("hand.R")] * _mount)
	if pose.has("left_at"):
		clip.set_meta(&"held_left", global_poses[_skeleton.find_bone("forearm.L")] * _held_left(pose, global_poses))
	print("held ", clip.get_meta(&"held"), " left ", clip.get_meta(&"held_left", ""))
