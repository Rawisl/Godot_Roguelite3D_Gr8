extends RefCounted
## The campaign bosses' break clips, put together at run time: stretches of the clips their rigs
## already have, laid end to end, with turns of single bones laid on top. A turn is given in the
## skeleton's own space, whatever the bone's axes are: +X its left, +Y up, +Z ahead. So a negative x
## rears up, a positive x bows, and for a hanging left arm a positive z lifts it out to the side.
##
## A recipe:
##   "length": the clip's seconds, LENGTH when left out.
##   "parts": [[until, clip, from, to], ...]  from the end of the part before until "until" seconds,
##            the source clip from "from" to "to" seconds (to == from holds a pose).
##   "keys":  [[time, {bone: Vector3 degrees, "lift": Vector3 metres of the hips}, ease], ...]
##            what a key leaves out is zero; ease is how the key is come into.
##
## Arms are better posed by where they end up than by their turns. A key may also give, for each
## side "l" and "r":
##   "hand.l"   where the hand (the centipede's: the blade's root) is, from its own shoulder;
##   "elbow.l"  which way the elbow bends out; without it, out to its side and back;
##   "point.l"  which way the weapon or blade points from there.
## A key without "hand" for a side leaves that arm to the parts' clip.

const FPS := 30.0
const LENGTH := 2.5
## A clip whose source holds still goes on breathing this long, past the camera going back.
const BREATHED := 3.3
## Seconds one part fades into the next.
const SEAM := 0.12
## How a key is come into: eased both ends, faster and faster like a blow, at one speed, or slowing to
## a stop.
const SOFT := 0
const SNAP := 1
const LINEAR := 2
const SETTLE := 3
## Per side, the bones of an arm on either rig: shoulder, elbow, hand, and what carries the weapon.
const ARMS := {
	"l": [["upperarm.l", "lowerarm.l", "hand.l", "handslot.l"], ["Arm_Upper.L", "Arm_Forearm.L", "Scythe.L", "Scythe.L"]],
	"r": [["upperarm.r", "lowerarm.r", "hand.r", "handslot.r"], ["Arm_Upper.R", "Arm_Forearm.R", "Scythe.R", "Scythe.R"]],
}


## Keys for two breaths from LENGTH to BREATHED, about the pose the clip has come to rest in.
static func breaths(rest: Dictionary) -> Array:
	var out := rest.merged({"Head": Vector3(7, 0, 0), "Torso_Upper": Vector3(5, 0, 0), "lift": Vector3(0, -0.05, 0)})
	return [[2.7, out, SOFT], [2.9, rest, SOFT], [3.1, out, SOFT], [BREATHED, rest, SOFT]]


## Adds the clip of recipe to player under its own library, once, and returns its name; &"" when a
## source clip is missing.
static func make(player: AnimationPlayer, skeleton: Skeleton3D, style: StringName, recipe: Dictionary) -> StringName:
	var library_name := StringName("stage_%s" % style)
	var clip := StringName("%s/Break" % library_name)
	if player.has_animation(clip):
		return clip
	var parts: Array = recipe.parts
	for part: Array in parts:
		if not player.has_animation(part[1]):
			return &""
	var path := String(player.get_node(player.root_node).get_path_to(skeleton))
	var sources := {}
	for part: Array in parts:
		if not sources.has(part[1]):
			sources[part[1]] = _tracks(player.get_animation(part[1]), skeleton)

	var length: float = recipe.get("length", LENGTH)
	var animation := Animation.new()
	animation.length = length
	var turns: Array[int] = []
	var moves: Array[int] = []
	for bone in skeleton.get_bone_count():
		var bone_path := NodePath("%s:%s" % [path, skeleton.get_bone_name(bone)])
		var turn := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(turn, bone_path)
		turns.append(turn)
		var move := animation.add_track(Animation.TYPE_POSITION_3D)
		animation.track_set_path(move, bone_path)
		moves.append(move)

	var frames := roundi(length * FPS)
	for frame in frames + 1:
		var time := length * frame / frames
		var pose := _pose(skeleton, sources, parts, time)
		_lay_over(skeleton, pose, recipe.keys, time)
		for bone in skeleton.get_bone_count():
			animation.rotation_track_insert_key(turns[bone], time, pose.turns[bone])
			animation.position_track_insert_key(moves[bone], time, pose.moves[bone])

	var library := AnimationLibrary.new()
	library.add_animation(&"Break", animation)
	player.add_animation_library(library_name, library)
	return clip


## The tracks of source that drive skeleton's bones: {animation, turns: {bone: track}, moves: {...}}.
static func _tracks(source: Animation, skeleton: Skeleton3D) -> Dictionary:
	var turns := {}
	var moves := {}
	for track in source.get_track_count():
		var bone := skeleton.find_bone(String(source.track_get_path(track).get_concatenated_subnames()))
		if bone < 0:
			continue
		match source.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				turns[bone] = track
			Animation.TYPE_POSITION_3D:
				moves[bone] = track
	return {"animation": source, "turns": turns, "moves": moves}


