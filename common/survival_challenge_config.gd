class_name SurvivalChallengeConfig
extends Resource
## Numbers of the survival challenge that follows the campaign: how many points each stage takes to clear,
## how much stronger the units get at each, how fast they come, and the look of the dome and the arrival.
## Hand written (data/config/survival_challenge.tres). A stage is one whole step of the multiplier:
## stage 1 runs from 1.0x to 2.0x, stage 2 from 2.0x to 3.0x, and so on. Every unit brought down gives
## points by its tier and moves the multiplier on.

## Points that clear stage 1, stage 2, ...; the last number serves every stage after.
@export var stage_points: PackedInt32Array = PackedInt32Array([75, 100, 150])
## Points of a unit brought down: tier C, B and A. A unit in neither list is tier C.
@export var points_tier_c: int = 1
@export var points_tier_b: int = 2
@export var points_tier_a: int = 3
@export var tier_b_units: Array[StringName] = [&"undead", &"captain", &"assassin", &"rider", &"sniper"]
@export var tier_a_units: Array[StringName] = [&"brute", &"knight", &"bulwark"]
## Seconds the units of the old stage take to go, one after another, once a new stage began; the new
## units are already coming out.
@export var retire_time: float = 12.0
@export_group("Units")
## Factors of each stage over the stage before it; stage 1 uses the numbers of the last scripted wave.
@export var hp_step: float = 1.4
@export var damage_step: float = 1.25
## Added to the speed factor per stage, and the highest the speed factor reaches (2 is twice the speed).
@export var speed_step: float = 0.15
@export var speed_cap: float = 1.8
## Seconds between two units in stage 1, the factor each stage gives that time, and the shortest.
@export var spawn_interval: float = 1.4
@export var spawn_interval_step: float = 0.87
@export var spawn_interval_min: float = 0.35
## Most units alive at once.
@export var max_alive: int = 45
## Share of the units that run for the point ahead of the commander instead of its back, and the range
## of how far ahead each one looks (a factor of its time to get there).
@export_range(0.0, 1.0) var intercept_chance: float = 0.6
@export var intercept_bias_min: float = 0.6
@export var intercept_bias_max: float = 1.3
@export_group("Commander")
## Seconds of the Recall Scroll cast during the challenge.
@export var recall_cast_time: float = 0.3
## Metres past the edge of the magic circle where the commander is put at the start.
@export var start_distance: float = 14.0
## Seconds the commander takes to melt away in the old place, and to rise in the new one.
@export var leave_time: float = 0.6
@export var arrive_time: float = 0.8
@export_group("Look")
## The dome and the magic circle under it: they reach dome_margin metres past the farthest point of
## the Fortress quarter. Walking into the circle ends the challenge.
@export var dome_rim_color := Color(0.55, 0.85, 1.0, 1.0)
@export var dome_fill_color := Color(0.25, 0.55, 0.9, 1.0)
@export var dome_margin: float = 11.0
## The dome is clear from dome_fade_top up (a share of its height) and gone below dome_fade_bottom.
@export var dome_fade_bottom: float = 0.04
@export var dome_fade_top: float = 0.8
@export var dome_fade_curve: float = 1.8
@export var circle_color := Color(0.55, 0.9, 1.0, 1.0)
## Radians per second the runes of the circle turn.
@export var circle_spin_speed: float = 0.25
## The light column and the ring of the arrival.
@export var arrival_color := Color(0.55, 0.9, 1.0, 1.0)
@export var arrival_beam_height: float = 7.0
@export var arrival_ring_radius: float = 6.0
@export var arrival_ring_time: float = 0.7


## Points that clear the stage.
func points_needed(stage: int) -> int:
	if stage_points.is_empty():
		return 100
	return maxi(stage_points[mini(maxi(stage, 1), stage_points.size()) - 1], 1)


## Points of a unit brought down, by its tier.
func points_for(unit_id: StringName) -> int:
	if unit_id in tier_a_units:
		return points_tier_a
	if unit_id in tier_b_units:
		return points_tier_b
	return points_tier_c


func hp_mult(stage: int) -> float:
	return pow(hp_step, maxi(stage, 1) - 1)


func damage_mult(stage: int) -> float:
	return pow(damage_step, maxi(stage, 1) - 1)


func speed_mult(stage: int) -> float:
	return minf(1.0 + speed_step * float(maxi(stage, 1) - 1), speed_cap)


## Seconds between two units in the stage.
func spawn_interval_at(stage: int) -> float:
	return maxf(spawn_interval * pow(spawn_interval_step, maxi(stage, 1) - 1), spawn_interval_min)
