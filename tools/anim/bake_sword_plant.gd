extends SceneTree
## Makes Sword_Plant, the last blow of the ice sword: the fox leaps, brings the blade point down in both hands and
## drives it into the ground in front of it, stays down on it, then pulls it out. Saved in the fox "combo" library.
## The keys below place the hips, the back, the feet, the grip and the way of the blade; arms and legs are bent to
## reach them. It starts on the first pose of Combo7_7, so it follows the sixth swing without a jump, and the blade
## goes in at floor_time, when Combo7_7 meets the ground too, so both can stand for the same blow.
## Run: godot --headless --path . -s res://tools/anim/bake_sword_plant.gd

const MODEL := "res://contents/assets/characters/fox_commander/fox_commander_model.tscn"
const COMBO := "res://contents/assets/characters/fox_commander/animations/fox_combo7_low_windup.res"
const OUTPUT := "res://contents/assets/characters/fox_commander/animations/fox_combo.res"
const FROM_CLIP := &"Combo7_7"
const CLIP := &"Sword_Plant"
const FPS := 60.0
const RIG := "Fox_Rig/Skeleton3D:"
const LENGTH := 1.15
## Metres from the right hand up the grip to the left one, along the blade's own way back.
const HAND_GAP := 0.13
## Clip second the blade is in the ground and the place it goes in, for whoever shows it.
const FLOOR_TIME := 0.325

## time, metres the whole fox is off the ground, hips [x, height, z], hips [pitch, yaw, roll], back the same, head
## the same, right hand, way of the blade, left foot, right foot (standing), tail [pitch, yaw]. Degrees and metres,
## in the fox's own space: x its left, z ahead. Pitch is forward and down.
var _keys: Array[Dictionary] = [
	{t = 0.07, up = 0.06, hips = Vector3(0.0, 0.25, 0.13), hip = Vector3(8, 0, 0), back = Vector3(6, 0, 0), head = Vector3(-6, 0, 0),
		hand = Vector3(-0.08, 1.02, 0.40), blade = Vector3(-0.25, 0.75, -0.5), left = Vector3(0.15, 0.07, 0.16), right = Vector3(-0.16, 0.07, 0.10), tail = Vector2(-10, 0)},
	{t = 0.17, up = 0.78, hips = Vector3(0.0, 0.31, 0.12), hip = Vector3(-10, 0, 0), back = Vector3(-16, 0, 0), head = Vector3(12, 0, 0),
		hand = Vector3(-0.03, 1.13, 0.36), blade = Vector3(0.0, -0.93, 0.36), left = Vector3(0.15, 0.20, 0.02), right = Vector3(-0.15, 0.15, -0.10), tail = Vector2(35, 0)},
	{t = 0.225, up = 0.80, hips = Vector3(0.0, 0.32, 0.12), hip = Vector3(-12, 0, 0), back = Vector3(-18, 0, 0), head = Vector3(20, 0, 0),
		hand = Vector3(-0.03, 1.15, 0.36), blade = Vector3(0.0, -0.97, 0.22), left = Vector3(0.16, 0.22, 0.0), right = Vector3(-0.16, 0.18, -0.12), tail = Vector2(45, 0)},
	{t = 0.325, up = 0.0, hips = Vector3(0.0, 0.22, 0.04), hip = Vector3(10, 0, 0), back = Vector3(16, 0, 0), head = Vector3(-6, 0, 0),
		hand = Vector3(-0.02, 0.80, 0.60), blade = Vector3(0.0, -1.0, 0.05), left = Vector3(0.22, 0.07, 0.24), right = Vector3(-0.22, 0.07, -0.02), tail = Vector2(-20, 0)},
	{t = 0.39, up = 0.0, hips = Vector3(0.0, 0.18, 0.02), hip = Vector3(12, 0, 0), back = Vector3(18, 0, 0), head = Vector3(2, 0, 0),
		hand = Vector3(-0.02, 0.70, 0.58), blade = Vector3(0.0, -1.0, 0.05), left = Vector3(0.22, 0.07, 0.24), right = Vector3(-0.22, 0.07, -0.02), tail = Vector2(22, 6)},
	{t = 0.52, up = 0.0, hips = Vector3(0.0, 0.20, 0.02), hip = Vector3(8, 0, 0), back = Vector3(14, 0, 0), head = Vector3(-10, 0, 0),
		hand = Vector3(-0.02, 0.74, 0.55), blade = Vector3(0.0, -1.0, 0.05), left = Vector3(0.22, 0.07, 0.24), right = Vector3(-0.22, 0.07, -0.02), tail = Vector2(8, -4)},
	{t = 0.85, up = 0.0, hips = Vector3(0.0, 0.21, 0.02), hip = Vector3(7, 0, 0), back = Vector3(12, 0, 0), head = Vector3(-12, 0, 0),
		hand = Vector3(-0.02, 0.75, 0.55), blade = Vector3(0.0, -1.0, 0.05), left = Vector3(0.22, 0.07, 0.24), right = Vector3(-0.22, 0.07, -0.02), tail = Vector2(2, -6)},
	{t = 1.15, up = 0.0, hips = Vector3(0.0, 0.29, 0.13), hip = Vector3(2, 0, 0), back = Vector3(4, 0, 0), head = Vector3(0, 0, 0),
		hand = Vector3(-0.12, 1.00, 0.46), blade = Vector3(-0.10, -0.80, 0.60), left = Vector3(0.15, 0.07, 0.17), right = Vector3(-0.15, 0.07, 0.12), tail = Vector2(0, 0)},
]

