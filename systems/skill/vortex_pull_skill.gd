class_name VortexPullSkill
extends TimedSkill
## Vortex Pull, cast round the caster while it gathers for CAST_TIME. Every enemy in the circle is
## slowed for the whole cast (slow, slow_high on the high tier) and takes the skill's damage bit by
## bit, one TICK_COUNT-th every TICK seconds. On the high tier the ticks stop when the wind streaks
## come (PULL_START): enemies are pulled in towards the caster, from PULL_SPEED_START up to
## PULL_SPEED in PULL_RAMP seconds, and BURST_DELAY after the streaks the rest of the damage lands
## at once; while they are pulled in the caster takes GUARD_TAKEN of its damage and is not pushed.
## A cut cast (EventBus.skill_cast_interrupted) before the circle is at its widest (GROW_TIME) takes
## it all away; after that the low tier plays on, and the high tier plays on as the low tier does
## (slow and ticks, with its own numbers), without the pull and the burst. The times follow
## SkillAreaFx's pull_grow_time, pull_streak_start and pull_time.

const CAST_TIME := 3.0
const GROW_TIME := 1.0
const PULL_START := 2.0
const TICK := 0.5
const TICK_COUNT := 6
## Metres a second the pull starts at, and reaches PULL_RAMP seconds later.
const PULL_SPEED_START := 0.5
const PULL_SPEED := 3.0
const PULL_RAMP := 0.2
const BURST_DELAY := 0.1
## Enemies stop this far from the caster.
const PULL_STOP := 0.5
## Share of the damage the caster takes while the high tier pulls.
const GUARD_TAKEN := 0.1
## The slow is laid on for this long and laid on again while the enemy stays in the circle.
const SLOW_REFRESH := 0.25
## The pull moves enemies in steps of this many game seconds.
const PULL_STEP := 0.05

var _next_slow := 0.0
var _next_tick := TICK
var _ticks_done := 0
var _next_pull := PULL_START
var _burst_done := false
var _guarded := false
## True once a cut after GROW_TIME turned the high tier into the low tier's play.
var _cut := false


func stops_with_cast() -> bool:
	return true


## The pull and the burst are on: high tier, not cut.
func _pulls() -> bool:
	return high_tier and not _cut


func _total_damage() -> float:
	var key := &"damage_high" if high_tier and data.values.has(&"damage_high") else &"damage"
	return value(key) if data.values.has(key) else 0.0


func _on_cut_kept() -> void:
	_cut = true
	if caster != null and caster.has_method(&"end_skill_guard"):
		caster.call(&"end_skill_guard")


func _advance(_from: float, to: float) -> bool:
	if caster != null:
		global_position = caster.global_position
	var radius := value(&"radius")
	if to >= _next_slow and to < CAST_TIME:
		_next_slow = to + SLOW_REFRESH
		var slow := value(&"slow_high") if high_tier and data.values.has(&"slow_high") else value(&"slow")
		for enemy in targets_in_circle(global_position, radius):
			if enemy.has_method(&"apply_slow"):
				enemy.call(&"apply_slow", slow, SLOW_REFRESH + 0.05, -1, &"vortex")
	_advance_ticks(to, radius)
	if _pulls():
		_advance_pull(to, radius)
	return to < CAST_TIME


func _advance_ticks(to: float, radius: float) -> void:
	var per_tick := _total_damage() / float(TICK_COUNT)
	while to >= _next_tick and _ticks_done < TICK_COUNT:
		# The high tier's ticks stop at the streaks; the burst brings the rest.
		if _pulls() and _next_tick >= PULL_START:
			return
		_ticks_done += 1
		_next_tick += TICK
		if per_tick <= 0.0:
			continue
		for enemy in targets_in_circle(global_position, radius):
			hit(enemy, per_tick, TimedSkill.flat_dir(global_position, enemy))


func _advance_pull(to: float, radius: float) -> void:
	if not _guarded and to >= PULL_START:
		_guarded = true
		if caster != null and caster.has_method(&"guard_skill"):
			caster.call(&"guard_skill", CAST_TIME - PULL_START, GUARD_TAKEN)
	while to >= _next_pull and _next_pull < CAST_TIME:
		var ramp := clampf((_next_pull - PULL_START) / PULL_RAMP, 0.0, 1.0)
		var speed := lerpf(PULL_SPEED_START, PULL_SPEED, ramp)
		_next_pull += PULL_STEP
		TimedSkill.pull_towards(targets_in_circle(global_position, radius), global_position,
				speed * PULL_STEP, PULL_STEP, PULL_STOP)
	if not _burst_done and to >= PULL_START + BURST_DELAY:
		_burst_done = true
		var rest := _total_damage() * float(TICK_COUNT - _ticks_done) / float(TICK_COUNT)
		_ticks_done = TICK_COUNT
		for enemy in targets_in_circle(global_position, radius):
			hit(enemy, rest, TimedSkill.flat_dir(global_position, enemy))
