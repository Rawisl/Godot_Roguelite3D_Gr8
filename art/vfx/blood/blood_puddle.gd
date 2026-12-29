class_name BloodPuddle
extends BloodPicture
## Blood that stays on the ground for a moment after a blow: runs out, lies there, dries up. There are never more than a
## few: the oldest goes when a new one comes. Decals do not exist in the renderer the game uses, so it is a flat mesh.

const LOOK := preload("res://art/materials/blood_puddle.tres")
const GROUP := &"blood_puddle"
const MOST := 14
const HEIGHT := 0.035
const RUN_OUT := 0.18
## The share of its time it begins to dry at.
const DRIES_AT := 0.4


var _run_out := RUN_OUT


static func lay(parent: Node, at: Vector3, metres: float, look: DemonFxLook, time: float = 1.8, run_out: float = RUN_OUT) -> BloodPuddle:
	CoopMode.echo(&"blood_puddle", &"lay", [parent, at, metres, look, time, run_out])
	var others := parent.get_tree().get_nodes_in_group(GROUP)
	if others.size() >= MOST:
		others[0].remove_from_group(GROUP)
		others[0].queue_free()
	var puddle := BloodPuddle.new()
	puddle.name = "Puddle"
	puddle.mesh = ground_mesh(metres * 1.35)
	puddle.material_override = LOOK
	puddle.seconds = time
	puddle._run_out = maxf(run_out, 0.01)
	puddle.add_to_group(GROUP)
	puddle.begin(parent, Vector3(at.x, maxf(at.y, 0.0) + HEIGHT + randf() * 0.01, at.z), look)
	puddle.rotation.y = randf() * TAU
	puddle.put(&"seed", randf())
	return puddle


func show_at(share: float) -> void:
	put(&"spread", ease(clampf(age / _run_out, 0.02, 1.0), 0.4))
	put(&"dried", clampf((share - DRIES_AT) / (1.0 - DRIES_AT), 0.0, 1.0))
