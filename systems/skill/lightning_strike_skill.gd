class_name LightningStrikeSkill
extends RefCounted
## Lightning Strike: a bolt at the aim point (within cast_range of the caster). Every enemy whose
## hurt box touches the circle of radius round it is hit once with damage and stunned for stun
## seconds (bosses cannot be stunned). A single tier skill: it reads its plain keys.


## Where the bolt lands for a caster at caster_at aiming at cursor: the cursor, or range_m metres out
## on the way to it when the cursor is farther.
static func strike_point(caster_at: Vector3, cursor: Vector3, range_m: float) -> Vector3:
	return GravityWellSkill.well_point(caster_at, cursor, range_m)


## Returns how many enemies were hit. damage_mult is the caster's skill damage multiplier.
static func cast(caster: Node3D, data: SkillData, level: int, damage_mult: float, point: Vector3) -> int:
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree() or data == null:
		return 0
	var base_damage := data.get_value(&"damage", level)
	var stun := data.get_value(&"stun", level)
	var hits := 0
	for enemy in SkillGeometry.enemies_in_circle(caster, point, data.get_value(&"radius", level), data.hit_height, data.id):
		enemy.call(&"take_damage", DamageInfo.skill_hit(base_damage, damage_mult, data.damage_type, caster,
				TimedSkill.flat_dir(point, enemy)).caused_by(data.id))
		if is_instance_valid(enemy) and enemy.has_method(&"apply_stun"):
			enemy.call(&"apply_stun", stun)
		hits += 1
	return hits
