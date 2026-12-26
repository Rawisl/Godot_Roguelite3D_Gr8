extends "res://tools/anim/fox_key_baker.gd"
## Makes the last blows of the ice and the lightning sword, both struck with two hands on the grip:
## - Sword_Plant: the fox leaps, brings the point down and drives the blade into the ground in front of it, stays
##   down on it, then bends its knees and tears it out with a hop;
## - Sword_Call: it holds the blade up to the sky, for lightning to gather in it, and cuts straight down.
## Saved in the fox "combo" library. Both start on the first pose of Combo7_7, so they follow the sixth swing without
## a jump, and meet the ground at FLOOR_TIME like Combo7_7 does, so each can stand for that blow.
## Metas of a clip: floor_time and floor_point, when and where the blade meets the ground; of a cut also path, the way
## of the blade as in combo7_paths.tres; of the plant also out_time, when the point comes out of the ground, and
## free_time, until when the commander stays with the sword.
## Run: godot --headless --path . -s res://tools/anim/bake_sword_blows.gd

const COMBO := "res://contents/assets/characters/fox_commander/animations/fox_combo7_low_windup.res"
const OUTPUT := "res://contents/assets/characters/fox_commander/animations/fox_combo.res"
const FROM_CLIP := &"Combo7_7"
const LENGTH := 1.15
const PLANT_LENGTH := 1.30
const OUT_TIME := 0.80
const FREE_TIME := 0.98
const FLOOR_TIME := 0.325
## The way of the blade is written down from the end of the wind-up to here, so many places a second.
const CUT_FROM := 0.17
const CUT_TO := 0.36
const CUT_RATE := 120.0
## The two ends of the way written down, along the blade in its own metres: FoxSword's, as tools/bake_combo7.gd has them.
const CUT_BASE := -0.0465
const CUT_TIP := 1.9644

