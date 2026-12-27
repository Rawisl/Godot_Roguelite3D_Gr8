@abstract
class_name FoxPoseLayer
extends SkeletonModifier3D
## A layer that moves bones of the fox on top of the clip that plays. It turns them around the fox's own axes: x its
## right-to-left, y up, z ahead.

@export var player_path: NodePath = ^"../../../FoxAnimationPlayer"

var _player: AnimationPlayer
var _ids: Dictionary[StringName, int] = {}
## Bone -> turn from the fox's own axes to the axes of the bone's parent.
var _axes: Dictionary[StringName, Quaternion] = {}


## The bones the layer moves.
@abstract func _bones() -> Array[StringName]


func _ready() -> void:
	_player = get_node_or_null(player_path) as AnimationPlayer
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	for bone in _bones():
		var id := skeleton.find_bone(bone)
		_ids[bone] = id
		if id < 0:
			continue
		var parent := skeleton.get_bone_parent(id)
		_axes[bone] = Quaternion.IDENTITY if parent < 0 \
				else skeleton.get_bone_global_rest(parent).basis.get_rotation_quaternion()


## Turns a bone on top of its clip: degrees around the fox's own right, up and front axes.
func _turn(skeleton: Skeleton3D, bone: StringName, degrees: Vector3) -> void:
	var id := _ids[bone]
	if id < 0:
		return
	var axes := _axes[bone]
	var turn := axes.inverse() * Quaternion.from_euler(degrees * (PI / 180.0)) * axes
	skeleton.set_bone_pose_rotation(id, turn * skeleton.get_bone_pose_rotation(id))


## Raises a bone by metres on top of its clip.
func _shift(skeleton: Skeleton3D, bone: StringName, metres: float) -> void:
	var id := _ids[bone]
	if id < 0:
		return
	skeleton.set_bone_pose_position(id, skeleton.get_bone_pose_position(id) + _axes[bone].inverse() * (Vector3.UP * metres))
