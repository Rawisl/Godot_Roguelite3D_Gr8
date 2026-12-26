extends Node
## Builds the clips of the fox when a boss has hold of it, on the skeleton of its game model: hung in chains, held in a
## fist, and thrown to the ground and up again. Run make_fox_caught.tscn headless; it writes LIBRARY and quits.
## A pose is degrees a bone is turned by from how it stands in Idle, about the axes of the model (x to its left, y up, z
## ahead), its children going along.

const MODEL := "res://contents/assets/characters/fox_commander/fox_commander_model.tscn"
const LIBRARY := "res://contents/assets/characters/fox_commander/animations/fox_caught.res"
const IDLE := &"general/Idle_A"
const RIG := "Fox_Rig/Skeleton3D"
const STEP := 1.0 / 30.0

## [second, pose, metres the hips are moved], eased from one to the next.
var hang := [
	[0.0, {"spine": Vector3(-10, 0, 4), "head": Vector3(34, 8, -8), "upper_arm.L": Vector3(-14, 0, 112), "forearm.L": Vector3(0, 0, 12),
		"upper_arm.R": Vector3(-14, 0, -112), "forearm.R": Vector3(0, 0, -12), "thigh.L": Vector3(14, 0, 6), "shin.L": Vector3(20, 0, 0),
		"thigh.R": Vector3(-8, 0, -4), "shin.R": Vector3(30, 0, 0), "foot.L": Vector3(34, 0, 0), "foot.R": Vector3(34, 0, 0), "tail.1": Vector3(-34, 0, 0)}, Vector3.ZERO],
	[0.7, {"spine": Vector3(-4, 0, -5), "head": Vector3(26, -10, 8), "upper_arm.L": Vector3(-14, 0, 118), "forearm.L": Vector3(0, 0, 4),
		"upper_arm.R": Vector3(-14, 0, -106), "forearm.R": Vector3(0, 0, -18), "thigh.L": Vector3(-8, 0, 4), "shin.L": Vector3(34, 0, 0),
		"thigh.R": Vector3(16, 0, -6), "shin.R": Vector3(16, 0, 0), "foot.L": Vector3(34, 0, 0), "foot.R": Vector3(34, 0, 0), "tail.1": Vector3(-40, 8, 0)}, Vector3.ZERO],
]
var held := [
	[0.0, {"spine": Vector3(-14, 10, 0), "head": Vector3(-24, 12, 0), "upper_arm.L": Vector3(-66, 0, 24), "forearm.L": Vector3(-50, 0, 0),
		"upper_arm.R": Vector3(-52, 0, -34), "forearm.R": Vector3(-64, 0, 0), "thigh.L": Vector3(-46, 0, 8), "shin.L": Vector3(48, 0, 0),
		"thigh.R": Vector3(20, 0, -8), "shin.R": Vector3(34, 0, 0), "foot.L": Vector3(20, 0, 0), "foot.R": Vector3(30, 0, 0), "tail.1": Vector3(-20, 18, 0)}, Vector3.ZERO],
	[0.22, {"spine": Vector3(-20, -8, 0), "head": Vector3(-30, -14, 0), "upper_arm.L": Vector3(-50, 0, 36), "forearm.L": Vector3(-66, 0, 0),
		"upper_arm.R": Vector3(-68, 0, -22), "forearm.R": Vector3(-48, 0, 0), "thigh.L": Vector3(22, 0, 8), "shin.L": Vector3(30, 0, 0),
		"thigh.R": Vector3(-48, 0, -8), "shin.R": Vector3(50, 0, 0), "foot.L": Vector3(30, 0, 0), "foot.R": Vector3(20, 0, 0), "tail.1": Vector3(-26, -18, 0)}, Vector3.ZERO],
]
const FLAT := {"spine": Vector3(-6, 0, 0), "head": Vector3(8, 34, 0), "upper_arm.L": Vector3(0, 0, 70), "forearm.L": Vector3(0, 0, 24),
	"upper_arm.R": Vector3(0, 0, -86), "forearm.R": Vector3(0, 0, 20), "thigh.L": Vector3(-26, 0, 14), "shin.L": Vector3(46, 0, 0),
	"thigh.R": Vector3(-4, 0, -14), "shin.R": Vector3(10, 0, 0), "foot.L": Vector3(20, 0, 0), "foot.R": Vector3(24, 0, 0), "tail.1": Vector3(40, 30, 0), "hips": Vector3(-88, 0, 0)}
