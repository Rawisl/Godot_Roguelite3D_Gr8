class_name ScaleConfig
extends Resource

## Endless wave difficulty scale configuration 
## Tunable in .tres resource file

@export_group("Budget & Duration")
@export var budget_base: float = 8.0
@export var budget_linear: float = 2.2
@export var budget_quadratic: float = 0.05
@export var scale_soft_cap_wave: int = 40
@export var budget_soft_cap_factor: float = 0.5
@export var spawn_duration_base: float = 15.0
@export var spawn_duration_linear: float = 0.5
@export var spawn_duration_min: float = 15.0
@export var spawn_duration_max: float = 45.0

@export_group("Multipliers")
@export var hp_mult_base: float = 1.0
@export var hp_mult_linear: float = 0.10
@export var hp_mult_quadratic: float = 0.004

@export var dmg_mult_base: float = 1.0
@export var dmg_mult_linear: float = 0.06
@export var dmg_mult_quadratic: float = 0.002

@export var speed_mult_base: float = 1.0
@export var speed_mult_linear: float = 0.005
@export var speed_mult_max: float = 1.25

@export_group("Reward Scale")
@export var gold_growth_per_wave: float = 0.04

# Backward compatibility
@export var hp_growth_per_wave: float = 0.08
@export var damage_growth_per_wave: float = 0.05

@export_group("Endless")
## Endless waves read the wave formulas above this many waves further on, so the first one is as strong as the wave
## after the old thirty.
@export var endless_wave_offset: int = 12
## Budget of an endless wave: the budget formula times this.
@export var endless_budget_mult: float = 1.15
## Share of that budget each tier gets (C is the weak tier, A the strongest).
@export var endless_share_c: float = 0.10
@export var endless_share_b: float = 0.45
@export var endless_share_a: float = 0.45
## Most units of the C type of one wave, so cheap Grunts and Suicide Squads stay rare.
@export var endless_c_max_units: int = 4
## Types of each tier in a wave: always one C, endless_b_types B and 1 to endless_a_types_max A.
@export var endless_b_types: int = 2
@export var endless_a_types_max: int = 2
## A unit type may come out at most this many times its max_per_wave.
@export var endless_max_per_wave_mult: int = 3
## HP and damage multipliers grow from the last scripted wave by 1 + linear * n + quadratic * n^2,
## n being the waves past victory_wave. No hit-count rule: they just climb every wave.
@export var endless_hp_linear: float = 0.05
@export var endless_hp_quadratic: float = 0.0008
@export var endless_dmg_linear: float = 0.035
@export var endless_dmg_quadratic: float = 0.0006
## Spawn zones an endless wave uses at the least (a boss wave keeps the main one).
@export var endless_min_lanes: int = 2
## Waves 1..victory_wave that are not boss waves send this many times the units of their WaveScript
## row (rounded). Each flag unit then pays the share of its kill rewards (gold, XP, prestige,
## Mithril chance) that keeps the wave's total what it was at 1x, so the economy does not move.
@export var enemy_count_mult: float = 1.4
## Spawn zones of waves 1..victory_wave, boss waves included: (from this wave on, fewest, most), in order of the
## wave. Each wave draws a number between the two; a level with fewer zones uses all it has.
@export var wave_lanes: Array[Vector3i] = [Vector3i(1, 1, 1), Vector3i(5, 1, 2), Vector3i(9, 2, 2), Vector3i(15, 1, 3)]
## Elites of waves 1..victory_wave: each wave that is not a boss wave picks this many of its flag
## units to come out elite (bigger, more HP and damage, a purple aura), all in the last
## elite_tail_share of the wave so they close it. Boss waves never have one, nor does the
## background stream.
@export var elite_per_wave_min: int = 1
@export var elite_per_wave_max: int = 2
@export var elite_tail_share: float = 0.25
@export var elite_hp_mult: float = 2.5
@export var elite_damage_mult: float = 1.5
## What an elite hits the Fortress for, next to a normal unit of its type, on every wave (endless
## included). It replaces elite_damage_mult and endless_elite_damage_mult there.
@export var elite_fortress_damage_mult: float = 1.07
@export var elite_size: float = 1.5
## Endless elites: each endless wave rolls its elite share in this range instead of a fixed count;
## so many of them come out that they are weaker than the elites above.
@export var endless_elite_chance_min: float = 0.3
@export var endless_elite_chance_max: float = 0.5
@export var endless_elite_hp_mult: float = 1.6
@export var endless_elite_damage_mult: float = 1.25
@export var endless_elite_size: float = 1.3
## Endless boss waves pick one of these at random, each equally likely. A big boss has more HP and
## is bigger. The hidden boss of the WaveManager can take the place of the pick: each boss wave rolls
## endless_hidden_boss_chance until it has come once in its block of endless_hidden_boss_block waves
## (19-38, 39-58, ...). It never comes out big.
@export var endless_boss_ids: Array[StringName] = [&"bulwark", &"skeletal_centipede"]
@export var endless_hidden_boss_chance: float = 0.25
@export var endless_hidden_boss_block: int = 20
@export var endless_boss_big_chance: float = 0.35
@export var endless_boss_big_hp_mult: float = 1.5
@export var endless_boss_big_size: float = 1.25


