class_name WhirlwindSkill
extends RefCounted
## Whirlwind: one 360 degree sweep around the caster that hits every enemy it touches.

const SkillHitOrder = preload("res://systems/skill/skill_hit_order.gd")


## Returns how many enemies were hit. The sweep is a cylinder around the caster: an enemy is hit when
## the cylinder touches its hurt box. damage_mult is the caster's skill damage multiplier (1.0 = none).
static func cast(caster: Node3D, data: SkillData, level: int, damage_mult: float = 1.0) -> int:
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree() or data == null:
		return 0
	var base_damage := data.get_value(&"damage", level)
	var hits := 0
	for enemy in targets_in_radius(caster, data.get_value(&"radius", level), data.hit_height):
		enemy.call(&"take_damage", DamageInfo.skill_hit(base_damage, damage_mult, data.damage_type, caster, hit_direction(caster, enemy)))
		hits += 1
	return hits


## Live, damageable enemies whose hurt box touches the cylinder of radius around the caster, in hit order.
## Pass a query whose shape is a cylinder of that radius and height to reuse it across ticks.
static func targets_in_radius(caster: Node3D, radius: float, height: float = SkillData.DEFAULT_HIT_HEIGHT,
		query: HitboxQuery = null) -> Array[Node3D]:
	var result: Array[Node3D] = []
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree():
		return result
	var world := caster.get_world_3d()
	if world == null:
		return result
	if query == null:
		query = SkillGeometry.make_query(SkillGeometry.make_cylinder(radius, height))
	var hits := query.hit(world.direct_space_state, SkillGeometry.standing_transform(caster.global_position, height))
	return SkillGeometry.damageable(SkillHitOrder.order(hits, caster, SkillHitOrder.caster_aim(caster)))


## Ground-plane direction from the caster to the enemy, forward when they overlap.
static func hit_direction(caster: Node3D, enemy: Node3D) -> Vector3:
	var offset := enemy.global_position - caster.global_position
	offset.y = 0.0
	return offset.normalized() if not offset.is_zero_approx() else Vector3.FORWARD
