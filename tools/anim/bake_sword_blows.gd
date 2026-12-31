extends "res://tools/anim/fox_key_baker.gd"
## Makes the last blows of the ice and the lightning sword and the swings of the greatswords, all struck with two hands on
## the grip:
## - Sword_Plant: the fox leaps high up, hangs there while it turns the point down, and comes down with its blade
##   through the ground in front of it, stays down on it, then bends its knees and tears it out with a hop;
## - Sword_Call: it holds the blade up to the sky, for lightning to gather in it, and cuts straight down;
## - Great_1 to Great_4, swings of both greatswords: the whole fox swings the heavy blade round from the left to the right,
##   from there back to the left, to the right again, and to the right after a smash; the blade pulls it on and comes to lie
##   where the next one begins;
## - Great_Smash, a swing: it drags the blade up from its left, over its head, and brings it down with all its weight;
## - Great_Heaven: it crouches beside the blade and gathers its strength, leaps up with the point hanging down, drags the
##   blade up to the sky and comes down with it.
## Saved in the fox "combo" library. The first two start on the first pose of Combo7_7, so they follow the sixth swing
## without a jump. The cut meets the ground at FLOOR_TIME like Combo7_7 does and is played as that one is; the leap keeps a
## time of its own, in the seconds it takes at the sword's plain speed.
## Metas of a clip: floor_time and floor_point, when and where the blade meets the ground; of a cut also path, the way
## of the blade as in combo7_paths.tres; of the plant take_off, when it leaves the ground, path with t0, when it starts
## to fall, out_time, when the point comes out of the ground, and free_time, until when the commander stays with the sword; of the
## greatsword's swings contact, when one strikes, and takes, how many times as long as another swing it is; of Great_Heaven charge, how long it
## gathers its strength on the ground, call_time, when its blade
## points up at the sky, and fall, where the middle of the fox is from when it begins to fall.
## Run: godot --headless --path . -s res://tools/anim/bake_sword_blows.gd

const COMBO := "res://contents/assets/characters/fox_commander/animations/fox_combo7_low_windup.res"
const OUTPUT := "res://contents/assets/characters/fox_commander/animations/fox_combo.res"
const FROM_CLIP := &"Combo7_7"
const LENGTH := 1.15
const FLOOR_TIME := 0.325
## The leap: off the ground, at the top, the blade in the ground, the point out again, and free to walk.
const TAKE_OFF := 0.17
const TOP := 0.50
const PLANT_FLOOR := 0.80
const OUT_TIME := 1.11
const FREE_TIME := 1.23
const PLANT_LENGTH := 1.54
## The greatsword's: when the smash meets the ground and ends, and how many times as long as another swing it takes.
const SMASH_CUT := 0.42
const SMASH_FLOOR := 0.56
const SMASH_LENGTH := 0.95
const SMASH_TAKES := 1.6
## When its leap leaves the ground, is at the top and comes down, how high it goes, and when it is free to walk.
const CHARGE := 1.0
const HEAVEN_TOP := 1.46
## When its blade points at the sky, and when it begins to fall: in between it hangs in the air and the dragon comes to it.
const HEAVEN_CALL := 1.62
const HEAVEN_FALL := 2.4
const HEAVEN_CUT := 2.53
const HEAVEN_FLOOR := 2.76
const HEAVEN_FREE := 3.16
const HEAVEN_LENGTH := 3.5
const HEAVEN_HEIGHT := 4.4
## Metres up the ice sword's goes, and how a leap hangs there: the powers of the way up and of the fall.
const LEAP_HEIGHT := 2.7
const RISE_POWER := 2.2
const FALL_POWER := 2.6
## The way of the blade is written down from the end of the wind-up to here, so many places a second.
const CUT_FROM := 0.17
const CUT_TO := 0.36
const CUT_RATE := 120.0
## The two ends of the way written down, along the blade in its own metres: FoxSword's, as tools/bake_combo7.gd has them.
const CUT_BASE := -0.0465
const CUT_TIP := 1.9644

