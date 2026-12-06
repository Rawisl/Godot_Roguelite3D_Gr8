class_name FoxHoldShake
extends SkeletonModifier3D
## While the fox holds a pose, its joints sway a little, like breathing, so it never looks frozen:
## its player paused on a held frame (a gathering cast), a clip played out and resting on its last
## frame, or a clip made to be held. It eases in over fade_in and lets go over fade_out as soon as a
## clip moves again. Death and the clips in still_clips stay still.

@export var player_path: NodePath = ^"../../../FoxAnimationPlayer"
## Clips that are a held pose though they play.
@export var held_clips: Array[StringName] = [&"skill/Skill_BladeRain_Point"]
## Clips that rest on their last frame on purpose and must not sway.
@export var still_clips: Array[StringName] = [&"general/Death_A"]
## Most sway of a joint in degrees (times its weight below), and how many sways a second.
@export var amplitude := 1.6
@export var rate := 0.9
@export var fade_in := 0.3
@export var fade_out := 0.12

## Bone -> how much of the sway it gets. The tail swings most, the hand least.
const BONES := {
	&"hips": 0.4, &"spine": 1.0, &"head": 0.8,
	&"upper_arm.L": 0.9, &"forearm.L": 0.6, &"upper_arm.R": 0.7, &"forearm.R": 0.5, &"hand.R": 0.4,
	&"tail.1": 1.4, &"tail.2": 1.8,
}

var _time := 0.0
var _weight := 0.0
var _ids := {}
var _player: AnimationPlayer


func _process(delta: float) -> void:
	_time += delta
	var held := _is_held()
	var fade := fade_in if held else fade_out
	_weight = move_toward(_weight, 1.0 if held else 0.0, delta / maxf(fade, 0.01))
	influence = _weight
	active = _weight > 0.0


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	for bone: StringName in BONES:
		var id: int = _ids.get(bone, -2)
		if id == -2:
			id = skeleton.find_bone(bone)
			_ids[bone] = id
		if id < 0:
			continue
		var a := deg_to_rad(amplitude * float(BONES[bone]))
		var phase := float(id) * 1.7
		var t := _time * rate * TAU
		# Three slow waves at uneven rates per joint, so the joints never sway together.
		var sway := Vector3(sin(t + phase), sin(t * 1.31 + phase * 2.3) * 0.6, sin(t * 0.77 + phase * 0.6) * 0.8) * a
		var turn := Quaternion.from_euler(sway)
		skeleton.set_bone_pose_rotation(id, skeleton.get_bone_pose_rotation(id) * turn)


func _is_held() -> bool:
	if _player == null:
		_player = get_node_or_null(player_path) as AnimationPlayer
		if _player == null:
			return false
	var clip := _player.assigned_animation
	if clip == &"" or still_clips.has(clip):
		return false
	return not _player.is_playing() or held_clips.has(clip)
