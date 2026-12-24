class_name BlackDragonRig
extends DragonRig
## The skeleton of the Black Dragon: five fingers to a wing, folded high over its back.

## Where the bones of the left wing point while it is folded over the back, half raised: along x (out), y (up), z (ahead).
const FOLDED: Dictionary[String, Vector3] = {
	"Wing": Vector3(0.63, 0.69, -0.64), "WingFore": Vector3(0.7, 1.25, 0.3),
	"Finger1": Vector3(1.7, -0.35, -0.5), "Tip1": Vector3(1.6, -1.1, -0.7), "Finger2": Vector3(1.65, -1.2, -0.8), "Tip2": Vector3(1.4, -2.2, -1.0),
	"Finger3": Vector3(1.1, -2.1, -1.0), "Tip3": Vector3(0.8, -2.9, -1.2), "Finger4": Vector3(0.2, -2.5, -1.2), "Tip4": Vector3(-0.1, -3.1, -1.5),
	"Finger5": Vector3(-0.6, -2.3, -1.2), "Tip5": Vector3(-0.8, -2.8, -1.5),
}


func _init(of: Skeleton3D) -> void:
	super(of, 5, FOLDED)


## open: 0 folded over the back to 1 spread. The rest as in DragonRig.
func spread(side: String, open: float, beats: Vector3, sweep: float, ruffle: Vector2 = Vector2.ZERO) -> void:
	_spread(side, Vector3.ONE * open, beats, sweep, ruffle)
