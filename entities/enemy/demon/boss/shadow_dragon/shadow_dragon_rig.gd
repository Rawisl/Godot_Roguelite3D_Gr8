class_name ShadowDragonRig
extends RefCounted
## The skeleton of the Shadow Dragon: turns its bones, bends its legs to where its feet stand, folds and spreads its wings
## and lets it down into the ground a bone at a time. Every bone rests unturned, so all turns are about the x, y and z of the dragon: x tips the nose down, y turns
## it to its left, z rolls it.

const SIDES: Array[String] = ["L", "R"]
const FINGERS := 4
## Where the bones of the left wing point while it is folded along the flank: along x (out), y (up), z (ahead).
const FOLDED: Dictionary[String, Vector3] = {
	"Wing": Vector3(0.42, 0.5, -0.95), "WingFore": Vector3(0.35, 0.3, 0.95),
	"Finger1": Vector3(0.4, 0.05, -2.5), "Tip1": Vector3(0.0, -0.3, -2.5), "Finger2": Vector3(0.32, -0.3, -2.4), "Tip2": Vector3(-0.05, -0.55, -2.4),
	"Finger3": Vector3(0.15, -0.65, -2.1), "Tip3": Vector3(-0.1, -0.85, -2.1), "Finger4": Vector3(-0.05, -0.85, -1.6), "Tip4": Vector3(-0.2, -0.85, -1.6),
}
## Its spine from the head to the end of the tail.
const SPINE: Array[String] = ["Head", "Neck4", "Neck3", "Neck2", "Neck1", "Chest", "Body", "Hips", "Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6"]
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


## Moves the joint a limb hangs from by metres: a shoulder blade sliding over the breast.
func slide(bone: String, metres: Vector3) -> void:
	skeleton.set_bone_pose_position(_index[bone], joints[bone] - joints[_above[bone]] + metres)


## Lets every bone of the spine down by its own metres, whatever it hangs on; what hangs on them goes along. Call it once the
## bones are turned.
func let_down(metres: Dictionary[String, float], step_metres: Vector3) -> void:
	for bone: String in ["Body", "Chest", "Neck1", "Neck2", "Neck3", "Neck4", "Head", "Hips", "Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6"]:
		var above := _above[bone]
		if above == "":
			skeleton.set_bone_pose_position(_index[bone], joints[bone] + step_metres + Vector3.DOWN * metres[bone])
			continue
		var further := Vector3.DOWN * (metres[bone] - metres[above])
		skeleton.set_bone_pose_position(_index[bone], joints[bone] - joints[above] + place(above).basis.orthonormalized().inverse() * further)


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
## that the tips drag after the shoulder. sweep: degrees the wing is drawn back.
func spread(side: String, open: float, beats: Vector3, sweep: float) -> void:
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
		var finger := turns[2] * _fold("Finger%d%s" % [i, side], open)
		_rotate("Finger%d%s" % [i, side], fore.inverse() * finger)
		# The end of a finger bends on the way the hand is lagging.
		var tip := Quaternion(Vector3.BACK, deg_to_rad(beats.z - beats.y) * 0.6 * k) * turns[2] * _fold("Tip%d%s" % [i, side], open)
		_rotate("Tip%d%s" % [i, side], finger.inverse() * tip)


func _fold(bone: String, open: float) -> Quaternion:
	return _folds[bone].slerp(Quaternion.IDENTITY, clampf(open, 0.0, 1.0))


func _rotate(bone: String, rotation: Quaternion) -> void:
	skeleton.set_bone_pose_rotation(_index[bone], rotation.normalized())
#endregion
