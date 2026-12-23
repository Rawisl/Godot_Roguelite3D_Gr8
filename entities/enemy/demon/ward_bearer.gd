class_name WardBearer
extends DemonEnemy
## Keeps every effect off the demons within DemonData.aura_radius, itself included: no slow, burn, stun,
## freeze, pull, push or taunt. They take damage as usual, and all of it works again once it is dead.
## Its blow is both fists brought down, which throws the commander back out of the ward.

const RENEW_INTERVAL := 0.25
## A little longer than the interval, so the ward never blinks between two renewals.
const HOLD := 0.4

var _clock := 0.0


func _physics_process(delta: float) -> void:
	super(delta)
	if is_dead or spawn_grace:
		return
	_clock += delta * TimeManager.arena_scale_for(self)
	if _clock < RENEW_INTERVAL:
		return
	_clock = 0.0
	ward_around()


func ward_around() -> void:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as Enemy
		if unit != null and _flat_distance_to(unit) <= demon().aura_radius:
			unit.hold_effect_ward(HOLD)
