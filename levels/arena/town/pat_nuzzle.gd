class_name PatNuzzle
extends SkeletonModifier3D
## A child pushing its head up into the hand, rolling it from side to side. `influence` blends it.

const ROLL := 0.17
const LIFT := 0.1
## Rolls a second.
const RATE := 1.1

var _time := 0.0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	_time += delta
	var head := skeleton.find_bone(&"head")
	var turn := Quaternion.from_euler(Vector3(-LIFT, 0.0, sin(_time * RATE * TAU) * ROLL))
	skeleton.set_bone_pose_rotation(head, skeleton.get_bone_pose_rotation(head) * turn)
