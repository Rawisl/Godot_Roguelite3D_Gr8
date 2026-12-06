class_name GravityWellSkill
extends TimedSkill
## Gravity Well, at the aim point while the caster gathers. From PULL_START to PULL_END it drags
## every enemy in the circle in towards its middle at pull_speed metres a second, twice as hard while
## the sphere squeezes (SQUEEZE_START to SQUEEZE_END); at BURST it hits the whole circle once and is
## over. A cut cast (EventBus.skill_cast_interrupted) stops it before the burst. The times follow
## SkillAreaFx's well_pop_in, well_squeeze_start, well_squeeze_end, well_impact_start and
## well_burst_end; the wave and flying rocks past the circle are only drawn.

const PULL_START := 0.25
const PULL_END := 2.5
const SQUEEZE_START := 1.5
const SQUEEZE_END := 2.0
const BURST := 2.7
## The pull moves enemies in steps of this many game seconds.
const PULL_STEP := 0.1
## Enemies stop this far from the middle.
const PULL_STOP := 0.8

var _next_pull := PULL_START


## Where the well opens for a caster at caster_at aiming at cursor: at the cursor, or reach metres
## out on the way to it when the cursor is farther.
static func well_point(caster_at: Vector3, cursor: Vector3, reach: float) -> Vector3:
	var flat := Vector3(cursor.x - caster_at.x, 0.0, cursor.z - caster_at.z)
	if flat.length() <= reach:
		return cursor
	return Vector3(caster_at.x, cursor.y, caster_at.z) + flat.normalized() * reach


func stops_with_cast() -> bool:
	return true


func _advance(_from: float, to: float) -> bool:
	var radius := value(&"radius")
	while to >= _next_pull and _next_pull < PULL_END:
		var squeeze := _next_pull >= SQUEEZE_START and _next_pull < SQUEEZE_END
		var step := value(&"pull_speed") * PULL_STEP * (2.0 if squeeze else 1.0)
		_next_pull += PULL_STEP
		TimedSkill.pull_towards(targets_in_circle(global_position, radius), global_position, step, PULL_STEP, PULL_STOP)
	if to >= BURST:
		for enemy in targets_in_circle(global_position, radius):
			hit(enemy, value(&"damage"), TimedSkill.flat_dir(global_position, enemy))
		return false
	return true
