class_name TripleDashSkill
extends TimedSkill
## Triple Dash: the caster dashes three times, DASH_GAP apart, each time towards the aim point as
## that dash starts (its aim_dir when it has none). The caster moves itself (skill_dash): it takes
## no damage from the cast until the skill is over and stops at enemies instead of passing through them. The first two
## dashes end in a slash over a cone ahead, reach metres deep and cone degrees wide, hitting each
## enemy in it once with slash_damage; the last runs on into a full turn that hits each enemy in the
## reach circle round the caster once with ring_damage. The times and lengths follow SkillAreaFx's
## dash_* exports, so the hits land as the sweeps are drawn. It stops when the caster stops using
## the skill (a stun between dashes, death). Every slash and the turn reach the skill's reach and the
## slashes open its cone, each tier with its own; the dashes stay the same. The VFX draws the
## sweeps to the same reach and cone. On the high tier a shockwave follows WAVE_DELAY after the
## turn, over the same reach circle where the turn ended: a hit of its own with wave_damage, then a
## push away by its radius.

const DASH_COUNT := 3
const DASH_GAP := 0.25
const DASH_TIME := 0.2
const DASH_LENGTH := 2.0
## The last dash is longer and slows into the spin: dash_time + dash_spin_time + dash_spin_pause.
const LAST_DASH_TIME := 0.45
const LAST_DASH_LENGTH := 3.0
## Seconds the ring lives after the last dash; the caster is busy with the skill until it has faded.
const RING_LIFE := 0.45
## Seconds after the last turn the high tier's shockwave lands (the turn has swept by then); the
## VFX plays its shockwave at the same moment.
const WAVE_DELAY := 0.3
## Game seconds the shockwave's push out takes.
const PUSH_TIME := 0.25
const BUSY_TIME := DASH_GAP * (DASH_COUNT - 1) + LAST_DASH_TIME + RING_LIFE
## Extra reach of the cone's edges at an enemy, for the half width of its body.
const BODY_RADIUS := 0.5

var _dirs: Array[Vector3] = []
var _ring_at := Vector3.ZERO


## Reach in metres of the slashes and the turn on this cast's tier.
func _reach() -> float:
	return value(&"reach")


## Seconds after the cast dash i starts and how long it runs.
static func dash_start(i: int) -> float:
	return float(i) * DASH_GAP


static func dash_length(i: int) -> float:
	return LAST_DASH_LENGTH if i == DASH_COUNT - 1 else DASH_LENGTH


static func dash_time(i: int) -> float:
	return LAST_DASH_TIME if i == DASH_COUNT - 1 else DASH_TIME


## Seconds after the cast the last turn sweeps round.
static func ring_time() -> float:
	return dash_start(DASH_COUNT - 1) + LAST_DASH_TIME


func effect_length() -> float:
	return ring_time() + (WAVE_DELAY if high_tier else 0.0)


## A stun or death of the commander (EventBus.skill_cast_interrupted) ends it.
func stops_with_cast() -> bool:
	return true


func _advance(from: float, to: float) -> bool:
	if from > 0.0 and caster.get(&"is_using_skill") == false:
		return false
	for i in DASH_COUNT:
		if TimedSkill.crossed(from, to, dash_start(i)):
			var dir := _aim_dir()
			_dirs.append(dir)
			if caster.has_method(&"skill_dash"):
				caster.call(&"skill_dash", i, dir, dash_length(i), dash_time(i))
		if i < DASH_COUNT - 1 and TimedSkill.crossed(from, to, dash_start(i) + DASH_TIME) and i < _dirs.size():
			_slash(_dirs[i])
	if TimedSkill.crossed(from, to, ring_time()):
		_ring_at = caster.global_position
		for enemy in targets_in_circle(_ring_at, _reach()):
			hit(enemy, value(&"ring_damage"), TimedSkill.flat_dir(_ring_at, enemy))
		if not high_tier:
			return false
	if high_tier and TimedSkill.crossed(from, to, ring_time() + WAVE_DELAY):
		var targets := targets_in_circle(_ring_at, _reach())
		if data.values.has(&"wave_damage"):
			for enemy in targets:
				hit(enemy, value(&"wave_damage"), TimedSkill.flat_dir(_ring_at, enemy))
		TimedSkill.push_out(targets.filter(func(e: Node3D) -> bool: return is_instance_valid(e)), _ring_at, _reach(), PUSH_TIME)
		return false
	return true


## Flat way from the caster to its aim point as a dash starts.
func _aim_dir() -> Vector3:
	var at: Variant = caster.get(&"aim_point")
	if at is Vector3 and at != Vector3.INF:
		var flat := Vector3((at as Vector3).x - caster.global_position.x, 0.0, (at as Vector3).z - caster.global_position.z)
		if flat.length_squared() > 0.01:
			return flat.normalized()
	var aim: Variant = caster.get(&"aim_dir")
	if aim is Vector3:
		var flat := Vector3((aim as Vector3).x, 0.0, (aim as Vector3).z)
		if flat.length_squared() > 0.0001:
			return flat.normalized()
	return Vector3.FORWARD


## Hits each enemy in the cone ahead of the caster along dir once.
func _slash(dir: Vector3) -> void:
	var half := deg_to_rad(value(&"cone")) * 0.5
	var at := caster.global_position
	for enemy in targets_in_circle(at, _reach()):
		var offset := enemy.global_position - at
		offset.y = 0.0
		var distance := offset.length()
		if distance > 0.01 and dir.angle_to(offset / distance) > half + atan2(BODY_RADIUS, distance):
			continue
		hit(enemy, value(&"slash_damage"), offset / distance if distance > 0.01 else dir)
