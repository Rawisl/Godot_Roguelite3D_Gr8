extends "res://tools/anim/fox_key_baker.gd"
## Makes the last blows of the ice and the lightning sword, both struck with two hands on the grip:
## - Sword_Plant: the fox leaps high up, hangs there while it turns the point down, and comes down with its blade
##   through the ground in front of it, stays down on it, then bends its knees and tears it out with a hop;
## - Sword_Call: it holds the blade up to the sky, for lightning to gather in it, and cuts straight down.
## Saved in the fox "combo" library. Both start on the first pose of Combo7_7, so they follow the sixth swing without
## a jump. The cut meets the ground at FLOOR_TIME like Combo7_7 does and is played as that one is; the leap keeps a
## time of its own, in the seconds it takes at the sword's plain speed.
## Metas of a clip: floor_time and floor_point, when and where the blade meets the ground; of a cut also path, the way
## of the blade as in combo7_paths.tres; of the plant take_off, when it leaves the ground, path with t0, when it starts
## to fall, out_time, when the point comes out of the ground, and free_time, until when the commander stays with the sword.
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
## Metres up it goes, and how it hangs there: the powers of the way up and of the fall.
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


func _bake() -> void:
	var start := _read_pose(COMBO, FROM_CLIP)
	_flowing = true
	_stop_at = PLANT_FLOOR
	var plant := _make_clip(_plant, PLANT_LENGTH, start)
	plant.set_meta(&"take_off", TAKE_OFF)
	plant.set_meta(&"floor_time", PLANT_FLOOR)
	plant.set_meta(&"floor_point", _where_it_goes_in(PLANT_FLOOR))
	plant.set_meta(&"path", {"t0": TOP})
	plant.set_meta(&"out_time", OUT_TIME)
	plant.set_meta(&"free_time", FREE_TIME)
	_flowing = false
	_stop_at = FLOOR_TIME
	var call_down := _make_clip(_call, LENGTH, start)
	call_down.set_meta(&"floor_time", FLOOR_TIME)
	call_down.set_meta(&"floor_point", _where_it_goes_in(FLOOR_TIME))
	call_down.set_meta(&"path", _way_of_the_blade())
	print("in at ", plant.get_meta(&"floor_point"), ", down at ", call_down.get_meta(&"floor_point"))
	quit(_save_clips(OUTPUT, {&"Sword_Plant": plant, &"Sword_Call": call_down}))


func _pose_at(time: float) -> Dictionary:
	var pose := super(time)
	if _flowing:
		pose.up += _height(time)
	return pose


## Metres the leap has the fox off the ground. It slows down towards the top, hangs there and falls ever faster.
func _height(time: float) -> float:
	if time <= TAKE_OFF or time >= PLANT_FLOOR:
		return 0.0
	if time < TOP:
		return LEAP_HEIGHT * (1.0 - pow((TOP - time) / (TOP - TAKE_OFF), RISE_POWER))
	return LEAP_HEIGHT * (1.0 - pow((time - TOP) / (PLANT_FLOOR - TOP), FALL_POWER))


func _where_it_goes_in(time: float) -> Vector3:
	var pose := _pose_at(time)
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
