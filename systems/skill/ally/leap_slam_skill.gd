class_name LeapSlamSkill
extends TimedSkill
## The Tanker's leap: the caster (AllyHero.leap) jumps at its target and slams the ground as it comes down. Every enemy
## within radius is hit once with damage, thrown launch metres up and stunned for stun seconds. Bosses are only hit.

## Game seconds in the air, and those it stays down in the landing.
const AIR_TIME := 0.55
const LAND_TIME := 0.3
## Metres from its target it comes down.
const SHORT_OF := 1.0


func _advance(_from: float, _to: float) -> bool:
	var hero := caster as AllyHero
	if hero == null or not hero.can_be_fought():
		return false
	if hero.is_leaping():
		return true
	global_position = hero.global_position
	EventBus.skill_moment.emit(data.id, &"land", global_position)
	for enemy in targets_in_circle(global_position, value(&"radius")):
		hero.drain(hit(enemy, value(&"damage"), TimedSkill.flat_dir(global_position, enemy), true))
		if is_instance_valid(enemy) and enemy.has_method(&"apply_launch"):
			enemy.call(&"apply_launch", value(&"launch"), value(&"stun"))
	return false
