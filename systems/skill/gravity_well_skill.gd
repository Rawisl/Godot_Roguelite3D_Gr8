class_name GravityWellSkill
extends TimedSkill
## Gravity Well, at the aim point while the caster gathers. From PULL_START to PULL_END it drags
## every enemy in the circle in towards its middle, at PULL_SPEED_START metres a second at first,
## speeding up to pull_speed over PULL_RAMP seconds; at BURST it hits the whole circle once and
## pushes everything in it away by the circle's radius, then it is over. A cut cast
## (EventBus.skill_cast_interrupted) before the sphere is full size (FULL_TIME) stops it; after that
## it plays on. The times follow SkillAreaFx's well_pop_in, well_full and well_burst_end.

const PULL_START := 0.25
const FULL_TIME := 0.5
const PULL_END := 2.5
const BURST := 2.7
## Metres a second the pull starts at; it reaches the skill's pull_speed PULL_RAMP seconds later.
const PULL_SPEED_START := 0.5
const PULL_RAMP := 1.0
## The pull moves enemies in steps of this many game seconds.
const PULL_STEP := 0.05
## Enemies stop this far from the middle.
const PULL_STOP := 0.8
## Game seconds the push out at the burst takes.
const PUSH_TIME := 0.3

var _next_pull := PULL_START


## Where the well opens for a caster at caster_at aiming at cursor: at the cursor, or reach metres
## out on the way to it when the cursor is farther.
static func well_point(caster_at: Vector3, cursor: Vector3, reach: float) -> Vector3:
	var flat := Vector3(cursor.x - caster_at.x, 0.0, cursor.z - caster_at.z)
	if flat.length() <= reach:
		return cursor
	return Vector3(caster_at.x, cursor.y, caster_at.z) + flat.normalized() * reach


## Pull speed in metres a second at t seconds into the cast, for a top speed of top.
static func pull_speed_at(t: float, top: float) -> float:
	return lerpf(PULL_SPEED_START, top, clampf((t - PULL_START) / PULL_RAMP, 0.0, 1.0))


func effect_length() -> float:
	return BURST


func stops_with_cast() -> bool:
	return true


func _advance(_from: float, to: float) -> bool:
	var radius := value(&"radius")
	while to >= _next_pull and _next_pull < PULL_END:
		var step := pull_speed_at(_next_pull, value(&"pull_speed")) * PULL_STEP
		_next_pull += PULL_STEP
		TimedSkill.pull_towards(targets_in_circle(global_position, radius), global_position, step, PULL_STEP, PULL_STOP)
	if to >= BURST:
		var targets := targets_in_circle(global_position, radius)
		for enemy in targets:
			hit(enemy, value(&"damage"), TimedSkill.flat_dir(global_position, enemy))
		TimedSkill.push_out(targets, global_position, radius, PUSH_TIME)
		return false
	return true
