class_name DragonRig
extends RefCounted
## The skeleton of a dragon: turns its bones, bends its legs to where its feet stand and folds and spreads its wings. Every
## bone rests unturned, so all turns are about the x, y and z of the dragon: x tips the nose down, y turns it to its left,
## z rolls it. Each dragon has a rig of its own that tells how its wings fold and adds what only it can do.

const SIDES: Array[String] = ["L", "R"]
## Share of a leg's whole length it is stretched to at most.
const LONGEST := 0.995

var skeleton: Skeleton3D
## Joint of each bone in the space of the dragon, at rest.
var joints: Dictionary[String, Vector3] = {}

var _index: Dictionary[String, int] = {}
var _above: Dictionary[String, String] = {}
var _fingers := 0
var _folds: Dictionary[String, Quaternion] = {}
## Which way the elbow and the knee of a left leg point.
var _elbow := Vector3(0.25, 0.0, -1.0)
var _knee := Vector3(0.3, 0.0, 1.0)
## A wing opens past spread by as much as this is above 1.
var _most_open := 1.0


## folded: where the bones of the left wing point while it is folded, along x (out), y (up), z (ahead). Empty for a dragon
## that moves its wings in a way of its own.
func _init(of: Skeleton3D, fingers: int, folded: Dictionary[String, Vector3] = {}) -> void:
	skeleton = of
	_fingers = fingers
	for i in of.get_bone_count():
		var bone := of.get_bone_name(i)
		_index[bone] = i
		joints[bone] = of.get_bone_global_rest(i).origin
		var above := of.get_bone_parent(i)
		_above[bone] = of.get_bone_name(above) if above >= 0 else ""
	if not folded.is_empty():
		for side in SIDES:
			_fold_wing(side, folded)


func _fold_wing(side: String, folded: Dictionary[String, Vector3]) -> void:
	_folds["Wing" + side] = _fold_of(folded["Wing"], side, joints["WingFore" + side] - joints["Wing" + side])
	_folds["WingFore" + side] = _fold_of(folded["WingFore"], side, joints["WingHand" + side] - joints["WingFore" + side])
	for i in range(1, _fingers + 1):
		var way := joints["Tip%d%s" % [i, side]] - joints["Finger%d%s" % [i, side]]
		_folds["Finger%d%s" % [i, side]] = _fold_of(folded["Finger%d" % i], side, way)
		# A finger runs on past its knuckle nearly the way it came.
		_folds["Tip%d%s" % [i, side]] = _fold_of(folded["Tip%d" % i], side, way)


static func _fold_of(way: Vector3, side: String, open: Vector3) -> Quaternion:
	return Quaternion(open.normalized(), _on(side, way).normalized())


## A vector of the left side, mirrored for the right.
static func _on(side: String, of_left: Vector3) -> Vector3:
	return of_left if side == "L" else Vector3(-of_left.x, of_left.y, of_left.z)


func has(bone: String) -> bool:
	return _index.has(bone)


## Turns a bone by degrees against the one it hangs on.
func turn(bone: String, degrees: Vector3) -> void:
	skeleton.set_bone_pose_rotation(_index[bone], Quaternion.from_euler(degrees * (PI / 180.0)))


func swell(bone: String, size: Vector3) -> void:
	skeleton.set_bone_pose_scale(_index[bone], size)


## Moves the whole body by metres from where it rests, its feet stay behind.
func shift(metres: Vector3) -> void:
	skeleton.set_bone_pose_position(_index["Body"], joints["Body"] + metres)


## Moves a bone by metres from where it rests on the one above.
func slide(bone: String, metres: Vector3) -> void:
	skeleton.set_bone_pose_position(_index[bone], joints[bone] - joints[_above[bone]] + metres)


## Where a bone is now, in the space of the dragon.
func place(bone: String) -> Transform3D:
	return skeleton.get_bone_global_pose(_index[bone])


func _stand(bone: String, facing: Basis) -> void:
	var above := place(_above[bone]).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(_index[bone], (above.inverse() * facing).get_rotation_quaternion())


func _rotate(bone: String, rotation: Quaternion) -> void:
	skeleton.set_bone_pose_rotation(_index[bone], rotation.normalized())


