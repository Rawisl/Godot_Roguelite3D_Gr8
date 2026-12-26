extends "res://tools/anim/fox_key_baker.gd"
## Makes the clips of the twin blades, one blade in each hand:
## - Twin_1 to Twin_6: the hands strike in turn, the right one first: down across the body, back up the way it came,
##   then level. While one strikes the other is drawn back for the next;
## - Twin_Spin: the fox gathers both blades, holds them out and whirls round twice on one foot.
## Saved in the fox "combo" library. Each clip begins on the last pose of the one before.
## Metas of a clip: contact, when a strike meets its enemy; path, the way of the blade that strikes, as in
## combo7_paths.tres, and of the spin path_left too, that of the left one; of the spin also free_time, until when the
## commander whirls, and pace, its speed against that of a plain last blow.
## Run: godot --headless --path . -s res://tools/anim/bake_twin_blades.gd

const OUTPUT := "res://contents/assets/characters/fox_commander/animations/fox_combo.res"
const LENGTH := 0.5
const CONTACT := 0.25
const CUT := Vector2(0.15, 0.34)
const SPIN_LENGTH := 1.30
const SPIN_CUT := Vector2(0.17, 0.80)
const SPIN_FREE := 0.95
## The whirl runs slower than a plain last blow, or two turns would be a blur.
const SPIN_PACE := 0.6
const CUT_RATE := 120.0
## The two ends of the way written down, along a blade in its own metres, as tools/bake_combo7.gd has them.
const CUT_BASE := -0.0465
const CUT_TIP := 1.9644

## What each arm does in a strike: the hand and the blade from the back and the way the edge looks, at the seconds of
## BEATS. Told for the right arm; the left one does it mirrored.
const BEATS: Array[float] = [0.08, 0.15, 0.20, 0.25, 0.30, 0.35, 0.50]
const DOWN: Array = [
	[Vector3(-0.38, 0.46, -0.06), Vector3(-0.30, 0.80, -0.50), Vector3(0.3, 0.2, 0.9)],
	[Vector3(-0.44, 0.44, 0.08), Vector3(-0.62, 0.74, 0.05), Vector3(0.6, -0.2, 0.8)],
	[Vector3(-0.32, 0.36, 0.32), Vector3(-0.48, 0.38, 0.78), Vector3(0.8, -0.5, 0.3)],
	[Vector3(-0.05, 0.22, 0.42), Vector3(0.12, 0.02, 0.98), Vector3(0.85, -0.55, -0.1)],
	[Vector3(0.13, 0.08, 0.38), Vector3(0.72, -0.28, 0.62), Vector3(0.6, -0.5, -0.65)],
	[Vector3(0.21, 0.01, 0.31), Vector3(0.94, -0.40, 0.05), Vector3(0.1, -0.5, -0.9)],
	[Vector3(0.18, 0.04, 0.30), Vector3(0.90, -0.28, 0.20), Vector3(0.1, -0.5, -0.9)],
]
const BACK_UP: Array = [
	[Vector3(0.22, 0.02, 0.27), Vector3(0.92, -0.34, -0.15), Vector3(-0.1, 0.6, 0.8)],
	[Vector3(0.21, 0.03, 0.31), Vector3(0.88, -0.32, 0.34), Vector3(-0.4, 0.5, 0.75)],
	[Vector3(0.10, 0.10, 0.39), Vector3(0.52, -0.16, 0.84), Vector3(-0.8, 0.5, 0.4)],
	[Vector3(-0.08, 0.23, 0.42), Vector3(-0.12, 0.12, 0.98), Vector3(-0.85, 0.5, -0.1)],
	[Vector3(-0.32, 0.36, 0.31), Vector3(-0.66, 0.42, 0.62), Vector3(-0.6, 0.5, -0.6)],
	[Vector3(-0.46, 0.44, 0.10), Vector3(-0.78, 0.62, 0.02), Vector3(-0.2, 0.6, -0.75)],
	[Vector3(-0.44, 0.40, 0.08), Vector3(-0.70, 0.62, -0.05), Vector3(-0.2, 0.6, -0.75)],
]
const LEVEL: Array = [
	[Vector3(-0.42, 0.30, -0.08), Vector3(-0.60, 0.16, -0.76), Vector3(-0.6, 0.0, 0.7)],
	[Vector3(-0.50, 0.28, 0.04), Vector3(-0.96, 0.12, -0.16), Vector3(-0.2, 0.0, 0.95)],
	[Vector3(-0.38, 0.24, 0.29), Vector3(-0.66, 0.05, 0.74), Vector3(0.7, 0.0, 0.65)],
	[Vector3(-0.06, 0.20, 0.43), Vector3(0.10, 0.0, 0.99), Vector3(1.0, 0.0, -0.1)],
	[Vector3(0.14, 0.18, 0.38), Vector3(0.74, 0.0, 0.66), Vector3(0.66, 0.0, -0.74)],
	[Vector3(0.23, 0.17, 0.29), Vector3(0.99, 0.02, 0.02), Vector3(0.05, 0.0, -1.0)],
	[Vector3(0.20, 0.17, 0.29), Vector3(0.95, 0.10, 0.18), Vector3(0.05, 0.0, -1.0)],
]
const STRIKES: Array = [DOWN, BACK_UP, LEVEL]
## The body in a strike of the right hand: turn, bend and lean of the hips and of the back, the height of the hips and
## how far they go ahead.
const BODY: Array = [
	[Vector3(-2, -16, 0), Vector3(-6, -34, -4), 0.27, 0.10],
	[Vector3(2, -14, 0), Vector3(-2, -30, -4), 0.25, 0.13],
	[Vector3(5, -4, 0), Vector3(6, -10, 0), 0.23, 0.17],
	[Vector3(7, 6, 0), Vector3(10, 12, 2), 0.22, 0.20],
	[Vector3(7, 14, 0), Vector3(11, 26, 4), 0.22, 0.20],
	[Vector3(6, 18, 0), Vector3(10, 34, 5), 0.23, 0.19],
	[Vector3(4, 14, 0), Vector3(6, 26, 3), 0.25, 0.16],
]


