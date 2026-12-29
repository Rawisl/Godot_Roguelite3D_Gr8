extends "res://tools/anim/fox_key_baker.gd"
## Makes the dodges of the fox, one for each way it may go from where it faces, in the "advance" library:
## - Dodge_Roll: ahead, curled up in a roll over the ground;
## - Dodge_Flip: back, over both hands on the ground (a back handspring);
## - Dodge_Left, Dodge_Right: to its side, the body thrown over that way with the arms and the back leg trailing, and
##   rocked back the other way as it stops.
## The commander moves the fox; the clips stay on the spot. They are as long as the dodge (dodge_iframe), and the
## hands of the flip slide by as fast as the ground does then, so they stay where they were put.
## Run: godot --headless --path . -s res://tools/anim/bake_fox_dodges.gd

const OUTPUT := "res://contents/assets/characters/fox_commander/animations/fox_advance.res"
const LENGTH := 0.3
## Metres the ground goes by in a second: dodge_distance over dodge_iframe.
const GROUND_SPEED := 4.0 / 0.3
## Clip second the flip stands on its hands.
const ON_HANDS := 0.14

var _roll: Array[Dictionary] = [
	{t = 0.0, mid = Vector3(0, 0.50, 0.14), hip = Vector3(14, 0, 0), back = Vector3(14, 0, 0), head = Vector3(8, 0, 0), tail = Vector2(-10, 0),
		left_in = Vector3(0.15, -0.20, 0.10), right_in = Vector3(-0.15, -0.20, -0.06), hand_in = Vector3(-0.26, 0.10, 0.28), left_hand_in = Vector3(0.24, 0.10, 0.30),
		plant = 0.0, hand_on = Vector3(-0.2, 0.05, 0.5), left_hand_on = Vector3(0.2, 0.05, 0.5), blade = Vector3(-0.9, 0.25, -0.35), ground = 0.6},
	{t = 0.05, mid = Vector3(0, 0.42, 0.10), hip = Vector3(72, 0, 0), back = Vector3(34, 0, 0), head = Vector3(38, 0, 0), tail = Vector2(-40, 0),
		left_in = Vector3(0.14, -0.10, 0.14), right_in = Vector3(-0.14, -0.10, 0.10), hand_in = Vector3(-0.22, 0.16, 0.32), left_hand_in = Vector3(0.22, 0.16, 0.32),
		plant = 0.0, hand_on = Vector3(-0.2, 0.05, 0.5), left_hand_on = Vector3(0.2, 0.05, 0.5), blade = Vector3(-0.95, 0.30, -0.10), ground = 1.0},
	{t = 0.11, mid = Vector3(0, 0.38, 0.06), hip = Vector3(140, 0, 0), back = Vector3(58, 0, 0), head = Vector3(62, 0, 0), tail = Vector2(-55, 0),
		left_in = Vector3(0.12, 0.07, 0.20), right_in = Vector3(-0.12, 0.07, 0.20), hand_in = Vector3(-0.17, -0.02, 0.32), left_hand_in = Vector3(0.17, -0.02, 0.32),
		plant = 0.0, hand_on = Vector3(-0.2, 0.05, 0.5), left_hand_on = Vector3(0.2, 0.05, 0.5), blade = Vector3(-0.95, 0.32, 0.0), ground = 1.0},
	{t = 0.18, mid = Vector3(0, 0.36, 0.06), hip = Vector3(236, 0, 0), back = Vector3(58, 0, 0), head = Vector3(58, 0, 0), tail = Vector2(-55, 0),
		left_in = Vector3(0.12, 0.07, 0.20), right_in = Vector3(-0.12, 0.07, 0.20), hand_in = Vector3(-0.17, -0.02, 0.32), left_hand_in = Vector3(0.17, -0.02, 0.32),
		plant = 0.0, hand_on = Vector3(-0.2, 0.05, 0.5), left_hand_on = Vector3(0.2, 0.05, 0.5), blade = Vector3(-0.95, 0.32, 0.0), ground = 1.0},
	{t = 0.245, mid = Vector3(0, 0.40, 0.08), hip = Vector3(322, 0, 0), back = Vector3(42, 0, 0), head = Vector3(28, 0, 0), tail = Vector2(-30, 0),
		left_in = Vector3(0.15, -0.12, 0.17), right_in = Vector3(-0.15, -0.10, 0.12), hand_in = Vector3(-0.24, 0.02, 0.28), left_hand_in = Vector3(0.24, 0.06, 0.30),
		plant = 0.0, hand_on = Vector3(-0.2, 0.05, 0.5), left_hand_on = Vector3(0.2, 0.05, 0.5), blade = Vector3(-0.92, 0.28, -0.2), ground = 1.0},
	{t = 0.3, mid = Vector3(0, 0.48, 0.13), hip = Vector3(376, 0, 0), back = Vector3(16, 0, 0), head = Vector3(-4, 0, 0), tail = Vector2(20, 0),
		left_in = Vector3(0.15, -0.19, 0.12), right_in = Vector3(-0.15, -0.19, -0.08), hand_in = Vector3(-0.30, 0.06, 0.18), left_hand_in = Vector3(0.28, 0.10, 0.20),
		plant = 0.0, hand_on = Vector3(-0.2, 0.05, 0.5), left_hand_on = Vector3(0.2, 0.05, 0.5), blade = Vector3(-0.8, 0.1, -0.5), ground = 1.0},
]

