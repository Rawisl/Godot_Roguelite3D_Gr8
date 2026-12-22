class_name ChainBoltSkill
extends TimedSkill
## Chain Bolt: a bolt leaves the commander's paw at FIRST_DELAY and strikes strikes times, STRIKE_GAP apart. The
## first enemy is the one nearest to the cursor among those within range of the commander and within radius of the
## cursor (measured to the hurt box); with none there, the nearest enemy in front (within FRONT_ANGLE of the aim and
## range); with none, the bolt strikes the ground at the aim point (held to range) and does nothing. Each next strike
## goes to the nearest enemy not struck yet within jump_range of the last one (or of where it stood when it died).
## Strike n (from 0) deals damage * STRIKE_GROWTH^n percent. When no new enemy is in reach, every strike left falls
## on the last struck enemy at REPEAT_SHARE of that strike's value; when that enemy is dead the chain ends. The
## cooldown counts from the cast and the chain runs to its end once thrown: it never stops with the cast or the
## commander. Each enemy a strike hits is stunned for stun seconds. It never slows or moves an enemy. Its moments for the sound are "strike" and "final".
## A single tier skill.

## Game seconds from the cast to the first strike: the paw releases the bolt.
const FIRST_DELAY := 0.1
## Game seconds between two strikes.
const STRIKE_GAP := 0.08
## Each strike deals this much of the one before.
const STRIKE_GROWTH := 1.25
## Share of a strike's value a repeat strike on the last enemy deals.
const REPEAT_SHARE := 0.5
## Half angle in front of the aim, in degrees, where the fallback first target may stand.
const FRONT_ANGLE := 45.0

enum Kind { FIRST, JUMP, REPEAT, GROUND }

## Strike index fell from from_point on to_point (both on the ground plane, the feet of the struck enemy; for the
## first strike from_point is the commander) with damage_value percent (0 for the ground strike), as kind.
signal struck(index: int, from_point: Vector3, to_point: Vector3, damage_value: float, kind: Kind)
## The chain ended at point: after strikes strikes that hit an enemy (0 when the bolt found none).
signal finished(point: Vector3, strikes: int)

var _next := 0
var _done := false
var _repeating := false
## Enemies already struck, so none is struck twice before the repeats.
var _struck: Array[Node3D] = []
var _last_enemy: Node3D
## Where the last struck enemy stood when it was struck.
var _last_point := Vector3.ZERO
var _hits := 0
## The cursor and the way the commander looked at the cast. Read then and kept: a phone cast or a picked target
## sets them only for the moment of the cast, so at the first strike they may be something else.
var _cast_aim := Vector3.INF
var _cast_dir := Vector3.FORWARD


func _ready() -> void:
	super._ready()
	var at: Variant = caster.get(&"aim_point")
	_cast_aim = at if at is Vector3 else Vector3.INF
	var dir: Variant = caster.get(&"aim_dir")
	if dir is Vector3 and not Vector3(dir.x, 0.0, dir.z).is_zero_approx():
		_cast_dir = Vector3(dir.x, 0.0, dir.z).normalized()


func effect_length() -> float:
	return 0.0


## Strikes in one chain.
func strikes() -> int:
	return roundi(value(&"strikes"))


## Game second strike index falls at.
static func strike_time(index: int) -> float:
	return FIRST_DELAY + STRIKE_GAP * float(index)


## Percent of the base damage strike index (from 0) deals before a repeat's share.
func strike_value(index: int) -> float:
	return value(&"damage") * pow(STRIKE_GROWTH, float(index))


## True once the chain has ended.
func is_done() -> bool:
	return _done


## Where the bolt would strike the ground for a cursor at wish: the cursor held to range from the commander.
func ground_point(wish: Vector3) -> Vector3:
	var from := caster.global_position
	if not wish.is_finite():
		return from + _cast_dir * value(&"range")
	return GravityWellSkill.well_point(from, wish, value(&"range"))


