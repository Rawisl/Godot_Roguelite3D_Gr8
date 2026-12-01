extends RefCounted


## Puts the owners a hitbox query returned in hit order. While the caster's weapon chain can start,
## nearest first (then by angle to aim, then id) so the chain lands on the same target as the sword;
## otherwise the query order is kept.
static func order(candidates: Array[Node3D], caster: Node3D, aim: Vector3) -> Array[Node3D]:
	if caster == null or not caster.has_method(&"can_start_weapon_chain") or not caster.call(&"can_start_weapon_chain"):
		return candidates

	var ranked: Array[Dictionary] = []
	for enemy in candidates:
		if enemy == null or enemy.is_queued_for_deletion():
			continue
		var offset := enemy.global_position - caster.global_position
		offset.y = 0.0
		ranked.append({
			"enemy": enemy,
			"distance": offset.length(),
			"angle": offset.angle_to(aim) if not offset.is_zero_approx() else 0.0,
			"id": int(enemy.get(&"entity_id")) if &"entity_id" in enemy else enemy.get_instance_id(),
		})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(a.distance, b.distance):
			return a.distance < b.distance
		if not is_equal_approx(a.angle, b.angle):
			return a.angle < b.angle
		return a.id < b.id)

	var ordered: Array[Node3D] = []
	for entry in ranked:
		ordered.append(entry.enemy)
	return ordered


static func caster_aim(caster: Node3D) -> Vector3:
	return caster.get(&"aim_dir") if caster != null and &"aim_dir" in caster else Vector3.FORWARD
