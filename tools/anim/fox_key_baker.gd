extends SceneTree
## Base of the tools that make a clip of the fox out of a few keys (bake_sword_blows.gd, bake_fox_dodges.gd). A key
## places the hips, the back, the feet and the hands at a clip second; arms and legs are bent to reach them.
## Everything is in the fox's own space: x its left, y up, z ahead, metres and degrees; pitch is forward and down.
## Fields of a key:
## - t: clip second; hip, back, head: [pitch, yaw, roll] of the hips, of the back on them, of the head on that;
##   tail: [pitch, yaw];
## - hips: where the hips are, or mid: where the middle of the body is (the hips swing round it, for a roll);
##   up: metres the whole fox is off the ground;
## - left, right: the feet in the standing fox, or left_in, right_in: from the hips, turning with them;
## - hand: the right hand, blade: the way of the blade in it; the left hand holds on behind it, or as far as it does
##   not (grip) is at left_free. Or hand_in,
##   left_hand_in: the hands from the back, turning with it, and plant (0 to 1): how firmly they are on hand_on
##   and left_hand_on instead; without plant they are where the back carries them;
## - blade_in, left_blade_in: the way of a blade in each hand, from the back, turning with it, and edge_in,
##   left_edge_in: the way its cutting edge looks. The left one is turned in the hand by a track of its own;
## - ground (0 to 1): how firmly the lowest part of the body lies on the ground. Nothing ever goes below it.

const MODEL := "res://contents/assets/characters/fox_commander/fox_commander_model.tscn"
const FPS := 60.0
const RIG := "Fox_Rig/Skeleton3D:"
## What the fox holds in its left hand turns with this node.
const LEFT_MOUNT := "Fox_Rig/Skeleton3D/LeftHand/WeaponMountLeft/Turn"
## Metres from the right hand up the grip to the left one, along the blade's own way back.
const HAND_GAP := 0.13
## Of the body that is swung round its middle: metres from the hips up to it.
const MIDDLE_UP := 0.24
## Not part of the body that has to stay above the ground: the arms may lean on it, the tail gives way.
const LOOSE: Array[String] = ["upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R", "hand.R", "tail.1", "tail.2"]

var _model: Node3D
var _skeleton: Skeleton3D
var _mount: Transform3D
var _left_mount: Transform3D
var _keys: Array[Dictionary] = []
## Clip second at whose key everything stops dead after gathering speed; negative for none.
var _stop_at := -1.0
## Runs through the keys without slowing down at each, but for the one at _stop_at.
var _flowing := false
## Bone -> places of the skin that hangs on it, in the bone's own space.
var _skin: Dictionary[int, PackedVector3Array] = {}


func _initialize() -> void:
	_model = (load(MODEL) as PackedScene).instantiate() as Node3D
	root.add_child(_model)
	_skeleton = _model.find_child("Skeleton3D", true, false) as Skeleton3D
	_mount = (_model.find_child("WeaponMount", true, false) as Node3D).transform
	_left_mount = (_model.find_child("WeaponMountLeft", true, false) as Node3D).transform
	_read_skin()
	_bake.call_deferred()


## Makes the clips and quits.
func _bake() -> void:
	pass


## A clip of the keys. start, if given, is a pose from _read_pose the clip begins on and leaves in leave_time.
func _make_clip(keys: Array[Dictionary], length: float, start := {}, leave_time := 0.05) -> Animation:
	_keys = keys.duplicate()
	if not start.is_empty():
		_keys.push_front(start)
	var out := Animation.new()
	out.length = length
	var tracks: Dictionary[StringName, int] = {}
	for bone in _skeleton.get_bone_count():
		var id := _skeleton.get_bone_name(bone)
		tracks[id] = _add_track(out, Animation.TYPE_ROTATION_3D, id)
	var hips := _add_track(out, Animation.TYPE_POSITION_3D, "hips")
	var in_left := out.add_track(Animation.TYPE_ROTATION_3D) if _keys[-1].has("left_blade_in") else -1
	if in_left >= 0:
		out.track_set_path(in_left, NodePath(LEFT_MOUNT))
	for i in ceili(length * FPS) + 1:
		var time := minf(i / FPS, length)
		var pose := _on_the_ground(_pose_at(time))
		var global_poses := _solve(pose)
		if in_left >= 0:
			out.rotation_track_insert_key(in_left, time, (_left_mount.affine_inverse() * _held_left(pose, global_poses)).basis.get_rotation_quaternion())
		var own := 1.0 if start.is_empty() else smoothstep(0.0, leave_time, time)
		for bone in _skeleton.get_bone_count():
			var parent := _skeleton.get_bone_parent(bone)
			var above := global_poses[parent] if parent >= 0 else Transform3D.IDENTITY
			var local := above.affine_inverse() * global_poses[bone]
			var turn := local.basis.get_rotation_quaternion()
			var place := local.origin
			if own < 1.0:
				var began: Transform3D = start.locals[bone]
				turn = began.basis.get_rotation_quaternion().slerp(turn, own)
				place = began.origin.lerp(place, own)
			out.rotation_track_insert_key(tracks[_skeleton.get_bone_name(bone)], time, turn)
			if _skeleton.get_bone_name(bone) == "hips":
				out.position_track_insert_key(hips, time, place)
	return out


