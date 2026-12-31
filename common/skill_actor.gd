class_name SkillActor
extends RefCounted
## Whose skills act right now. In a co-op run the skills of the other player are played on this machine as well,
## for their looks only: the same skill nodes and effects, with that player's fox (CoopAlly) as the caster. What
## they do meanwhile must not reach the units, nor be taken for the local commander's. Everything outside such a
## moment, and every run of one player, belongs to the local commander.

## Group of the foxes that play on another machine.
const SHOWN := &"shown_hero"
## Metres from this player's own commander within which what another player's fox does is heard.
const EARSHOT := 22.0

## The other player's fox while its skills act, null for the local commander.
static var current: Node3D = null


## Whether hero is only shown here and plays on another machine.
static func is_shown_only(hero: Variant) -> bool:
	return is_instance_valid(hero) and hero is Node and (hero as Node).is_in_group(SHOWN)


## Whether this player hears what hero does: the local commander's always, another player's fox only from near.
static func is_heard(hero: Variant) -> bool:
	if not is_shown_only(hero):
		return true
	var fox := hero as Node3D
	var me := fox.get_tree().get_first_node_in_group(&"commander") as Node3D if fox.is_inside_tree() else null
	return me != null and me.global_position.distance_to(fox.global_position) < EARSHOT


## Runs step as the doing of hero.
static func play(hero: Variant, step: Callable) -> void:
	var before := current
	current = hero if is_shown_only(hero) else null
	step.call()
	current = before
