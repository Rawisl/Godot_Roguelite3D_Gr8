class_name BroodRig
extends DragonRig
## The skeleton of the Brood Queen: her wings never fold, they gather and bend round what is before her, and the plates of the
## nest on her back open. Made by brood_queen_rig.py.

const PLATES: Array[String] = ["Plate1L", "Plate2L", "Plate3L", "Plate1R", "Plate2R", "Plate3R", "PlateF", "PlateB"]
const EGGS := 7
## Middle of the nest in the space of the dragon.
const NEST := Vector3(0.0, 2.7, -0.8)

## What each finger turns by to lie along the first one.
var _gathers: Dictionary[String, Quaternion] = {}
## The way a plate of the nest leans as it opens: the axis it turns round.
var _hinges: Dictionary[String, Vector3] = {}


func _init(of: Skeleton3D) -> void:
	_elbow = Vector3(0.7, 0.25, -1.0)
	_knee = Vector3(0.6, 0.1, 1.0)
	super(of, 4)
	for side in SIDES:
		var first := (joints["Tip1" + side] - joints["Finger1" + side]).normalized()
		for i in range(1, _fingers + 1):
			var own := (joints["Tip%d%s" % [i, side]] - joints["Finger%d%s" % [i, side]]).normalized()
			_gathers["%d%s" % [i, side]] = Quaternion(own, first)
	for plate in PLATES:
		var out := (joints[plate] - NEST) * Vector3(1.0, 0.0, 1.0)
		_hinges[plate] = Vector3.UP.cross(out.normalized())


## Leans a plate of the nest outward by degrees.
func open_plate(plate: String, degrees: float) -> void:
	skeleton.set_bone_pose_rotation(_index[plate], Quaternion(_hinges[plate], deg_to_rad(degrees)))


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
	for i in range(1, _fingers + 1):
		_rotate("Finger%d%s" % [i, side], Quaternion.IDENTITY.slerp(_gathers["%d%s" % [i, side]], clampf(gather, 0.0, 1.0)))
		_rotate("Tip%d%s" % [i, side], Quaternion(Vector3.BACK, lag))
