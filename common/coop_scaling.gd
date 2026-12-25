class_name CoopScaling
extends Resource
## How the enemies of a co-op run grow with its players, on top of the rules of the map being played
## (GameModeData). Each list holds one factor per number of players, the first for somebody alone.

const PATH := "res://data/config/coop_scaling.tres"

## HP of every unit but the bosses.
@export var enemy_hp: Array[float] = [1.0]
## Units of a normal wave.
@export var enemy_count: Array[float] = [1.0]
## What a hit does to a commander, a tower or the Fortress.
@export var enemy_damage: Array[float] = [1.0]
@export var boss_hp: Array[float] = [1.0]
## What the Fortress pays for one fall of one commander.
@export var fall_cost: Array[float] = [1.0]


static func load_default() -> CoopScaling:
	return load(PATH) as CoopScaling


static func of(factors: Array[float], players: int) -> float:
	return factors[clampi(players, 1, factors.size()) - 1] if not factors.is_empty() else 1.0


## Sets the rules of a run to those of its map for so many players. map_rules is only read.
func apply(rules: GameModeData, map_rules: GameModeData, players: int) -> void:
	rules.enemy_hp_mult = map_rules.enemy_hp_mult * of(enemy_hp, players)
	rules.enemy_count_mult = map_rules.enemy_count_mult * of(enemy_count, players)
	rules.damage_to_commander_mult = map_rules.damage_to_commander_mult * of(enemy_damage, players)
	rules.damage_to_fortress_mult = map_rules.damage_to_fortress_mult * of(enemy_damage, players)
	rules.boss_hp_mult = map_rules.boss_hp_mult * of(boss_hp, players)
	rules.commander_fall_cost_pct = map_rules.get_fall_cost() * of(fall_cost, players)
