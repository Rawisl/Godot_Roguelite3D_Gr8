class_name FoxSwordCarry
extends FoxPoseLayer
## Holds the body and the arms the way the sword in hand is carried (FoxCarry), on top of the fox's run and idle
## clips and of FoxBodySway: a greatsword is dragged along behind with both hands, its tip on the ground and left
## behind in turns like a trailer; with a blade in each hand the fox runs bent forward, both arms out behind it.
## Every other clip (swings, skills, dodges) has the arms to itself.

@export var sway_path: NodePath = ^"../FoxBodySway"
@export var mount_path: NodePath = ^"../hand_R/WeaponMount"
@export var left_mount_path: NodePath = ^"../LeftHand/WeaponMountLeft"
## Seconds it takes to come and to go when the clip changes.
@export var fade_in := 0.16
@export var fade_out := 0.09
## Degrees the arms that are stretched out behind rise and fall with the steps, and share of the tail's swing in
## turns the blades in them take.
@export var arm_beat := 5.0
@export var trailing_share := 0.35

const ROOT := &"root"
const HIPS := &"hips"
const SPINE := &"spine"
const HEAD := &"head"
const UPPER_L := &"upper_arm.L"
const UPPER_R := &"upper_arm.R"
const LOWER_L := &"forearm.L"
const LOWER_R := &"forearm.R"
const HAND_R := &"hand.R"
const LEG_L := &"thigh.L"
const LEG_R := &"thigh.R"
const BONES: Array[StringName] = [ROOT, HIPS, SPINE, HEAD, UPPER_L, UPPER_R, LOWER_L, LOWER_R, HAND_R, LEG_L, LEG_R]
## Metres the fox moves in one frame that are a placement, not a move.
const PLACED_FROM := 1.5

## How the sword in hand is carried, and metres from the grip to the tip of its blade. Set by its owner.
var carry := FoxCarry.new()
var blade_length := 1.0

var _run := 0.0
var _idle := 0.0
## Where the dragged tip is on the ground, in the world.
var _tip := Vector3.INF
var _long_upper := 0.21
var _long_lower := 0.21
var _left_rest := Transform3D.IDENTITY

@onready var _sway := get_node(sway_path) as FoxBodySway
@onready var _mount := get_node(mount_path) as Node3D
@onready var _left_mount := get_node(left_mount_path) as Node3D


func _bones() -> Array[StringName]:
	return BONES


func _ready() -> void:
	super()
	var skeleton := get_skeleton()
	_left_rest = _left_mount.transform
	var places := [UPPER_R, LOWER_R, HAND_R].map(func(bone: StringName) -> Vector3: return skeleton.get_bone_global_rest(_ids[bone]).origin)
	_long_upper = places[0].distance_to(places[1])
	_long_lower = places[1].distance_to(places[2])


func _process(delta: float) -> void:
	if _player == null:
		return
	var clip := _player.assigned_animation
	_run = _faded(_run, _sway.run_clips.has(clip), delta)
	_idle = _faded(_idle, _sway.idle_clips.has(clip), delta)


func _faded(now: float, on: bool, delta: float) -> float:
	return move_toward(now, 1.0 if on else 0.0, delta / maxf(fade_in if on else fade_out, 0.01))


## How much of the carried pose is on, 0 to 1.
func weight() -> float:
	return _run if carry.arms == FoxCarry.Arms.SWEPT_BACK else minf(_run + _idle, 1.0)


## True while the tip of a dragged sword lies on the ground.
func is_dragging() -> bool:
	return carry.arms == FoxCarry.Arms.DRAGGED and weight() > 0.9


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	var on := weight()
	if skeleton == null or _ids.is_empty():
		return
	if carry.arms != FoxCarry.Arms.SWEPT_BACK or on <= 0.0:
		_left_mount.transform = _left_rest
	if on <= 0.0 or carry.arms == FoxCarry.Arms.FREE:
		_tip = Vector3.INF
		return
	_pose_body(skeleton)
	if carry.arms == FoxCarry.Arms.DRAGGED:
		_drag_sword(skeleton, on, delta)
	else:
		_sweep_back(skeleton, on)


func _pose_body(skeleton: Skeleton3D) -> void:
	var hips := carry.run_hips * _run + carry.idle_hips * _idle
	var chest := carry.run_chest * _run + carry.idle_chest * _idle
	_shift(skeleton, ROOT, -carry.crouch * weight())
	_turn(skeleton, HIPS, hips)
	# The legs stay under it, the head looks ahead.
	_turn(skeleton, LEG_L, -hips)
	_turn(skeleton, LEG_R, -hips)
	_turn(skeleton, SPINE, chest)
	_turn(skeleton, HEAD, -(hips + chest) * Vector3(0.85, 0.9, 0.7))


## Both hands on the grip at its right hip; the blade lies behind, from there down to its tip on the ground.
func _drag_sword(skeleton: Skeleton3D, on: float, delta: float) -> void:
	var fox := skeleton.global_transform.orthonormalized()
	# The grip gives a little with every step.
	var beat := cos(_sway.step_angle() * 2.0 - 0.5) * _run
	var hand := carry.grip + Vector3(0.0, -0.018 * beat, 0.0)
	var tip := _trailed_tip(fox, hand, delta)
	var way := (tip - hand).normalized()
	var left := hand - way * carry.hand_gap
	_bend(skeleton, UPPER_R, LOWER_R, hand, Vector3(-1.0, -0.2, -0.7), on)
	_bend(skeleton, UPPER_L, LOWER_L, left, Vector3(0.5, -0.3, 1.0), on)
	_face(skeleton, HAND_R, _held(way, carry.edge) * _mount.transform.basis.orthonormalized().inverse(), on)