## Every bone's local turn and place at time, from the parts.
static func _pose(skeleton: Skeleton3D, sources: Dictionary, parts: Array, time: float) -> Dictionary:
	var index := 0
	while index < parts.size() - 1 and time > float(parts[index][0]):
		index += 1
	var start: float = 0.0 if index == 0 else float(parts[index - 1][0])
	var part: Array = parts[index]
	var share := clampf((time - start) / maxf(float(part[0]) - start, 0.001), 0.0, 1.0)
	var pose := _sample(skeleton, sources[part[1]], lerpf(part[2], part[3], share))
	if index == 0 or time - start >= SEAM:
		return pose
	var before: Array = parts[index - 1]
	var from := _sample(skeleton, sources[before[1]], before[3])
	var k := smoothstep(0.0, 1.0, (time - start) / SEAM)
	for bone in skeleton.get_bone_count():
		pose.turns[bone] = (from.turns[bone] as Quaternion).slerp(pose.turns[bone], k)
		pose.moves[bone] = (from.moves[bone] as Vector3).lerp(pose.moves[bone], k)
	return pose


static func _sample(skeleton: Skeleton3D, source: Dictionary, at: float) -> Dictionary:
	var animation: Animation = source.animation
	var turns: Array[Quaternion] = []
	var moves: Array[Vector3] = []
	for bone in skeleton.get_bone_count():
		var rest := skeleton.get_bone_rest(bone)
		turns.append(animation.rotation_track_interpolate(source.turns[bone], at) if source.turns.has(bone)
				else rest.basis.get_rotation_quaternion())
		moves.append(animation.position_track_interpolate(source.moves[bone], at) if source.moves.has(bone)
				else rest.origin)
	return {"turns": turns, "moves": moves}


## Turns the keyed bones of pose further, each about its own joint in skeleton space; what hangs from
## a turned bone goes with it. Then puts the arms where the keys want the hands.
static func _lay_over(skeleton: Skeleton3D, pose: Dictionary, keys: Array, time: float) -> void:
	var laid := _between(keys, time)
	if laid.is_empty():
		return
	var globals: Array[Basis] = []
	for bone in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		var above := globals[parent] if parent >= 0 else Basis.IDENTITY
		var global := above * Basis(pose.turns[bone] as Quaternion)
		var bone_name := skeleton.get_bone_name(bone)
		if laid.has(bone_name):
			var degrees: Vector3 = laid[bone_name]
			global = Basis.from_euler(degrees * PI / 180.0, EULER_ORDER_YXZ) * global
			pose.turns[bone] = (above.inverse() * global).orthonormalized().get_rotation_quaternion()
		if bone_name == "hips" or bone_name == "COG":
			pose.moves[bone] += above.inverse() * (laid.get("lift", Vector3.ZERO) as Vector3)
		globals.append(global)
	# The reach is measured in the body's frame, so it turns with the hips when they spin.
	var facing := Basis.IDENTITY
	for root: String in ["Root", "root"]:
		if laid.has(root):
			facing = Basis.from_euler((laid[root] as Vector3) * PI / 180.0, EULER_ORDER_YXZ)
	for side: String in ARMS:
		if laid.has("hand." + side):
			_reach(skeleton, pose, side, laid, facing)


## Where a bone is in the skeleton's space, with pose's turns and places.
static func _global(skeleton: Skeleton3D, pose: Dictionary, bone: int) -> Transform3D:
	var at := Transform3D(Basis(pose.turns[bone] as Quaternion), pose.moves[bone])
	var parent := skeleton.get_bone_parent(bone)
	while parent >= 0:
		at = Transform3D(Basis(pose.turns[parent] as Quaternion), pose.moves[parent]) * at
		parent = skeleton.get_bone_parent(parent)
	return at