func _add_track(clip: Animation, type: Animation.TrackType, bone: String) -> int:
	var track := clip.add_track(type)
	clip.track_set_path(track, NodePath(RIG + bone))
	return track


## Puts clips into a library file in place of those with the same names. Returns the error of saving it.
func _save_clips(path: String, clips: Dictionary[StringName, Animation]) -> Error:
	var library := load(path) as AnimationLibrary
	for clip in clips:
		if library.has_animation(clip):
			library.remove_animation(clip)
		library.add_animation(clip, clips[clip])
	var error := ResourceSaver.save(library, path, ResourceSaver.FLAG_COMPRESS)
	print("saved ", ", ".join(clips.keys()), " in ", path, ": ", error_string(error))
	return error


#region Poses
## The keys' numbers for the first pose of a clip of another library.
func _read_pose(library: String, clip: StringName) -> Dictionary:
	var player := _model.find_child("FoxAnimationPlayer", true, false) as AnimationPlayer
	var from := &"from"
	for had in player.get_animation_library_list():
		if player.get_animation_library(had).resource_path == library:
			from = had
	if not player.has_animation_library(from):
		player.add_animation_library(from, load(library) as AnimationLibrary)
	player.play(from + "/" + clip)
	player.seek(0.0, true)
	var locals: Array[Transform3D] = []
	for bone in _skeleton.get_bone_count():
		locals.append(_skeleton.get_bone_pose(bone))
	var hand := _at("hand.R")
	return {t = 0.0, up = 0.0, hips = _at("hips").origin, hip = _angles("hips", ""), back = _angles("spine", "hips"), head = _angles("head", "spine"),
			hand = hand.origin, blade = (hand * _mount).basis.y.normalized(), left = _at("foot.L").origin, right = _at("foot.R").origin,
			tail = Vector2.ZERO, locals = locals, left_hand = _at("forearm.L") * Vector3(0.0, 0.2, 0.0)}


func _at(bone: String) -> Transform3D:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(bone))


func _rest(bone: String) -> Transform3D:
	return _skeleton.get_bone_global_rest(_skeleton.find_bone(bone))


## Turn of a bone from its rest pose against that of the bone above, in degrees.
func _angles(bone: String, above: String) -> Vector3:
	var turn := _at(bone).basis.orthonormalized() * _rest(bone).basis.orthonormalized().inverse()
	if above != "":
		turn = (_at(above).basis.orthonormalized() * _rest(above).basis.orthonormalized().inverse()).inverse() * turn
	return turn.get_euler() * (180.0 / PI)


func _pose_at(time: float) -> Dictionary:
	var next := 1
	while next < _keys.size() - 1 and time > float(_keys[next].t):
		next += 1
	var a := _keys[next - 1]
	var b := _keys[next]
	var share := clampf(inverse_lerp(float(a.t), float(b.t), time), 0.0, 1.0)
	var pose := {}
	if _flowing:
		var before := a if is_equal_approx(float(a.t), _stop_at) else _keys[maxi(next - 2, 0)]
		var after := b if is_equal_approx(float(b.t), _stop_at) else _keys[mini(next + 1, _keys.size() - 1)]
		var span := float(b.t) - float(a.t)
		for part: StringName in b:
			if part != &"t":
				pose[part] = cubic_interpolate_in_time(a[part], b[part], before[part], after[part], share, span,
						float(before.t) - float(a.t), float(after.t) - float(a.t)) if b[part] is float else \
						a[part].cubic_interpolate_in_time(b[part], before[part], after[part], share, span,
						float(before.t) - float(a.t), float(after.t) - float(a.t))
		pose.grip = _grip(time)
		return pose
	var stopping := is_equal_approx(float(b.t), _stop_at)
	share = share * share if stopping else smoothstep(0.0, 1.0, share)
	for part: StringName in b:
		if a.has(part) and part != &"blade" and part != &"t":
			pose[part] = lerp(a[part], b[part], share)
	pose.blade = _turned(a.blade, b.blade, share)
	pose.grip = _grip(time)
	return pose


