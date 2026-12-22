class_name NightVeil
extends ShadowStain
## The veil of night round the Shadow Dragon: whoever is in it is slowed, and free again a moment after leaving.

const BEAT := 0.2
## Never shortens a longer slow that runs already.
const MOST_SECONDS := 3.0

var slow := 0.4
var linger := 0.5

var _clock := 0.0


func _tick(delta: float) -> void:
	_clock += delta
	if _clock < BEAT:
		return
	_clock -= BEAT
	var who := get_tree().get_first_node_in_group(&"commander") as Node3D
	if who == null or who.get(&"is_dead") == true or who.call(&"is_untouchable") or not covers(who.global_position):
		return
	var status := who.get(&"status") as StatusComponent
	# A hand's grip is stronger and short: slowing on top of it would draw it out.
	if status.strength(StatusComponent.SLOW) <= slow:
		status.apply(StatusComponent.SLOW, slow, linger, MOST_SECONDS)


func covers(point: Vector3) -> bool:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() <= _radius
