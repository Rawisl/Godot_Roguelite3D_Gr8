class_name DamageInfo
extends RefCounted

## Attack a percent is read against when the caster has none of its own (the skill lab dummy, tests):
## the commander's at level 0.
const REFERENCE_STATS: CharacterStats = preload("res://data/config/commander_stats.tres")

var amount: int = 0
var damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL
var source: Node = null
var knockback_force: float = 0.0
var hit_direction: Vector3 = Vector3.ZERO
var hit_by_commander: bool = false
## Pre-multiplier damage and the attacker's total dealt multiplier, read by DamageCalc.resolve.
var raw: float = 0.0
var dealt_mult: float = 1.0
var is_dot: bool = false
var is_weapon_effect: bool = false
## A jump of the lightning sword's chain, which WeaponFxManager draws. Set along with is_weapon_effect.
var is_chain: bool = false
## The first hit of its chain: no lightning leads to it.
var opens_chain: bool = false
## The floating damage number of this hit stays longer and bigger (a very heavy skill hit).
var heavy_number: bool = false
## A hit of an active skill (skill_hit).
var is_skill: bool = false
## The skill it is a hit of, for its look (SkillHitFx) and its feel (SkillFeelFx); empty when nobody said.
var skill_id: StringName = &""
## A blow from afar: an arrow, a thrown thing, a beam, a rock out of the sky. It cannot be parried, however near who sent it stands.
var is_ranged: bool = false
## Above 0: the hit goes through every guard (a shield, a ward, an invulnerable spell), breaks it, and keeps the
## target from being warded again for that many game seconds.
var guard_break: float = 0.0
## A hit of a passive card. Passive cards never react to one, so they cannot set each other off.
var is_passive: bool = false
## Above 0: the hit takes this share of the commander's full HP whatever its armour, in place of amount. A dodge,
## a parry and a shield still stop it. Only the commander reads it.
var hp_share: float = 0.0
## Ignores resist, taken multipliers, armour and dodge: the Fortress's death penalty, a fall, a
## Hazard pillar. Built with true_damage().
var is_true: bool = false
## A tower hit: no damage type, so a boss's resisted type does not reduce it. The target's
## get_untyped_resist still applies (a Knight's invulnerability).
var typeless: bool = false
## A blast or a stomp: the hit target gets no slash spark (the area has its own telegraph).
var is_area: bool = false
## Poise this hit takes off a regular unit. Only the commander's sword hits set it.
var poise_damage: int = 0
## Metres a sword hit pushes the unit back (CharacterStats.sword_knockback_hit1..3); 0 for other hits.
var sword_knockback: float = 0.0
## Name the run statistics file this hit under when source cannot tell: the skill or passive card that dealt
## it, or the unit behind an area hit. Never read by combat.
var cause: StringName = &""
## Id of the enemy behind the hit, kept by what outlives it (an arrow, a bomb, a fire pool); empty when source tells.
var unit_id: StringName = &""
## Written by the commander's take_damage: a passive card parried it, so nothing else it brings (a slow, a stun, a pull) may follow.
var parried: bool = false
## Written by DamageCalc.resolve.
var resist: float = 1.0
var immune: bool = false


func _init(
	p_amount: int = 0,
	p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL,
	p_source: Variant = null,
	p_knockback_force: float = 0.0,
	p_hit_direction: Vector3 = Vector3.ZERO,
	p_hit_by_commander: bool = false
) -> void:
	amount = p_amount
	raw = float(p_amount)
	damage_type = p_damage_type
	source = (p_source as Node) if is_instance_valid(p_source) else null
	knockback_force = p_knockback_force
	hit_direction = p_hit_direction
	hit_by_commander = p_hit_by_commander or _check_is_commander_source(p_source)


## Unresolved hit: the receiver applies resist, taken_mult and rounding once.
static func outgoing(
	p_raw: float,
	p_dealt_mult: float,
	p_damage_type: Enums.DamageType,
	p_source: Variant = null,
	p_knockback_force: float = 0.0,
	p_hit_direction: Vector3 = Vector3.ZERO,
	p_is_dot: bool = false
) -> DamageInfo:
	var info := DamageInfo.new(0, p_damage_type, p_source, p_knockback_force, p_hit_direction)
	info.raw = p_raw
	info.dealt_mult = p_dealt_mult
	info.is_dot = p_is_dot
	info.amount = maxi(1, roundi(p_raw * p_dealt_mult)) if p_raw > 0.0 else 0
	return info


## A hit that ignores resist, taken multipliers, armour and dodge.
static func true_damage(p_amount: int, p_source: Variant = null) -> DamageInfo:
	var info := DamageInfo.new(p_amount, Enums.DamageType.PHYSICAL, p_source)
	info.is_true = true
	return info


## p_raw is the skill's damage in percent of the caster's Attack (attack_of). Percent bonuses (Sharpness)
## are not in it: they come through the dealt multiplier.
static func skill_hit(
	p_raw: float,
	p_dealt_mult: float,
	p_damage_type: Enums.DamageType,
	p_caster: Node,
	p_hit_direction: Vector3,
	p_is_dot: bool = false,
	p_skill_id: StringName = &""
) -> DamageInfo:
	var dealt_mult := p_dealt_mult
	var raw := p_raw * attack_of(p_caster) / 100.0
	if is_instance_valid(p_caster):
		if p_caster.has_method(&"get_weapon_dealt_bonus"):
			dealt_mult += float(p_caster.call(&"get_weapon_dealt_bonus"))
	var info := outgoing(raw, dealt_mult, p_damage_type, p_caster, 0.0, p_hit_direction, p_is_dot)
	info.is_skill = true
	info.skill_id = p_skill_id
	info.cause = p_skill_id
	return info


## The caster's Attack that damage percents are read against; the reference one without a caster that has it.
static func attack_of(p_caster: Node) -> float:
	if is_instance_valid(p_caster) and p_caster.has_method(&"get_attack"):
		return float(p_caster.call(&"get_attack"))
	return REFERENCE_STATS.attack if REFERENCE_STATS != null else 20.0


## Names the hit for the run statistics (see cause) and gives it back.
func caused_by(id: StringName) -> DamageInfo:
	cause = id
	return self


## Id of the enemy a node is, empty for anything else.
static func enemy_id_of(node: Variant) -> StringName:
	var unit := node as Enemy if is_instance_valid(node) else null
	return unit.data.id if unit != null and unit.data != null else &""


func is_from_commander() -> bool:
	if hit_by_commander:
		return true
	if source != null and is_instance_valid(source) and source.is_in_group(&"commander"):
		return true
	return false


func _check_is_commander_source(p_source: Variant) -> bool:
	if p_source is Node and is_instance_valid(p_source):
		return p_source.is_in_group(&"commander")
	if (p_source is String or p_source is StringName) and str(p_source).to_lower() == "commander":
		return true
	return false