## The tip stays where it lies until the grip pulls it along, like a trailer; in the fox's own space.
func _trailed_tip(fox: Transform3D, hand: Vector3, delta: float) -> Vector3:
	var out := sqrt(maxf(blade_length * blade_length - pow(hand.y - carry.tip_height, 2.0), 0.01))
	var angle := carry.behind
	var grip := fox * hand
	if _tip.is_finite() and _tip.distance_to(grip) < blade_length + PLACED_FROM:
		var lies := fox.basis.inverse() * (_tip - grip)
		angle = clampf(rad_to_deg(atan2(-lies.x, -lies.z)), carry.behind_range.x, carry.behind_range.y)
		# Its weight brings it back to where the arms hold it with the least strain.
		angle = lerpf(angle, carry.behind, 1.0 - exp(-1.6 * delta))
	var turn := deg_to_rad(angle)
	var tip := Vector3(hand.x - sin(turn) * out, carry.tip_height, hand.z - cos(turn) * out)
	_tip = fox * tip
	return tip


## Both arms out behind it, the blades in line with them.
func _sweep_back(skeleton: Skeleton3D, on: float) -> void:
	var beat := cos(_sway.step_angle() * 2.0 - 0.9) * arm_beat
	var roll := sin(_sway.step_angle()) * arm_beat * 0.6
	var late := Basis(Vector3.UP, deg_to_rad(_sway.trailing() * trailing_share))
	var mirror := Vector3(-1.0, 1.0, 1.0)
	for left: bool in [true, false]:
		var side := Vector3.ONE if left else mirror
		var lift := Basis(Vector3.RIGHT, deg_to_rad(beat + (roll if left else -roll)))
		var arm := lift * (carry.arm_way * side).normalized()
		var blade := late * lift * (carry.blade_way * side).normalized()
		_aim(skeleton, UPPER_L if left else UPPER_R, arm, on)
		_aim(skeleton, LOWER_L if left else LOWER_R, (arm + blade * 0.35).normalized(), on)
		var held := _held(blade, carry.edge * side)
		if not left:
			_face(skeleton, HAND_R, held * _mount.transform.basis.orthonormalized().inverse(), on)
			continue
		var grown := _left_rest.basis.get_scale()
		var own := _own_turn(_left_mount)
		var forearm := skeleton.get_bone_global_pose(_ids[LOWER_L]).basis.orthonormalized()
		var target := (forearm.inverse() * held * own.inverse()).get_rotation_quaternion()
		var rest := _left_rest.basis.get_rotation_quaternion()
		_left_mount.transform = Transform3D(Basis(rest.slerp(target, on)).scaled_local(grown), _left_rest.origin)


## What the clips turn the left blade by in the hand.
static func _own_turn(mount: Node3D) -> Basis:
	var turn := mount.get_child(0) as Node3D if mount.get_child_count() > 0 else null
	return turn.transform.basis.orthonormalized() if turn != null else Basis.IDENTITY


## How a blade is held that lies along way with its cutting edge towards edge.
static func _held(way: Vector3, edge: Vector3) -> Basis:
	if absf(edge.normalized().dot(way)) > 0.95:
		edge = Vector3.FORWARD
	var face := edge.cross(way).normalized()
	return Basis(way.cross(face).normalized(), way, face)


## Bends an arm so its hand reaches goal, the elbow pushed out along pole.
func _bend(skeleton: Skeleton3D, upper: StringName, lower: StringName, goal: Vector3, pole: Vector3, share: float) -> void:
	var from := skeleton.get_bone_global_pose(_ids[upper]).origin
	var far := clampf(from.distance_to(goal), absf(_long_upper - _long_lower) + 0.01, _long_upper + _long_lower - 0.002)
	var way := (goal - from).normalized()
	var side := (pole - way * pole.dot(way)).normalized()
	var along := (_long_upper * _long_upper - _long_lower * _long_lower + far * far) / (2.0 * far)
	var joint := way * along + side * sqrt(maxf(_long_upper * _long_upper - along * along, 0.0))
	_aim(skeleton, upper, joint, share)
	_aim(skeleton, lower, way * far - joint, share)


## Turns a bone, which lies along its own y, by the shortest way until it points along way.
func _aim(skeleton: Skeleton3D, bone: StringName, way: Vector3, share: float) -> void:
	var had := skeleton.get_bone_global_pose(_ids[bone]).basis.orthonormalized()
	_face(skeleton, bone, Basis(Quaternion(had.y, way.normalized())) * had, share)


## Turns a bone to stand as basis in the fox's own space, by share of the way.
func _face(skeleton: Skeleton3D, bone: StringName, basis: Basis, share: float) -> void:
	var id := _ids[bone]
	var above := skeleton.get_bone_global_pose(skeleton.get_bone_parent(id)).basis.orthonormalized()
	var to := (above.inverse() * basis).get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(id, skeleton.get_bone_pose_rotation(id).slerp(to, share))
