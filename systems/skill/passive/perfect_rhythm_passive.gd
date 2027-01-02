class_name PerfectRhythmPassive
extends PassiveEffect
## Riposte, the answer to the heavy blows of elites and bosses. A swing pressed within `window` game seconds after the
## last one ended deals `perfect_mult` more sword damage; one pressed too early (a press the buffer dropped) breaks the
## rhythm for the next. A blow that reaches the commander within `parry_window` seconds after a swing began is parried:
## it does nothing, and its dealer takes `parry_damage` percent of a sword hit and loses its poise, and
## nothing hurts the commander for `parry_iframe` seconds. Dodging through a
## blow answers it too, for `dodge_damage` percent. Then it rests `parry_rest` seconds. Only a blow struck from close by can
## be answered: nothing that was shot, thrown or called down from afar (DamageInfo.is_ranged), no blow whose dealer stands
## further than `area_reach` metres off, and no burning.
## Looks: a gold ring closes on the commander as a blow is about to land on it; the riposte is a gold cut across the
## attacker, a burst of sparks where the blades met, and the game stands still for a moment.

const BLADE_RUN := 0.06
const BLADE_AFTER := 0.15
const BUFFER_LEAD := 0.15
## The combo's last swing: no beat ring after it (the combo starts again).
const FINISHER := 7
## Game seconds the bonus stays after the blade lands, so the swing's own hits all get it.
const HOLD_AFTER_STRIKE := 0.05
## Metres past the reach of a telegraph from which it still warns.
const CUE_MARGIN := 0.5
## A boss strikes from further off: `area_reach` times this for one.
const BOSS_REACH := 2.0
## Seconds a copy waits longer for the hits of a perfect blow: the server sends them after the word of it.
const COPY_LAG := 0.15

## Perfect blows struck and blows parried while held, for the tests.
var perfect_count := 0
var parry_count := 0
var _hold_left := 0.0
var _parry_left := 0.0
var _rest := 0.0
var _swing := {}
## A copy: the blade time of the perfect swing being shown, and whether its hit has flashed.
var _shine_strike := 0.0
var _flashed := false


func listen() -> void:
	EventBus.melee_telegraph_started.connect(_on_melee_telegraph)
	EventBus.telegraph_started.connect(_on_telegraph)


func on_swing_started(swing: Dictionary) -> void:
	if is_copy():
		# The owner's card says which swing is perfect; this one may be it, so its light stays on top.
		if _hold_left > 0.0:
			_light(_shine_strike)
		return
	_swing = swing
	_parry_left = value(&"parry_window")
	if not is_perfect(swing):
		_clear()
		return
	perfect_count += 1
	shine(float(swing.get("strike_in", 0.0)))


## The swing just started is a perfect one, its blade strike seconds from landing.
func shine(strike: float) -> void:
	tell(&"shine", [strike])
	_hold_left = strike + HOLD_AFTER_STRIKE + (COPY_LAG if is_copy() else 0.0)
	_shine_strike = strike
	_flashed = false
	var block := stat_block()
	if block != null:
		block.set_mul(&"basic_attack_damage", data.id, value(&"perfect_mult"))
	_light(strike)
	if fx() != null:
		fx().rhythm_perfect()


func _light(strike: float) -> void:
	if fx() != null:
		fx().request_swing(fx().rhythm_color, 1.3, 50, BLADE_RUN, strike + BLADE_AFTER)


func on_copy_hit(unit: Node3D) -> void:
	if _hold_left <= 0.0 or _flashed or fx() == null:
		return
	_flashed = true
	fx().rhythm_impact(unit.global_position + Vector3.UP * 1.0)
	sound(&"sword_hit_armor", caster().global_position)