func _bake() -> void:
	_flowing = true
	var clips: Dictionary[StringName, Animation] = {}
	var last := _guard()
	for hit in 6:
		var keys := _strike(hit)
		keys.push_front(last)
		var clip := _make_clip(keys, LENGTH)
		clip.set_meta(&"contact", CONTACT)
		clip.set_meta(&"path", _way_of(hit % 2 == 1, CUT))
		clips[StringName("Twin_%d" % (hit + 1))] = clip
		last = keys[-1].duplicate()
		last.t = 0.0
	var spin := _make_clip(_spin(last), SPIN_LENGTH)
	spin.set_meta(&"path", _way_of(false, SPIN_CUT))
	spin.set_meta(&"path_left", _way_of(true, SPIN_CUT))
	spin.set_meta(&"free_time", SPIN_FREE)
	spin.set_meta(&"pace", SPIN_PACE)
	clips[&"Twin_Spin"] = spin
	quit(_save_clips(OUTPUT, clips))


## Ready to fight: both blades up before the body, the right one drawn back a little.
func _guard() -> Dictionary:
	return {t = 0.0, up = 0.0, hips = Vector3(0, 0.26, 0.12), hip = Vector3(2, -8, 0), back = Vector3(4, -14, 0), head = Vector3(0, 16, 0),
			left = Vector3(0.17, 0.07, 0.26), right = Vector3(-0.17, 0.07, 0.04), tail = Vector2(0, 0),
			hand_in = Vector3(-0.34, 0.20, 0.16), blade_in = Vector3(-0.40, 0.72, 0.55), edge_in = Vector3(0.3, -0.3, 0.9),
			left_hand_in = Vector3(0.26, 0.14, 0.30), left_blade_in = Vector3(0.20, 0.60, 0.78), left_edge_in = Vector3(-0.3, -0.3, 0.9)}


## The keys of strike hit, 0 to 5: even ones are the right hand's.
func _strike(hit: int) -> Array[Dictionary]:
	var with_left := hit % 2 == 1
	var strike: Array = STRIKES[hit / 2]
	# The other hand comes on its way to where its next strike begins. Before the spin both gather in front.
	var next: Array = (STRIKES[hit / 2 + (1 if with_left else 0)] if hit < 5 else LEVEL)[0]
	var before: Array = strike[-1] if with_left else (STRIKES[hit / 2 - 1] as Array)[-1] if hit > 1 else DOWN[0]
	var keys: Array[Dictionary] = []
	for i in BEATS.size():
		var share := smoothstep(0.0, 1.0, inverse_lerp(BEATS[0], BEATS[-1], BEATS[i]))
		var rest: Array[Vector3] = []
		for k in 3:
			var towards: Vector3 = (next[k] as Vector3) * (Vector3.ONE if k > 0 else Vector3(0.9, 0.9, 0.9))
			rest.append((before[k] as Vector3).lerp(towards, share))
		var body: Array = BODY[i]
		var turn: Vector3 = body[0]
		var bend: Vector3 = body[1]
		var key := {t = BEATS[i], up = 0.0, hips = Vector3(0, body[2], body[3]), hip = turn, back = bend,
				# It keeps looking at its enemy.
				head = Vector3(-4.0 - (turn.x + bend.x) * 0.5, -(turn.y + bend.y) * 0.85, 0.0),
				left = Vector3(0.17, 0.07, -0.02), right = Vector3(-0.17, 0.07, 0.34), tail = Vector2(10.0 - i * 5.0, -bend.y * 0.7),
				hand_in = strike[i][0], blade_in = strike[i][1], edge_in = strike[i][2],
				left_hand_in = rest[0] * Vector3(-1, 1, 1), left_blade_in = rest[1] * Vector3(-1, 1, 1), left_edge_in = rest[2] * Vector3(-1, 1, 1)}
		keys.append(_mirrored(key) if with_left else key)
	return keys


