extends SkeletonModifier3D
## Turns a cave boss's chest and head ahead of its feet, on top of whatever clip plays, so it looks
## where it is about to turn instead of coming round in one piece. Works on both bosses' rigs.

## The chest's share of the lead; the head takes the rest on top of it.
const CHEST_SHARE := 0.45

## Radians the upper body leads the feet by, left positive.
var lead := 0.0

var _chest := -1
var _head := -1


func _ready() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	for prefix: String in ["", "B-"]:
		if _chest < 0:
			_chest = skeleton.find_bone(prefix + "chest")
		if _head < 0:
			_head = skeleton.find_bone(prefix + "head")


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or absf(lead) < 0.005:
		return
	var up := (skeleton.global_basis.inverse() * Vector3.UP).normalized()
	_turn(skeleton, _chest, up, lead * CHEST_SHARE)
	_turn(skeleton, _head, up, lead * (1.0 - CHEST_SHARE))


static func _turn(skeleton: Skeleton3D, bone: int, up: Vector3, angle: float) -> void:
	if bone < 0:
		return
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(up, angle) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
