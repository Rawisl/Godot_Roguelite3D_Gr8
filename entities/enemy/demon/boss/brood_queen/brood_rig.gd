class_name BroodRig
extends RefCounted
## The skeleton of the Brood Queen: turns its bones, bends its legs to where its feet stand, raises, sweeps and gathers
## its wings, and opens the nest. Every bone rests unturned, so all turns are about the x, y and z of the dragon: x tips
## the nose down, y turns it to its left, z rolls it. Made by brood_queen_rig.py.

const SIDES: Array[String] = ["L", "R"]
const FINGERS := 4
const PLATES: Array[String] = ["Plate1L", "Plate2L", "Plate3L", "Plate1R", "Plate2R", "Plate3R", "PlateF", "PlateB"]
const EGGS := 7
## Middle of the nest in the space of the dragon.
const NEST := Vector3(0.0, 2.7, -0.8)
## Share of a leg's whole length it is stretched to at most.
const LONGEST := 0.995

var skeleton: Skeleton3D
## Joint of each bone in the space of the dragon, at rest.
var joints: Dictionary[String, Vector3] = {}

var _index: Dictionary[String, int] = {}
var _above: Dictionary[String, String] = {}
## What each finger turns by to lie along the first one.
var _gathers: Dictionary[String, Quaternion] = {}
## The way a plate of the nest leans as it opens: the axis it turns round.
var _hinges: Dictionary[String, Vector3] = {}


func _init(of: Skeleton3D) -> void:
	skeleton = of
	for i in of.get_bone_count():
		var bone := of.get_bone_name(i)
		_index[bone] = i
		joints[bone] = of.get_bone_global_rest(i).origin
		var above := of.get_bone_parent(i)
		_above[bone] = of.get_bone_name(above) if above >= 0 else ""
	for side in SIDES:
		var first := (joints["Tip1" + side] - joints["Finger1" + side]).normalized()
		for i in range(1, FINGERS + 1):
			var own := (joints["Tip%d%s" % [i, side]] - joints["Finger%d%s" % [i, side]]).normalized()
			_gathers["%d%s" % [i, side]] = Quaternion(own, first)
	for plate in PLATES:
		var out := (joints[plate] - NEST) * Vector3(1.0, 0.0, 1.0)
		_hinges[plate] = Vector3.UP.cross(out.normalized())


## Turns a bone by degrees against the one it hangs on.
func turn(bone: String, degrees: Vector3) -> void:
	skeleton.set_bone_pose_rotation(_index[bone], Quaternion.from_euler(degrees * (PI / 180.0)))


func swell(bone: String, size: Vector3) -> void:
	skeleton.set_bone_pose_scale(_index[bone], size)


## Moves the whole body by metres from where it rests, its feet stay behind.
func shift(metres: Vector3) -> void:
	skeleton.set_bone_pose_position(_index["Body"], joints["Body"] + metres)


## Moves a bone by metres from where it rests on the one above.
func raise(bone: String, metres: Vector3) -> void:
	skeleton.set_bone_pose_position(_index[bone], joints[bone] - joints[_above[bone]] + metres)


## Where a bone is now, in the space of the dragon.
func place(bone: String) -> Transform3D:
	return skeleton.get_bone_global_pose(_index[bone])


## Leans a plate of the nest outward by degrees.
func open_plate(plate: String, degrees: float) -> void:
	skeleton.set_bone_pose_rotation(_index[plate], Quaternion(_hinges[plate], deg_to_rad(degrees)))


func _stand(bone: String, facing: Basis) -> void:
	var above := place(_above[bone]).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(_index[bone], (above.inverse() * facing).get_rotation_quaternion())


#region Legs
## Bends a front leg so that its wrist is at a point and its paw stands as told, the elbow out and behind. about is the
## way the body faces.
func reach(side: String, wrist: Vector3, paw: Basis, about: Basis) -> void:
	_bend("Arm" + side, "Fore" + side, "Hand" + side, wrist, about * Vector3(0.7 if side == "L" else -0.7, 0.25, -1.0))
	_stand("Hand" + side, paw)


## Bends a hind leg so that its ankle is at a point: the knee ahead, the hock behind. rise tips the foot up on its toes, in degrees.
func step(side: String, ankle: Vector3, foot: Basis, rise: float, about: Basis) -> void:
	var up := joints["Hock" + side] - joints["Foot" + side]
	var hock := ankle + (foot * up).rotated(foot.x.normalized(), deg_to_rad(rise))
	_bend("Leg" + side, "Shin" + side, "Hock" + side, hock, about * Vector3(0.6 if side == "L" else -0.6, 0.1, 1.0))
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
## gather: 0 with the fingers spread to 1 with all of them along the first. beats: degrees the arm, the forearm and the
## hand are raised, each its own so that the tips drag after the shoulder. sweep: degrees the wing is brought forward.
func spread(side: String, gather: float, beats: Vector3, sweep: float) -> void:
	var k := 1.0 if side == "L" else -1.0
	# The forearm and the hand come round further than the arm: the wing bends round what is before it.
	var arm := Quaternion(Vector3.UP, deg_to_rad(sweep * -0.75) * k) * Quaternion(Vector3.BACK, deg_to_rad(beats.x) * k)
	var fore := Quaternion(Vector3.UP, deg_to_rad(sweep * -1.1) * k) * Quaternion(Vector3.BACK, deg_to_rad(beats.y) * k)
	var hand := Quaternion(Vector3.UP, deg_to_rad(sweep * -1.35) * k) * Quaternion(Vector3.BACK, deg_to_rad(beats.z) * k)
	_rotate("Wing" + side, arm)
	_rotate("WingFore" + side, arm.inverse() * fore)
	_rotate("WingHand" + side, fore.inverse() * hand)
	var lag := deg_to_rad(beats.z - beats.y) * 0.6 * k
	for i in range(1, FINGERS + 1):
		_rotate("Finger%d%s" % [i, side], Quaternion.IDENTITY.slerp(_gathers["%d%s" % [i, side]], clampf(gather, 0.0, 1.0)))
		_rotate("Tip%d%s" % [i, side], Quaternion(Vector3.BACK, lag))


func _rotate(bone: String, rotation: Quaternion) -> void:
	skeleton.set_bone_pose_rotation(_index[bone], rotation.normalized())
#endregion