func on_sword_hit(_combo_step: int, _direction: Vector3, targets: Array) -> void:
	var look := fx()
	if look == null or _swing.is_empty():
		return
	if _hold_left > 0.0 and not targets.is_empty() and is_instance_valid(targets[0]):
		var target: Node3D = targets[0]
		look.rhythm_impact(target.global_position + Vector3.UP * 1.0)
		if caster() != null:
			sound(&"sword_hit_armor", caster().global_position)
	if int(_swing.get("combo_step", 0)) == FINISHER:
		return
	# This runs when the blade lands; the beat is when the swing ends.
	var beat := maxf(float(_swing.get("length", 0.0)) - float(_swing.get("strike_in", 0.0)), 0.0)
	look.rhythm_cue(maxf(beat - BUFFER_LEAD, 0.0), beat, beat + value(&"window"))


func is_perfect(swing: Dictionary) -> bool:
	var gap := float(swing.get("rhythm_gap", -1.0))
	return gap >= 0.0 and gap <= value(&"window") and not bool(swing.get("rushed", false))


func on_blow(info: DamageInfo) -> bool:
	if _parry_left <= 0.0 or not _can_answer(info):
		return false
	parry_count += 1
	_parry_left = 0.0
	if caster().has_method(&"grant_iframe"):
		caster().call(&"grant_iframe", value(&"parry_iframe"))
	riposte(info.source as Enemy, value(&"parry_damage"))
	return true


func on_dodged(info: DamageInfo) -> void:
	if _can_answer(info):
		riposte(info.source as Enemy, value(&"dodge_damage"))


func _can_answer(info: DamageInfo) -> bool:
	if _rest > 0.0 or info.is_dot or info.is_true or info.is_ranged or not is_instance_valid(info.source):
		return false
	var dealer := info.source as Enemy
	if dealer == null or dealer.is_dead:
		return false
	return _is_close(dealer)


func _is_close(dealer: Enemy) -> bool:
	return flat_gap(dealer) <= value(&"area_reach") * (BOSS_REACH if dealer.is_boss() else 1.0)


## Cuts across dealer for percent of a sword hit and breaks its poise.
func riposte(dealer: Enemy, percent: float) -> void:
	tell(&"riposte", [dealer, percent])
	if dealer == null:
		return
	_rest = value(&"parry_rest")
	var who := caster()
	var way := way_to(dealer)
	var at := dealer.global_position
	# Cut off before the damage: the unit may be freed by it.
	dealer.take_damage(sword_hit_info(percent, way))
	if not dealer.is_dead:
		dealer.break_poise(way, 0.0)
	var look := fx()
	if look != null:
		look.riposte(who.global_position, at, way)
	sound(&"parry_clash", at)


func _on_melee_telegraph(_kind: StringName, origin: Vector3, _forward: Vector3, reach: float, _arc: float, _width: float,
		duration: float) -> void:
	_warn(origin, reach, duration)


func _on_telegraph(_kind: StringName, position: Vector3, radius: float, duration: float) -> void:
	_warn(position, radius, duration)


## The gold ring for a blow that reaches the commander in duration seconds, when it could be answered by then.
func _warn(origin: Vector3, reach: float, duration: float) -> void:
	var who := caster()
	if who == null or fx() == null or _rest > duration or duration <= 0.0:
		return
	var gap := who.global_position - origin
	if Vector2(gap.x, gap.z).length() > reach + CUE_MARGIN:
		return
	# A warning does not say whose it is: the ring only shows with somebody close by who strikes up close.
	var near := foes_near(value(&"area_reach") * BOSS_REACH)
	if near.any(func(enemy: Enemy) -> bool: return _is_close(enemy) and not enemy.data.is_ranged):
		fx().parry_cue(duration)


func on_removed() -> void:
	super()
	_clear()


func _physics_process(delta: float) -> void:
	_parry_left = maxf(0.0, _parry_left - delta)
	_rest = maxf(0.0, _rest - delta)
	if _hold_left <= 0.0:
		return
	_hold_left -= delta
	if _hold_left <= 0.0:
		_clear()


func _clear() -> void:
	_hold_left = 0.0
	var block := stat_block()
	if block != null:
		block.clear_source(data.id)
