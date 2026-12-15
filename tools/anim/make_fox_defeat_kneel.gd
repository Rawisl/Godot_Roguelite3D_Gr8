extends SceneTree
## Builds the fox's defeat clips and saves them in the fox "general" library:
## - Defeat_Kneel: the sword hand opens, the fox drops onto both knees and lifts both hands to its
##   head. It ends on the held pose.
## - Defeat_Kneel_Loop: that pose, the shoulders shaking a little, for as long as the fall of the
##   Fortress lasts.
## Each key pose says where the limbs point in the model's space (the fox faces +Z, its left is +X).
## A bone is turned from its rest the shortest way onto that line, the way
## retarget_spawn_ground.gd carries a pose over, so the rest pose (arms out) does not twist it.
## Run: godot --headless --path . -s res://tools/anim/make_fox_defeat_kneel.gd

const FOX_MODEL := "res://contents/assets/characters/fox_commander/fox_commander.glb"
const FOX_LIB := "res://contents/assets/characters/fox_commander/animations/fox_general.res"
const CLIP := &"Defeat_Kneel"
const LOOP_CLIP := &"Defeat_Kneel_Loop"
const FPS := 30.0
const PATH := "Fox_Rig/Skeleton3D:"

## Arms hanging, standing: the sword has just left the hand.
const STAND := {
	"drop": 0.0, "hips": 0.0, "spine": 4.0, "head": 6.0,
	"thigh": Vector3(0.0, -1.0, 0.04), "shin": Vector3(0.0, -1.0, -0.04), "foot": Vector3(0.0, -0.27, 0.96),
	"upper_arm": Vector3(0.32, -0.94, 0.08), "forearm": Vector3(0.22, -0.96, 0.18), "tail": Vector3(0.0, -0.3, -0.95),
}
## On the way down: the knees bend forward and the body sinks.
const SINK := {
	"drop": 0.09, "hips": 6.0, "spine": 14.0, "head": 10.0,
	"thigh": Vector3(0.0, -0.62, 0.78), "shin": Vector3(0.0, -0.92, -0.4), "foot": Vector3(0.0, -0.6, 0.8),
	"upper_arm": Vector3(0.36, -0.9, 0.24), "forearm": Vector3(0.26, -0.86, 0.44), "tail": Vector3(0.0, -0.45, -0.9),
}
## Both knees on the ground, shins flat behind, arms still slack.
const KNEEL := {
	"drop": 0.15, "hips": 2.0, "spine": 10.0, "head": 12.0,
	"thigh": Vector3(0.0, -1.0, 0.12), "shin": Vector3(0.0, -0.06, -1.0), "foot": Vector3(0.0, -0.75, -0.66),
	"upper_arm": Vector3(0.3, -0.92, 0.26), "forearm": Vector3(0.2, -0.8, 0.56), "tail": Vector3(0.0, -0.5, -0.87),
}
## Hands on the head, the head bowed.
const HANDS_UP := {
	"drop": 0.15, "hips": 4.0, "spine": 16.0, "head": 18.0,
	"thigh": Vector3(0.0, -1.0, 0.12), "shin": Vector3(0.0, -0.06, -1.0), "foot": Vector3(0.0, -0.75, -0.66),
	"upper_arm": Vector3(0.82, 0.38, 0.45), "forearm": Vector3(-0.25, 0.88, 0.4), "tail": Vector3(0.0, -0.35, -0.94),
}
## Keys of the clip: seconds and pose.
const KEYS := [[0.0, STAND], [0.4, SINK], [0.75, KNEEL], [1.25, HANDS_UP]]
const LOOP_SECONDS := 1.6

var _skel: Skeleton3D
var _rest_g: Array[Transform3D] = []


func _init() -> void:
	_skel = (load(FOX_MODEL) as PackedScene).instantiate().find_children("*", "Skeleton3D", true, false)[0]
	_rest_g = _global_rests()
	var lib: AnimationLibrary = load(FOX_LIB)
	var clip := _bake(KEYS, 1.25)
	clip.loop_mode = Animation.LOOP_NONE
	var loop := _bake_loop()
	loop.loop_mode = Animation.LOOP_LINEAR
	for pair in [[CLIP, clip], [LOOP_CLIP, loop]]:
		if lib.has_animation(pair[0]):
			lib.remove_animation(pair[0])
		lib.add_animation(pair[0], pair[1])
	print("saved ", CLIP, " ", LOOP_CLIP, ": ", ResourceSaver.save(lib, FOX_LIB))
	quit()


