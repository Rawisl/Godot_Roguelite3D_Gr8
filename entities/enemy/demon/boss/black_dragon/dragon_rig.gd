class_name DragonRig
extends RefCounted
## The skeleton of the Black Dragon: turns its bones, bends its legs to where its feet stand and folds and spreads its
## wings. Every bone rests unturned, so all turns are about the x, y and z of the dragon: x tips the nose down, y turns
## it to its left, z rolls it.

const SIDES: Array[String] = ["L", "R"]
const FINGERS := 5
## Where the bones of the left wing point while it is folded over the back, half raised: along x (out), y (up), z (ahead).
const FOLDED: Dictionary[String, Vector3] = {
	"Wing": Vector3(0.63, 0.69, -0.64), "WingFore": Vector3(0.7, 1.25, 0.3),
	"Finger1": Vector3(1.7, -0.35, -0.5), "Tip1": Vector3(1.6, -1.1, -0.7), "Finger2": Vector3(1.65, -1.2, -0.8), "Tip2": Vector3(1.4, -2.2, -1.0),
	"Finger3": Vector3(1.1, -2.1, -1.0), "Tip3": Vector3(0.8, -2.9, -1.2), "Finger4": Vector3(0.2, -2.5, -1.2), "Tip4": Vector3(-0.1, -3.1, -1.5),
	"Finger5": Vector3(-0.6, -2.3, -1.2), "Tip5": Vector3(-0.8, -2.8, -1.5),
}
## Share of a leg's whole length it is stretched to at most.
const LONGEST := 0.995

var skeleton: Skeleton3D
## Joint of each bone in the space of the dragon, at rest.
var joints: Dictionary[String, Vector3] = {}

var _index: Dictionary[String, int] = {}
var _above: Dictionary[String, String] = {}
var _folds: Dictionary[String, Quaternion] = {}


func _init(of: Skeleton3D) -> void:
	skeleton = of
	for i in of.get_bone_count():
		var bone := of.get_bone_name(i)
		_index[bone] = i
		joints[bone] = of.get_bone_global_rest(i).origin
		var above := of.get_bone_parent(i)
		_above[bone] = of.get_bone_name(above) if above >= 0 else ""
	for side in SIDES:
		_folds["Wing" + side] = _fold_of("Wing", side, joints["WingFore" + side] - joints["Wing" + side])
		_folds["WingFore" + side] = _fold_of("WingFore", side, joints["WingHand" + side] - joints["WingFore" + side])
		for i in range(1, FINGERS + 1):
			var way := joints["Tip%d%s" % [i, side]] - joints["Finger%d%s" % [i, side]]
			_folds["Finger%d%s" % [i, side]] = _fold_of("Finger%d" % i, side, way)
			# A finger runs on past its knuckle nearly the way it came.
			_folds["Tip%d%s" % [i, side]] = _fold_of("Tip%d" % i, side, way)


static func _fold_of(bone: String, side: String, open: Vector3) -> Quaternion:
	var way := FOLDED[bone]
	if side == "R":
		way.x = -way.x
	return Quaternion(open.normalized(), way.normalized())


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


## Where a bone is now, in the space of the dragon.
func place(bone: String) -> Transform3D:
	return skeleton.get_bone_global_pose(_index[bone])


func _stand(bone: String, facing: Basis) -> void:
	var above := place(_above[bone]).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(_index[bone], (above.inverse() * facing).get_rotation_quaternion())


#region Legs
## Bends a front leg so that its wrist is at a point and its paw stands as told, the elbow behind.
func reach(side: String, wrist: Vector3, paw: Basis) -> void:
	_bend("Arm" + side, "Fore" + side, "Hand" + side, wrist, Vector3(0.25 if side == "L" else -0.25, 0.0, -1.0))
	_stand("Hand" + side, paw)


## Bends a hind leg so that its ankle is at a point: the knee ahead, the hock behind. rise tips the foot up on its toes, in degrees.
func step(side: String, ankle: Vector3, foot: Basis, rise: float) -> void:
	var up := joints["Hock" + side] - joints["Foot" + side]
	var hock := ankle + (foot * up).rotated(foot.x.normalized(), deg_to_rad(rise))
	_bend("Leg" + side, "Shin" + side, "Hock" + side, hock, Vector3(0.3 if side == "L" else -0.3, 0.0, 1.0))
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
## open: 0 folded over the back to 1 spread. beats: degrees the arm, the forearm and the hand are raised, each its own so
## that the tips drag after the shoulder. sweep: degrees the wing is drawn back. ruffle: radians and degrees of a ripple that
## runs through the fingers, so that the skin between them is never still.
func spread(side: String, open: float, beats: Vector3, sweep: float, ruffle: Vector2 = Vector2.ZERO) -> void:
	var k := 1.0 if side == "L" else -1.0
	var back := Quaternion(Vector3.UP, deg_to_rad(sweep) * k)
	var turns: Array[Quaternion] = []
	for beat: float in [beats.x, beats.y, beats.z]:
		turns.append(back * Quaternion(Vector3.BACK, deg_to_rad(beat) * k))
	var arm := turns[0] * _fold("Wing" + side, open)
	var fore := turns[1] * _fold("WingFore" + side, open)
	_rotate("Wing" + side, arm)
	_rotate("WingFore" + side, arm.inverse() * fore)
	_rotate("WingHand" + side, Quaternion.IDENTITY)
	for i in range(1, FINGERS + 1):
		var ripple := sin(ruffle.x - i * 0.9) * ruffle.y
		var finger := Quaternion(Vector3.BACK, deg_to_rad(ripple) * k) * turns[2] * _fold("Finger%d%s" % [i, side], open)
		_rotate("Finger%d%s" % [i, side], fore.inverse() * finger)
		# The end of a finger bends on the way the hand is lagging.
		var tip := Quaternion(Vector3.BACK, deg_to_rad((beats.z - beats.y) * 0.6 + ripple * 1.6) * k) * turns[2] * _fold("Tip%d%s" % [i, side], open)
		_rotate("Tip%d%s" % [i, side], finger.inverse() * tip)


func _fold(bone: String, open: float) -> Quaternion:
	return _folds[bone].slerp(Quaternion.IDENTITY, clampf(open, 0.0, 1.0))


func _rotate(bone: String, rotation: Quaternion) -> void:
	skeleton.set_bone_pose_rotation(_index[bone], rotation.normalized())
#endregion
