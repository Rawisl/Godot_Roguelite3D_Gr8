class_name FoxFireSkill
extends TimedSkill
## Fox Fire: ORB_COUNT fire orbs. After ORBIT_TIME (the cast) they leave one by one, LAUNCH_GAP seconds
## apart, each at one of the nearest enemies within range of the caster (the spare orbs go for enemies
## already picked, nearest first). An orb flies at ORB_SPEED and, every CHECK_INTERVAL seconds, not every
## frame, looks at its target: while the target is farther than LOCK_DISTANCE it turns to face it; once
## it is within LOCK_DISTANCE, or has already passed it, or the target is gone, it stops turning and
## flies straight on for STRAIGHT_RANGE metres. It pierces: every enemy it touches on the way, the first
## one included, is hit once by that orb with damage and a burn (burn over burn_time). A single tier
## skill: it reads its plain keys. The cooldown is the skill's own: the orbs are shots, not an effect
## that stays on the caster.

const ORBIT_TIME := 0.5
const LAUNCH_GAP := 0.3
const ORB_COUNT := 4
const ORB_SPEED := 8.0
const ORB_RADIUS := 0.6
const CHECK_INTERVAL := 0.5
const LOCK_DISTANCE := 1.0
const STRAIGHT_RANGE := 6.0
## An orb that has not locked by then flies straight on (its target keeps running).
const MAX_HOMING_TIME := 2.0
## Seconds the last orb leaves after the cast starts.
const LAST_LAUNCH := ORBIT_TIME + LAUNCH_GAP * (ORB_COUNT - 1)

var _orbs: Array[Dictionary] = []
var _launched := 0
## How many times an orb looked at its target (every CHECK_INTERVAL, not every frame). For tests.
var checks_done := 0


## The count nearest of enemies within range_m of from on the ground plane, nearest first.
static func pick_targets(from: Vector3, enemies: Array[Node3D], range_m: float, count: int) -> Array[Node3D]:
	var near: Array[Node3D] = []
	for enemy in enemies:
		if enemy != null and is_instance_valid(enemy) and _flat_distance(from, enemy) <= range_m:
			near.append(enemy)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _flat_distance(from, a) < _flat_distance(from, b))
	return near.slice(0, count)


static func _flat_distance(from: Vector3, enemy: Node3D) -> float:
	var offset := enemy.global_position - from
	offset.y = 0.0
	return offset.length()


func launched_count() -> int:
	return _launched


## Where the orbs in flight are. For tests.
func orb_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for orb in _orbs:
		out.append(orb.pos)
	return out


func _advance(from: float, to: float) -> bool:
	while _launched < ORB_COUNT and to >= ORBIT_TIME + LAUNCH_GAP * _launched:
		_launch(to)
	var delta := to - from
	for orb in _orbs:
		if not orb.done:
			_fly(orb, delta, to)
	_orbs = _orbs.filter(func(orb: Dictionary) -> bool: return not orb.done)
	return _launched < ORB_COUNT or not _orbs.is_empty()


## Sends the next orb at the nearest enemies in range; with none there it is not fired.
func _launch(now: float) -> void:
	var index := _launched
	_launched += 1
	var range_m := value(&"range")
	var in_range := SkillGeometry.enemies_in_circle(caster, caster.global_position, range_m, data.hit_height, data.id)
	var picked := pick_targets(caster.global_position, in_range, range_m, ORB_COUNT)
	if picked.is_empty():
		return
	_orbs.append({"pos": caster.global_position, "dir": Vector3.FORWARD, "target": picked[index % picked.size()],
			"next_check": now, "born": now, "aimed": false, "locked": false, "straight": 0.0, "done": false, "hit": {}})


func _fly(orb: Dictionary, delta: float, now: float) -> void:
	if not orb.locked:
		if now >= orb.next_check:
			_check(orb, now)
		elif now - orb.born >= MAX_HOMING_TIME:
			orb.locked = true
	var step: float = ORB_SPEED * delta
	if orb.locked:
		step = minf(step, STRAIGHT_RANGE - orb.straight)
		orb.straight += step
	orb.pos += orb.dir * step
	_touch(orb)
	if orb.locked and orb.straight >= STRAIGHT_RANGE:
		orb.done = true


## The look at the target: turn to face it while it is far, lock once it is near, passed or gone.
func _check(orb: Dictionary, now: float) -> void:
	checks_done += 1
	orb.next_check = now + CHECK_INTERVAL
	var target: Variant = orb.target
	if target == null or not is_instance_valid(target) or (target as Node3D).is_queued_for_deletion() \
			or (target as Node3D).get("is_dead") == true:
		orb.locked = true
		return
	var offset: Vector3 = (target as Node3D).global_position - orb.pos
	offset.y = 0.0
	# Already facing it once, and it is behind now: the orb went past it, so it goes straight on.
	if (orb.aimed and offset.dot(orb.dir) <= 0.0) or offset.is_zero_approx():
		orb.locked = true
		return
	orb.aimed = true
	orb.dir = offset.normalized()
	if offset.length() <= LOCK_DISTANCE:
		orb.locked = true


## Hits every enemy the orb touches that it has not hit yet.
func _touch(orb: Dictionary) -> void:
	for enemy in SkillGeometry.enemies_in_circle(caster, orb.pos, ORB_RADIUS, data.hit_height, data.id):
		var id := enemy.get_instance_id()
		if orb.hit.has(id):
			continue
		orb.hit[id] = true
		var dir: Vector3 = orb.dir
		hit(enemy, value(&"damage"), dir)
		if is_instance_valid(enemy) and enemy.has_method(&"apply_burn"):
			var fire := DamageInfo.skill_hit(value(&"burn"), damage_mult, data.damage_type, caster, dir, true)
			enemy.call(&"apply_burn", fire.raw, value(&"burn_time"), data.damage_type, caster, fire.dealt_mult)