## The left hand comes over to the grip while the blade is brought round.
func _grip(time: float) -> float:
	return smoothstep(0.02, 0.13, time)


## From one way of the blade to the next, over the front of the fox when they lie opposite.
func _turned(from: Vector3, to: Vector3, share: float) -> Vector3:
	var a := from.normalized()
	var b := to.normalized()
	if a.angle_to(b) > PI * 0.6:
		var over := Vector3(-0.55, 0.15, 0.8).normalized()
		return a.slerp(over, share * 2.0) if share < 0.5 else over.slerp(b, share * 2.0 - 1.0)
	return a.slerp(b, share)


## The pose with the body raised or lowered until its lowest part is on the ground, as firmly as the key says.
func _on_the_ground(pose: Dictionary) -> Dictionary:
	if not pose.has("mid"):
		return pose
	for i in 2:
		var low := _lowest(_solve(pose))
		pose.mid.y -= low if low < 0.0 else low * clampf(pose.get("ground", 0.0), 0.0, 1.0)
	return pose


## Height of the lowest part of the skin in these poses, but for the arms and the tail.
func _lowest(global_poses: Array[Transform3D]) -> float:
	var low := INF
	for bone in _skin:
		if LOOSE.has(String(_skeleton.get_bone_name(bone))):
			continue
		var turn := global_poses[bone]
		var row := Vector3(turn.basis.x.y, turn.basis.y.y, turn.basis.z.y)
		for place in _skin[bone]:
			low = minf(low, row.dot(place) + turn.origin.y)
	return low


func _read_skin() -> void:
	for node in _skeleton.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.skin == null or not mesh.visible:
			continue
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var each := bones.size() / places.size()
			for i in range(0, places.size(), 3):
				var most := 0
				for k in each:
					if weights[i * each + k] > weights[i * each + most]:
						most = k
				var bind := bones[i * each + most]
				var bone := mesh.skin.get_bind_bone(bind)
				if bone < 0:
					bone = _skeleton.find_bone(mesh.skin.get_bind_name(bind))
				if not _skin.has(bone):
					_skin[bone] = PackedVector3Array()
				_skin[bone].append(mesh.skin.get_bind_pose(bind) * places[i])
#endregion


#region Bones
## Global poses of all bones for a pose of the keys.
func _solve(pose: Dictionary) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for bone in _skeleton.get_bone_count():
		out.append(_skeleton.get_bone_global_rest(bone))
	var lift := Vector3.UP * float(pose.get("up", 0.0))
	var hips := _turn(pose.hip)
	var hips_at: Vector3 = pose.mid - hips * (Vector3.UP * MIDDLE_UP) if pose.has("mid") else pose.hips
	_put(out, "hips", hips_at + lift, hips)
	var back := hips * _turn(pose.back)
	_put(out, "spine", _carried(out, "spine", "hips"), back)
	_put(out, "head", _carried(out, "head", "spine"), back * _turn(pose.head))
	var tail: Vector2 = pose.tail
	var first := hips * Basis.from_euler(Vector3(deg_to_rad(tail.x), deg_to_rad(tail.y), 0.0))
	_put(out, "tail.1", _carried(out, "tail.1", "hips"), first)
	_put(out, "tail.2", _carried(out, "tail.2", "tail.1"), first * Basis.from_euler(Vector3(deg_to_rad(tail.x * 0.7), deg_to_rad(tail.y), 0.0)))
	for side: String in ["L", "R"]:
		_put(out, "thigh." + side, _carried(out, "thigh." + side, "hips"), hips)
		var knee := Vector3(0.25 if side == "L" else -0.25, 0.0, 1.0)
		if pose.has("left_in"):
			var from_hips: Vector3 = pose.left_in if side == "L" else pose.right_in
			_bend(out, "thigh." + side, "shin." + side, "foot." + side, hips_at + hips * from_hips, hips * knee)
			_put(out, "foot." + side, out[_skeleton.find_bone("foot." + side)].origin, hips)
			continue
		var foot: Vector3 = pose.left if side == "L" else pose.right
		_bend(out, "thigh." + side, "shin." + side, "foot." + side, foot + lift, knee)
		# Flat on the ground, hanging down in the air.
		var hang := Basis(Vector3.RIGHT, clampf(lift.y, 0.0, 0.8) * 0.9)
		_put(out, "foot." + side, out[_skeleton.find_bone("foot." + side)].origin, hang)
	var way: Vector3 = (back * (pose.blade_in as Vector3) if pose.has("blade_in") else pose.blade as Vector3).normalized()
	var hand: Vector3
	var left: Vector3
	if pose.has("hand_in"):
		var chest := out[_skeleton.find_bone("spine")].origin
		var plant := clampf(pose.get("plant", 0.0), 0.0, 1.0)
		hand = chest + back * (pose.hand_in as Vector3)
		left = chest + back * (pose.left_hand_in as Vector3)
		if plant > 0.0:
			hand = hand.lerp(pose.hand_on, plant)
			left = left.lerp(pose.left_hand_on, plant)
	else:
		hand = pose.hand + lift
		left = hand - way * HAND_GAP
		if _keys[0].has("left_hand"):
			left = (pose.get("left_free", _keys[0].left_hand) + lift).lerp(left, pose.grip)
	for side: String in ["R", "L"]:
		_put(out, "upper_arm." + side, _carried(out, "upper_arm." + side, "spine"), back)
		var out_way := (back if pose.has("hand_in") else Basis.IDENTITY) * Vector3(-1.0 if side == "R" else 1.0, -0.55, -0.2)
		_bend(out, "upper_arm." + side, "forearm." + side, "hand.R" if side == "R" else "", hand if side == "R" else left, out_way)
	# The right hand turns the blade; its flat faces the fox, or with a key edge the blade's edge lies that way.
	var across: Vector3 = back * (pose.edge_in as Vector3) if pose.has("edge_in") else pose.get("edge", Vector3.RIGHT)
	var mount := _held(way, across)
	var right := _skeleton.find_bone("hand.R")
	out[right] = Transform3D(mount * _mount.basis.orthonormalized().inverse(), out[right].origin)
	return out


