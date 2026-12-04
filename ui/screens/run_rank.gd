class_name RunRank
extends RefCounted
## Rank letters of the victory panel (by the time the victory wave took) and of the endless end
## panel (by the wave reached). Thresholds live in GameConfig.

const VICTORY_RANKS := ["A", "B", "C"]
const ENDLESS_RANKS := ["A+", "S", "S+", "SS", "SSS"]


## A up to victory_rank_a_time seconds, B up to victory_rank_b_time, C after that.
static func victory_rank(run_elapsed: float) -> String:
	if run_elapsed <= GameConfig.victory_rank_a_time:
		return VICTORY_RANKS[0]
	if run_elapsed <= GameConfig.victory_rank_b_time:
		return VICTORY_RANKS[1]
	return VICTORY_RANKS[2]


## The highest rank whose lowest wave was reached; empty below the first one.
static func endless_rank(wave: int) -> String:
	var rank := ""
	var waves := GameConfig.endless_rank_waves
	for i in mini(waves.size(), ENDLESS_RANKS.size()):
		if wave >= waves[i]:
			rank = ENDLESS_RANKS[i]
	return rank