var _plant: Array[Dictionary] = [
	{t = 0.07, up = 0.06, hips = Vector3(0.0, 0.25, 0.13), hip = Vector3(8, 0, 0), back = Vector3(6, 0, 0), head = Vector3(-6, 0, 0),
		hand = Vector3(-0.08, 1.02, 0.40), blade = Vector3(-0.25, 0.75, -0.5), left = Vector3(0.15, 0.07, 0.16), right = Vector3(-0.16, 0.07, 0.10), tail = Vector2(-10, 0)},
	{t = 0.17, up = 0.78, hips = Vector3(0.0, 0.31, 0.12), hip = Vector3(-10, 0, 0), back = Vector3(-16, 0, 0), head = Vector3(12, 0, 0),
		hand = Vector3(-0.03, 1.13, 0.36), blade = Vector3(0.0, -0.93, 0.36), left = Vector3(0.15, 0.20, 0.02), right = Vector3(-0.15, 0.15, -0.10), tail = Vector2(35, 0)},
	{t = 0.225, up = 0.80, hips = Vector3(0.0, 0.32, 0.12), hip = Vector3(-12, 0, 0), back = Vector3(-18, 0, 0), head = Vector3(20, 0, 0),
		hand = Vector3(-0.03, 1.15, 0.36), blade = Vector3(0.0, -0.97, 0.22), left = Vector3(0.16, 0.22, 0.0), right = Vector3(-0.16, 0.18, -0.12), tail = Vector2(45, 0)},
	{t = 0.325, up = 0.0, hips = Vector3(0.0, 0.22, 0.04), hip = Vector3(10, 0, 0), back = Vector3(16, 0, 0), head = Vector3(-6, 0, 0),
		hand = Vector3(-0.02, 0.88, 0.58), blade = Vector3(0.0, -1.0, 0.05), left = Vector3(0.22, 0.07, 0.24), right = Vector3(-0.22, 0.07, -0.02), tail = Vector2(-20, 0)},
	{t = 0.39, up = 0.0, hips = Vector3(0.0, 0.18, 0.02), hip = Vector3(12, 0, 0), back = Vector3(18, 0, 0), head = Vector3(2, 0, 0),
		hand = Vector3(-0.02, 0.79, 0.57), blade = Vector3(0.0, -1.0, 0.05), left = Vector3(0.22, 0.07, 0.24), right = Vector3(-0.22, 0.07, -0.02), tail = Vector2(22, 6)},
	{t = 0.50, up = 0.0, hips = Vector3(0.0, 0.19, 0.02), hip = Vector3(10, 0, 0), back = Vector3(17, 0, 0), head = Vector3(-8, 0, 0),
		hand = Vector3(-0.02, 0.81, 0.56), blade = Vector3(0.0, -1.0, 0.05), left = Vector3(0.22, 0.07, 0.24), right = Vector3(-0.22, 0.07, -0.02), tail = Vector2(8, -4)},
	{t = 0.64, up = 0.0, hips = Vector3(0.0, 0.16, -0.02), hip = Vector3(16, 0, 0), back = Vector3(22, 0, 0), head = Vector3(6, 0, 0),
		hand = Vector3(-0.02, 0.78, 0.55), blade = Vector3(0.0, -1.0, 0.05), left = Vector3(0.23, 0.07, 0.26), right = Vector3(-0.23, 0.07, 0.10), tail = Vector2(-18, 0)},
	{t = 0.74, up = 0.16, hips = Vector3(0.0, 0.31, 0.02), hip = Vector3(-6, 0, 0), back = Vector3(-10, 0, 0), head = Vector3(-14, 0, 0),
		hand = Vector3(-0.02, 1.10, 0.44), blade = Vector3(0.0, -0.99, 0.14), left = Vector3(0.18, 0.12, 0.16), right = Vector3(-0.18, 0.10, 0.0), tail = Vector2(-34, 0)},
	{t = 0.84, up = 0.52, hips = Vector3(0.0, 0.33, 0.04), hip = Vector3(-14, 0, 0), back = Vector3(-18, 0, 0), head = Vector3(-6, 0, 0),
		hand = Vector3(-0.03, 1.16, 0.40), blade = Vector3(0.0, -0.82, 0.57), left = Vector3(0.17, 0.22, 0.10), right = Vector3(-0.17, 0.20, -0.06), tail = Vector2(-20, 0)},
	{t = 0.95, up = 0.34, hips = Vector3(0.0, 0.31, 0.04), hip = Vector3(-8, 0, 0), back = Vector3(-10, 0, 0), head = Vector3(0, 0, 0),
		hand = Vector3(-0.06, 1.08, 0.44), blade = Vector3(-0.05, 0.05, 1.0), left = Vector3(0.18, 0.18, 0.18), right = Vector3(-0.18, 0.14, 0.0), tail = Vector2(24, 0)},
	{t = 1.06, up = 0.0, hips = Vector3(0.0, 0.21, 0.07), hip = Vector3(8, 0, 0), back = Vector3(12, 0, 0), head = Vector3(-4, 0, 0),
		hand = Vector3(-0.12, 0.90, 0.46), blade = Vector3(-0.18, 0.42, 0.88), left = Vector3(0.20, 0.07, 0.26), right = Vector3(-0.20, 0.07, 0.0), tail = Vector2(30, 0)},
	{t = 1.30, up = 0.0, hips = Vector3(0.0, 0.29, 0.13), hip = Vector3(2, 0, 0), back = Vector3(4, 0, 0), head = Vector3(0, 0, 0),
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


func _bake() -> void:
	_stop_at = FLOOR_TIME
	var start := _read_pose(COMBO, FROM_CLIP)
	var plant := _make_clip(_plant, PLANT_LENGTH, start)
	plant.set_meta(&"floor_time", FLOOR_TIME)
	plant.set_meta(&"floor_point", _where_it_goes_in())
	plant.set_meta(&"out_time", OUT_TIME)
	plant.set_meta(&"free_time", FREE_TIME)
	var call_down := _make_clip(_call, LENGTH, start)
	call_down.set_meta(&"floor_time", FLOOR_TIME)
	call_down.set_meta(&"floor_point", _where_it_goes_in())
	call_down.set_meta(&"path", _way_of_the_blade())
	print("in at ", plant.get_meta(&"floor_point"), ", down at ", call_down.get_meta(&"floor_point"))
	quit(_save_clips(OUTPUT, {&"Sword_Plant": plant, &"Sword_Call": call_down}))


func _where_it_goes_in() -> Vector3:
	var pose := _pose_at(FLOOR_TIME)
	var way: Vector3 = (pose.blade as Vector3).normalized()
	var hand: Vector3 = pose.hand
	return hand - way * (hand.y / way.y)


func _way_of_the_blade() -> Dictionary:
	var base := PackedVector3Array()
	var tip := PackedVector3Array()
	var hand := _skeleton.find_bone("hand.R")
	for i in roundi((CUT_TO - CUT_FROM) * CUT_RATE) + 1:
		var held := _solve(_pose_at(CUT_FROM + i / CUT_RATE))[hand] * _mount
		base.append(held * Vector3(0.0, CUT_BASE, 0.0))
		tip.append(held * Vector3(0.0, CUT_TIP, 0.0))
	return {"t0": CUT_FROM, "t1": CUT_TO, "base": base, "tip": tip}