var _plant: Array[Dictionary] = [
	# Down into the knees, the blade back over the shoulder; off the ground at TAKE_OFF.
	{t = 0.1, up = 0.0, hips = Vector3(0.0, 0.17, 0.06), hip = Vector3(16, 0, -4), back = Vector3(20, -14, -6), head = Vector3(-20, 8, 0),
		hand = Vector3(-0.24, 0.8, 0.04), blade = Vector3(-0.42, 0.28, -0.86), left = Vector3(0.15, 0.07, 0.2), right = Vector3(-0.17, 0.07, 0.04), tail = Vector2(20, 0)},
	{t = 0.19, up = 0.0, hips = Vector3(0.0, 0.33, 0.12), hip = Vector3(-4, 0, 0), back = Vector3(-6, -4, 0), head = Vector3(-10, 0, 0),
		hand = Vector3(-0.16, 1.08, 0.1), blade = Vector3(-0.2, 0.76, -0.62), left = Vector3(0.13, 0.05, 0.1), right = Vector3(-0.13, 0.04, 0.0), tail = Vector2(-25, 0)},
	# The blade wheels over the head as it rises, and points down once it hangs in the air.
	{t = 0.33, up = 0.0, hips = Vector3(0.0, 0.32, 0.12), hip = Vector3(-12, 0, 0), back = Vector3(-16, 0, 0), head = Vector3(-2, 0, 0),
		hand = Vector3(-0.05, 1.17, 0.16), blade = Vector3(0.0, 0.98, -0.18), left = Vector3(0.13, 0.06, -0.04), right = Vector3(-0.13, 0.02, -0.16), tail = Vector2(-35, 0)},
	{t = 0.46, up = 0.0, hips = Vector3(0.0, 0.31, 0.12), hip = Vector3(4, 0, 0), back = Vector3(-6, 0, 0), head = Vector3(10, 0, 0),
		hand = Vector3(-0.03, 1.16, 0.32), blade = Vector3(0.0, 0.55, 0.83), left = Vector3(0.15, 0.22, 0.16), right = Vector3(-0.15, 0.17, 0.02), tail = Vector2(5, 0)},
	{t = 0.57, up = 0.0, hips = Vector3(0.0, 0.31, 0.12), hip = Vector3(6, 0, 0), back = Vector3(-4, 0, 0), head = Vector3(18, 0, 0),
		hand = Vector3(-0.03, 1.14, 0.39), blade = Vector3(0.0, -0.45, 0.89), left = Vector3(0.16, 0.25, 0.12), right = Vector3(-0.16, 0.22, -0.02), tail = Vector2(30, 0)},
	{t = 0.67, up = 0.0, hips = Vector3(0.0, 0.32, 0.12), hip = Vector3(-8, 0, 0), back = Vector3(-16, 0, 0), head = Vector3(20, 0, 0),
		hand = Vector3(-0.03, 1.16, 0.36), blade = Vector3(0.0, -0.97, 0.24), left = Vector3(0.16, 0.22, 0.0), right = Vector3(-0.16, 0.18, -0.12), tail = Vector2(48, 0)},
	# In to the guard, and down on it.
	{t = PLANT_FLOOR, up = 0.0, hips = Vector3(0.0, 0.22, 0.04), hip = Vector3(10, 0, 0), back = Vector3(16, 0, 0), head = Vector3(-6, 0, 0),
		hand = Vector3(-0.02, 0.88, 0.58), blade = Vector3(0.0, -1.0, 0.05), left = Vector3(0.22, 0.07, 0.24), right = Vector3(-0.22, 0.07, -0.02), tail = Vector2(-20, 0)},
	{t = 0.845, up = 0.0, hips = Vector3(0.0, 0.18, 0.02), hip = Vector3(12, 0, 0), back = Vector3(18, 0, 0), head = Vector3(2, 0, 0),
		hand = Vector3(-0.02, 0.79, 0.57), blade = Vector3(0.0, -1.0, 0.05), left = Vector3(0.22, 0.07, 0.24), right = Vector3(-0.22, 0.07, -0.02), tail = Vector2(22, 6)},
	{t = 0.92, up = 0.0, hips = Vector3(0.0, 0.19, 0.02), hip = Vector3(10, 0, 0), back = Vector3(17, 0, 0), head = Vector3(-8, 0, 0),
		hand = Vector3(-0.02, 0.81, 0.56), blade = Vector3(0.0, -1.0, 0.05), left = Vector3(0.22, 0.07, 0.24), right = Vector3(-0.22, 0.07, -0.02), tail = Vector2(8, -4)},
	# It bends its knees and tears it out.
	{t = 1.01, up = 0.0, hips = Vector3(0.0, 0.16, -0.02), hip = Vector3(16, 0, 0), back = Vector3(22, 0, 0), head = Vector3(6, 0, 0),
		hand = Vector3(-0.02, 0.78, 0.55), blade = Vector3(0.0, -1.0, 0.05), left = Vector3(0.23, 0.07, 0.26), right = Vector3(-0.23, 0.07, 0.1), tail = Vector2(-18, 0)},
	{t = 1.085, up = 0.1, hips = Vector3(0.0, 0.31, 0.02), hip = Vector3(-6, 0, 0), back = Vector3(-10, 0, 0), head = Vector3(-14, 0, 0),
		hand = Vector3(-0.02, 1.1, 0.44), blade = Vector3(0.0, -0.99, 0.14), left = Vector3(0.18, 0.12, 0.16), right = Vector3(-0.18, 0.1, 0.0), tail = Vector2(-34, 0)},
	{t = 1.155, up = 0.28, hips = Vector3(0.0, 0.33, 0.04), hip = Vector3(-14, 0, 0), back = Vector3(-18, 0, 0), head = Vector3(-6, 0, 0),
		hand = Vector3(-0.03, 1.16, 0.4), blade = Vector3(0.0, -0.72, 0.69), left = Vector3(0.17, 0.22, 0.1), right = Vector3(-0.17, 0.2, -0.06), tail = Vector2(-20, 0)},
	{t = 1.245, up = 0.18, hips = Vector3(0.0, 0.31, 0.04), hip = Vector3(-8, 0, 0), back = Vector3(-10, 0, 0), head = Vector3(0, 0, 0),
		hand = Vector3(-0.06, 1.08, 0.44), blade = Vector3(-0.05, 0.05, 1.0), left = Vector3(0.18, 0.18, 0.18), right = Vector3(-0.18, 0.14, 0.0), tail = Vector2(24, 0)},
	{t = 1.34, up = 0.0, hips = Vector3(0.0, 0.21, 0.07), hip = Vector3(8, 0, 0), back = Vector3(12, 0, 0), head = Vector3(-4, 0, 0),
		hand = Vector3(-0.12, 0.9, 0.46), blade = Vector3(-0.18, 0.42, 0.88), left = Vector3(0.2, 0.07, 0.26), right = Vector3(-0.2, 0.07, 0.0), tail = Vector2(30, 0)},
	{t = PLANT_LENGTH, up = 0.0, hips = Vector3(0.0, 0.29, 0.13), hip = Vector3(2, 0, 0), back = Vector3(4, 0, 0), head = Vector3(0, 0, 0),
		hand = Vector3(-0.12, 0.92, 0.48), blade = Vector3(-0.15, 0.35, 0.92), left = Vector3(0.15, 0.07, 0.17), right = Vector3(-0.15, 0.07, 0.12), tail = Vector2(0, 0)},
]