## Turns bone by turn, which is given in the skeleton's space, about its own joint.
static func _turn(skeleton: Skeleton3D, pose: Dictionary, bone: int, turn: Quaternion) -> void:
	var parent := skeleton.get_bone_parent(bone)
	var above := _global(skeleton, pose, parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	var global := Basis(turn) * _global(skeleton, pose, bone).basis.orthonormalized()
	pose.turns[bone] = (above.inverse() * global).orthonormalized().get_rotation_quaternion()


## Two joints bent so that the hand lands where the key wants it, as far as the arm is long; then the
## hand turned so that what it carries points the asked way. Blended with the clip by the key's weight.
static func _reach(skeleton: Skeleton3D, pose: Dictionary, side: String, laid: Dictionary, facing: Basis) -> void:
	var bones: Array[int] = []
	for names: Array in ARMS[side]:
		if skeleton.find_bone(names[0]) >= 0:
			for bone_name: String in names:
				bones.append(skeleton.find_bone(bone_name))
	if bones.is_empty() or bones.has(-1):
		return
	var upper := bones[0]
	var fore := bones[1]
	var hand := bones[2]
	var carrier := bones[3]
	var clip_turns := [pose.turns[upper], pose.turns[fore], pose.turns[hand]]
	var out := Vector3(1.0 if side == "l" else -1.0, 0.0, -0.6)
	var shoulder := _global(skeleton, pose, upper).origin
	var elbow := _global(skeleton, pose, fore).origin
	var wrist := _global(skeleton, pose, hand).origin
	var long := shoulder.distance_to(elbow)
	var short := elbow.distance_to(wrist)
	var to: Vector3 = facing * (laid["hand." + side] as Vector3)
	var far := clampf(to.length(), absf(long - short) + 0.001, long + short - 0.001)
	var along := to.normalized()
	var bend: Vector3 = facing * (laid.get("elbow." + side, out) as Vector3)
	bend = (bend - along * bend.dot(along)).normalized()
	var cosine := clampf((long * long + far * far - short * short) / (2.0 * long * far), -1.0, 1.0)
	var knee := shoulder + along * (long * cosine) + bend * (long * sqrt(1.0 - cosine * cosine))
	_turn(skeleton, pose, upper, Quaternion((elbow - shoulder).normalized(), (knee - shoulder).normalized()))
	elbow = _global(skeleton, pose, fore).origin
	wrist = _global(skeleton, pose, hand).origin
	_turn(skeleton, pose, fore, Quaternion((wrist - elbow).normalized(), (shoulder + along * far - elbow).normalized()))
	if laid.has("point." + side):
		var now := _global(skeleton, pose, carrier).basis.y.normalized()
		var aim: Vector3 = (facing * (laid["point." + side] as Vector3)).normalized()
		var loose: Quaternion = pose.turns[hand]
		_turn(skeleton, pose, hand, Quaternion(now, aim))
		# A side held by one key only fades as a whole, below.
		pose.turns[hand] = loose.slerp(pose.turns[hand], laid["aim." + side])
	var weight: float = laid["weight." + side]
	for i in 3:
		var bone: int = bones[i]
		pose.turns[bone] = (clip_turns[i] as Quaternion).slerp(pose.turns[bone], weight)


## What the keys lay over the parts at time.
static func _between(keys: Array, time: float) -> Dictionary:
	if keys.is_empty():
		return {}
	var index := 0
	while index < keys.size() - 2 and time > float(keys[index + 1][0]):
		index += 1
	var a: Array = keys[index]
	var b: Array = keys[mini(index + 1, keys.size() - 1)]
	var u := clampf((time - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0)
	match int(b[2]):
		SNAP:
			u *= u
		SETTLE:
			u = 1.0 - (1.0 - u) * (1.0 - u)
		SOFT:
			u = smoothstep(0.0, 1.0, u)
	var out := {}
	for side: String in ARMS:
		var from: Dictionary = a[1]
		var to: Dictionary = b[1]
		var hand := "hand." + side
		if not from.has(hand) and not to.has(hand):
			continue
		# A side that only one of the two keys holds fades between it and the clip.
		out["weight." + side] = lerpf(1.0 if from.has(hand) else 0.0, 1.0 if to.has(hand) else 0.0, u)
		# The aim too, or the hand would flip the frame a key stops giving one.
		var point := "point." + side
		out["aim." + side] = lerpf(1.0 if from.has(point) else 0.0, 1.0 if to.has(point) else 0.0, u) \
				if from.has(hand) and to.has(hand) else 1.0
		for part: String in [hand, "elbow." + side, "point." + side]:
			if from.has(part) or to.has(part):
				out[part] = (from.get(part, to.get(part)) as Vector3).lerp(to.get(part, from.get(part)), u)
	for part: String in (a[1] as Dictionary):
		if not out.has(part):
			out[part] = (a[1][part] as Vector3).lerp(b[1].get(part, Vector3.ZERO), u)
	for part: String in (b[1] as Dictionary):
		if not out.has(part):
			out[part] = Vector3.ZERO.lerp(b[1][part], u)
	return out


## Both arms alike, mirrored; written for the left one.
static func both(hand: Vector3, elbow: Vector3, point := Vector3.ZERO) -> Dictionary:
	var mirror := Vector3(-1.0, 1.0, 1.0)
	var out := {"hand.l": hand, "elbow.l": elbow, "hand.r": hand * mirror, "elbow.r": elbow * mirror}
	if point != Vector3.ZERO:
		out["point.l"] = point
		out["point.r"] = point * mirror
	return out


## Keys that hold a shaking strain from "from" to "until": the turns of "low" and "high" by turns,
## "beats" times, growing from the first to the last.
static func shake(from: float, until: float, beats: int, low: Dictionary, high: Dictionary) -> Array:
	var keys: Array = []
	for i in beats:
		var time := lerpf(from, until, float(i) / maxi(beats - 1, 1))
		keys.append([time, high if i % 2 == 1 else low, SOFT])
	return keys
