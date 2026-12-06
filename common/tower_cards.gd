class_name TowerCards
extends RefCounted
## The four tower reward cards and what their levels do. Cards are STAT cards without a skill slot;
## the level is the number of times the card was picked this run (RunSkillState.levels).

## Upgrades one random standing Arrow / Cannon tower below level 3 by one level.
const UPGRADE_ARROW := &"tower_upgrade_arrow"
const UPGRADE_CANNON := &"tower_upgrade_cannon"
## Arrow hits make the enemy take more damage for a short time (Trong thuong).
const WOUND := &"tower_wound"
## Cannon explosions slow enemies (Bang gia).
const FROST := &"tower_frost"
const ALL: Array[StringName] = [UPGRADE_ARROW, UPGRADE_CANNON, WOUND, FROST]

## Slow source ids of Enemy.apply_slow.
const SLOW_SOURCE_FROST_CARD := &"frost_card"

const WOUND_DURATION := 3.0
const FROST_DURATION := 2.0
const _WOUND_DATA := preload("res://data/skills/tower_wound.tres")
const _FROST_DATA := preload("res://data/skills/tower_frost.tres")

## Extra damage taken by a wounded enemy at card level 1..3 (5 / 10 / 20%).
static func wound_pct(level: int) -> float:
	return _WOUND_DATA.get_value(&"wound_pct", level)

## Slow of a Cannon explosion at card level 1..3 (10 / 20 / 30%).
static func frost_pct(level: int) -> float:
	return _FROST_DATA.get_value(&"frost_pct", level)

## Times the card was picked in the run the tree is playing; 0 without a RunState.
static func card_level(tree: SceneTree, card: StringName) -> int:
	if tree == null:
		return 0
	var rs := tree.get_first_node_in_group(&"run_state")
	if rs == null or not (&"skill_state" in rs):
		return 0
	var state := rs.get(&"skill_state") as RunSkillState
	return int(state.levels.get(card, 0)) if state != null else 0