var _call: Array[Dictionary] = [
	{t = 0.055, up = 0.0, hips = Vector3(0.0, 0.24, 0.12), hip = Vector3(4, 0, 0), back = Vector3(2, 0, 0), head = Vector3(-6, 0, 0),
		hand = Vector3(-0.05, 0.98, 0.42), blade = Vector3(-0.10, 0.95, 0.05), left = Vector3(0.18, 0.07, 0.24), right = Vector3(-0.18, 0.07, 0.0), tail = Vector2(-14, 0)},
	{t = 0.10, up = 0.05, hips = Vector3(0.0, 0.31, 0.10), hip = Vector3(-7, 0, 0), back = Vector3(-14, 0, 0), head = Vector3(-14, 0, 0),
		hand = Vector3(-0.02, 1.17, 0.33), blade = Vector3(0.0, 1.0, -0.06), left = Vector3(0.18, 0.07, 0.26), right = Vector3(-0.18, 0.07, -0.04), tail = Vector2(26, 0)},
	{t = 0.17, up = 0.10, hips = Vector3(0.0, 0.32, 0.09), hip = Vector3(-9, 0, 0), back = Vector3(-17, 0, 0), head = Vector3(-10, 0, 0),
		hand = Vector3(-0.02, 1.18, 0.30), blade = Vector3(0.0, 1.0, -0.22), left = Vector3(0.18, 0.09, 0.24), right = Vector3(-0.18, 0.09, -0.06), tail = Vector2(34, 0)},
	{t = 0.325, up = 0.0, hips = Vector3(0.0, 0.20, 0.16), hip = Vector3(16, 0, 0), back = Vector3(26, 0, 0), head = Vector3(-14, 0, 0),
		hand = Vector3(-0.02, 0.52, 0.66), blade = Vector3(0.0, -0.335, 0.94), left = Vector3(0.20, 0.07, 0.34), right = Vector3(-0.20, 0.07, -0.12), tail = Vector2(-30, 0)},
	{t = 0.40, up = 0.0, hips = Vector3(0.0, 0.18, 0.16), hip = Vector3(18, 0, 0), back = Vector3(28, 0, 0), head = Vector3(-16, 0, 0),
		hand = Vector3(-0.02, 0.48, 0.64), blade = Vector3(0.0, -0.33, 0.94), left = Vector3(0.20, 0.07, 0.34), right = Vector3(-0.20, 0.07, -0.12), tail = Vector2(26, 6)},
	{t = 0.70, up = 0.0, hips = Vector3(0.0, 0.20, 0.15), hip = Vector3(14, 0, 0), back = Vector3(22, 0, 0), head = Vector3(-20, 0, 0),
		hand = Vector3(-0.02, 0.51, 0.63), blade = Vector3(0.0, -0.31, 0.95), left = Vector3(0.20, 0.07, 0.34), right = Vector3(-0.20, 0.07, -0.12), tail = Vector2(6, -6)},
	{t = 1.15, up = 0.0, hips = Vector3(0.0, 0.29, 0.13), hip = Vector3(2, 0, 0), back = Vector3(4, 0, 0), head = Vector3(0, 0, 0),
		hand = Vector3(-0.12, 0.92, 0.48), blade = Vector3(-0.15, 0.35, 0.92), left = Vector3(0.15, 0.07, 0.17), right = Vector3(-0.15, 0.07, 0.12), tail = Vector2(0, 0)},
]


## The greatsword is as heavy as the fox: it lies on the ground on one side of it, is heaved up and swung round with the
## whole body, and pulls the fox on past the end of the cut, over to the other side, where the next swing begins.
## Where it lies: on its right, on its left, and ahead after a smash.
const LIES_RIGHT := {up = 0.0, hips = Vector3(-0.05, 0.2, 0.06), hip = Vector3(8, -30, 0), back = Vector3(14, -34, 6), head = Vector3(-14, 46, -4),
		hand = Vector3(-0.31, 0.52, 0.04), blade = Vector3(-0.62, -0.2, -0.76), edge = Vector3(0.76, 0.0, -0.62),
		left = Vector3(0.19, 0.07, 0.26), right = Vector3(-0.21, 0.07, -0.08), tail = Vector2(6, 14)}
const LIES_LEFT := {up = 0.0, hips = Vector3(0.05, 0.2, 0.06), hip = Vector3(8, 34, 0), back = Vector3(14, 40, -6), head = Vector3(-14, -54, 4),
		hand = Vector3(0.24, 0.52, 0.14), blade = Vector3(0.68, -0.2, -0.7), edge = Vector3(0.7, 0.0, 0.68),
		left = Vector3(0.21, 0.07, -0.08), right = Vector3(-0.19, 0.07, 0.26), tail = Vector2(6, -14)}
const LIES_AHEAD := {up = 0.0, hips = Vector3(0.0, 0.18, 0.13), hip = Vector3(14, 0, 0), back = Vector3(22, 0, 0), head = Vector3(-20, 0, 0),
		hand = Vector3(-0.02, 0.5, 0.6), blade = Vector3(0.0, -0.2, 0.98), edge = Vector3(0.0, -1.0, -0.2),
		left = Vector3(0.21, 0.07, 0.3), right = Vector3(-0.21, 0.07, -0.08), tail = Vector2(4, 0)}

