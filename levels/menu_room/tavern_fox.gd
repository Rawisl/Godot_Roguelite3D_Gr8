class_name TavernFox
extends AllyFigure
## The fox at the quest board of the tavern: it walks and turns as the heroes do, and reaches out with its right paw. Its
## sword stays by the bar.

const MODEL := preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
## Where the elbow bends to, in the skeleton's space.
const ELBOW := Vector3(-1.0, -0.6, -0.4)

var _skeleton: Skeleton3D
## Where the paw goes, in the fox's own space, and how far it is there.
var _paw := Vector3.ZERO
var _reach := 0.0
var _arm: Tween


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


func _ready() -> void:
	super()
	_anim.mixer_applied.connect(_bend_arm)


func stand(at: Transform3D) -> void:
	super(at)
	lower_paw(0.0)


## Stretches the paw to a place in the fox's own space.
func reach_to(place: Vector3, time: float) -> void:
	_move_arm(1.0, place, time)


func lower_paw(time: float) -> void:
	_move_arm(0.0, _paw, time)


## Where the paw is, in the world.
func paw() -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(&"hand.R")).origin


func _move_arm(weight: float, place: Vector3, time: float) -> void:
	if _arm != null:
		_arm.kill()
	if _reach <= 0.0:
		_paw = place
	if time <= 0.0:
		_reach = weight
		_paw = place
		return
	_arm = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_arm.tween_property(self, ^"_reach", weight, time)
	_arm.tween_property(self, ^"_paw", place, time)


## Bends the arm over the animation, so the paw comes as near the place as the arm is long.
func _bend_arm() -> void:
	if _reach <= 0.0:
		return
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
	var turn := Quaternion.IDENTITY.slerp(Quaternion(pose.basis.y.normalized(), way.normalized()), _reach)
	_skeleton.set_bone_global_pose(bone, Transform3D(Basis(turn) * pose.basis, pose.origin))
