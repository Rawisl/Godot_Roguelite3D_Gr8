class_name GroundPoundSkill
extends RefCounted
## Ground Pound: the sword slams the floor round the caster. Every enemy whose hurt box touches the
## circle is hit once and slides straight out from the caster, keeping what it was doing (bosses and
## knockback-immune units stay put): push metres on the low tier, out past the circle's edge (where
## its air rush ends) on the high tier. It all lands at the cast, with the effect;
## the commander's clip starts close to the slam so the blade meets the floor just after.

## Game seconds the push out takes.
const PUSH_TIME := 0.2


## Returns how many enemies were hit. damage_mult is the caster's skill damage multiplier.
static func cast(caster: Node3D, data: SkillData, level: int, damage_mult: float = 1.0, high_tier := false) -> int:
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree() or data == null:
		return 0
	var base_damage := data.get_value(&"damage", level)
	var push := data.get_value(&"push", level)
	var radius := data.get_value(&"radius", level)
	var hits := 0
	var targets := WhirlwindSkill.targets_in_radius(caster, radius, data.hit_height, null, data.id)
	for enemy in targets:
		var dir := WhirlwindSkill.hit_direction(caster, enemy)
		enemy.call(&"take_damage", DamageInfo.skill_hit(base_damage, damage_mult, data.damage_type, caster, dir))
		if not high_tier and push > 0.0 and enemy.has_method(&"apply_skill_slide"):
			enemy.call(&"apply_skill_slide", dir * push, PUSH_TIME)
		hits += 1
	if high_tier:
		TimedSkill.push_out(targets, caster.global_position, radius, PUSH_TIME)
	return hits
