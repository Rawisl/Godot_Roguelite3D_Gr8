class_name GroundPoundSkill
extends RefCounted
## Ground Pound: the sword slams the floor round the caster. Every enemy whose hurt box touches the
## circle is hit once with damage (the same on both tiers). On the high tier the slam's shockwave
## then hits each of them a second time with wave_damage and slides it straight out from the caster
## past the circle's edge (where its air rush ends), keeping what it was doing (bosses and
## knockback-immune units stay put); the low tier pushes nothing. It all lands at the cast, with the
## effect; the commander's clip starts close to the slam so the blade meets the floor just after.

## Game seconds the push out takes.
const PUSH_TIME := 0.2


## Returns how many enemies were hit. damage_mult is the caster's skill damage multiplier.
static func cast(caster: Node3D, data: SkillData, level: int, damage_mult: float = 1.0, high_tier := false) -> int:
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree() or data == null:
		return 0
	var base_damage := data.get_tier_value(&"damage", level, high_tier)
	var radius := data.get_tier_value(&"radius", level, high_tier)
	var hits := 0
	var targets := WhirlwindSkill.targets_in_radius(caster, radius, data.hit_height, null, data.id)
	for enemy in targets:
		var dir := WhirlwindSkill.hit_direction(caster, enemy)
		enemy.call(&"take_damage", DamageInfo.skill_hit(base_damage, damage_mult, data.damage_type, caster, dir).caused_by(data.id))
		hits += 1
	if high_tier:
		var wave_damage := data.get_tier_value(&"wave_damage", level, true) if data.values.has(&"wave_damage") else 0.0
		if wave_damage > 0.0:
			for enemy in targets:
				if is_instance_valid(enemy) and enemy.has_method(&"take_damage"):
					enemy.call(&"take_damage", DamageInfo.skill_hit(wave_damage, damage_mult, data.damage_type, caster,
							WhirlwindSkill.hit_direction(caster, enemy)).caused_by(data.id))
		TimedSkill.push_out(targets.filter(func(e: Node3D) -> bool: return is_instance_valid(e)),
				caster.global_position, radius, PUSH_TIME)
	return hits