var _skeleton: Skeleton3D
var _mount: Transform3D
var _out := Animation.new()
var _tracks: Dictionary[StringName, int] = {}


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var model := (load(MODEL) as PackedScene).instantiate() as Node3D
	root.add_child(model)
	var player := model.find_child("FoxAnimationPlayer", true, false) as AnimationPlayer
	_skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	_mount = (model.find_child("WeaponMount", true, false) as Node3D).transform
	player.add_animation_library(&"from", load(COMBO))
	player.play("from/" + FROM_CLIP)
	player.seek(0.0, true)
	var start := _read_pose()
	_keys.push_front(start)
	_out.length = LENGTH
	for bone in _skeleton.get_bone_count():
		var id := _skeleton.get_bone_name(bone)
		_tracks[id] = _add_track(Animation.TYPE_ROTATION_3D, id)
	var hips := _add_track(Animation.TYPE_POSITION_3D, "hips")
	var times := PackedFloat32Array()
	for i in ceili(LENGTH * FPS) + 1:
		times.append(minf(i / FPS, LENGTH))
	for time in times:
		var pose := _pose_at(time)
		var global_poses := _solve(pose)
		# The first frames leave the swing before it.
		var own := smoothstep(0.0, 0.05, time)
		for bone in _skeleton.get_bone_count():
			var parent := _skeleton.get_bone_parent(bone)
			var above := global_poses[parent] if parent >= 0 else Transform3D.IDENTITY
			var local := above.affine_inverse() * global_poses[bone]
			var turn := (start.locals[bone] as Transform3D).basis.get_rotation_quaternion().slerp(local.basis.get_rotation_quaternion(), own)
			_out.rotation_track_insert_key(_tracks[_skeleton.get_bone_name(bone)], time, turn)
			if _skeleton.get_bone_name(bone) == "hips":
				_out.position_track_insert_key(hips, time, (start.locals[bone] as Transform3D).origin.lerp(local.origin, own))
	_out.set_meta(&"floor_time", FLOOR_TIME)
	_out.set_meta(&"floor_point", _where_it_goes_in())
	var library := load(OUTPUT) as AnimationLibrary
	if library.has_animation(CLIP):
		library.remove_animation(CLIP)
	library.add_animation(CLIP, _out)
	var error := ResourceSaver.save(library, OUTPUT)
	print("saved ", CLIP, " in at ", _out.get_meta(&"floor_point"), ": ", error)
	quit(error)


func _add_track(type: Animation.TrackType, bone: String) -> int:
	var track := _out.add_track(type)
	_out.track_set_path(track, NodePath(RIG + bone))
	return track


func _where_it_goes_in() -> Vector3:
	var pose := _pose_at(FLOOR_TIME)
	var way: Vector3 = (pose.blade as Vector3).normalized()
	var hand: Vector3 = pose.hand
	return hand - way * (hand.y / way.y)


