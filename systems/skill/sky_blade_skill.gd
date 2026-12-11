class_name SkyBladeSkill
extends TimedSkill
## Sky Blade, at the leap's target (SkyLeap.clamp_target of the aim). The blades leave the sword when
## the caster's first cut ends (its get_sky_blade_cut_time(), DEFAULT_CUT without one) and fall for
## FALL_TIME: the first then hits every enemy in the circle and stuns them for the skill's stun time;
## the second lands STAGGER later and hits them again. SkillFxManager starts the falling blades at the
## same cut time and SkillAreaFx falls them over the same FALL_TIME and STAGGER, so the hits land
## with the blades. At the cut the circle moves to where the caster's leaping model cuts down
## (get_sky_blade_strike_point), so it follows the model even when the body was moved meanwhile.
## The high tier adds a third hit over the same circle WAVE_DELAY after the first blade lands, as the
## glowing X of the VFX (SkillFxManager.play_sky_pillar) rises out of the blades' cuts there: wave_damage.
## A cut cast (EventBus.skill_cast_interrupted) stops whatever has not landed.

## Seconds into the cast when the blades leave the sword, for a caster that cannot say.
const DEFAULT_CUT := 0.58
## Seconds a blade falls from the sword to the floor.
const FALL_TIME := 0.15
## Seconds between the first blade landing and the second.
const STAGGER := 0.1
## Seconds after the first blade lands that the high tier's glowing X hits.
const WAVE_DELAY := 0.8

var _cut := DEFAULT_CUT
var _first_hit := DEFAULT_CUT + FALL_TIME
var _second_hit := DEFAULT_CUT + FALL_TIME + STAGGER
var _wave_hit := DEFAULT_CUT + FALL_TIME + WAVE_DELAY


func _ready() -> void:
	super._ready()
	if caster != null and caster.has_method(&"get_sky_blade_cut_time"):
		_cut = float(caster.call(&"get_sky_blade_cut_time"))
	_first_hit = _cut + FALL_TIME
	_second_hit = _first_hit + STAGGER
	_wave_hit = _first_hit + WAVE_DELAY


func stops_with_cast() -> bool:
	return true


func _advance(from: float, to: float) -> bool:
	var radius := value(&"radius")
	if TimedSkill.crossed(from, to, _cut):
		_follow_model()
	if TimedSkill.crossed(from, to, _first_hit):
		for enemy in targets_in_circle(global_position, radius):
			hit(enemy, value(&"damage"), TimedSkill.flat_dir(global_position, enemy))
			if enemy.has_method(&"apply_stun"):
				enemy.call(&"apply_stun", value(&"stun"))
	if TimedSkill.crossed(from, to, _second_hit):
		for enemy in targets_in_circle(global_position, radius):
			hit(enemy, value(&"damage"), TimedSkill.flat_dir(global_position, enemy))
		if not _has_wave():
			return false
	if _has_wave() and TimedSkill.crossed(from, to, _wave_hit):
		for enemy in targets_in_circle(global_position, radius):
			hit(enemy, value(&"wave_damage"), TimedSkill.flat_dir(global_position, enemy))
		return false
	return true


func effect_length() -> float:
	return _wave_hit if _has_wave() else _second_hit


## True on the high tier, which has the glowing X's hit.
func _has_wave() -> bool:
	return high_tier and data.values.has(&"wave_damage")


func _follow_model() -> void:
	if caster == null or not caster.has_method(&"get_sky_blade_strike_point"):
		return
	var at: Vector3 = caster.call(&"get_sky_blade_strike_point")
	if at != Vector3.INF:
		global_position = at
