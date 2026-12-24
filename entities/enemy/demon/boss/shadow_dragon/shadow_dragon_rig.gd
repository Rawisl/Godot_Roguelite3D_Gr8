class_name ShadowDragonRig
extends DragonRig
## The skeleton of the Shadow Dragon: its wings fold along its flanks, and it can be let down into the ground a bone at a time.

## Where the bones of the left wing point while it is folded along the flank: along x (out), y (up), z (ahead).
const FOLDED: Dictionary[String, Vector3] = {
	"Wing": Vector3(0.42, 0.5, -0.95), "WingFore": Vector3(0.35, 0.3, 0.95),
	"Finger1": Vector3(0.4, 0.05, -2.5), "Tip1": Vector3(0.0, -0.3, -2.5), "Finger2": Vector3(0.32, -0.3, -2.4), "Tip2": Vector3(-0.05, -0.55, -2.4),
	"Finger3": Vector3(0.15, -0.65, -2.1), "Tip3": Vector3(-0.1, -0.85, -2.1), "Finger4": Vector3(-0.05, -0.85, -1.6), "Tip4": Vector3(-0.2, -0.85, -1.6),
}
## Its spine from the head to the end of the tail.
const SPINE: Array[String] = ["Head", "Neck4", "Neck3", "Neck2", "Neck1", "Chest", "Body", "Hips", "Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6"]


func _init(of: Skeleton3D) -> void:
	super(of, 4, FOLDED)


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


## open: 0 folded to 1 spread. The rest as in DragonRig.
func spread(side: String, open: float, beats: Vector3, sweep: float) -> void:
	_spread(side, Vector3.ONE * open, beats, sweep)
