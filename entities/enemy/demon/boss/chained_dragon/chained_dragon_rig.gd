class_name ChainedDragonRig
extends DragonRig
## The skeleton of the Chained Dragon: its neck can be drawn out, and its wings are pressed against its flanks.

const NECK: Array[String] = ["Neck1", "Neck2", "Neck3", "Neck4", "Head"]
## Where the bones of the left wing point while the wing is pressed against its flank: along x (out), y (up), z (ahead).
const FOLDED: Dictionary[String, Vector3] = {
	"Wing": Vector3(0.42, 0.3, -0.9), "WingFore": Vector3(0.3, 0.25, 1.2),
	"Finger1": Vector3(0.75, -0.5, -1.85), "Tip1": Vector3(0.45, -0.85, -1.85), "Finger2": Vector3(0.7, -1.2, -1.9), "Tip2": Vector3(0.25, -1.45, -1.9),
	"Finger3": Vector3(0.45, -1.4, -2.0), "Tip3": Vector3(0.05, -1.35, -2.2), "Finger4": Vector3(0.1, -1.6, -1.5), "Tip4": Vector3(-0.15, -1.3, -1.7),
}


func _init(of: Skeleton3D) -> void:
	_elbow = Vector3(0.3, 0.0, -1.0)
	_knee = Vector3(0.35, 0.0, 1.0)
	_most_open = 1.05
	super(of, 4, FOLDED)


## Draws the parts of its neck apart, times how far they lie from each other at rest. The skin between them is drawn along.
func stretch(times: float) -> void:
	for i in range(1, NECK.size()):
		skeleton.set_bone_pose_position(_index[NECK[i]], (joints[NECK[i]] - joints[NECK[i - 1]]) * times)


## open: the arm, the forearm and the fingers each by itself, so that the frame opens first and the skin is pulled taut last.
## The rest as in DragonRig.
func spread(side: String, open: Vector3, beats: Vector3, sweep: float) -> void:
	_spread(side, open, beats, sweep)