## Swept from the left to the right, up to where it lies there. The first heaves it over its back from the right, where
## it is carried, one after a smash drags it round over the ground from ahead, one after a sweep only sinks deeper beside it.
var _to_left_over_back: Array[Dictionary] = [
	{t = 0.11, up = 0.0, hips = Vector3(-0.02, 0.24, 0.05), hip = Vector3(2, -12, 0), back = Vector3(4, -14, 6), head = Vector3(-8, 24, 0),
		hand = Vector3(-0.2, 0.86, 0.02), blade = Vector3(-0.45, 0.5, -0.74), edge = Vector3(0.7, 0.3, -0.3),
		left = Vector3(0.17, 0.07, 0.2), right = Vector3(-0.2, 0.07, -0.04), tail = Vector2(-10, 6)},
	{t = 0.22, up = 0.0, hips = Vector3(0.03, 0.27, 0.05), hip = Vector3(-2, 14, 0), back = Vector3(-4, 22, -6), head = Vector3(-6, -26, 0),
		hand = Vector3(0.08, 0.98, 0.08), blade = Vector3(0.42, 0.52, -0.74), edge = Vector3(0.74, 0.0, 0.42),
		left = Vector3(0.2, 0.07, 0.04), right = Vector3(-0.18, 0.07, 0.12), tail = Vector2(-16, -6)},
]
var _to_left_over_ground: Array[Dictionary] = [
	{t = 0.13, up = 0.0, hips = Vector3(0.03, 0.17, 0.06), hip = Vector3(14, 16, 0), back = Vector3(20, 18, -8), head = Vector3(-20, -14, 0),
		hand = Vector3(0.14, 0.5, 0.48), blade = Vector3(0.62, -0.2, 0.76), edge = Vector3(-0.6, -0.5, 0.5),
		left = Vector3(0.22, 0.07, 0.16), right = Vector3(-0.2, 0.07, 0.06), tail = Vector2(8, 10)},
	{t = 0.23, up = 0.0, hips = Vector3(0.05, 0.17, 0.05), hip = Vector3(12, 28, 0), back = Vector3(18, 32, -9), head = Vector3(-18, -38, 0),
		hand = Vector3(0.25, 0.51, 0.3), blade = Vector3(0.96, -0.2, 0.18), edge = Vector3(-0.18, -0.1, 0.96),
		left = Vector3(0.22, 0.07, 0.0), right = Vector3(-0.19, 0.07, 0.18), tail = Vector2(10, 16)},
]
var _to_left_deeper: Array[Dictionary] = [
	{t = 0.18, up = 0.0, hips = Vector3(0.08, 0.17, 0.03), hip = Vector3(10, 40, 0), back = Vector3(16, 48, -8), head = Vector3(-14, -64, 0),
		hand = Vector3(0.26, 0.52, 0.08), blade = Vector3(0.58, -0.18, -0.8), edge = Vector3(0.8, 0.0, 0.58),
		left = Vector3(0.22, 0.07, -0.1), right = Vector3(-0.19, 0.07, 0.28), tail = Vector2(4, 20)},
]
const SWEEP_CUT := 0.36
const SWEEP_HIT := 0.45
const SWEEP_END := 0.53
const SWEEP_LENGTH := 0.92
var _to_right: Array[Dictionary] = [
	{t = 0.32, up = 0.0, hips = Vector3(0.07, 0.17, 0.02), hip = Vector3(8, 40, 0), back = Vector3(12, 48, -8), head = Vector3(-12, -62, 0),
		hand = Vector3(0.26, 0.6, 0.08), blade = Vector3(0.7, -0.1, -0.72), edge = Vector3(0.72, 0.0, 0.7),
		left = Vector3(0.22, 0.07, -0.1), right = Vector3(-0.19, 0.07, 0.26), tail = Vector2(4, 20)},
	{t = 0.4, up = 0.0, hips = Vector3(0.03, 0.2, 0.08), hip = Vector3(6, 20, 0), back = Vector3(10, 24, -4), head = Vector3(-10, -30, 0),
		hand = Vector3(0.22, 0.66, 0.42), blade = Vector3(0.88, 0.0, 0.48), edge = Vector3(-0.48, 0.0, 0.88),
		left = Vector3(0.21, 0.07, 0.0), right = Vector3(-0.2, 0.07, 0.24), tail = Vector2(-6, -20)},
	{t = SWEEP_HIT, up = 0.0, hips = Vector3(-0.01, 0.21, 0.12), hip = Vector3(8, -8, 0), back = Vector3(12, -12, 3), head = Vector3(-12, 14, 0),
		hand = Vector3(-0.06, 0.68, 0.58), blade = Vector3(-0.12, 0.0, 1.0), edge = Vector3(-1.0, 0.0, -0.12),
		left = Vector3(0.2, 0.07, 0.16), right = Vector3(-0.21, 0.07, 0.12), tail = Vector2(-4, -26)},
	{t = SWEEP_END, up = 0.0, hips = Vector3(-0.06, 0.22, 0.12), hip = Vector3(8, -32, 0), back = Vector3(10, -40, 9), head = Vector3(-10, 50, -6),
		hand = Vector3(-0.35, 0.67, 0.3), blade = Vector3(-0.98, 0.04, 0.08), edge = Vector3(-0.08, 0.0, -0.98),
		left = Vector3(0.18, 0.09, 0.3), right = Vector3(-0.22, 0.07, 0.02), tail = Vector2(0, -10)},
	# It pulls the fox along.
	{t = 0.63, up = 0.0, hips = Vector3(-0.11, 0.21, 0.08), hip = Vector3(8, -44, 3), back = Vector3(12, -52, 13), head = Vector3(-10, 66, -10),
		hand = Vector3(-0.36, 0.6, 0.02), blade = Vector3(-0.66, -0.06, -0.75), edge = Vector3(0.75, 0.0, -0.66),
		left = Vector3(0.14, 0.1, 0.32), right = Vector3(-0.23, 0.07, -0.06), tail = Vector2(6, 24)},
	{t = 0.74, up = 0.0, hips = Vector3(-0.08, 0.185, 0.06), hip = Vector3(10, -36, 0), back = Vector3(17, -40, 9), head = Vector3(-16, 54, -6),
		hand = Vector3(-0.33, 0.49, 0.0), blade = Vector3(-0.56, -0.2, -0.8), edge = Vector3(0.8, 0.0, -0.56),
		left = Vector3(0.18, 0.07, 0.28), right = Vector3(-0.22, 0.07, -0.08), tail = Vector2(10, 18)},
]
## And back, from the right to the left.
var _to_left: Array[Dictionary] = [
	{t = 0.18, up = 0.0, hips = Vector3(-0.08, 0.17, 0.03), hip = Vector3(10, -38, 0), back = Vector3(16, -44, 8), head = Vector3(-14, 58, 0),
		hand = Vector3(-0.33, 0.52, -0.04), blade = Vector3(-0.5, -0.18, -0.85), edge = Vector3(0.85, 0.0, -0.5),
		left = Vector3(0.19, 0.07, 0.28), right = Vector3(-0.22, 0.07, -0.1), tail = Vector2(4, -20)},
	{t = 0.32, up = 0.0, hips = Vector3(-0.07, 0.175, 0.02), hip = Vector3(8, -42, 0), back = Vector3(12, -50, 8), head = Vector3(-12, 64, 0),
		hand = Vector3(-0.34, 0.6, -0.02), blade = Vector3(-0.66, -0.08, -0.75), edge = Vector3(0.75, 0.0, -0.66),
		left = Vector3(0.19, 0.07, 0.26), right = Vector3(-0.22, 0.07, -0.1), tail = Vector2(4, -20)},
	{t = 0.4, up = 0.0, hips = Vector3(-0.03, 0.2, 0.08), hip = Vector3(6, -22, 0), back = Vector3(10, -28, 4), head = Vector3(-10, 36, 0),
		hand = Vector3(-0.34, 0.66, 0.34), blade = Vector3(-0.9, 0.0, 0.44), edge = Vector3(-0.44, 0.0, -0.9),
		left = Vector3(0.2, 0.07, 0.24), right = Vector3(-0.21, 0.07, 0.0), tail = Vector2(-6, 20)},
	{t = SWEEP_HIT, up = 0.0, hips = Vector3(0.01, 0.21, 0.12), hip = Vector3(8, 6, 0), back = Vector3(12, 8, -3), head = Vector3(-12, -10, 0),
		hand = Vector3(-0.02, 0.68, 0.6), blade = Vector3(0.1, 0.0, 1.0), edge = Vector3(-1.0, 0.0, 0.1),
		left = Vector3(0.21, 0.07, 0.12), right = Vector3(-0.2, 0.07, 0.16), tail = Vector2(-4, 26)},
	{t = SWEEP_END, up = 0.0, hips = Vector3(0.06, 0.22, 0.12), hip = Vector3(8, 32, 0), back = Vector3(10, 42, -9), head = Vector3(-10, -54, 6),
		hand = Vector3(0.24, 0.67, 0.38), blade = Vector3(0.98, 0.04, 0.06), edge = Vector3(-0.06, 0.0, 0.98),
		left = Vector3(0.22, 0.07, 0.02), right = Vector3(-0.18, 0.09, 0.3), tail = Vector2(0, 10)},
	{t = 0.63, up = 0.0, hips = Vector3(0.11, 0.21, 0.08), hip = Vector3(8, 46, -3), back = Vector3(12, 56, -13), head = Vector3(-10, -72, 10),
		hand = Vector3(0.29, 0.6, 0.1), blade = Vector3(0.7, -0.06, -0.72), edge = Vector3(0.72, 0.0, 0.7),
		left = Vector3(0.23, 0.07, -0.06), right = Vector3(-0.14, 0.1, 0.32), tail = Vector2(6, -24)},
	{t = 0.74, up = 0.0, hips = Vector3(0.08, 0.185, 0.06), hip = Vector3(10, 40, 0), back = Vector3(17, 46, -9), head = Vector3(-16, -62, 6),
		hand = Vector3(0.26, 0.49, 0.1), blade = Vector3(0.62, -0.2, -0.76), edge = Vector3(0.76, 0.0, 0.62),
		left = Vector3(0.22, 0.07, -0.08), right = Vector3(-0.18, 0.07, 0.28), tail = Vector2(10, -18)},
]
## Dragged up from the left, over its head and down.
var _smash: Array[Dictionary] = [
	{t = 0.12, up = 0.0, hips = Vector3(0.05, 0.15, 0.03), hip = Vector3(14, 34, 0), back = Vector3(22, 38, -8), head = Vector3(-18, -48, 0),
		hand = Vector3(0.24, 0.48, 0.12), blade = Vector3(0.6, -0.16, -0.78), edge = Vector3(0.7, 0.3, 0.5),
		left = Vector3(0.22, 0.07, -0.06), right = Vector3(-0.2, 0.07, 0.26), tail = Vector2(14, -10)},
	{t = 0.24, up = 0.0, hips = Vector3(0.05, 0.28, 0.02), hip = Vector3(-4, 22, 0), back = Vector3(-8, 26, -8), head = Vector3(-10, -30, 0),
		hand = Vector3(0.17, 0.84, 0.1), blade = Vector3(0.46, 0.3, -0.83), edge = Vector3(0.4, 0.8, 0.5),
		left = Vector3(0.21, 0.07, 0.04), right = Vector3(-0.19, 0.07, 0.2), tail = Vector2(-20, -6)},
	{t = 0.34, up = 0.08, hips = Vector3(0.02, 0.33, 0.05), hip = Vector3(-12, 6, 0), back = Vector3(-22, 8, 0), head = Vector3(-4, -10, 0),
		hand = Vector3(0.04, 1.17, 0.1), blade = Vector3(0.1, 0.82, -0.56), edge = Vector3(0.06, 0.55, 0.83),
		left = Vector3(0.19, 0.11, 0.16), right = Vector3(-0.19, 0.09, 0.02), tail = Vector2(36, 0)},
	{t = SMASH_CUT, up = 0.18, hips = Vector3(0.0, 0.33, 0.08), hip = Vector3(-12, 0, 0), back = Vector3(-22, 0, 0), head = Vector3(0, 0, 0),
		hand = Vector3(-0.01, 1.2, 0.18), blade = Vector3(0.0, 0.97, -0.24), edge = Vector3(0.0, 0.24, 0.97),
		left = Vector3(0.19, 0.18, 0.2), right = Vector3(-0.19, 0.14, -0.08), tail = Vector2(38, 0)},
	{t = SMASH_FLOOR, up = 0.0, hips = Vector3(0.0, 0.16, 0.16), hip = Vector3(18, 0, 0), back = Vector3(30, 0, 0), head = Vector3(-16, 0, 0),
		hand = Vector3(-0.02, 0.5, 0.66), blade = Vector3(0.0, -0.25, 0.97), edge = Vector3(0.0, -0.97, -0.25),
		left = Vector3(0.23, 0.07, 0.36), right = Vector3(-0.23, 0.07, -0.14), tail = Vector2(-34, 0)},
	{t = 0.63, up = 0.0, hips = Vector3(0.0, 0.14, 0.16), hip = Vector3(20, 0, 0), back = Vector3(32, 0, 0), head = Vector3(-18, 0, 0),
		hand = Vector3(-0.02, 0.46, 0.64), blade = Vector3(0.0, -0.24, 0.97), edge = Vector3(0.0, -0.97, -0.24),
		left = Vector3(0.23, 0.07, 0.36), right = Vector3(-0.23, 0.07, -0.14), tail = Vector2(26, 6)},
]

