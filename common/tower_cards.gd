class_name TowerCards
extends RefCounted
## The tower reward cards and what their levels do. Cards are STAT cards without a skill slot;
## the level is the number of times the card was picked this run (RunSkillState.levels).

## Upgrades one random standing Arrow / Cannon tower below level 3 by one level.
const UPGRADE_ARROW := &"tower_upgrade_arrow"
const UPGRADE_CANNON := &"tower_upgrade_cannon"
## Arrow hits make the enemy take more damage for a short time (Trong thuong).
const WOUND := &"tower_wound"
## Cannon explosions slow enemies (Bang gia).
const FROST := &"tower_frost"
## Arrow hits send weak lightning to the enemies near the one hit; enough zaps stun (Loi Tien).
const CHAIN := &"tower_chain"
## Cannons fire a laser at the toughest enemy on the field instead of shells (Phao Laser).
const LASER := &"tower_laser"
## Weak, fast arrows that make the enemy take more damage from the commander (Ten Chi Diem). One level.
const MARK := &"tower_mark"
## Every few shots of an Arrow tower is a giant arrow at the thickest group, which throws it back (Cu Tien).
const GIANT := &"tower_giant"
## Every few seconds a shell that pulls enemies together takes the place of a Cannon's shot (Phao Trong Truong). One level.
const GRAVITY := &"tower_gravity"
## Every few seconds a smoke shell takes the place of a Cannon's shot; enemies in its cloud deal less damage (Dan Khoi). One level.
const SMOKE := &"tower_smoke"
const ALL: Array[StringName] = [UPGRADE_ARROW, UPGRADE_CANNON, WOUND, FROST, CHAIN, LASER, MARK, GIANT, GRAVITY, SMOKE]

## Slow source ids of Enemy.apply_slow.
const SLOW_SOURCE_FROST_CARD := &"frost_card"
const SLOW_SOURCE_LASER_HOLE := &"laser_hole"

const WOUND_DURATION := 3.0
const FROST_DURATION := 2.0
## Seconds the cannon turns to its target before the beam leaves.
const LASER_WINDUP := 0.25
## The even parts the damage of the gravity shell's field comes in.
const GRAVITY_HITS := 5
const _WOUND_DATA := preload("res://data/skills/tower_wound.tres")
const _FROST_DATA := preload("res://data/skills/tower_frost.tres")
const _CHAIN_DATA := preload("res://data/skills/tower_chain.tres")
const _LASER_DATA := preload("res://data/skills/tower_laser.tres")
const _MARK_DATA := preload("res://data/skills/tower_mark.tres")
const _GIANT_DATA := preload("res://data/skills/tower_giant.tres")
const _GRAVITY_DATA := preload("res://data/skills/tower_gravity.tres")
const _SMOKE_DATA := preload("res://data/skills/tower_smoke.tres")

## Extra damage taken by a wounded enemy at card level 1..3 (5 / 10 / 20%).
static func wound_pct(level: int) -> float:
	return _WOUND_DATA.get_value(&"wound_pct", level)

## Slow of a Cannon explosion at card level 1..3 (10 / 20 / 30%).
static func frost_pct(level: int) -> float:
	return _FROST_DATA.get_value(&"frost_pct", level)

## Bang gia on an enemy a cannon hit: the slow, and less healing for as long.
static func apply_frost(e: Enemy, level: int) -> void:
	if level <= 0:
		return
	e.apply_slow(frost_pct(level), FROST_DURATION, -1, SLOW_SOURCE_FROST_CARD)
	e.apply_heal_cut(_FROST_DATA.get_value(&"heal_cut", level), FROST_DURATION, FROST)

## Loi Tien at card level 1..3: damage_pct (share of the arrow's damage), jumps, jump_range (metres), stacks
## (zaps that stun), stack_duration (game seconds they last without a new one), stun (game seconds).
static func chain_value(key: StringName, level: int) -> float:
	return _CHAIN_DATA.get_value(key, level)

## Phao Laser at card level 1..3: damage_mult and burn_pct (shares of the tower's damage), hole_radius (metres),
## interval (game seconds between two shots, at any tower level), fire_duration (how long the fire burns an
## enemy), hole_every (shots that leave one hole), hole_duration, hole_slow (share of speed lost in it), heal_cut (share of healing lost in it), fire_share (what each further cannon adds of its own fire to an enemy already burning).
static func laser_value(key: StringName, level: int) -> float:
	return _LASER_DATA.get_value(key, level)

## Phao Laser at the level held now; at level 1 without the card, for a fire that is still out.
static func laser_now(tree: SceneTree, key: StringName) -> float:
	return laser_value(key, maxi(1, card_level(tree, LASER)))

## Ten Chi Diem: arrow_damage_cut, fire_rate_bonus, commander_bonus (per arrow), commander_bonus_max
## and mark_duration (game seconds).
static func mark_value(key: StringName, level: int) -> float:
	return _MARK_DATA.get_value(key, level)

## Cu Tien at card level 1..3: every_shots, size_mult (looks only), range_mult, radius (metres round the hit),
## push (metres) and stun (game seconds).
static func giant_value(key: StringName, level: int) -> float:
	return _GIANT_DATA.get_value(key, level)

## Phao Trong Truong: interval (seconds), damage_mult (share of the tower's damage), radius (metres), pull_speed,
## field_time (game seconds the field stays open).
static func gravity_value(key: StringName, level: int) -> float:
	return _GRAVITY_DATA.get_value(key, level)

## Dan Khoi: interval (seconds), radius (metres), cloud_time (game seconds), weaken_pct (share of their damage
## enemies in it lose), boss_share (how much of that a boss loses) and heal_cut (share of healing lost in it).
static func smoke_value(key: StringName, level: int) -> float:
	return _SMOKE_DATA.get_value(key, level)

## Times the card was picked in the run the tree is playing; 0 without a RunState.
static func card_level(tree: SceneTree, card: StringName) -> int:
	if tree == null:
		return 0
	var rs := tree.get_first_node_in_group(&"run_state")
	if rs == null or not (&"skill_state" in rs):
		return 0
	var state := rs.get(&"skill_state") as RunSkillState
	return int(state.levels.get(card, 0)) if state != null else 0
