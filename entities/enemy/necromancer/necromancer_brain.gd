class_name NecromancerBrain
extends RefCounted

## Utility scoring for the Necromancer: which spell, phantom or step comes next. Pure functions over
## a Situation snapshot, so the scoring is testable without a scene. The boss only asks at a decision
## point (never in the middle of a move).

const STAFF_LASER: StringName = &"staff_laser"
const BIG_LASER: StringName = &"big_laser"
const SHIELD: StringName = &"shield"
const METEOR: StringName = &"meteor"
const STAR_RAIN: StringName = &"star_rain"
const SUMMON: StringName = &"summon"
const PHANTOM_COMBO: StringName = &"phantom_combo"
const POISON_CLOUD: StringName = &"poison_cloud"
const PHANTOM_SLAM: StringName = &"phantom_slam"
const TELEPORT: StringName = &"teleport"
const VORTEX: StringName = &"vortex"
const REPOSITION: StringName = &"reposition"
const CHASE: StringName = &"chase"

## Fixed order, so a tie roll is the same for the same seed.
const ACTIONS: Array[StringName] = [
	STAFF_LASER, BIG_LASER, SHIELD, METEOR, STAR_RAIN, SUMMON,
	PHANTOM_COMBO, POISON_CLOUD, PHANTOM_SLAM, TELEPORT, VORTEX, REPOSITION, CHASE,
]


## What the boss knows about the fight at one decision point.
class Situation extends RefCounted:
	var commander_valid: bool = false
	## Flat distance to the commander.
	var dist: float = 0.0
	var phase: int = 1
	## Game seconds since the boss appeared.
	var time_alive: float = 0.0
	## Seconds since the boss or one of its phantoms last hurt the commander.
	var no_hit_time: float = 0.0
	var summons_alive: int = 0
	## Seconds in a row the commander has stayed in the Fortress quarter (0 outside).
	var town_time: float = 0.0
	## Rising into stage 2 or holding the last shield: the boss does nothing else.
	var holding: bool = false
	## Damage taken in the last few seconds, as a share of max HP.
	var recent_damage_taken: float = 0.0
	var cd_staff_laser: float = 0.0
	var cd_big_laser: float = 0.0
	var cd_shield: float = 0.0
	var cd_meteor: float = 0.0
	var cd_star_rain: float = 0.0
	var cd_summon: float = 0.0
	## The shortest gap between two phantom moves; each phantom move also has its own cooldown.
	var cd_phantom: float = 0.0
	var cd_combo: float = 0.0
	var cd_cloud: float = 0.0
	var cd_slam: float = 0.0
	var cd_reposition: float = 0.0
	var cd_chase: float = 0.0
	var cd_teleport: float = 0.0
	var cd_vortex: float = 0.0


static func _g(cond: bool) -> float:
	return UtilityBrain.gate(cond)


static func _ramp(x: float, from: float, to: float) -> float:
	return UtilityBrain.ramp(x, from, to)


## Score of every action (0 = not possible right now).
static func score_all(s: Situation, d: NecromancerBossData) -> Dictionary:
	var scores := {}
	for action: StringName in ACTIONS:
		scores[action] = 0.0
	if s.holding:
		return scores
	# The combo and the big laser belong to stage 2 only.
	var stage2 := _g(s.phase >= 2)
	# The big laser goes at the Fortress, so it does not need a commander to aim at.
	scores[BIG_LASER] = d.weight_big_laser * stage2 * _g(NecromancerRules.big_laser_ready(s.time_alive, s.no_hit_time, s.cd_big_laser, d))
	if not s.commander_valid:
		# Hiding in town for too long brings the meteors down on the Fortress.
		scores[METEOR] = d.weight_meteor * _g(s.cd_meteor <= 0.0 and s.town_time >= d.meteor_town_delay)
		return scores
	var close := s.dist < d.teleport_trigger_range
	var phantom := _g(s.cd_phantom <= 0.0)
	scores[TELEPORT] = d.weight_teleport * _g(close and s.cd_teleport <= 0.0)
	# Both answer a commander that comes close; the vortex wins when it is ready.
	scores[VORTEX] = d.weight_vortex * _g(s.cd_vortex <= 0.0 and s.dist < d.vortex_trigger_range)
	scores[REPOSITION] = d.weight_reposition * _g(not close and s.cd_reposition <= 0.0) * clampf(
			_ramp(d.keep_range_min - s.dist, 0.0, 2.0) + _ramp(s.dist - d.keep_range_max, 0.0, 2.0), 0.0, 1.0)
	# Goes before the spells, which reach any distance.
	scores[CHASE] = d.weight_far_chase * _g(s.cd_chase <= 0.0 and s.dist > d.chase_range)
	scores[SUMMON] = d.weight_summon * _g(s.cd_summon <= 0.0 and NecromancerRules.summon_count(s.summons_alive, d) > 0) \
			* (1.0 - float(s.summons_alive) / maxf(1.0, float(d.summon_alive_cap)))
	scores[PHANTOM_COMBO] = d.weight_phantom_combo * stage2 * phantom * _g(s.cd_combo <= 0.0) * _ramp(d.keep_range_max - s.dist, 0.0, 6.0)
	scores[PHANTOM_SLAM] = d.weight_phantom_slam * phantom * _g(s.cd_slam <= 0.0) * _ramp(d.keep_range_max - s.dist, 2.0, 8.0)
	scores[POISON_CLOUD] = d.weight_poison_cloud * _g(s.cd_cloud <= 0.0)
	scores[SHIELD] = d.weight_shield * _g(s.cd_shield <= 0.0) * _ramp(s.recent_damage_taken, 0.02, 0.08)
	scores[STAFF_LASER] = d.weight_staff_laser * _g(s.cd_staff_laser <= 0.0 and s.dist <= d.staff_laser_trigger_range)
	scores[METEOR] = d.weight_meteor * _g(s.cd_meteor <= 0.0)
	scores[STAR_RAIN] = d.weight_star_rain * _g(s.cd_star_rain <= 0.0)
	return scores


## The best action; close scores are rolled in proportion. &"" when nothing scores.
static func pick(scores: Dictionary, d: NecromancerBossData, roll: Callable) -> StringName:
	return UtilityBrain.pick(ACTIONS, scores, d.tie_margin, roll)


static func decide(s: Situation, d: NecromancerBossData, roll: Callable) -> StringName:
	return pick(score_all(s, d), d, roll)