var _flip: Array[Dictionary] = [
	{t = 0.0, mid = Vector3(0, 0.50, 0.14), hip = Vector3(-4, 0, 0), back = Vector3(-6, 0, 0), head = Vector3(-6, 0, 0), tail = Vector2(20, 0),
		left_in = Vector3(0.15, -0.20, 0.10), right_in = Vector3(-0.15, -0.20, 0.06), hand_in = Vector3(-0.32, 0.20, 0.22), left_hand_in = Vector3(0.32, 0.20, 0.22),
		plant = 0.0, blade = Vector3(-0.8, 0.45, 0.3), ground = 1.0},
	{t = 0.05, mid = Vector3(0, 0.64, 0.10), hip = Vector3(-52, 0, 0), back = Vector3(-26, 0, 0), head = Vector3(-46, 0, 0), tail = Vector2(40, 0),
		left_in = Vector3(0.13, -0.27, 0.02), right_in = Vector3(-0.13, -0.27, 0.0), hand_in = Vector3(-0.24, 0.62, 0.04), left_hand_in = Vector3(0.24, 0.62, 0.04),
		plant = 0.0, blade = Vector3(-0.95, 0.30, -0.1), ground = 0.0},
	{t = 0.10, mid = Vector3(0, 0.72, 0.02), hip = Vector3(-122, 0, 0), back = Vector3(-26, 0, 0), head = Vector3(-80, 0, 0), tail = Vector2(45, 0),
		left_in = Vector3(0.12, -0.27, -0.06), right_in = Vector3(-0.12, -0.25, 0.06), hand_in = Vector3(-0.22, 0.62, 0.02), left_hand_in = Vector3(0.22, 0.62, 0.02),
		plant = 0.75, blade = Vector3(-1.0, 0.16, 0.0), ground = 0.0},
	{t = ON_HANDS, mid = Vector3(0, 0.67, 0.0), hip = Vector3(-176, 0, 0), back = Vector3(-6, 0, 0), head = Vector3(-88, 0, 0), tail = Vector2(30, 0),
		left_in = Vector3(0.12, -0.27, -0.10), right_in = Vector3(-0.12, -0.24, 0.12), hand_in = Vector3(-0.22, 0.62, 0.02), left_hand_in = Vector3(0.22, 0.62, 0.02),
		plant = 1.0, blade = Vector3(-1.0, 0.12, 0.0), ground = 0.0},
	{t = 0.185, mid = Vector3(0, 0.68, 0.02), hip = Vector3(-240, 0, 0), back = Vector3(14, 0, 0), head = Vector3(-62, 0, 0), tail = Vector2(0, 0),
		left_in = Vector3(0.13, -0.24, 0.12), right_in = Vector3(-0.13, -0.24, 0.14), hand_in = Vector3(-0.22, 0.60, 0.10), left_hand_in = Vector3(0.22, 0.60, 0.10),
		plant = 0.6, blade = Vector3(-1.0, 0.18, 0.0), ground = 0.0},
	{t = 0.245, mid = Vector3(0, 0.54, 0.08), hip = Vector3(-316, 0, 0), back = Vector3(26, 0, 0), head = Vector3(6, 0, 0), tail = Vector2(-20, 0),
		left_in = Vector3(0.15, -0.20, 0.16), right_in = Vector3(-0.15, -0.20, 0.12), hand_in = Vector3(-0.30, 0.34, 0.26), left_hand_in = Vector3(0.30, 0.34, 0.26),
		plant = 0.0, blade = Vector3(-0.95, 0.3, 0.1), ground = 0.5},
	{t = 0.3, mid = Vector3(0, 0.44, 0.13), hip = Vector3(-344, 0, 0), back = Vector3(18, 0, 0), head = Vector3(-14, 0, 0), tail = Vector2(24, 0),
		left_in = Vector3(0.17, -0.17, 0.14), right_in = Vector3(-0.17, -0.17, -0.02), hand_in = Vector3(-0.34, 0.12, 0.12), left_hand_in = Vector3(0.32, 0.16, 0.18),
		plant = 0.0, blade = Vector3(-0.8, 0.2, -0.4), ground = 1.0},
]

