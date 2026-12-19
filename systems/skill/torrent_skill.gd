class_name TorrentSkill
extends TimedSkill
## Torrent: a column of water falls at the aim point (within cast_range of the caster). At once every
## enemy in the circle of radius takes damage once, is slowed (slow for slow_time) and slides out by
## push metres (bosses and knockback-immune units stay put). The pool it leaves stays pool_time
## seconds, keeps slowing whoever stands in it and hits it with pool_damage every POOL_TICK seconds.
## The pool is a thing left on the field, so the cooldown runs from the cast. A single tier skill.

const SLOW_SOURCE := &"torrent"
## The slow is laid on again this often while an enemy stays in the pool.
const SLOW_REFRESH := 0.25
## Seconds between the pool's hits.
const POOL_TICK := 0.5
## Game seconds the push out takes.
const PUSH_TIME := 0.25

var _next_slow := SLOW_REFRESH
var _ticks_done := 0


## Where the column falls for a caster at caster_at aiming at cursor, kept within range_m of it.
static func fall_point(caster_at: Vector3, cursor: Vector3, range_m: float) -> Vector3:
	return GravityWellSkill.well_point(caster_at, cursor, range_m)


func _advance(from: float, to: float) -> bool:
	var radius := value(&"radius")
	if crossed(from, to, 0.0):
		var targets := targets_in_circle(global_position, radius)
		for enemy in targets:
			hit(enemy, value(&"damage"), TimedSkill.flat_dir(global_position, enemy))
		_slow(targets)
		TimedSkill.push_out(targets.filter(func(e: Node3D) -> bool: return is_instance_valid(e)),
				global_position, value(&"push"), PUSH_TIME)
	elif to >= _next_slow:
		_next_slow = to + SLOW_REFRESH
		_slow(targets_in_circle(global_position, radius))
	var ticks := roundi(value(&"pool_time") / POOL_TICK)
	while _ticks_done < ticks and crossed(from, to, float(_ticks_done + 1) * POOL_TICK):
		_ticks_done += 1
		EventBus.skill_moment.emit(data.id, &"tick", global_position)
		for enemy in targets_in_circle(global_position, radius):
			hit(enemy, value(&"pool_damage"), TimedSkill.flat_dir(global_position, enemy))
	return to < value(&"pool_time")


func _slow(targets: Array[Node3D]) -> void:
	for enemy in targets:
		if is_instance_valid(enemy) and enemy.has_method(&"apply_slow"):
			enemy.call(&"apply_slow", value(&"slow"), value(&"slow_time"), -1, SLOW_SOURCE)
