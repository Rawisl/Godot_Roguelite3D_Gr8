class_name EnemyLungeStep
extends SkeletonModifier3D
## The light step a melee unit takes as it swings at the commander: on top of the attack clip the
## right leg lifts forward and plants again, the left leg pushes off and the hips dip, while the unit
## slides forward (Enemy.lunge_step_weight, 0 to 1 and back over the step). Every unit shares the
## same rig bone names; a skeleton without them is left alone.

## Degrees the front thigh swings forward and the front knee bends at the top of the step.
@export var front_thigh_deg := 32.0
@export var front_knee_deg := 38.0
## Degrees the back thigh swings back as it pushes off.
@export var back_thigh_deg := 14.0
## Metres the hips sink and degrees the body leans forward at the top of the step.
@export var hips_drop := 0.05
@export var lean_deg := 6.0

const FRONT_THIGH := &"upperleg.r"
const FRONT_SHIN := &"lowerleg.r"
const BACK_THIGH := &"upperleg.l"
const HIPS := &"hips"

var enemy: Enemy
var _ids := {}


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or enemy == null or not is_instance_valid(enemy):
		return
	var w := enemy.lunge_step_weight()
	if w <= 0.0:
		return
	var to_skeleton := skeleton.global_basis.inverse()
	var up := (to_skeleton * Vector3.UP).normalized()
	var forward := (to_skeleton * enemy.global_basis.z).normalized()
	# Turning a bone hanging down about forward x up swings it towards forward.
	var axis := forward.cross(up).normalized()
	if axis.is_zero_approx():
		return
	var hips := _bone(skeleton, HIPS)
	if hips >= 0:
		var pose := skeleton.get_bone_global_pose(hips)
		pose.basis = Basis(axis, deg_to_rad(lean_deg) * w) * pose.basis
		pose.origin -= up * hips_drop * w
		skeleton.set_bone_global_pose(hips, pose)
	_turn(skeleton, _bone(skeleton, FRONT_THIGH), axis, deg_to_rad(front_thigh_deg) * w)
	_turn(skeleton, _bone(skeleton, FRONT_SHIN), axis, -deg_to_rad(front_knee_deg) * w)
	_turn(skeleton, _bone(skeleton, BACK_THIGH), axis, -deg_to_rad(back_thigh_deg) * w)


func _turn(skeleton: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
	if bone < 0:
		return
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(axis, angle) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


func _bone(skeleton: Skeleton3D, bone_name: StringName) -> int:
	var id: int = _ids.get(bone_name, -2)
	if id == -2:
		id = skeleton.find_bone(bone_name)
		_ids[bone_name] = id
	return id