## Struck through the air, over on its back, up on its knee, on its feet.
var fall := [
	[0.0, {"hips": Vector3(-30, 0, 0), "spine": Vector3(26, 0, 0), "head": Vector3(24, 0, 0), "upper_arm.L": Vector3(-84, 0, 26), "forearm.L": Vector3(-14, 0, 0),
		"upper_arm.R": Vector3(-84, 0, -26), "forearm.R": Vector3(-14, 0, 0), "thigh.L": Vector3(-64, 0, 8), "shin.L": Vector3(20, 0, 0),
		"thigh.R": Vector3(-52, 0, -8), "shin.R": Vector3(14, 0, 0), "tail.1": Vector3(-10, 0, 0)}, Vector3(0, 0.05, 0)],
	[0.55, {"hips": Vector3(-76, 0, 0), "spine": Vector3(18, 0, 0), "head": Vector3(22, 0, 0), "upper_arm.L": Vector3(-60, 0, 60), "forearm.L": Vector3(-20, 0, 0),
		"upper_arm.R": Vector3(-60, 0, -60), "forearm.R": Vector3(-20, 0, 0), "thigh.L": Vector3(-56, 0, 12), "shin.L": Vector3(34, 0, 0),
		"thigh.R": Vector3(-40, 0, -12), "shin.R": Vector3(24, 0, 0), "tail.1": Vector3(20, 0, 0)}, Vector3(0, 0.0, 0)],
	[0.64, FLAT, Vector3(0, 0.12, 0)],
	[0.76, FLAT, Vector3(0, 0.26, 0)],
	[0.88, FLAT, Vector3(0, 0.12, 0)],
	[1.45, FLAT, Vector3(0, 0.12, 0)],
	[1.85, {"hips": Vector3(24, 0, 0), "spine": Vector3(22, 0, 0), "head": Vector3(-20, 0, 0), "upper_arm.L": Vector3(-30, 0, 8), "forearm.L": Vector3(-20, 0, 0),
		"upper_arm.R": Vector3(-40, 0, -8), "forearm.R": Vector3(-10, 0, 0), "thigh.L": Vector3(-86, 0, 6), "shin.L": Vector3(84, 0, 0),
		"thigh.R": Vector3(-6, 0, -6), "shin.R": Vector3(84, 0, 0), "tail.1": Vector3(-20, 0, 0)}, Vector3(0, -0.12, 0)],
	[2.25, {}, Vector3.ZERO],
]

var _skeleton: Skeleton3D
var _locals: Dictionary[int, Quaternion] = {}
var _globals: Dictionary[int, Quaternion] = {}
var _places: Dictionary[int, Vector3] = {}


func _ready() -> void:
	var fox := (load(MODEL) as PackedScene).instantiate()
	add_child(fox)
	var player := fox.find_child("FoxAnimationPlayer", true, false) as AnimationPlayer
	_skeleton = fox.find_child("Skeleton3D", true, false) as Skeleton3D
	player.play(IDLE)
	player.seek(0.0, true)
	player.pause()
	# Axes of the model, whatever way the rig is turned in it.
	var rig := (_skeleton.global_transform.basis).get_rotation_quaternion()
	for bone in _skeleton.get_bone_count():
		_locals[bone] = _skeleton.get_bone_pose_rotation(bone)
		_places[bone] = _skeleton.get_bone_pose_position(bone)
		_globals[bone] = (rig * _skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()).normalized()
	var library := AnimationLibrary.new()
	library.add_animation(&"Hang", _clip(hang, true, rig))
	library.add_animation(&"Held", _clip(held, true, rig))
	library.add_animation(&"Fall", _clip(fall, false, rig))
	print("fox_caught saved: ", ResourceSaver.save(library, LIBRARY))
	get_tree().quit()


func _clip(keys: Array, loops: bool, rig: Quaternion) -> Animation:
	if loops:
		var again: Array = keys[0].duplicate()
		again[0] = keys[-1][0] * 2.0
		keys = keys + [again]
	var clip := Animation.new()
	clip.length = keys[-1][0]
	clip.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	var tracks: Dictionary[int, int] = {}
	for bone in _skeleton.get_bone_count():
		tracks[bone] = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(tracks[bone], "%s:%s" % [RIG, _skeleton.get_bone_name(bone)])
	var hips := _skeleton.find_bone("hips")
	var moved := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(moved, "%s:hips" % RIG)
	var parent := _skeleton.get_bone_parent(hips)
	var frames := ceili(clip.length / STEP)
	for f in frames + 1:
		var t := minf(f * STEP, clip.length)
		var pose := _pose_at(keys, t)
		var turned: Dictionary[int, Quaternion] = {}
		for bone in _skeleton.get_bone_count():
			var up := _skeleton.get_bone_parent(bone)
			var carried := turned[up] if up >= 0 else Quaternion.IDENTITY
			turned[bone] = carried * (pose[0].get(_skeleton.get_bone_name(bone), Quaternion.IDENTITY) as Quaternion)
			var whole := turned[bone] * _globals[bone]
			var above := turned[up] * _globals[up] if up >= 0 else rig
			clip.rotation_track_insert_key(tracks[bone], t, (above.inverse() * whole).normalized())
		var to_parent := (_globals[parent] if parent >= 0 else rig).inverse()
		clip.position_track_insert_key(moved, t, _places[hips] + to_parent * (pose[1] as Vector3))
	return clip


## [bone name -> turn, move of the hips] at a time.
func _pose_at(keys: Array, t: float) -> Array:
	var i := 0
	while i < keys.size() - 2 and t >= keys[i + 1][0]:
		i += 1
	var share := smoothstep(0.0, 1.0, clampf((t - keys[i][0]) / maxf(keys[i + 1][0] - keys[i][0], 0.001), 0.0, 1.0))
	var turns: Dictionary[String, Quaternion] = {}
	for bone: String in (keys[i][1] as Dictionary).keys() + (keys[i + 1][1] as Dictionary).keys():
		turns[bone] = _turn(keys[i][1].get(bone, Vector3.ZERO)).slerp(_turn(keys[i + 1][1].get(bone, Vector3.ZERO)), share)
	return [turns, (keys[i][2] as Vector3).lerp(keys[i + 1][2], share)]


static func _turn(degrees: Vector3) -> Quaternion:
	return Quaternion.from_euler(degrees * (PI / 180.0))