## To the fox's right (its -x); the left is the same the other way round, but the sword stays in the right hand.
var _right: Array[Dictionary] = [
	{t = 0.0, mid = Vector3(0.02, 0.50, 0.14), hip = Vector3(8, 0, 8), back = Vector3(8, 0, 6), head = Vector3(0, 0, -4), tail = Vector2(0, -12),
		left = Vector3(0.24, 0.07, 0.12), right = Vector3(-0.12, 0.07, 0.16), hand_in = Vector3(-0.22, 0.0, 0.20), left_hand_in = Vector3(0.32, 0.02, 0.10),
		plant = 0.0, blade = Vector3(0.2, 0.05, 0.9)},
	{t = 0.055, mid = Vector3(-0.10, 0.50, 0.14), hip = Vector3(8, 0, 30), back = Vector3(6, 0, 12), head = Vector3(0, -8, -14), tail = Vector2(4, -40),
		left = Vector3(0.44, 0.08, 0.06), right = Vector3(-0.22, 0.14, 0.22), hand_in = Vector3(-0.02, -0.02, 0.27), left_hand_in = Vector3(0.52, 0.12, -0.04),
		plant = 0.0, blade = Vector3(0.80, 0.10, 0.45)},
	{t = 0.13, mid = Vector3(-0.17, 0.56, 0.14), hip = Vector3(8, 0, 42), back = Vector3(4, 0, 14), head = Vector3(0, -12, -20), tail = Vector2(6, -55),
		left = Vector3(0.46, 0.24, 0.02), right = Vector3(-0.20, 0.20, 0.24), hand_in = Vector3(0.10, 0.00, 0.26), left_hand_in = Vector3(0.58, 0.20, -0.08),
		plant = 0.0, blade = Vector3(0.95, 0.22, 0.20)},
	{t = 0.20, mid = Vector3(-0.13, 0.51, 0.14), hip = Vector3(8, 0, 26), back = Vector3(6, 0, 8), head = Vector3(0, -8, -10), tail = Vector2(4, -40),
		left = Vector3(0.36, 0.14, 0.04), right = Vector3(-0.36, 0.08, 0.20), hand_in = Vector3(0.02, 0.00, 0.27), left_hand_in = Vector3(0.52, 0.14, 0.0),
		plant = 0.0, blade = Vector3(0.90, 0.10, 0.35)},
	{t = 0.255, mid = Vector3(0.02, 0.45, 0.14), hip = Vector3(8, 0, -8), back = Vector3(8, 0, -8), head = Vector3(0, 0, 6), tail = Vector2(0, 14),
		left = Vector3(0.20, 0.07, 0.04), right = Vector3(-0.34, 0.07, 0.18), hand_in = Vector3(-0.26, 0.02, 0.22), left_hand_in = Vector3(0.34, 0.04, 0.14),
		plant = 0.0, blade = Vector3(0.0, 0.0, 1.0)},
	{t = 0.3, mid = Vector3(0.07, 0.45, 0.14), hip = Vector3(6, 0, -14), back = Vector3(8, 0, -10), head = Vector3(0, 0, 10), tail = Vector2(0, 40),
		left = Vector3(0.20, 0.07, 0.06), right = Vector3(-0.28, 0.07, 0.17), hand_in = Vector3(-0.40, 0.06, 0.12), left_hand_in = Vector3(0.24, 0.0, 0.24),
		plant = 0.0, blade = Vector3(-0.5, 0.0, 0.8)},
]


func _bake() -> void:
	_flowing = true
	for key in _flip:
		# The hands stay on one place of the ground, which goes by towards the front.
		var by := (float(key.t) - ON_HANDS) * GROUND_SPEED
		key.hand_on = Vector3(-0.24, 0.05, by)
		key.left_hand_on = Vector3(0.24, 0.05, by)
	for key in _right:
		key.hand_on = Vector3.ZERO
		key.left_hand_on = Vector3.ZERO
		key.ground = 0.0
	quit(_save_clips(OUTPUT, {&"Dodge_Roll": _make_clip(_roll, LENGTH), &"Dodge_Flip": _make_clip(_flip, LENGTH),
			&"Dodge_Right": _make_clip(_right, LENGTH), &"Dodge_Left": _make_clip(_mirrored(_right), LENGTH)}))


## The keys the other way round: what the left side did the right one does.
func _mirrored(keys: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key in keys:
		var other := key.duplicate()
		for part: StringName in [&"mid", &"blade"]:
			other[part] = (key[part] as Vector3) * Vector3(-1, 1, 1)
		for part: StringName in [&"hip", &"back", &"head"]:
			other[part] = (key[part] as Vector3) * Vector3(1, -1, -1)
		other.tail = (key.tail as Vector2) * Vector2(1, -1)
		other.left = (key.right as Vector3) * Vector3(-1, 1, 1)
		other.right = (key.left as Vector3) * Vector3(-1, 1, 1)
		other.hand_in = (key.left_hand_in as Vector3) * Vector3(-1, 1, 1)
		other.left_hand_in = (key.hand_in as Vector3) * Vector3(-1, 1, 1)
		out.append(other)
	return out
