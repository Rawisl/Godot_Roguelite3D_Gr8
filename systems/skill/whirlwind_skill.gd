class_name WhirlwindSkill
extends RefCounted
## Whirlwind: one 360 degree sweep around the caster that hits every enemy it touches. Each tier
## reads its own radius and damage (SkillData.get_tier_value). On the high tier the slam's air rush
## runs out as the turn ends (SWING_TIME), over the same circle, hits every enemy inside it with
## wave_damage and pushes it out past its edge. The VFX takes SHRINK and SWING_TIME from here.

const SkillHitOrder = preload("res://systems/skill/skill_hit_order.gd")
## The drawn ring is SHRINK metres inside the skill radius; the high tier's air rush comes when the
## turn ends, SWING_TIME after the cast.
const SHRINK := 0.5
const SWING_TIME := 0.25
## Game seconds the push out of the air rush takes.
const PUSH_TIME := 0.25


## Returns how many enemies were hit. The sweep is a cylinder around the caster: an enemy is hit when
## the cylinder touches its hurt box. damage_mult is the caster's skill damage multiplier (1.0 = none).
static func cast(caster: Node3D, data: SkillData, level: int, damage_mult: float = 1.0, high_tier := false) -> int:
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree() or data == null:
		return 0
	var base_damage := data.get_tier_value(&"damage", level, high_tier)
	var radius := data.get_tier_value(&"radius", level, high_tier)
	var hits := 0
	for enemy in targets_in_radius(caster, radius, data.hit_height):
		enemy.call(&"take_damage", DamageInfo.skill_hit(base_damage, damage_mult, data.damage_type, caster, hit_direction(caster, enemy)))
		hits += 1
	if high_tier:
		var wave_damage := data.get_tier_value(&"wave_damage", level, true) if data.values.has(&"wave_damage") else 0.0
		TimedSkill.later(caster, SWING_TIME, _air_rush.bind(caster, radius,
				data.hit_height, data.id, wave_damage * damage_mult, data.damage_type))
	return hits


## The high tier's air rush: hits every enemy inside it, then pushes them out past its edge.
static func _air_rush(caster: Node3D, radius: float, height: float, tag: StringName, damage: float,
		damage_type: Enums.DamageType) -> void:
	var targets := targets_in_radius(caster, radius, height, null, tag)
	if damage > 0.0:
		for enemy in targets:
			enemy.call(&"take_damage", DamageInfo.skill_hit(damage, 1.0, damage_type, caster, hit_direction(caster, enemy)))
	TimedSkill.push_out(targets_in_radius(caster, radius, height, null, tag), caster.global_position, radius, PUSH_TIME)


## Live, damageable enemies whose hurt box touches the cylinder of radius around the caster, in hit order.
## Pass a query whose shape is a cylinder of that radius and height to reuse it across ticks; tag
## names the skill on a query made here, for debug tools.
static func targets_in_radius(caster: Node3D, radius: float, height: float = SkillData.DEFAULT_HIT_HEIGHT,
		query: HitboxQuery = null, tag: StringName = &"whirlwind") -> Array[Node3D]:
	var result: Array[Node3D] = []
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree():
		return result
	var world := caster.get_world_3d()
	if world == null:
		return result
	if query == null:
		query = SkillGeometry.make_query(SkillGeometry.make_cylinder(radius, height), tag)
	var hits := query.hit(world.direct_space_state, SkillGeometry.standing_transform(caster.global_position, height))
	return SkillGeometry.damageable(SkillHitOrder.order(hits, caster, SkillHitOrder.caster_aim(caster)))


## Ground-plane direction from the caster to the enemy, forward when they overlap.
static func hit_direction(caster: Node3D, enemy: Node3D) -> Vector3:
	var offset := enemy.global_position - caster.global_position
	offset.y = 0.0
	return offset.normalized() if not offset.is_zero_approx() else Vector3.FORWARD
