class_name SacrificeHierophantData
extends DemonBossData
## The Sacrifice Hierophant's numbers that no other boss has. What a move shares with every other boss is in its
## DemonBossMove.

@export_group("Sacrifice")
## Each Dark Seal adds this share to its sacrifice moves, up to so many seals.
@export var notch_bonus: float = 0.12
@export var notch_cap: int = 5
## Metres of the ring of sacrifice it carries with it, and how near the commander must be for it to stay where it is
## in the first stage.
@export var ring_radius: float = 4.5
@export var stand_reach: float = 13.0

@export_group("Blood Orbs")
## Metres a second, how fast an orb turns after its prey (radians a second), and the game seconds it lives.
@export var orb_speed: float = 4.4
@export var orb_turn: float = 1.5
@export var orb_life: float = 6.0

@export_group("Demons")
## How far a demon may stand from the commander to be blown up beside it.
@export var victim_reach: float = 5.0
## How far off a demon may be to trade places with, and the least that is worth it.
@export var trade_reach: float = 22.0
@export var trade_least: float = 5.0

@export_group("Offerlings")
## Metres from the ring they rise at, how near they come to kneel, and the most on the field at once.
@export var offering_distance: float = 10.0
@export var offering_touch: float = 3.0
@export var offering_most: int = 4
## Share of its whole core one that arrives gives back.
@export var offering_heal: float = 0.05

@export_group("Altar")
@export var altar_scene: PackedScene
@export var altar_distance: float = 8.0
## What it takes of any damage while its altar stands.
@export_range(0.0, 1.0) var shield_taken: float = 0.4

@export_group("Blood Chain")
## Game seconds between two pulls at a commander beyond the length of the chain.
@export var chain_interval: float = 1.0
## Metres past its length the chain still catches at the end of the wind-up; farther off it finds nobody.
@export var chain_slack: float = 2.0

@export_group("Black Spots")
@export var spot_reach: float = 9.0

@export_group("Blood Rain")
@export var rain_ring: float = 3.6

@export_group("Seal of Death")
## How near the commander demons count for the seal, how many must be there for it to be laid, and how many of them
## slain, or how many hits on the boss, break it.
@export var seal_reach: float = 7.0
@export var seal_demons: int = 3
@export var seal_kills: int = 2
@export var seal_hits: int = 3

@export_group("Last Rite")
## Share of its whole HP it bleeds each game second, and the share it never bleeds below.
@export var rite_bleed: float = 0.008
@export var rite_floor: float = 0.04
## Where the first band of a pulse starts and how wide each is, how many it has, and the game seconds each shows
## before it strikes.
@export var rite_from: float = 1.0
@export var rite_band: float = 2.4
@export var rite_steps: int = 5
@export var rite_step_time: float = 0.75

@export_group("Feel")
## What each blow does to the camera and to the clock, by the name it is played under (HierophantFeel): a move's id, or one of
## stage, chain_yank, drain_beat, rite_pulse, rite_last, seal_collapse, altar_broken, seal_broken, death_blow, death_pull, death_last,
## scythe_fall.
@export var impacts: Dictionary[StringName, BossImpact] = {}
