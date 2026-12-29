extends RefCounted
## How the cave's bosses come in (boss_entrance.gd). Each has a break clip of its own and an effect
## that gathers and bursts (levels/cave/enemies/breaks/), so its entrance is cut from those: stretches
## of its clips are played as they are, and the effect bursts as it arrives.

const Leap := preload("res://entities/enemy/cutscene/entrance_leap.gd")
const LAND := 0.75
## Seconds one stretch fades into the next where the pose jumps.
const SEAM := 0.12
## Metres under the floor that one coming up out of it starts from.
const DEPTH := 4.4

## [until, clip, from, to]: from the end of the stretch before until "until" seconds, the clip from
## "from" to "to" seconds.
const ACTS := {
	# Bang Thach comes up through the floor with its arms flung open, and beats its chest.
	&"golem": [[0.6, &"golem/Break", 1.16, 1.28], [LAND, &"golem/Break", 1.28, 1.4], [1.75, &"golem/Break", 1.4, 2.1],
			[2.2, &"golem/Break", 2.1, 2.5]],
	# Tinh Thach comes up curled in its crystals, is thrown open as they shatter, and stamps.
	&"crystal": [[0.6, &"golem/Break", 1.24, 1.38], [LAND, &"golem/Break", 1.38, 1.52], [1.65, &"golem/Break", 1.52, 2.18],
			[2.2, &"golem/Break", 2.18, 2.5]],
	# Chu Vuc is drawn up out of its pool of dark, its eyes on you, and calls as the star bursts.
	&"abyss": [[0.4, &"golem/Break", 1.0, 1.22], [LAND, &"golem/Break", 1.22, 1.62], [0.95, &"golem/Break", 1.62, 1.78],
			[1.75, &"golem/Break", 1.78, 2.18], [2.2, &"golem/Break", 2.18, 2.5]],
	# Cai Nguc is hauled down by the chains, lands on a knee, and tears itself open.
	&"jailer": [[LAND, &"melee/Melee_2H_Slam", 0.5, 0.9], [1.0, &"boss/Break", 0.52, 0.62], [1.2, &"boss/Break", 1.24, 1.41],
			[1.32, &"boss/Break", 1.41, 1.54], [1.8, &"boss/Break", 1.54, 2.04], [2.2, &"boss/Break", 2.04, 2.5]],
	# Khien Mo falls with its shields spread and claps them as it lands, twice.
	&"shield": [[0.6, &"boss/Break", 1.24, 1.32], [LAND, &"boss/Break", 1.32, 1.48], [1.0, &"boss/Break", 1.48, 1.76],
			[1.7, &"boss/Break", 1.76, 2.14], [2.2, &"boss/Break", 2.14, 2.5]],
	# Chu Te hangs in the column with the scythe over it, then drives it into the floor.
	&"priest": [[1.0, &"boss/Break", 1.3, 1.65], [1.2, &"boss/Break", 1.65, 1.76], [1.8, &"boss/Break", 1.76, 2.18],
			[2.2, &"boss/Break", 2.18, 2.5]],
}


## Where the model is, from where it stands, at t seconds.
static func place(style: StringName, t: float) -> Transform3D:
	match style:
		&"golem", &"crystal":
			var up := 1.0 - pow(1.0 - clampf((t - LAND + 0.16) / 0.26, 0.0, 1.0), 3.0)
			# Thrown a little clear of the floor before it stands.
			var hop := 0.7 * sin(PI * clampf((t - LAND + 0.04) / 0.34, 0.0, 1.0))
			return Transform3D(Basis(), Vector3(0.0, DEPTH * (up - 1.0) + hop, 0.0))
		&"abyss":
			return Transform3D(Basis(), Vector3(0.0, DEPTH * (smoothstep(0.15, 1.05, t) - 1.0), 0.0))
		&"priest":
			var down := clampf((t - 1.0) / 0.2, 0.0, 1.0)
			return Transform3D(Basis(), Vector3(0.0, 1.5 * (1.0 - down * down), 0.0))
	return Leap.place(t)


## Whether player has every clip of the style's act.
static func has_clips(player: AnimationPlayer, style: StringName) -> bool:
	return can_act(player, ACTS[style])


static func can_act(player: AnimationPlayer, parts: Array) -> bool:
	return player != null and parts.all(func(part: Array) -> bool: return player.has_animation(part[1]))


## Puts the body in its pose at t seconds.
static func pose(player: AnimationPlayer, skeleton: Skeleton3D, style: StringName, t: float) -> void:
	act(player, skeleton, ACTS[style], t)


## The same for stretches laid out as those of ACTS.
static func act(player: AnimationPlayer, skeleton: Skeleton3D, parts: Array, t: float) -> void:
	var index := 0
	while index < parts.size() - 1 and t > float(parts[index][0]):
		index += 1
	var part: Array = parts[index]
	var start := 0.0 if index == 0 else float(parts[index - 1][0])
	var before: Array = parts[maxi(index - 1, 0)]
	var jumps: bool = before[1] != part[1] or not is_equal_approx(before[3], part[2])
	var turns: Array[Quaternion] = []
	var moves: Array[Vector3] = []
	if index > 0 and jumps and t - start < SEAM and skeleton != null:
		_seek(player, before[1], before[3])
		for bone in skeleton.get_bone_count():
			turns.append(skeleton.get_bone_pose_rotation(bone))
			moves.append(skeleton.get_bone_pose_position(bone))
	var share := clampf((t - start) / (float(part[0]) - start), 0.0, 1.0)
	_seek(player, part[1], lerpf(part[2], part[3], share))
	var k := smoothstep(0.0, SEAM, t - start)
	for bone in turns.size():
		skeleton.set_bone_pose_rotation(bone, turns[bone].slerp(skeleton.get_bone_pose_rotation(bone), k))
		skeleton.set_bone_pose_position(bone, moves[bone].lerp(skeleton.get_bone_pose_position(bone), k))


static func _seek(player: AnimationPlayer, clip: StringName, at: float) -> void:
	player.play(clip, 0.0)
	player.seek(at, true)
	player.pause()
