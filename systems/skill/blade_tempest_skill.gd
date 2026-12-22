class_name BladeTempestSkill
extends TimedSkill
## Blade Tempest: the caster's Whirlwind sweep turns once (HIGH_TURNS times on the high tier) and
## OVERSHOOT degrees more, clockwise seen from above, from the caster's aim, one turn every
## TURN_TIME (HIGH_TURN_TIME) seconds. The sweep hits each enemy in the ring (the skill's radius on
## that tier) with whirl_damage each time it passes it, once a turn: the OVERSHOOT only finishes the
## swing and passes no enemy a second time. It also
## throws WAVES (HIGH_WAVES) Sword Waves every turn at even steps. Each leaves WAVE_START metres out
## from the caster, only WAVE_START_WIDTH wide, and widens as it flies until it is width metres wide
## as its front leaves the ring; it flies as a Sword Wave sweep (SwordWaveSkill.send_sweep, as far
## as SwordWaveSkill.reach of the skill's range) with wave_damage, hitting as the slash passes. The waves of one turn share their hits, so
## an enemy close to the caster, where they overlap, takes wave_damage once a turn and not once for
## every wave. SkillFxManager.play_tempest_blade draws the same turns and waves from these numbers.
## The caster spins for duration() seconds.

const TURN_TIME := 0.45
const HIGH_TURN_TIME := 0.25
const HIGH_TURNS := 2
const OVERSHOOT := 30.0
const WAVES := 3
const HIGH_WAVES := 5
## Where each wave leaves the caster and how wide it is then (metres); SkillFxManager draws it so.
const WAVE_START := 0.3
const WAVE_START_WIDTH := 0.2

## Angle the sweep head starts at (radians, SkillFxManager's start_head), and the turned angle of
## each wave still to throw.
var _start_head := 0.0
var _marks: Array[float] = []
var _waves_done := 0
## Enemy instance id -> true for each turn: the enemies that turn's waves have hit.
var _turn_hits: Array[Dictionary] = []


## Seconds the sweep turns on that tier.
static func duration(high_tier: bool) -> float:
	return (turns(high_tier) + OVERSHOOT / 360.0) * (HIGH_TURN_TIME if high_tier else TURN_TIME)


static func turns(high_tier: bool) -> int:
	return HIGH_TURNS if high_tier else 1


static func waves_per_turn(high_tier: bool) -> int:
	return HIGH_WAVES if high_tier else WAVES


## Turned angle (radians) of every wave on that tier, in order: even steps each turn, the next turn
## half a step on so the waves of two turns do not overlap.
static func wave_marks(high_tier: bool) -> Array[float]:
	var marks: Array[float] = []
	var per_turn := waves_per_turn(high_tier)
	for turn in turns(high_tier):
		for k in per_turn:
			marks.append(TAU * (turn + (float(k) + 0.5 * turn) / per_turn))
	return marks


func effect_length() -> float:
	return duration(high_tier)


## A dodge, stun or death of the commander (EventBus.skill_cast_interrupted) stops the sweep.
func stops_with_cast() -> bool:
	return true


func _ready() -> void:
	super._ready()
	var aim: Variant = caster.get(&"aim_dir") if caster != null else null
	var start: Vector3 = aim if aim is Vector3 else Vector3.FORWARD
	_start_head = atan2(-start.z, start.x)
	_marks = wave_marks(high_tier)
	for turn in turns(high_tier):
		_turn_hits.append({})


## Flat way the sweep head points after it has turned angle radians.
func head_dir(angle: float) -> Vector3:
	var a := _start_head - angle
	return Vector3(cos(a), 0.0, -sin(a))


func _advance(from: float, to: float) -> bool:
	if caster != null:
		global_position = caster.global_position
	var speed := TAU / (HIGH_TURN_TIME if high_tier else TURN_TIME)
	var limit := TAU * turns(high_tier) + deg_to_rad(OVERSHOOT)
	var turned_from := minf(from * speed, limit)
	var turned_to := minf(to * speed, limit)
	_sweep(turned_from, turned_to)
	while _waves_done < _marks.size() and turned_to >= _marks[_waves_done] - 0.0001:
		_throw(head_dir(_marks[_waves_done]), _turn_hits[_waves_done / waves_per_turn(high_tier)])
		_waves_done += 1
	return to < duration(high_tier)


## Hits each enemy in the ring once for every time the head passes its angle between the two
## turned angles (excluded, unless the turn is just starting, and included), in the full turns only.
func _sweep(turned_from: float, turned_to: float) -> void:
	var ring := value(&"radius")
	var last := TAU * turns(high_tier)
	for enemy in targets_in_circle(global_position, ring):
		var offset := enemy.global_position - global_position
		var at := 0.0
		if Vector2(offset.x, offset.z).length_squared() > 0.0001:
			at = wrapf(_start_head - atan2(-offset.z, offset.x), 0.0, TAU)
		var mark := at
		while mark <= turned_to and mark < last - 0.0001:
			if mark > turned_from or (turned_from == 0.0 and mark == 0.0):
				hit(enemy, value(&"whirl_damage"), TimedSkill.flat_dir(global_position, enemy))
			mark += TAU


func _throw(dir: Vector3, hits: Dictionary) -> void:
	var end := SwordWaveSkill.clear_distance(caster, dir, SwordWaveSkill.reach(value(&"range")))
	end = minf(end, SwordWaveSkill.spawn_zone_distance(caster, dir, end))
	SwordWaveSkill.send_sweep(caster, data, level, damage_mult, dir, value(&"wave_damage"), value(&"width"),
			WAVE_START, end, 0.0, high_tier, hits, WAVE_START_WIDTH, value(&"radius"))