var _heaven: Array[Dictionary] = [
	# It draws the blade in to its side over the ground and sinks into its knees as the strength gathers.
	{t = 0.16, up = 0.0, hips = Vector3(-0.03, 0.17, 0.06), hip = Vector3(16, -14, 0), back = Vector3(22, -16, 6), head = Vector3(-24, 26, 0),
		hand = Vector3(-0.26, 0.5, 0.34), blade = Vector3(-0.92, -0.2, 0.34), edge = Vector3(-0.34, -0.2, -0.92),
		left = Vector3(0.2, 0.07, 0.32), right = Vector3(-0.22, 0.07, -0.12), tail = Vector2(-10, 0)},
	{t = 0.34, up = 0.0, hips = Vector3(-0.03, 0.17, 0.0), hip = Vector3(16, -26, 0), back = Vector3(23, -28, 4), head = Vector3(-28, 46, 0),
		hand = Vector3(-0.31, 0.47, 0.0), blade = Vector3(-0.45, -0.18, -0.88), edge = Vector3(0.88, 0.0, -0.45),
		left = Vector3(0.21, 0.07, 0.33), right = Vector3(-0.23, 0.07, -0.18), tail = Vector2(16, 6)},
	{t = 0.75, up = 0.0, hips = Vector3(0.0, 0.145, -0.03), hip = Vector3(18, -29, 0), back = Vector3(26, -31, 2), head = Vector3(-32, 50, 0),
		hand = Vector3(-0.32, 0.43, -0.03), blade = Vector3(-0.36, -0.16, -0.92), edge = Vector3(0.92, 0.0, -0.36),
		left = Vector3(0.21, 0.07, 0.34), right = Vector3(-0.23, 0.07, -0.2), tail = Vector2(24, -6)},
	{t = 0.93, up = 0.0, hips = Vector3(0.0, 0.12, -0.02), hip = Vector3(20, -26, 0), back = Vector3(30, -28, 0), head = Vector3(-34, 44, 0),
		hand = Vector3(-0.31, 0.4, -0.02), blade = Vector3(-0.32, -0.14, -0.94), edge = Vector3(0.9, 0.2, -0.3),
		left = Vector3(0.21, 0.07, 0.33), right = Vector3(-0.23, 0.07, -0.18), tail = Vector2(-20, 0)},
	# Up it goes, the heavy blade hangs down from its hands and pulls its shoulders down.
	{t = CHARGE + 0.05, up = 0.0, hips = Vector3(0.0, 0.34, 0.1), hip = Vector3(-4, -10, 0), back = Vector3(2, -12, 0), head = Vector3(-20, 14, 0),
		hand = Vector3(-0.2, 0.74, 0.14), blade = Vector3(-0.2, -0.42, -0.88), edge = Vector3(0.5, 0.75, -0.4),
		left = Vector3(0.13, 0.05, 0.08), right = Vector3(-0.13, 0.04, -0.04), tail = Vector2(-34, 0)},
	{t = 1.2, up = 0.0, hips = Vector3(0.0, 0.33, 0.1), hip = Vector3(6, 0, 0), back = Vector3(14, 0, 0), head = Vector3(-4, 0, 0),
		hand = Vector3(-0.05, 0.72, 0.36), blade = Vector3(0.0, -0.96, -0.26), edge = Vector3(0.0, 0.26, -0.96),
		left = Vector3(0.14, 0.12, 0.0), right = Vector3(-0.14, 0.05, -0.14), tail = Vector2(-44, 0)},
	{t = 1.32, up = 0.0, hips = Vector3(0.0, 0.32, 0.1), hip = Vector3(8, 0, 0), back = Vector3(18, 0, 0), head = Vector3(4, 0, 0),
		hand = Vector3(-0.03, 0.7, 0.38), blade = Vector3(0.0, -1.0, 0.04), edge = Vector3(0.0, -0.04, -1.0),
		left = Vector3(0.15, 0.16, 0.06), right = Vector3(-0.15, 0.1, -0.08), tail = Vector2(-20, 0)},
	# It drags it up behind it to the sky,
	{t = 1.44, up = 0.0, hips = Vector3(0.0, 0.32, 0.12), hip = Vector3(0, -6, 0), back = Vector3(4, -10, 0), head = Vector3(-8, 8, 0),
		hand = Vector3(-0.12, 0.84, 0.26), blade = Vector3(-0.16, -0.5, -0.85), edge = Vector3(0.1, 0.85, -0.5),
		left = Vector3(0.16, 0.22, 0.1), right = Vector3(-0.16, 0.16, -0.06), tail = Vector2(20, 0)},
	{t = 1.54, up = 0.0, hips = Vector3(0.0, 0.32, 0.12), hip = Vector3(-14, -2, 0), back = Vector3(-20, -4, 0), head = Vector3(-12, 4, 0),
		hand = Vector3(-0.06, 1.12, 0.08), blade = Vector3(-0.06, 0.4, -0.92), edge = Vector3(0.0, 0.92, 0.4),
		left = Vector3(0.16, 0.26, 0.12), right = Vector3(-0.16, 0.2, -0.08), tail = Vector2(36, 0)},
	{t = HEAVEN_CALL, up = 0.0, hips = Vector3(0.0, 0.32, 0.1), hip = Vector3(-14, 0, 0), back = Vector3(-20, 0, 0), head = Vector3(-24, 0, 0),
		hand = Vector3(-0.02, 1.22, 0.12), blade = Vector3(0.0, 1.0, -0.04), edge = Vector3(0.0, 0.04, 1.0),
		left = Vector3(0.18, 0.2, 0.14), right = Vector3(-0.17, 0.14, -0.1), tail = Vector2(10, 0)},
	# where it hangs while the sky answers,
	{t = 1.95, up = 0.12, hips = Vector3(0.0, 0.33, 0.1), hip = Vector3(-15, 0, 0), back = Vector3(-22, 0, 0), head = Vector3(-26, 0, 0),
		hand = Vector3(-0.02, 1.23, 0.11), blade = Vector3(0.0, 1.0, 0.02), edge = Vector3(0.0, -0.02, 1.0),
		left = Vector3(0.18, 0.16, 0.12), right = Vector3(-0.17, 0.2, -0.12), tail = Vector2(-14, 8)},
	{t = 2.24, up = 0.06, hips = Vector3(0.0, 0.32, 0.1), hip = Vector3(-17, 0, 0), back = Vector3(-25, 0, 0), head = Vector3(-18, 0, 0),
		hand = Vector3(-0.02, 1.22, 0.09), blade = Vector3(0.0, 0.99, -0.12), edge = Vector3(0.0, 0.12, 0.99),
		left = Vector3(0.17, 0.24, 0.12), right = Vector3(-0.17, 0.2, -0.1), tail = Vector2(18, -6)},
	{t = HEAVEN_FALL, up = 0.0, hips = Vector3(0.0, 0.32, 0.1), hip = Vector3(-18, 0, 0), back = Vector3(-26, 0, 0), head = Vector3(-8, 0, 0),
		hand = Vector3(-0.02, 1.21, 0.08), blade = Vector3(0.0, 0.98, -0.2), edge = Vector3(0.0, 0.2, 0.98),
		left = Vector3(0.17, 0.28, 0.12), right = Vector3(-0.17, 0.22, -0.08), tail = Vector2(40, 0)},
	{t = HEAVEN_CUT, up = 0.0, hips = Vector3(0.0, 0.32, 0.1), hip = Vector3(-16, 0, 0), back = Vector3(-26, 0, 0), head = Vector3(8, 0, 0),
		hand = Vector3(-0.02, 1.2, 0.1), blade = Vector3(0.0, 0.86, -0.5), edge = Vector3(0.0, 0.5, 0.86),
		left = Vector3(0.17, 0.28, 0.12), right = Vector3(-0.17, 0.22, -0.06), tail = Vector2(40, 0)},
	# and comes down with all of it.
	{t = HEAVEN_FLOOR, up = 0.0, hips = Vector3(0.0, 0.15, 0.14), hip = Vector3(20, 0, 0), back = Vector3(32, 0, 0), head = Vector3(-18, 0, 0),
		hand = Vector3(-0.02, 0.48, 0.66), blade = Vector3(0.0, -0.24, 0.97), edge = Vector3(0.0, -0.97, -0.24),
		left = Vector3(0.24, 0.07, 0.38), right = Vector3(-0.24, 0.07, -0.16), tail = Vector2(-30, 0)},
	{t = HEAVEN_FLOOR + 0.08, up = 0.0, hips = Vector3(0.0, 0.13, 0.14), hip = Vector3(22, 0, 0), back = Vector3(34, 0, 0), head = Vector3(-20, 0, 0),
		hand = Vector3(-0.02, 0.44, 0.64), blade = Vector3(0.0, -0.23, 0.97), edge = Vector3(0.0, -0.97, -0.23),
		left = Vector3(0.24, 0.07, 0.38), right = Vector3(-0.24, 0.07, -0.16), tail = Vector2(28, 6)},
	{t = HEAVEN_FLOOR + 0.34, up = 0.0, hips = Vector3(0.0, 0.15, 0.14), hip = Vector3(20, 0, 0), back = Vector3(30, 0, 0), head = Vector3(-24, 0, 0),
		hand = Vector3(-0.02, 0.48, 0.63), blade = Vector3(0.0, -0.22, 0.97), edge = Vector3(0.0, -0.97, -0.22),
		left = Vector3(0.23, 0.07, 0.36), right = Vector3(-0.23, 0.07, -0.14), tail = Vector2(4, -6)},
]

