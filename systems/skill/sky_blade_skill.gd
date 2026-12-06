class_name SkyBladeSkill
extends TimedSkill
## Sky Blade, at the leap's target (SkyLeap.clamp_target of the aim). The first blade lands at
## FIRST_HIT: it hits every enemy in the circle and stuns them for the skill's stun time; the second
## lands at SECOND_HIT and hits them again. A cut cast (EventBus.skill_cast_interrupted) stops
## whatever has not landed. The times follow SkillAreaFx's sky blade: the first blade leaves the
## sword at 0.59 s and falls for sky_fall_time, the second follows sky_blade_stagger later.

const FIRST_HIT := 0.74
const SECOND_HIT := 0.84


func stops_with_cast() -> bool:
	return true


func _advance(from: float, to: float) -> bool:
	var radius := value(&"radius")
	if TimedSkill.crossed(from, to, FIRST_HIT):
		for enemy in targets_in_circle(global_position, radius):
			hit(enemy, value(&"damage"), TimedSkill.flat_dir(global_position, enemy))
			if enemy.has_method(&"apply_stun"):
				enemy.call(&"apply_stun", value(&"stun"))
	if TimedSkill.crossed(from, to, SECOND_HIT):
		for enemy in targets_in_circle(global_position, radius):
			hit(enemy, value(&"damage"), TimedSkill.flat_dir(global_position, enemy))
		return false
	return true