## The clip through its keys, a frame every 1/FPS, each pose eased into the next.
func _bake(keys: Array, length: float) -> Animation:
	var out := _new_clip(length)
	var frames := int(ceil(length * FPS))
	for f in frames + 1:
		var time := minf(f / FPS, length)
		_key(out, time, _pose_at(keys, time))
	return out


## The held pose, the shoulders and head shaking a little with each sob.
func _bake_loop() -> Animation:
	var out := _new_clip(LOOP_SECONDS)
	var frames := int(round(LOOP_SECONDS * FPS))
	for f in frames + 1:
		var time := f / FPS
		var sob := sin(time / LOOP_SECONDS * TAU * 2.0)
		var pose := HANDS_UP.duplicate()
		pose["spine"] = float(HANDS_UP["spine"]) + 2.5 * sob
		pose["head"] = float(HANDS_UP["head"]) + 3.0 * sob
		pose["drop"] = float(HANDS_UP["drop"]) + 0.006 * (sob + 1.0)
		_key(out, time, pose)
	return out


func _new_clip(length: float) -> Animation:
	var out := Animation.new()
	out.length = length
	for b in _skel.get_bone_count():
		if _skel.get_bone_name(b) == "root":
			continue
		out.track_set_path(out.add_track(Animation.TYPE_ROTATION_3D), NodePath(PATH + _skel.get_bone_name(b)))
	out.track_set_path(out.add_track(Animation.TYPE_POSITION_3D), NodePath(PATH + "hips"))
	return out


func _pose_at(keys: Array, time: float) -> Dictionary:
	for i in range(keys.size() - 1):
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if time <= float(b[0]):
			var w := smoothstep(float(a[0]), float(b[0]), time)
			return _blend(a[1], b[1], w)
	return keys[-1][1]


func _blend(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var out := {}
	for key in a:
		if a[key] is Vector3:
			out[key] = (a[key] as Vector3).slerp(b[key], w).normalized()
		else:
			out[key] = lerpf(a[key], b[key], w)
	return out


## Writes one frame of pose into the clip's tracks.
func _key(out: Animation, time: float, pose: Dictionary) -> void:
	var posed: Array[Transform3D] = []
	posed.resize(_skel.get_bone_count())
	for b in _skel.get_bone_count():
		var parent := _skel.get_bone_parent(b)
		var parent_g := Transform3D.IDENTITY if parent < 0 else posed[parent]
		var local := _skel.get_bone_rest(b)
		var turn := _turn_of(_skel.get_bone_name(b), pose, b)
		if parent >= 0:
			var want := turn * _rest_g[b].basis.get_rotation_quaternion()
			local.basis = Basis(parent_g.basis.get_rotation_quaternion().inverse() * want)
		if _skel.get_bone_name(b) == "hips":
			var world := _rest_g[b].origin - Vector3(0.0, float(pose["drop"]), 0.0)
			local.origin = parent_g.affine_inverse() * world
			out.position_track_insert_key(out.find_track(NodePath(PATH + "hips"), Animation.TYPE_POSITION_3D), time, local.origin)
		posed[b] = parent_g * local
		if parent >= 0:
			var track := out.find_track(NodePath(PATH + _skel.get_bone_name(b)), Animation.TYPE_ROTATION_3D)
			out.rotation_track_insert_key(track, time, local.basis.get_rotation_quaternion())


## The world turn of a bone from its rest: a lean forward for the body, the shortest turn onto the
## pose's line for a limb (mirrored for the right side).
func _turn_of(bone: String, pose: Dictionary, b: int) -> Quaternion:
	match bone:
		"hips", "spine", "head":
			return Quaternion(Vector3.RIGHT, deg_to_rad(float(pose[bone])))
	var side := 1.0
	var key := bone
	if bone.ends_with(".L") or bone.ends_with(".R"):
		side = -1.0 if bone.ends_with(".R") else 1.0
		key = bone.substr(0, bone.length() - 2)
	if key == "hand":
		key = "forearm"
	elif key.begins_with("tail"):
		key = "tail"
	if not pose.has(key):
		return Quaternion.IDENTITY
	var want: Vector3 = pose[key]
	want.x *= side
	var rest_dir := _rest_g[b].basis.y.normalized()
	return Quaternion(rest_dir, want.normalized())


func _global_rests() -> Array[Transform3D]:
	var g: Array[Transform3D] = []
	g.resize(_skel.get_bone_count())
	for b in _skel.get_bone_count():
		var parent := _skel.get_bone_parent(b)
		g[b] = _skel.get_bone_rest(b) if parent < 0 else g[parent] * _skel.get_bone_rest(b)
	return g
