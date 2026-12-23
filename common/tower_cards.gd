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
## Arrow hits send lightning to the enemies near the one hit (Ten Set).
const CHAIN := &"tower_chain"
## Cannons fire a laser at the toughest enemy on the field instead of shells (Phao Laser).
const LASER := &"tower_laser"
## Weak, fast arrows that make the enemy take more damage from the commander (Ten Chi Diem). One level.
const MARK := &"tower_mark"
## Every few shots of an Arrow tower is a giant arrow (Cu Tien).
const GIANT := &"tower_giant"
## Every few seconds a shell that pulls enemies together takes the place of a Cannon's shot (Phao Trong Truong). One level.
const GRAVITY := &"tower_gravity"
const ALL: Array[StringName] = [UPGRADE_ARROW, UPGRADE_CANNON, WOUND, FROST, CHAIN, LASER, MARK, GIANT, GRAVITY]

## Slow source ids of Enemy.apply_slow.
const SLOW_SOURCE_FROST_CARD := &"frost_card"

const WOUND_DURATION := 3.0
const FROST_DURATION := 2.0
const MARK_DURATION := 5.0
## Game seconds between two laser shots, at any tower level.
const LASER_INTERVAL := 2.0
## Seconds the cannon turns to its target before the beam leaves.
const LASER_WINDUP := 0.25
## Share of its own fire each further cannon adds to an enemy another cannon already burns.
const LASER_FIRE_SHARE := 0.5
## How long the laser's fire burns an enemy, and how long the hole it leaves stays.
const BURN_DURATION := 3.0
const HOLE_DURATION := 3.0
## Game seconds the gravity shell's field stays open, and the even parts its damage comes in.
const GRAVITY_TIME := 1.5
const GRAVITY_HITS := 5
const _WOUND_DATA := preload("res://data/skills/tower_wound.tres")
const _FROST_DATA := preload("res://data/skills/tower_frost.tres")
const _CHAIN_DATA := preload("res://data/skills/tower_chain.tres")
const _LASER_DATA := preload("res://data/skills/tower_laser.tres")
const _MARK_DATA := preload("res://data/skills/tower_mark.tres")
const _GIANT_DATA := preload("res://data/skills/tower_giant.tres")
const _GRAVITY_DATA := preload("res://data/skills/tower_gravity.tres")

## Extra damage taken by a wounded enemy at card level 1..3 (5 / 10 / 20%).
static func wound_pct(level: int) -> float:
	return _WOUND_DATA.get_value(&"wound_pct", level)

## Slow of a Cannon explosion at card level 1..3 (10 / 20 / 30%).
static func frost_pct(level: int) -> float:
	return _FROST_DATA.get_value(&"frost_pct", level)

## Ten Set at card level 1..3: damage_pct (share of the arrow's damage), jumps, jump_range (metres).
static func chain_value(key: StringName, level: int) -> float:
	return _CHAIN_DATA.get_value(key, level)

## Phao Laser at card level 1..3: damage_mult and burn_pct (shares of the tower's damage), hole_radius (metres).
static func laser_value(key: StringName, level: int) -> float:
	return _LASER_DATA.get_value(key, level)

## Ten Chi Diem: arrow_damage_cut, fire_rate_bonus, commander_bonus (per arrow) and commander_bonus_max.
static func mark_value(key: StringName, level: int) -> float:
	return _MARK_DATA.get_value(key, level)

## Cu Tien at card level 1..3: every_shots, size_mult (size and damage), range_mult.
static func giant_value(key: StringName, level: int) -> float:
	return _GIANT_DATA.get_value(key, level)

## Phao Trong Truong: interval (seconds), damage_mult (share of the tower's damage), radius (metres), pull_speed.
static func gravity_value(key: StringName, level: int) -> float:
	return _GRAVITY_DATA.get_value(key, level)

## Times the card was picked in the run the tree is playing; 0 without a RunState.
static func card_level(tree: SceneTree, card: StringName) -> int:
	if tree == null:
		return 0
	var rs := tree.get_first_node_in_group(&"run_state")
	if rs == null or not (&"skill_state" in rs):
		return 0
	var state := rs.get(&"skill_state") as RunSkillState
	return int(state.levels.get(card, 0)) if state != null else 0
