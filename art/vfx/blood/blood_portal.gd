class_name BloodPortal
extends BloodPicture
## A black spot that opens like a wound, stays open while something comes out of it, and closes over it again.

const LOOK := preload("res://art/materials/blood_portal.tres")
const CLOSE_TIME := 0.32

var _open_time := 0.6


## Opens to metres over open_time seconds and is shut again after time.
static func tear(parent: Node, at: Vector3, metres: float, open_time: float, time: float) -> BloodPortal:
	CoopMode.echo(&"blood_portal", &"tear", [parent, at, metres, open_time, time])
	var portal := BloodPortal.new()
	portal.name = "BloodPortal"
	portal._open_time = maxf(open_time, 0.05)
	portal.seconds = time
	portal.mesh = ground_mesh(metres * 1.5)
	portal.material_override = LOOK
	portal.begin(parent, Vector3(at.x, 0.06, at.z), null)
	portal.rotation.y = randf() * TAU
	CoopMode.track(portal)
	return portal


func show_at(_share: float) -> void:
	# It gapes a little at first, then gives way.
	var opened := clampf(age / _open_time, 0.0, 1.0)
	var share := 0.3 * smoothstep(0.0, 0.35, opened) + 0.7 * smoothstep(0.5, 1.0, opened)
	put(&"open_share", share * smoothstep(0.0, CLOSE_TIME, seconds - age))
	put(&"clock", age)