## How a blade is held that lies along way with its cutting edge towards edge.
static func _held(way: Vector3, edge: Vector3) -> Basis:
	if absf(edge.normalized().dot(way)) > 0.95:
		edge = Vector3.FORWARD
	var face := edge.cross(way).normalized()
	return Basis(way.cross(face).normalized(), way, face)


## Where the blade in the left hand is, against the forearm that carries it.
func _held_left(pose: Dictionary, global_poses: Array[Transform3D]) -> Transform3D:
	var back := _turn(pose.hip) * _turn(pose.back)
	var turn := _held((back * (pose.left_blade_in as Vector3)).normalized(), back * (pose.left_edge_in as Vector3))
	var arm := global_poses[_skeleton.find_bone("forearm.L")].basis.orthonormalized()
	return Transform3D((arm.inverse() * turn).scaled_local(_left_mount.basis.get_scale()), _left_mount.origin)


## The pitch is forward and down, like the keys say.
func _turn(degrees: Vector3) -> Basis:
	return Basis.from_euler(degrees * (PI / 180.0))


## Where a bone starts that is carried by another one.
func _carried(out: Array[Transform3D], bone: String, by: String) -> Vector3:
	return out[_skeleton.find_bone(by)] * (_rest(by).affine_inverse() * _rest(bone).origin)


## Puts a bone at a place, turned by turn from its rest pose.
func _put(out: Array[Transform3D], bone: String, at: Vector3, turn: Basis) -> void:
	out[_skeleton.find_bone(bone)] = Transform3D(turn * _rest(bone).basis.orthonormalized(), at)


## Bends two bones so the end of the lower one reaches goal, the joint pushed out along pole. Without an end bone
## the lower one is as long as the other arm's.
func _bend(out: Array[Transform3D], upper: String, lower: String, end: String, goal: Vector3, pole: Vector3) -> void:
	var from := out[_skeleton.find_bone(upper)].origin
	var long := _rest(upper).origin.distance_to(_rest(lower).origin)
	var short := _rest(lower).origin.distance_to(_rest(end if end != "" else "hand.R").origin) if end != "" else _rest("forearm.R").origin.distance_to(_rest("hand.R").origin)
	var to := goal - from
	var far := clampf(to.length(), absf(long - short) + 0.01, long + short - 0.002)
	var way := to.normalized()
	var side := (pole - way * pole.dot(way)).normalized()
	var along := (long * long - short * short + far * far) / (2.0 * far)
	var joint := from + way * along + side * sqrt(maxf(long * long - along * along, 0.0))
	var reached := from + way * far
	_aim(out, upper, from, joint - from)
	_aim(out, lower, joint, reached - joint)
	if end != "":
		out[_skeleton.find_bone(end)].origin = reached


## Turns a bone, which lies along its own y, by the shortest way until it points along way.
func _aim(out: Array[Transform3D], bone: String, at: Vector3, way: Vector3) -> void:
	var i := _skeleton.find_bone(bone)
	var had := out[i].basis.orthonormalized() if out[i].origin.is_equal_approx(at) else _rest(bone).basis.orthonormalized()
	out[i] = Transform3D(Basis(Quaternion(had.y.normalized(), way.normalized())) * had, at)
#endregion
