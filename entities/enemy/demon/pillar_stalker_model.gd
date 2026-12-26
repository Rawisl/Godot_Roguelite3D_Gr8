class_name PillarStalkerModel
extends DemonRigModel
## The Pillar Stalker, which besides its other clips climbs its pillar and falls off it. The unit asks for both; the climb
## holds while it is on the pillar, the fall while it lies stunned.


func _move_goes_on() -> bool:
	var stalker := _unit as PillarStalker
	if stalker == null:
		return false
	if _move == &"climb":
		return stalker.is_perched()
	return (stalker.current_state == Enums.EnemyState.STAGGER) == (_move == &"fall")
