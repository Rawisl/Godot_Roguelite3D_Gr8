class_name VortexPullSkill
extends TimedSkill
## Vortex Pull, cast round the caster while it gathers for CAST_TIME. The low tier only slows: every
## enemy in the circle is slowed by the skill's slow share until SLOW_END, the moment the field
## starts to fade. The high tier slows from the start, pulls enemies PULL_DISTANCE metres in towards
## the caster from PULL_START to the end, and hits the whole circle once at the end. A cut cast
## (EventBus.skill_cast_interrupted) stops it all at once. The times follow SkillAreaFx's pull_time
## and pull_streak_start.

const CAST_TIME := 3.0
const SLOW_END := 2.5
const PULL_START := 2.0
const PULL_DISTANCE := 1.5
## The slow is laid on for this long and laid on again while the enemy stays in the circle.
const SLOW_REFRESH := 0.25
## The pull moves enemies in steps of this many game seconds.
const PULL_STEP := 0.1

var _next_slow := 0.0
var _next_pull := PULL_START


func stops_with_cast() -> bool:
	return true


func _advance(_from: float, to: float) -> bool:
	if caster != null:
		global_position = caster.global_position
	var radius := value(&"radius")
	var slows := to < SLOW_END or high_tier
	if slows and to >= _next_slow:
		_next_slow = to + SLOW_REFRESH
		for enemy in targets_in_circle(global_position, radius):
			if enemy.has_method(&"apply_slow"):
				enemy.call(&"apply_slow", value(&"slow"), SLOW_REFRESH + 0.05, -1, &"vortex")
	if high_tier:
		while to >= _next_pull and _next_pull < CAST_TIME:
			_next_pull += PULL_STEP
			var step := PULL_DISTANCE * PULL_STEP / (CAST_TIME - PULL_START)
			TimedSkill.pull_towards(targets_in_circle(global_position, radius), global_position, step, PULL_STEP)
		if to >= CAST_TIME and data.values.has(&"damage"):
			for enemy in targets_in_circle(global_position, radius):
				hit(enemy, value(&"damage"), TimedSkill.flat_dir(global_position, enemy))
	return to < CAST_TIME
