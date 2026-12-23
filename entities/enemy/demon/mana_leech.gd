class_name ManaLeech
extends DemonEnemy
## Quick and after the commander: a hit that draws blood puts DemonData.cooldown_added seconds on the
## cooldown of every active skill.
## Its blow is a leap: it shoots down a strip of ground and drains whoever stands on it the same way.

const LEAP_TIME := 0.18
## Metres short of the end of the strip it lands.
const LEAP_STOP := 0.8


func _execute_melee_strike() -> void:
	var hero := current_target if _is_hero(current_target) else null
	var before := _hero_hp(hero)
	super()
	if hero == null or _hero_hp(hero) >= before:
		return
	_drain()


func _after_blow(_hits: Array[Node3D], bled: Node3D) -> void:
	_start_slide(_blow_area.way * maxf(_blow_area.reach - LEAP_STOP, 0.0), LEAP_TIME)
	if bled != null:
		_drain()


func _drain() -> void:
	var runner := get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner
	if runner != null:
		runner.delay_cooldowns(demon().cooldown_added)
	_set_model_flag(&"set_full", true)