## The same key with left and right swapped.
static func _mirrored(key: Dictionary) -> Dictionary:
	var flip := Vector3(-1, 1, 1)
	var turned := Vector3(1, -1, -1)
	var out := key.duplicate()
	for part: StringName in [&"hip", &"back", &"head"]:
		out[part] = (key[part] as Vector3) * turned
	out.tail = Vector2(key.tail.x, -key.tail.y)
	out.hips = key.hips * flip
	for pair: Array in [["left", "right"], ["hand_in", "left_hand_in"], ["blade_in", "left_blade_in"], ["edge_in", "left_edge_in"]]:
		out[pair[0]] = (key[pair[1]] as Vector3) * flip
		out[pair[1]] = (key[pair[0]] as Vector3) * flip
	return out


## The whirl. The feet go with the hips from here on.
func _spin(from: Dictionary) -> Array[Dictionary]:
	var start := from.duplicate()
	var hips := _turn(from.hip)
	start.left_in = hips.inverse() * ((from.left as Vector3) - (from.hips as Vector3))
	start.right_in = hips.inverse() * ((from.right as Vector3) - (from.hips as Vector3))
	var keys: Array[Dictionary] = [start,
		_whirl(0.09, -52.0, 0.0, 0.21, Vector3(10, -30, 0), 0.0, Vector3(0.15, -0.14, 0.12), Vector3(-0.17, -0.14, -0.06)),
		_whirl(0.17, -48.0, 0.0, 0.22, Vector3(8, -26, 0), 0.35, Vector3(0.14, -0.15, 0.10), Vector3(-0.16, -0.15, -0.04))]
	# Two turns, at their fastest in the middle.
	for i in 9:
		var share := i / 8.0
		var time := lerpf(0.25, SPIN_FREE, share)
		var turned := lerpf(20.0, 720.0, 1.0 - pow(1.0 - share, 1.35))
		var high := sin(share * PI)
		keys.append(_whirl(time, turned, 0.16 * high, lerpf(0.29, 0.25, share), Vector3(4.0 - 6.0 * high, 0, 5.0 * high), 1.0,
				Vector3(0.05, -0.22, 0.02), Vector3(-0.13, -0.15 + 0.05 * high, -0.13 * high)))
	var end := _guard()
	end.t = SPIN_LENGTH
	end.hip += Vector3(0, 720, 0)
	end.left_in = _turn(end.hip).inverse() * ((end.left as Vector3) - (end.hips as Vector3))
	end.right_in = _turn(end.hip).inverse() * ((end.right as Vector3) - (end.hips as Vector3))
	keys.append(end)
	return keys


## A moment of it: spread is how far the arms are out, from crossed before the chest to stretched to the sides.
func _whirl(time: float, turned: float, up: float, height: float, bend: Vector3, spread: float, left_in: Vector3, right_in: Vector3) -> Dictionary:
	var hand := Vector3(0.10, 0.16, 0.33).lerp(Vector3(-0.60, 0.22, 0.03), spread)
	var blade := Vector3(0.75, 0.45, 0.35).lerp(Vector3(-0.98, 0.06, 0.12), spread)
	if spread > 0.0 and spread < 1.0:
		# Round the front, not through the chest.
		hand.z = maxf(hand.z, 0.36)
		blade = Vector3(0.1, 0.3, 0.95)
	var flip := Vector3(-1, 1, 1)
	return {t = time, up = up, hips = Vector3(0, height, 0.12), hip = Vector3(0, turned, 0), back = bend, head = Vector3(-bend.x, 14.0 * spread, 0),
			left = Vector3.ZERO, right = Vector3.ZERO, left_in = left_in, right_in = right_in, tail = Vector2(-20.0 * spread, -26.0 * spread),
			hand_in = hand, blade_in = blade, edge_in = Vector3(0, 0, 1),
			left_hand_in = hand * flip + Vector3(0, 0.05 * (1.0 - spread), 0), left_blade_in = blade * flip, left_edge_in = Vector3(0, 0, -1) if spread > 0.5 else Vector3(0, 0, 1)}


## The way of the blade in one hand during a cut, in the clip whose keys were used last.
func _way_of(in_left: bool, cut: Vector2) -> Dictionary:
	var base := PackedVector3Array()
	var tip := PackedVector3Array()
	var bone := _skeleton.find_bone("forearm.L" if in_left else "hand.R")
	for i in roundi((cut.y - cut.x) * CUT_RATE) + 1:
		var pose := _pose_at(cut.x + i / CUT_RATE)
		var poses := _solve(pose)
		var held := poses[bone] * (_held_left(pose, poses) if in_left else _mount)
		base.append(held * Vector3(0.0, CUT_BASE, 0.0))
		tip.append(held * Vector3(0.0, CUT_TIP, 0.0))
	return {"t0": cut.x, "t1": cut.y, "base": base, "tip": tip}
