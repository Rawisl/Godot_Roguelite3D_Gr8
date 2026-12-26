class_name TownNod
extends SkeletonModifier3D
## One quick bow of the head to the commander, then it takes itself away.

const TIME := 0.9
const DEPTH := 0.38

var _time := 0.0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	_time += delta
	var head := skeleton.find_bone(&"head")
	var dip := sin(clampf(_time / TIME, 0.0, 1.0) * PI) * DEPTH
	skeleton.set_bone_pose_rotation(head, skeleton.get_bone_pose_rotation(head) * Quaternion(Vector3.RIGHT, dip))
	if _time >= TIME:
		queue_free()


static func on(person: Townsperson) -> void:
	var skeleton := person.model.get_node(^"Rig_Medium/Skeleton3D") as Skeleton3D
	if skeleton.get_children().any(func(c: Node) -> bool: return c is TownNod):
		return
	skeleton.add_child(TownNod.new())