#region Legs
## Bends a front leg so that its wrist is at a point and its paw stands as told, the elbow behind. about is the way the body
## faces.
func reach(side: String, wrist: Vector3, paw: Basis, about: Basis = Basis.IDENTITY) -> void:
	_bend("Arm" + side, "Fore" + side, "Hand" + side, wrist, about * _on(side, _elbow))
	_stand("Hand" + side, paw)


## Bends a hind leg so that its ankle is at a point: the knee ahead, the hock behind. rise tips the foot up on its toes, in degrees.
func step(side: String, ankle: Vector3, foot: Basis, rise: float, about: Basis = Basis.IDENTITY) -> void:
	var up := joints["Hock" + side] - joints["Foot" + side]
	var hock := ankle + (foot * up).rotated(foot.x.normalized(), deg_to_rad(rise))
	_bend("Leg" + side, "Shin" + side, "Hock" + side, hock, about * _on(side, _knee))
	_stand("Hock" + side, Basis(Quaternion((-up).normalized(), (ankle - place("Hock" + side).origin).normalized())))
	_stand("Foot" + side, foot)


## Two bones from where the first hangs to a goal, the joint between them pushed toward hint.
func _bend(upper: String, lower: String, end: String, goal: Vector3, hint: Vector3) -> void:
	var from := place(upper).origin
	var rest_upper := joints[lower] - joints[upper]
	var rest_lower := joints[end] - joints[lower]
	var long := rest_upper.length()
	var short := rest_lower.length()
	var way := goal - from
	var far := clampf(way.length(), absf(long - short) + 0.05, (long + short) * LONGEST)
	way = way.normalized()
	var aside := (hint - way * hint.dot(way)).normalized()
	var along := (long * long + far * far - short * short) / (2.0 * far)
	var joint := way * along + aside * sqrt(maxf(long * long - along * along, 0.0))
	_stand(upper, Basis(Quaternion(rest_upper.normalized(), joint.normalized())))
	_stand(lower, Basis(Quaternion(rest_lower.normalized(), (way * far - joint).normalized())))
#endregion


#region Wings
## open: how far the arm, the forearm and the fingers are spread, 0 folded to 1. beats: degrees each of them is raised, each
## its own so that the tips drag after the shoulder. sweep: degrees the wing is drawn back. ruffle: radians and degrees of a
## ripple that runs through the fingers, so that the skin between them is never still.
func _spread(side: String, open: Vector3, beats: Vector3, sweep: float, ruffle: Vector2 = Vector2.ZERO) -> void:
	var k := 1.0 if side == "L" else -1.0
	var back := Quaternion(Vector3.UP, deg_to_rad(sweep) * k)
	var turns: Array[Quaternion] = []
	for beat: float in [beats.x, beats.y, beats.z]:
		turns.append(back * Quaternion(Vector3.BACK, deg_to_rad(beat) * k))
	var arm := turns[0] * _fold("Wing" + side, open.x)
	var fore := turns[1] * _fold("WingFore" + side, open.y)
	_rotate("Wing" + side, arm)
	_rotate("WingFore" + side, arm.inverse() * fore)
	_rotate("WingHand" + side, Quaternion.IDENTITY)
	for i in range(1, _fingers + 1):
		var ripple := sin(ruffle.x - i * 0.9) * ruffle.y
		var finger := Quaternion(Vector3.BACK, deg_to_rad(ripple) * k) * turns[2] * _fold("Finger%d%s" % [i, side], open.z)
		_rotate("Finger%d%s" % [i, side], fore.inverse() * finger)
		# The end of a finger bends on the way the hand is lagging.
		var tip := Quaternion(Vector3.BACK, deg_to_rad((beats.z - beats.y) * 0.6 + ripple * 1.6) * k) * turns[2] * _fold("Tip%d%s" % [i, side], open.z)
		_rotate("Tip%d%s" % [i, side], finger.inverse() * tip)


func _fold(bone: String, open: float) -> Quaternion:
	return _folds[bone].slerp(Quaternion.IDENTITY, clampf(open, 0.0, _most_open))
#endregion
