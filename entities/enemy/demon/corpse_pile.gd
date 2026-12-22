class_name CorpsePile
extends DemonEnemy
## Turns aside for the black spots dead demons leave and takes them in. With DemonData.spots_needed of
## them it stops and raises one big demon, then starts gathering again.
## Its blow is thrown gore: a circle where the target stands, which stays foul and slows the commander.

## What it raises.
@export var raised_scene: PackedScene

var spots_held := 0
var _spot: Node3D


func _run_errand(_delta: float) -> bool:
	var rules := DemonRules.find(get_tree())
	if rules == null:
		return false
	if spots_held >= demon().spots_needed:
		start_cast()
		return is_casting()
	if not is_instance_valid(_spot) or _spot.is_queued_for_deletion():
		_spot = rules.nearest_spot(global_position, demon().spot_sense)
	if _spot == null:
		return false
	if walk_to(_spot.global_position, demon().spot_reach) and rules.take_spot(_spot):
		_spot = null
		_hold(spots_held + 1)
	return true


func _on_cast_done() -> void:
	_hold(0)
	var rules := DemonRules.find(get_tree())
	if rules != null:
		rules.raise_unit(raised_scene, self)


## Swells with what it holds.
func _hold(count: int) -> void:
	spots_held = count
	var model := get_node_or_null(^"Model") as Node3D
	if model != null:
		model.scale = Vector3.ONE * (1.0 + 0.4 * float(count) / float(maxi(1, demon().spots_needed)))
