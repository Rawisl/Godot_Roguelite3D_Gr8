class_name PatReach
extends SkeletonModifier3D
## Reaches the fox's left paw to a point in the world, over whatever clip is playing, and dips its
## head toward it. `influence` blends the reach in and out.

## The paw's length past the elbow: the rig has no left hand bone.
const PAW := 0.2
const HEAD_DIP := 0.12
const HEAD_TURN := 0.16

## Where the paw goes, in world space.
var target := Vector3.ZERO


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	var upper := skeleton.find_bone(&"upper_arm.L")
	var fore := skeleton.find_bone(&"forearm.L")
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var reach := skeleton.global_transform.affine_inverse() * target - shoulder
	var first := skeleton.get_bone_global_pose(fore).origin.distance_to(shoulder)
	var length := clampf(reach.length(), absf(first - PAW) + 0.001, first + PAW - 0.001)
	var toward := reach.normalized()
	# Two bones and a distance fix the elbow up to a swivel; it sits out and a little down.
	var along := (first * first - PAW * PAW + length * length) / (2.0 * length)
	var out := sqrt(maxf(first * first - along * along, 0.0))
	var elbow := shoulder + toward * along + Vector3(1.0, -0.6, -0.2).slide(toward).normalized() * out
	_aim(skeleton, upper, elbow)
	_aim(skeleton, fore, shoulder + toward * length)

	var head := skeleton.find_bone(&"head")
	var pose := skeleton.get_bone_global_pose(head)
	pose.basis = Basis(Vector3.UP, HEAD_TURN) * Basis(Vector3.RIGHT, HEAD_DIP) * pose.basis
	skeleton.set_bone_global_pose(head, pose)


## Turns a bone about its joint so that its length points at `at`, in skeleton space.
func _aim(skeleton: Skeleton3D, bone: int, at: Vector3) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	var turn := Quaternion(pose.basis.y.normalized(), (at - pose.origin).normalized())
	pose.basis = Basis(turn) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
