class_name TavernBody
extends RefCounted
## Somebody in the co-op tavern whose bones are set by hand: a clip gives the pose to start from and the calls below
## bend it. Directions and places are in the body's own frame, before its scale: +z ahead, +x to its left.

## The left arm has no hand bone: that is how long its lower half counts.
const FOREARM := 0.23

var node: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var size := 1.0
var _still: Array[Quaternion] = []
var _into := Transform3D.IDENTITY


func _init(p_node: Node3D, p_player: AnimationPlayer, p_size: float) -> void:
	node = p_node
	player = p_player
	size = p_size
	skeleton = node.find_child("Skeleton3D", true, false) as Skeleton3D
	# What sways a commander in a fight would bend these poses once more.
	for modifier in skeleton.find_children("*", "SkeletonModifier3D", true, false):
		(modifier as SkeletonModifier3D).active = false
	if player != null:
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_into = (node.global_transform.affine_inverse() * skeleton.global_transform).affine_inverse()


func place(at: Vector3, turned: Basis) -> void:
	node.global_transform = Transform3D(turned.orthonormalized().scaled(Vector3.ONE * size), at)


func play(clip: StringName, blend := 0.0, speed := 1.0, from := 0.0) -> void:
	player.play(clip, blend, speed)
	if from > 0.0:
		player.seek(from, true)


## The clip goes on. Its root stays where it is at rest: the way there is the node's. A bone the clip does not move
## starts from rest, or what bent it in the last frame would add up.
func advance(delta: float) -> void:
	skeleton.reset_bone_poses()
	player.advance(delta)
	skeleton.set_bone_pose_position(0, skeleton.get_bone_rest(0).origin)


## Keeps the pose of now, for hold() and settle().
func keep() -> void:
	_still.clear()
	for bone in skeleton.get_bone_count():
		_still.append(skeleton.get_bone_pose_rotation(bone))


func hold() -> void:
	for bone in _still.size():
		skeleton.set_bone_pose_rotation(bone, _still[bone])


## Between the kept pose (0) and the one it has now (1).
func settle(weight: float) -> void:
	if weight >= 1.0:
		return
	for bone in _still.size():
		skeleton.set_bone_pose_rotation(bone, _still[bone].slerp(skeleton.get_bone_pose_rotation(bone), weight))


func spot(bone: StringName) -> Vector3:
	return _into.affine_inverse() * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func way(from: StringName, to: StringName) -> Vector3:
	return (spot(to) - spot(from)).normalized()


## Points a bone that way.
func aim(bone: StringName, direction: Vector3) -> void:
	var index := skeleton.find_bone(bone)
	var pose := skeleton.get_bone_global_pose(index)
	var to := (_into.basis * direction).normalized()
	skeleton.set_bone_global_pose(index, Transform3D(Basis(Quaternion(pose.basis.y.normalized(), to)) * pose.basis, pose.origin))


func turn(bone: StringName, axis: Vector3, degrees: float) -> void:
	if degrees == 0.0:
		return
	var index := skeleton.find_bone(bone)
	var pose := skeleton.get_bone_global_pose(index)
	skeleton.set_bone_global_pose(index, Transform3D(Basis((_into.basis * axis).normalized(), deg_to_rad(degrees)) * pose.basis, pose.origin))


func right_hand(target: Vector3, elbow: Vector3) -> void:
	_reach(&"upper_arm.R", &"forearm.R", target, elbow, spot(&"forearm.R").distance_to(spot(&"hand.R")))


func left_hand(target: Vector3, elbow: Vector3) -> void:
	var has_hand := skeleton.find_bone(&"hand.L") >= 0
	_reach(&"upper_arm.L", &"forearm.L", target, elbow, spot(&"forearm.L").distance_to(spot(&"hand.L")) if has_hand else FOREARM)


## Where the left hand is.
func left_palm() -> Vector3:
	return spot(&"forearm.L") + (spot(&"forearm.L") - spot(&"upper_arm.L")) * 0.9


func right_leg(thigh: Vector3, shin: Vector3) -> void:
	aim(&"thigh.R", thigh)
	aim(&"shin.R", shin)


func left_leg(thigh: Vector3, shin: Vector3) -> void:
	aim(&"thigh.L", thigh)
	aim(&"shin.L", shin)


func _reach(upper: StringName, lower: StringName, target: Vector3, elbow_side: Vector3, lower_length: float) -> void:
	var shoulder := spot(upper)
	var upper_length := shoulder.distance_to(spot(lower))
	var far := clampf(shoulder.distance_to(target), 0.05, upper_length + lower_length - 0.001)
	var toward := (target - shoulder).normalized()
	var along := (upper_length * upper_length - lower_length * lower_length + far * far) / (2.0 * far)
	var out := sqrt(maxf(upper_length * upper_length - along * along, 0.0))
	var elbow := shoulder + toward * along + (elbow_side - toward * elbow_side.dot(toward)).normalized() * out
	aim(upper, elbow - shoulder)
	aim(lower, shoulder + toward * far - elbow)
