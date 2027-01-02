class_name HealthComponent
extends Node

signal hp_changed(hp: int, max_hp: int)
signal damaged(amount: int, info: DamageInfo)
signal died
## The dark shell is gone, worn through or burnt off (shell).
signal shell_broken
## A heal that heal_taken_mult kept from doing anything while HP was missing.
signal heal_blocked

@export var max_hp: int = 100
## Integer combat view. A living target with less than one HP still takes a hit.
var hp: int:
	get:
		return ceili(_precise_hp)
	set(value):
		_precise_hp = float(value)
var hit_by_commander: bool = false
## While true, take_damage changes nothing and returns 0. Set by the cheat panel of the test scene.
var invulnerable: bool = false
## Set by the beginner run: no hit takes the HP below min_hp, and one hit takes at most max_hit.
## 0 turns each of them off.
var min_hp: int = 0
var max_hit: int = 0
## While true no hit takes the last HP (UndyingLightSkill).
var undying: bool = false
## Active skills are not held to max_hit.
var max_hit_spares_skills: bool = false
## Fractional DoT damage carried between ticks.
var dot_remainder: float = 0.0
## Damage a dark shell still takes in the place of HP. A hit counts whole, whatever share of it the shell took; true
## damage goes past it.
var shell: int = 0
## Multiplies every heal. An enemy lowers its own while a cannon card cuts its healing.
var heal_taken_mult: float = 1.0
var _precise_hp: float = 0.0


func _ready() -> void:
	hp = max_hp


## Accepts either an int amount or a DamageInfo instance for backward compatibility.
func take_damage(damage_input: Variant, damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	if invulnerable:
		return 0
	if hp <= 0:
		return 0
	var amount: int = 0
	var info: DamageInfo = null
	if damage_input is DamageInfo:
		info = damage_input
		amount = info.amount
	elif damage_input is int:
		amount = damage_input
		info = DamageInfo.new(amount, damage_type)
	else:
		push_warning("HealthComponent.take_damage received invalid argument type")
		return 0
	if amount <= 0:
		return 0
	if max_hit > 0 and not (max_hit_spares_skills and info.is_skill):
		amount = mini(amount, max_hit)
	if is_at_floor():
		# Nothing is lost, but the hit still lands: it is seen and heard like any other.
		damaged.emit(0, info)
		return 0
	var held := 0 if info.is_true else mini(shell, amount)
	if held > 0:
		shell -= held
		amount -= held
		if shell == 0:
			shell_broken.emit()
	var previous_hp := hp
	_precise_hp = maxf(float(_floor_hp()), _precise_hp - amount)
	var damage_taken := previous_hp - hp + held

	# Flag flips on first damage >= 1 from commander
	if damage_taken >= 1 and not hit_by_commander:
		if info != null and (info.hit_by_commander or info.is_from_commander()):
			hit_by_commander = true

	hp_changed.emit(floori(_precise_hp), max_hp)
	damaged.emit(damage_taken, info)
	if hp == 0:
		died.emit()
	return damage_taken


## Takes the dark shell off, whatever is left of it.
func break_shell() -> void:
	if shell <= 0:
		return
	shell = 0
	shell_broken.emit()


## Gives up share of the current HP (rounded, at least 1 HP always stays) as a price the owner chose to
## pay. It is not damage: armour, shields and invulnerability do not apply, and neither `damaged` nor
## `died` fires, so nothing reacts as to a hit. Only hp_changed is emitted. Returns the HP paid.
func pay(share: float) -> int:
	var current := hp
	var cost := mini(roundi(float(current) * share), current - 1)
	if cost <= 0:
		return 0
	_precise_hp = float(current - cost)
	hp_changed.emit(floori(_precise_hp), max_hp)
	return cost


## Restores health, capped at max_hp.
func heal(amount: int) -> int:
	return floori(heal_fractional(float(amount)))


func heal_fractional(amount: float) -> float:
	if _precise_hp <= 0.0 or amount <= 0.0:
		return 0.0
	if heal_taken_mult <= 0.0:
		if _precise_hp < max_hp:
			heal_blocked.emit()
		return 0.0
	var previous_hp := _precise_hp
	var next_hp := minf(max_hp, _precise_hp + amount * heal_taken_mult)
	var whole_hp := ceilf(next_hp)
	_precise_hp = whole_hp if whole_hp - next_hp <= 0.000001 else next_hp
	var healed_amount := _precise_hp - previous_hp
	if healed_amount > 0:
		hp_changed.emit(floori(_precise_hp), max_hp)
	return healed_amount


## Changes max HP. With heal_gain, a living entity is healed by exactly the amount max HP grew.
func set_max_hp(value: int, heal_gain: bool = false) -> void:
	var gained := value - max_hp
	max_hp = value
	if heal_gain and gained > 0 and _precise_hp > 0.0:
		_precise_hp += gained
	_precise_hp = minf(_precise_hp, max_hp)
	hp_changed.emit(floori(_precise_hp), max_hp)


## True while min_hp or undying keeps every hit from taking anything.
func is_at_floor() -> bool:
	return _floor_hp() > 0 and _precise_hp <= _floor_hp()


func _floor_hp() -> int:
	return maxi(min_hp, 1) if undying else min_hp


func is_alive() -> bool:
	return hp > 0


func get_health_ratio() -> float:
	return _precise_hp / max_hp if max_hp > 0 else 0.0


func get_precise_hp() -> float:
	return _precise_hp


func restore_state(precise_hp: float, saved_max_hp: int, saved_remainder: float) -> void:
	max_hp = saved_max_hp
	_precise_hp = clampf(precise_hp, 0.0, max_hp)
	dot_remainder = saved_remainder
	hp_changed.emit(floori(_precise_hp), max_hp)
