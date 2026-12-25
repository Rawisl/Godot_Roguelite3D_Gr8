class_name SwordWaveSkill
extends RefCounted
## Sword Wave: a strike that flies along the aim with the slash. Its front leaves START_OFFSET metres ahead of
## the caster and moves at GameConfig.skill_sword_wave_speed, the speed the VFX flies at, as far as the slash
## goes (reach()); every enemy whose hurt box the blade (BLADE_DEPTH deep, width metres across) passes over is
## hit once, when the slash reaches it. The path is fixed at the cast: the caster moving on does not bend it. A
## wall in the way shortens it, and so does the edge of the spawn zone. The high tier sends a second sweep
## CROSS_DELAY later, with its upright slash. The VFX takes START_OFFSET, EXTRA_DISTANCE, HIGH_DISTANCE_SCALE
## and CROSS_DELAY from here. strike() is the instant whole box other skills reuse.

const SkillHitOrder = preload("res://systems/skill/skill_hit_order.gd")
const WORLD_MASK := 1
## Height of the blocker ray above the caster's feet.
const RAY_HEIGHT := 0.6
## A ray that keeps hitting towers is cut off after this many hits.
const MAX_RAY_HITS := 8
## The slash leaves START_OFFSET metres ahead of the caster and flies range + EXTRA_DISTANCE metres
## (each tier has its own range); the high tier's upright slash follows CROSS_DELAY seconds later
## (as the overhead chop of the high tier's clip lands).
const START_OFFSET := 0.5
const EXTRA_DISTANCE := 2.0
const CROSS_DELAY := 0.3
## Depth of the moving blade behind its front edge, in metres: each tick hits what it passed over.
const BLADE_DEPTH := 0.6


## Metres from the caster to where the slash of range metres ends.
static func reach(range_m: float) -> float:
	return START_OFFSET + range_m + EXTRA_DISTANCE


## Sends the sweep (and the high tier's second one); the hits come as the slash flies. aim_dir is flattened
## to the ground; a zero vector aims forward. damage_mult is the caster's skill damage multiplier (1.0 = none).
static func cast(caster: Node3D, data: SkillData, level: int, damage_mult: float, aim_dir: Vector3,
		high_tier := false) -> void:
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree() or data == null:
		return
	var flat := Vector3(aim_dir.x, 0.0, aim_dir.z)
	flat = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.FORWARD
	var end := clear_distance(caster, flat, reach(data.get_tier_value(&"range", level, high_tier)))
	end = minf(end, spawn_zone_distance(caster, flat, end))
	var damage := data.get_tier_value(&"damage", level, high_tier)
	var width := data.get_tier_value(&"width", level, high_tier)
	send_sweep(caster, data, level, damage_mult, flat, damage, width, START_OFFSET, end, 0.0, high_tier)
	if high_tier:
		send_sweep(caster, data, level, damage_mult, flat, damage, width, START_OFFSET, end, CROSS_DELAY, high_tier)


## Sends one flying blade from where the caster stands: its front leaves start metres out along dir
## delay seconds from now and stops at end. Blade Tempest throws its waves with it too. Blades given
## the same shared_hits Dictionary hit each enemy once between them. With a start_width of 0 or more
## the blade leaves that wide and widens evenly to width by the time its front is grow_end metres out.
static func send_sweep(caster: Node3D, data: SkillData, level: int, damage_mult: float, dir: Vector3,
		damage: float, width: float, start: float, end: float, delay: float, high_tier: bool,
		shared_hits: Variant = null, start_width := -1.0, grow_end := 0.0) -> void:
	var sweep := Sweep.new()
	if shared_hits is Dictionary:
		sweep._hit = shared_hits
	sweep.start_width = start_width
	sweep.grow_end = grow_end
	sweep.dir = dir
	sweep.damage = damage
	sweep.width = width
	sweep.start = start
	sweep.end = end
	sweep.delay = delay
	sweep.speed = GameConfig.skill_sword_wave_speed
	TimedSkill.spawn(sweep, caster, data, level, damage_mult, caster.global_position, high_tier)


## One flying blade: from start to end along dir from where it was sent, delay seconds after that.
class Sweep extends TimedSkill:
	var dir := Vector3.FORWARD
	var damage := 0.0
	var width := 0.0
	var start := SwordWaveSkill.START_OFFSET
	var end := 0.0
	var delay := 0.0
	var speed := 20.0
	## Width the blade leaves with (below 0: width from the start), reaching width at grow_end metres.
	var start_width := -1.0
	var grow_end := 0.0
	var _hit: Dictionary = {}
	## One box and one query for the whole flight: the box is resized and moved with the blade each
	## tick, so debug tools see one blade moving instead of a new box every tick.
	var _box := BoxShape3D.new()
	var _blade_query: HitboxQuery

	## Metres from where it was sent to the front of the blade, t game seconds after that.
	func front_at(t: float) -> float:
		return start + speed * maxf(t - delay, 0.0)

	## Width of the blade when its front is front metres out.
	func width_at(front: float) -> float:
		if start_width < 0.0 or grow_end <= start:
			return width
		return lerpf(start_width, width, clampf((front - start) / (grow_end - start), 0.0, 1.0))

	func _advance(from: float, to: float) -> bool:
		if to < delay:
			return true
		var back := maxf(start, front_at(from) - SwordWaveSkill.BLADE_DEPTH)
		var front := minf(front_at(to), end)
		if front > back:
			_strike_between(back, front)
		return front_at(to) < end

	func _strike_between(back: float, front: float) -> void:
		var world := get_world_3d()
		if world == null:
			return
		if _blade_query == null:
			_blade_query = SkillGeometry.make_query(_box, data.id)
		_box.size = Vector3(width_at(front), data.hit_height, front - back)
		var centre := global_position + dir * (back + (front - back) * 0.5)
		var xform := SkillGeometry.standing_transform(centre, data.hit_height, Basis.looking_at(dir, Vector3.UP))
		var found := _blade_query.hit(world.direct_space_state, xform)
		for enemy in SkillGeometry.damageable(SkillHitOrder.order(found, caster, dir)):
			var key := enemy.get_instance_id()
			if _hit.has(key):
				continue
			_hit[key] = true
			enemy.call(&"take_damage", DamageInfo.skill_hit(damage, damage_mult, data.damage_type, caster, dir).caused_by(data.id))


## Hits every enemy whose hurt box touches the box from start_offset to start_offset + reach along dir,
## width across. The wall and spawn zone clip run over start_offset + reach from the
## caster, so a blocker between the caster and start_offset also stops the strike.
## Returns how many enemies were hit. dir is flattened to the ground; a zero vector aims forward.
static func strike(caster: Node3D, dir: Vector3, base_damage: float, width: float, reach: float,
		start_offset: float, damage_type: Enums.DamageType, damage_mult: float,
		hit_height: float = SkillData.DEFAULT_HIT_HEIGHT, tag: StringName = &"sword_wave") -> int:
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
	var found := SkillGeometry.make_query(box, tag).hit(world.direct_space_state, xform)
	var hits := 0
	for enemy in SkillGeometry.damageable(SkillHitOrder.order(found, caster, flat)):
		enemy.call(&"take_damage", DamageInfo.skill_hit(base_damage, damage_mult, damage_type, caster, flat).caused_by(tag))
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


## How far the wave gets before the first wall. Towers let it through.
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
		if collider != null and collider.is_in_group(&"tower"):
			excluded.append(hit["rid"])
			continue
		return from.distance_to(hit["position"])
	return distance