#region Poses
## The keys' numbers for the pose the skeleton has now.
func _read_pose() -> Dictionary:
	var locals: Array[Transform3D] = []
	for bone in _skeleton.get_bone_count():
		locals.append(_skeleton.get_bone_pose(bone))
	var hips := _at("hips")
	var hand := _at("hand.R")
	return {t = 0.0, up = 0.0, hips = hips.origin, hip = _angles("hips", ""), back = _angles("spine", "hips"), head = _angles("head", "spine"),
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
	# The drop gathers speed and stops dead; everything else eases in and out.
	var dropping := is_equal_approx(float(b.t), FLOOR_TIME)
	share = share * share if dropping else smoothstep(0.0, 1.0, share)
	var pose := {}
	for part: StringName in [&"up", &"hips", &"hip", &"back", &"head", &"hand", &"left", &"right", &"tail"]:
		pose[part] = lerp(a[part], b[part], share)
	pose.blade = _turned(a.blade, b.blade, share)
	# The left hand comes over to the grip while the blade is brought round.
	pose.grip = smoothstep(0.02, 0.13, time)
	return pose


## From one way of the blade to the next, over the front of the fox when they lie opposite.
func _turned(from: Vector3, to: Vector3, share: float) -> Vector3:
	var a := from.normalized()
	var b := to.normalized()
	if a.angle_to(b) > PI * 0.6:
		var over := Vector3(-0.55, 0.15, 0.8).normalized()
		return a.slerp(over, share * 2.0) if share < 0.5 else over.slerp(b, share * 2.0 - 1.0)
	return a.slerp(b, share)
#endregion


#region Bones
## Global poses of all bones for a pose of the keys.
func _solve(pose: Dictionary) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for bone in _skeleton.get_bone_count():
		out.append(_skeleton.get_bone_global_rest(bone))
	var lift := Vector3.UP * float(pose.up)
	var hips := _turn(pose.hip)
	_put(out, "hips", pose.hips + lift, hips)
	var back := hips * _turn(pose.back)
	_put(out, "spine", _carried(out, "spine", "hips"), back)
	_put(out, "head", _carried(out, "head", "spine"), back * _turn(pose.head))
	var tail: Vector2 = pose.tail
	var first := hips * Basis.from_euler(Vector3(deg_to_rad(tail.x), deg_to_rad(tail.y), 0.0))
	_put(out, "tail.1", _carried(out, "tail.1", "hips"), first)
	_put(out, "tail.2", _carried(out, "tail.2", "tail.1"), first * Basis.from_euler(Vector3(deg_to_rad(tail.x * 0.7), deg_to_rad(tail.y), 0.0)))
	for side: String in ["L", "R"]:
		_put(out, "thigh." + side, _carried(out, "thigh." + side, "hips"), hips)
		var foot: Vector3 = pose.left if side == "L" else pose.right
		_bend(out, "thigh." + side, "shin." + side, "foot." + side, foot + lift, Vector3(0.25 if side == "L" else -0.25, 0.0, 1.0))
		# Flat on the ground, hanging down in the air.
		var hang := Basis(Vector3.RIGHT, clampf(float(pose.up), 0.0, 0.8) * 0.9)
		_put(out, "foot." + side, out[_skeleton.find_bone("foot." + side)].origin, hang)
	var way: Vector3 = (pose.blade as Vector3).normalized()
	var hand: Vector3 = pose.hand + lift
	var left: Vector3 = hand - way * HAND_GAP
	var start_left: Vector3 = _keys[0].left_hand
	left = (start_left + lift).lerp(left, pose.grip)
	for side: String in ["R", "L"]:
		_put(out, "upper_arm." + side, _carried(out, "upper_arm." + side, "spine"), back)
		var out_way := Vector3(-1.0 if side == "R" else 1.0, -0.55, -0.2)
		_bend(out, "upper_arm." + side, "forearm." + side, "hand.R" if side == "R" else "", hand if side == "R" else left, out_way)
	# The right hand turns the blade; its flat faces the fox.
	var across := Vector3.RIGHT
	var face := across.cross(way).normalized()
	var mount := Basis(way.cross(face).normalized(), way, face)
	var right := _skeleton.find_bone("hand.R")
	out[right] = Transform3D(mount * _mount.basis.orthonormalized().inverse(), out[right].origin)
	return out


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
