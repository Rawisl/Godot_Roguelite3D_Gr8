class_name SwordWaveSkill
extends RefCounted
## Sword Wave: one instant strike along the aim. Hits every enemy whose hurt box touches a box that starts at the
## caster and runs as far as the flying slash goes (reach()), width metres across. A barricade or a wall in the way
## shortens the rectangle, and so does the edge of the spawn zone. The high tier strikes the same box again
## CROSS_DELAY later, with its upright slash. The flying slash is only a visual and is drawn by the VFX, which
## takes START_OFFSET, EXTRA_DISTANCE, HIGH_DISTANCE_SCALE and CROSS_DELAY from here.

const SkillHitOrder = preload("res://systems/skill/skill_hit_order.gd")
const WORLD_MASK := 1
## Height of the blocker ray above the caster's feet.
const RAY_HEIGHT := 0.6
## A ray that keeps hitting towers (not barricades) is cut off after this many hits.
const MAX_RAY_HITS := 8
## The slash leaves START_OFFSET metres ahead of the caster and flies range + EXTRA_DISTANCE metres,
## HIGH_DISTANCE_SCALE times that on the high tier, whose upright slash follows CROSS_DELAY seconds later
## (as the overhead chop of the high tier's clip lands).
const START_OFFSET := 0.5
const EXTRA_DISTANCE := 2.0
const HIGH_DISTANCE_SCALE := 1.3
const CROSS_DELAY := 0.3


## Metres from the caster to where the slash of range metres ends on that tier.
static func reach(range_m: float, high_tier := false) -> float:
	return START_OFFSET + (range_m + EXTRA_DISTANCE) * (HIGH_DISTANCE_SCALE if high_tier else 1.0)


## Returns how many enemies were hit. aim_dir is flattened to the ground; a zero vector aims forward.
## damage_mult is the caster's skill damage multiplier (1.0 = none).
static func cast(caster: Node3D, data: SkillData, level: int, damage_mult: float, aim_dir: Vector3,
		high_tier := false) -> int:
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree() or data == null:
		return 0
	var length := reach(data.get_value(&"range", level), high_tier)
	var hits := strike(caster, aim_dir, data.get_value(&"damage", level), data.get_value(&"width", level),
			length, 0.0, data.damage_type, damage_mult, data.hit_height)
	if high_tier:
		TimedSkill.later(caster, CROSS_DELAY, strike.bind(caster, aim_dir, data.get_value(&"damage", level),
				data.get_value(&"width", level), length, 0.0, data.damage_type, damage_mult, data.hit_height))
	return hits


## Hits every enemy whose hurt box touches the box from start_offset to start_offset + reach along dir,
## width across. The wall, barricade and spawn zone clip run over start_offset + reach from the
## caster, so a blocker between the caster and start_offset also stops the strike.
## Returns how many enemies were hit. dir is flattened to the ground; a zero vector aims forward.
static func strike(caster: Node3D, dir: Vector3, base_damage: float, width: float, reach: float,
		start_offset: float, damage_type: Enums.DamageType, damage_mult: float,
		hit_height: float = SkillData.DEFAULT_HIT_HEIGHT) -> int:
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree():
		return 0
	var flat := Vector3(dir.x, 0.0, dir.z)
	flat = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.FORWARD
	var end := clear_distance(caster, flat, start_offset + reach)
	end = minf(end, spawn_zone_distance(caster, flat, end))
	var length := end - start_offset
	var world := caster.get_world_3d()
	if length <= 0.0 or world == null:
		return 0
	var box := BoxShape3D.new()
	box.size = Vector3(width, hit_height, length)
	# Looking along flat puts the long axis of the box (-Z) on the wave.
	var centre := caster.global_position + flat * (start_offset + length * 0.5)
	var xform := SkillGeometry.standing_transform(centre, hit_height, Basis.looking_at(flat, Vector3.UP))
	var found := SkillGeometry.make_query(box, &"sword_wave").hit(world.direct_space_state, xform)
	var hits := 0
	for enemy in SkillGeometry.damageable(SkillHitOrder.order(found, caster, flat)):
		enemy.call(&"take_damage", DamageInfo.skill_hit(base_damage, damage_mult, damage_type, caster, flat))
		hits += 1
	return hits


## Distance along dir to the first spawn zone edge, limit when the path stays clear of every zone.
static func spawn_zone_distance(caster: Node3D, dir: Vector3, limit: float) -> float:
	var result := limit
	for node in caster.get_tree().get_nodes_in_group(&"spawn_zone"):
		var shape_node := SkillGeometry.find_box_shape(node as Area3D)
		if shape_node == null:
			continue
		var origin := shape_node.to_local(caster.global_position)
		var local_dir := shape_node.global_transform.basis.inverse() * dir
		var half := (shape_node.shape as BoxShape3D).size * 0.5
		var enter := 0.0
		var leave := INF
		for axis in [Vector3.AXIS_X, Vector3.AXIS_Z]:
			if absf(local_dir[axis]) < 0.00001:
				if absf(origin[axis]) > half[axis]:
					leave = -1.0
				continue
			var t1: float = (-half[axis] - origin[axis]) / local_dir[axis]
			var t2: float = (half[axis] - origin[axis]) / local_dir[axis]
			enter = maxf(enter, minf(t1, t2))
			leave = minf(leave, maxf(t1, t2))
		if enter <= leave and enter < result:
			result = enter
	return result


## How far the wave gets before the first wall or barricade. Towers other than barricades let it through.
static func clear_distance(caster: Node3D, dir: Vector3, distance: float) -> float:
	var world := caster.get_world_3d()
	if world == null or distance <= 0.0:
		return distance
	var from := caster.global_position + Vector3.UP * RAY_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * distance, WORLD_MASK)
	var excluded: Array[RID] = []
	for i in MAX_RAY_HITS:
		query.exclude = excluded
		var hit := world.direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return distance
		var collider := hit.get("collider") as Node
		if collider != null and collider.is_in_group(&"tower") and not collider.is_in_group(&"barricade"):
			excluded.append(hit["rid"])
			continue
		return from.distance_to(hit["position"])
	return distance
