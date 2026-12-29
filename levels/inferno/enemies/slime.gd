extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Fire slime. Two that come together become one: the smaller dives into the bigger, which swells,
## takes its health and hits harder, up to four in one. Kill them before they meet.
## An elite swallows and is never swallowed, and bursts into two ordinary ones as it dies.

## Metres over which one notices another to join.
const SEEK := 6.0
const TOUCH := 1.0
const MAX_LEVEL := 4
## Scale of the body at each level.
const SIZES: Array[float] = [1.0, 1.35, 1.65, 1.95]
## Seconds a new one marches, counted from when it has left the spawn, before it looks for company:
## long enough to be fought on its own.
const SHY := 7.5
## Seconds after swallowing one before it looks again, so four never pile up in one go.
const DIGEST := 7.0
## Seconds it goes after one partner before giving up: something stands between them.
const PATIENCE := 4.0
## Its plain blow: a slap all round it that leaves a small patch of floor burning.
const PUDDLE := 0.9
const PUDDLE_BURNS := 1.2
const Pool := preload("res://levels/inferno/enemies/lava_pool.gd")

var level := 1
## The slime diving into this one, if any.
var claimed: Node
var _partner: Node
var _check := 0.0
var _age := 0.0
var _sought := 0.0
var _full := 0.0


func _update_state(delta: float) -> void:
	if not (spawn_grace or is_in_spawn_zone):
		_age += delta
		_full = maxf(0.0, _full - delta)
	super(delta)


func _execute_melee_strike() -> void:
	var at_hero := _is_hero(current_target)
	super()
	if at_hero:
		Fx.ring(holder(), global_position, data.attack_range + 0.4)
		Pool.pour(holder(), global_position, PUDDLE * SIZES[level - 1], PUDDLE_BURNS, self)


## Old enough, and not busy with the last one, to merge: neither diving nor being dived into before.
func is_ready_to_merge() -> bool:
	return _age >= SHY and _full <= 0.0 and not spawn_grace and not is_in_spawn_zone


## Never picked to work a stone thrower (siege_director): it would leave to merge.
func keeps_own_business() -> bool:
	return true


func _hold_ground(delta: float) -> bool:
	if level >= MAX_LEVEL or not is_ready_to_merge():
		return false
	_check -= delta
	if _check <= 0.0:
		_check = 0.3
		_partner = _find_partner()
	if _partner == null or not is_instance_valid(_partner) or _partner.is_dead:
		_sought = 0.0
		return false
	_sought += delta
	if _sought >= PATIENCE:
		_sought = 0.0
		_partner = null
		_full = DIGEST
		return false
	# The smaller does the diving; the bigger only drifts to meet it.
	if _is_diver(_partner) and flat_distance(_partner.global_position) <= TOUCH + 0.4 * level \
			and _partner.skill == &"" and _partner.claimed == null:
		_partner.claimed = self
		start_skill(&"dive")
		play_timed(&"merge", 0.45)
		sfx(&"inf_slime_leap")
		return true
	walk_to(_partner.global_position)
	# Off the lane on purpose, not wedged: PATIENCE is what gives up on a partner out of reach.
	_reset_stuck_tracking()
	return true


func _find_partner() -> Node:
	var best: Node = null
	var nearest := SEEK
	for other in others_within(SEEK):
		if other.get_script() != get_script() or not other.is_ready_to_merge() \
				or other.level + level > MAX_LEVEL:
			continue
		var distance := flat_distance(other.global_position)
		if distance < nearest:
			nearest = distance
			best = other
	return best


func _is_diver(other: Node) -> bool:
	if is_elite != other.is_elite:
		return other.is_elite
	return level < other.level or (level == other.level and spawn_serial > other.spawn_serial)


func _tick_skill(delta: float) -> void:
	if skill == &"gulp":
		if skill_time >= 0.7:
			end_skill(0.0)
		return
	if _partner == null or not is_instance_valid(_partner) or _partner.is_dead:
		cancel_skill(0.0)
		return
	glide_to(_partner.global_position, 0.45 - skill_time, delta)
	if skill_time >= 0.45:
		_partner.swallow(self)


func _on_skill_cancelled() -> void:
	if _partner != null and is_instance_valid(_partner) and _partner.claimed == self:
		_partner.claimed = null


## Takes other in: its health, its bite and what it was worth.
func swallow(other: Node) -> void:
	claimed = null
	var was_level := level
	level = mini(MAX_LEVEL, level + other.level)
	health.max_hp += other.health.max_hp
	health.hp += other.health.hp
	health.hp_changed.emit(health.hp, health.max_hp)
	scaled_damage += roundi(other.scaled_damage * 0.6)
	var grown := data.duplicate() as EnemyData
	grown.gold_reward += other.data.gold_reward
	grown.xp_value += other.data.xp_value
	grown.agent_radius = data.agent_radius * SIZES[level - 1] / SIZES[was_level - 1]
	data = grown
	nav.radius = data.agent_radius
	_full = DIGEST
	other.absorbed()
	_swell(SIZES[level - 1])
	start_skill(&"gulp")
	play_timed(&"gulp", 0.7)
	sfx(&"inf_slime_merge")
	Fx.ring(holder(), global_position, 0.8 + 0.4 * level)
	Fx.embers(holder(), global_position + Vector3.UP * 0.5, 14, 4.0)


func has_death_trick() -> bool:
	return has_elite_skill() and not cleansed or super()


func _on_died() -> void:
	# Before it is counted out, or the wave could read as cleared in between.
	if not is_dead and not is_reviving and not _will_revive() and has_death_trick() and not is_ally:
		var side := Vector3(cos(rotation.y), 0.0, -sin(rotation.y))
		for way: float in [1.0, -1.0]:
			call_up(global_position + side * way * 1.1, OPENING_DELAY)
		sfx(&"inf_slime_leap")
		Fx.ring(holder(), global_position, 2.0)
	super()


## Gone into another: nothing paid, nothing left on the floor.
func absorbed() -> void:
	if is_dead:
		return
	is_dead = true
	remove_from_group(&"enemy")
	collision_layer = 0
	collision_mask = 0
	# The wave is told to count again; no type, so nothing takes it for a kill to feed on.
	EventBus.enemy_died.emit(&"", spawn_wave, 0, 0.0, 0, global_position, &"OTHER", false, false)
	queue_free()


func _swell(factor: float) -> void:
	var tween := create_tween()
	tween.tween_property($Model, "scale", Vector3.ONE * factor, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for path: NodePath in [^"CollisionShape3D", ^"HurtBox/CollisionShape3D"]:
		var shape := get_node(path) as CollisionShape3D
		var capsule := (shape.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
		var base: float = shape.get_meta(&"base_radius", capsule.radius)
		shape.set_meta(&"base_radius", base)
		capsule.radius = base * factor
		capsule.height = maxf(capsule.radius * 2.0, base * 2.2 * factor)
		shape.shape = capsule
		shape.position.y = capsule.height * 0.5


func is_steady() -> bool:
	return skill != &""