## Raw unrounded budget formula f(w) = budget_base + budget_linear*(w-1) + budget_quadratic*(w-1)^2
func get_raw_budget(wave: int) -> float:
	var x: float = float(maxi(1, wave) - 1)
	return budget_base + budget_linear * x + budget_quadratic * (x * x)


## After scale_soft_cap_wave (40), growth is reduced by budget_soft_cap_factor (0.5):
## budget(w) = round(f(40) + budget_soft_cap_factor * (f(w) - f(40)))
func get_budget(wave: int) -> int:
	var w: int = maxi(1, wave)
	if w <= scale_soft_cap_wave:
		return int(round(get_raw_budget(w)))
	var f_cap: float = get_raw_budget(scale_soft_cap_wave)
	var f_w: float = get_raw_budget(w)
	return int(round(f_cap + budget_soft_cap_factor * (f_w - f_cap)))


## spawn_duration(w) = clamp(15 + 0.5(w-1), 15, 45)
func get_spawn_duration(wave: int) -> float:
	var x: float = float(maxi(1, wave) - 1)
	return clampf(spawn_duration_base + spawn_duration_linear * x, spawn_duration_min, spawn_duration_max)


## hp_mult(w) = 1 + 0.10(w-1) + 0.004(w-1)^2
func get_hp_mult(wave: int) -> float:
	var x: float = float(maxi(1, wave) - 1)
	return hp_mult_base + hp_mult_linear * x + hp_mult_quadratic * (x * x)


## dmg_mult(w) = 1 + 0.06(w-1) + 0.002(w-1)^2 
func get_dmg_mult(wave: int) -> float:
	var x: float = float(maxi(1, wave) - 1)
	return dmg_mult_base + dmg_mult_linear * x + dmg_mult_quadratic * (x * x)


## Fewest and most spawn zones of a scripted wave, from the last row of wave_lanes it has reached; one without a row.
func get_lane_range(wave: int) -> Vector2i:
	var lanes := Vector2i.ONE
	for row in wave_lanes:
		if wave >= row.x:
			lanes = Vector2i(row.y, row.z)
	return lanes


## speed_mult(w) = min(1.25, 1 + 0.005(w-1)) 
func get_speed_mult(wave: int) -> float:
	var x: float = float(maxi(1, wave) - 1)
	return minf(speed_mult_max, speed_mult_base + speed_mult_linear * x)


## gold_reward(w) = gold_reward_base * (1 + 0.04(w-1))
func get_gold_reward(base_gold: int, wave: int) -> int:
	var mult: float = 1.0 + gold_growth_per_wave * float(maxi(1, wave) - 1)
	return int(round(float(base_gold) * mult))


## Budget of an endless wave.
func get_endless_budget(wave: int) -> int:
	return int(round(float(get_budget(wave)) * endless_budget_mult))


## hp_mult of an endless wave: base (the last scripted wave) times its growth over waves_past waves.
func get_endless_hp_mult(base: float, waves_past: int) -> float:
	var n: float = float(maxi(0, waves_past))
	return base * (1.0 + endless_hp_linear * n + endless_hp_quadratic * n * n)


func get_endless_dmg_mult(base: float, waves_past: int) -> float:
	var n: float = float(maxi(0, waves_past))
	return base * (1.0 + endless_dmg_linear * n + endless_dmg_quadratic * n * n)


func get_scale_summary(wave: int) -> Dictionary:
	return {
		"wave": wave,
		"budget": get_budget(wave),
		"spawn_duration": get_spawn_duration(wave),
		"hp_mult": get_hp_mult(wave),
		"dmg_mult": get_dmg_mult(wave),
		"speed_mult": get_speed_mult(wave)
	}
