extends Node3D
## A staff that stands as its bearer's chest does, wherever the hand holding it goes: upright while he
## walks and casts, down with him when he falls. The hand still tips it a little.

const HAND_SHARE := 0.18

var skeleton: Skeleton3D
## The staff's axes against the chest's.
var turn := Basis()
var _chest := -1


func _ready() -> void:
	_chest = skeleton.find_bone("chest")
	_process(0.0)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var hand := (get_parent() as Node3D).global_transform
	# The clip he comes out of the ground with starts with every bone at no size: nothing to hold on to yet.
	if is_zero_approx(hand.basis.determinant()):
		return
	var chest := (skeleton.global_transform * skeleton.get_bone_global_pose(_chest)).basis.orthonormalized()
	var stand := (chest * turn).get_rotation_quaternion().slerp(hand.basis.get_rotation_quaternion(), HAND_SHARE)
	global_transform = Transform3D(Basis(stand).scaled(hand.basis.get_scale()), hand.origin)