## The leap of the clip being made: when it leaves the ground, is at the top and comes down, and how high it goes.
var _leap := {}


func _bake() -> void:
	var start := _read_pose(COMBO, FROM_CLIP)
	_flowing = true
	_leap = {off = TAKE_OFF, top = TOP, floor = PLANT_FLOOR, height = LEAP_HEIGHT}
	_stop_at = PLANT_FLOOR
	var plant := _make_clip(_plant, PLANT_LENGTH, start)
	plant.set_meta(&"take_off", TAKE_OFF)
	plant.set_meta(&"floor_time", PLANT_FLOOR)
	plant.set_meta(&"floor_point", _where_it_goes_in(PLANT_FLOOR))
	plant.set_meta(&"path", {"t0": TOP})
	plant.set_meta(&"out_time", OUT_TIME)
	plant.set_meta(&"free_time", FREE_TIME)
	_leap = {}
	_flowing = false
	_stop_at = FLOOR_TIME
	var call_down := _make_clip(_call, LENGTH, start)
	call_down.set_meta(&"floor_time", FLOOR_TIME)
	call_down.set_meta(&"floor_point", _where_it_goes_in(FLOOR_TIME))
	call_down.set_meta(&"path", _way_of_the_blade(CUT_FROM, CUT_TO))
	_flowing = true
	_stop_at = -1.0
	var sweeps: Dictionary[StringName, Animation] = {}
	for sweep: Array in [[&"Great_1", LIES_RIGHT, _to_left_over_back + _to_right, LIES_RIGHT], [&"Great_2", LIES_RIGHT, _to_left, LIES_LEFT],
			[&"Great_3", LIES_LEFT, _to_left_deeper + _to_right, LIES_RIGHT], [&"Great_4", LIES_AHEAD, _to_left_over_ground + _to_right, LIES_RIGHT]]:
		var clip := _make_clip(_round(sweep[1], sweep[2], sweep[3], SWEEP_LENGTH), SWEEP_LENGTH)
		clip.set_meta(&"contact", SWEEP_HIT)
		clip.set_meta(&"path", _way_of_the_blade(SWEEP_CUT, SWEEP_END + 0.03))
		sweeps[sweep[0]] = clip
	_stop_at = SMASH_FLOOR
	var smash := _make_clip(_round(LIES_LEFT, _smash, LIES_AHEAD, SMASH_LENGTH), SMASH_LENGTH)
	smash.set_meta(&"contact", SMASH_FLOOR)
	smash.set_meta(&"takes", SMASH_TAKES)
	smash.set_meta(&"floor_point", _where_it_goes_in(SMASH_FLOOR))
	smash.set_meta(&"path", _way_of_the_blade(SMASH_CUT, SMASH_FLOOR + 0.03))
	_leap = {off = CHARGE, top = HEAVEN_TOP, fall = HEAVEN_FALL, floor = HEAVEN_FLOOR, height = HEAVEN_HEIGHT}
	_stop_at = HEAVEN_FLOOR
	var heaven := _make_clip(_round(LIES_AHEAD, _heaven, LIES_AHEAD, HEAVEN_LENGTH), HEAVEN_LENGTH)
	heaven.set_meta(&"take_off", CHARGE)
	heaven.set_meta(&"charge", CHARGE)
	heaven.set_meta(&"floor_time", HEAVEN_FLOOR)
	heaven.set_meta(&"floor_point", _where_it_goes_in(HEAVEN_FLOOR))
	heaven.set_meta(&"path", _way_of_the_blade(HEAVEN_CUT, HEAVEN_FLOOR + 0.03))
	heaven.set_meta(&"free_time", HEAVEN_FREE)
	heaven.set_meta(&"call_time", HEAVEN_CALL)
	heaven.set_meta(&"fall", _way_of_the_fox(HEAVEN_FALL, HEAVEN_FLOOR))
	print("in at ", plant.get_meta(&"floor_point"), ", down at ", call_down.get_meta(&"floor_point"), ", smash at ", smash.get_meta(&"floor_point"), ", heaven at ", heaven.get_meta(&"floor_point"))
	sweeps.merge({&"Sword_Plant": plant, &"Sword_Call": call_down, &"Great_Smash": smash, &"Great_Heaven": heaven})
	quit(_save_clips(OUTPUT, sweeps))