func _advance(from: float, to: float) -> bool:
	while not _done and _next < strikes() and crossed(from, to, strike_time(_next)):
		_strike(_next)
		_next += 1
	if not _done and _next >= strikes():
		_finish()
	return not _done


func _strike(index: int) -> void:
	if index == 0:
		_strike_first()
		return
	if not _repeating:
		var next := _nearest_unstruck(_last_point)
		if next != null:
			_strike_enemy(index, next, Kind.JUMP, 1.0)
			return
		_repeating = true
	if _last_enemy == null or not is_instance_valid(_last_enemy) or _last_enemy.get("is_dead") == true:
		_finish()
		return
	_strike_enemy(index, _last_enemy, Kind.REPEAT, REPEAT_SHARE)


func _strike_first() -> void:
	_last_point = caster.global_position
	var first := _pick_first()
	if first != null:
		_strike_enemy(0, first, Kind.FIRST, 1.0)
		return
	var point := ground_point(_cast_aim)
	EventBus.skill_moment.emit(data.id, &"strike", point)
	struck.emit(0, caster.global_position, point, 0.0, Kind.GROUND)
	_finish(point)


## Hits enemy as strike index at share of the strike's value, and remembers where it stood.
func _strike_enemy(index: int, enemy: Node3D, kind: Kind, share: float) -> void:
	var from_point := _last_point
	var point := enemy.global_position
	var amount := strike_value(index) * share
	_struck.append(enemy)
	_last_enemy = enemy
	_last_point = point
	_hits += 1
	EventBus.skill_moment.emit(data.id, &"strike", point)
	struck.emit(index, from_point, point, amount, kind)
	hit(enemy, amount, flat_dir(from_point, enemy))
	if is_instance_valid(enemy) and enemy.has_method(&"apply_stun"):
		enemy.call(&"apply_stun", value(&"stun"))


## The enemy the first strike falls on, null when there is none to strike.
func _pick_first() -> Node3D:
	var origin := caster.global_position
	var reach := value(&"range")
	var candidates := Enemy.seen_only(targets_in_circle(origin, reach))
	var cursor := _cast_aim
	if cursor.is_finite():
		var best: Node3D = null
		var best_sq := INF
		var limit := value(&"radius")
		for enemy in candidates:
			var d_sq := _hurt_distance_sq(enemy, cursor)
			if d_sq <= limit * limit and d_sq < best_sq:
				best = enemy
				best_sq = d_sq
		if best != null:
			return best
	var nearest: Node3D = null
	var nearest_sq := INF
	for enemy in candidates:
		var offset := enemy.global_position - origin
		offset.y = 0.0
		if not offset.is_zero_approx() and rad_to_deg(offset.angle_to(_cast_dir)) > FRONT_ANGLE:
			continue
		var d_sq := _hurt_distance_sq(enemy, origin)
		if d_sq < nearest_sq:
			nearest = enemy
			nearest_sq = d_sq
	return nearest


## The nearest live enemy not struck yet whose hurt box is within jump_range of point.
func _nearest_unstruck(point: Vector3) -> Node3D:
	var best: Node3D = null
	var best_sq := INF
	for enemy in targets_in_circle(point, value(&"jump_range")):
		if _struck.has(enemy) or not Enemy.is_seen(enemy):
			continue
		var d_sq := _hurt_distance_sq(enemy, point)
		if d_sq < best_sq:
			best = enemy
			best_sq = d_sq
	return best


func _finish(point := Vector3.INF) -> void:
	if _done:
		return
	_done = true
	var at := _last_point if point == Vector3.INF else point
	if _hits > 0:
		EventBus.skill_moment.emit(data.id, &"final", at)
	finished.emit(at, _hits)


## Squared flat distance from point to the enemy's hurt box (to its position when it has none).
static func _hurt_distance_sq(enemy: Node3D, point: Vector3) -> float:
	if enemy.has_method(&"flat_hit_distance_sq"):
		return float(enemy.call(&"flat_hit_distance_sq", point))
	var offset := enemy.global_position - point
	offset.y = 0.0
	return offset.length_squared()

