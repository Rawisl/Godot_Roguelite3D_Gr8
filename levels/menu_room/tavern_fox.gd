class_name TavernFox
extends AllyFigure
## The fox by the quest board of the tavern: it stands and turns as the heroes do, without its sword, which leans on the
## bar. as_arm() makes the one its own eyes see: only the right paw, which reaches out.

const MODEL := preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
## Where the elbow bends to, in the skeleton's space.
const ELBOW := Vector3(-1.0, -0.6, -0.4)
## What its own eyes do not see of it.
const UNSEEN: Array[StringName] = [&"head", &"upper_arm.L", &"tail.1", &"thigh.L", &"thigh.R"]

var _skeleton: Skeleton3D
## Where the paw goes, in the fox's own space.
var _paw := Vector3.ZERO
var _arm: Tween
var _only_arm := false


static func create() -> TavernFox:
	var made := TavernFox.new()
	made.name = &"Fox"
	made.walk_clip = &"move/Fox_Walk"
	var model := MODEL.instantiate()
	made.add_child(model)
	made._anim = model.find_child("FoxAnimationPlayer", true, false) as AnimationPlayer
	made._skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	(model.find_child("FoxSword", true, false) as Node3D).hide()
	return made


static func as_arm() -> TavernFox:
	var made := create()
	made.name = &"Arm"
	made._only_arm = true
	return made


func _ready() -> void:
	super()
	_anim.mixer_applied.connect(_bend_arm)


## Moves the paw to a place given in the space of the fox's parent.
func reach_to(place: Vector3, time: float) -> void:
	if _arm != null:
		_arm.kill()
	var there := transform.affine_inverse() * place
	if time <= 0.0:
		_paw = there
		return
	_arm = create_tween().set_trans(Tween.TRANS_SINE)
	_arm.tween_property(self, ^"_paw", there, time)


## Where the paw is, in the world.
func paw_at() -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(&"hand.R")).origin


## Bends the arm over the animation, so the paw comes as near the place as the arm is long.
func _bend_arm() -> void:
	if not _only_arm:
		return
	for bone in UNSEEN:
		_skeleton.set_bone_pose_scale(_skeleton.find_bone(bone), Vector3.ONE * 0.001)
	var upper := _skeleton.find_bone(&"upper_arm.R")
	var lower := _skeleton.find_bone(&"forearm.R")
	var shoulder := _skeleton.get_bone_global_pose(upper).origin
	var elbow := _skeleton.get_bone_global_pose(lower).origin
	var first := shoulder.distance_to(elbow)
	var second := elbow.distance_to(_skeleton.get_bone_global_pose(_skeleton.find_bone(&"hand.R")).origin)
	var way := _skeleton.global_transform.affine_inverse() * to_global(_paw) - shoulder
	var length := clampf(way.length(), 0.01, first + second - 0.001)
	way = way.normalized()
	var along := (first * first - second * second + length * length) / (2.0 * length)
	var out := sqrt(maxf(first * first - along * along, 0.0))
	var bent := way * along + (ELBOW - way * ELBOW.dot(way)).normalized() * out
	_aim(upper, bent)
	_aim(lower, way * length - bent)


func _aim(bone: int, way: Vector3) -> void:
	var pose := _skeleton.get_bone_global_pose(bone)
	var turn := Quaternion(pose.basis.y.normalized(), way.normalized())
	_skeleton.set_bone_global_pose(bone, Transform3D(Basis(turn) * pose.basis, pose.origin))