## The keys of a blow of the greatsword, from where it lies to where it comes to lie.
func _round(from: Dictionary, keys: Array[Dictionary], to: Dictionary, length: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = [from.merged({t = 0.0})]
	out.append_array(keys)
	out.append(to.merged({t = length}))
	return out


func _pose_at(time: float) -> Dictionary:
	var pose := super(time)
	if not _leap.is_empty():
		pose.up += _height(time)
	return pose


## Metres the leap has the fox off the ground. It slows down towards the top, hangs there and falls ever faster.
func _height(time: float) -> float:
	if time <= _leap.off or time >= _leap.floor:
		return 0.0
	if time < _leap.top:
		return _leap.height * (1.0 - pow((_leap.top - time) / (_leap.top - _leap.off), RISE_POWER))
	var falls: float = _leap.get("fall", _leap.top)
	return _leap.height * (1.0 - pow(maxf(time - falls, 0.0) / (_leap.floor - falls), FALL_POWER))


func _where_it_goes_in(time: float) -> Vector3:
	var pose := _pose_at(time)
	var way: Vector3 = (pose.blade as Vector3).normalized()
	var hand: Vector3 = pose.hand
	return hand - way * (hand.y / way.y)


## Where the middle of the fox is from one clip second to another, as _way_of_the_blade has the blade.
func _way_of_the_fox(from: float, to: float) -> Dictionary:
	var at := PackedVector3Array()
	for i in roundi((to - from) * CUT_RATE) + 1:
		at.append(_solve(_pose_at(from + i / CUT_RATE))[_skeleton.find_bone("spine")].origin)
	return {"t0": from, "t1": to, "at": at}


func _way_of_the_blade(from: float, to: float) -> Dictionary:
	var base := PackedVector3Array()
	var tip := PackedVector3Array()
	var hand := _skeleton.find_bone("hand.R")
	for i in roundi((to - from) * CUT_RATE) + 1:
		var held := _solve(_pose_at(from + i / CUT_RATE))[hand] * _mount
		base.append(held * Vector3(0.0, CUT_BASE, 0.0))
		tip.append(held * Vector3(0.0, CUT_TIP, 0.0))
	return {"t0": from, "t1": to, "base": base, "tip": tip}
