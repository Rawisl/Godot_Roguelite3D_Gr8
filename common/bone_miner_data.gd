class_name BoneMinerData
extends EnemyData

## The miner (levels/cave/enemies/miner.gd). Damage is a multiple of its attack damage.

@export_group("Elite: burrow")
@export var burrow_range: float = 11.0
## Nearer than this it just swings.
@export var burrow_min_range: float = 3.0
@export var dig_seconds: float = 0.6
@export var burrow_speed: float = 8.0
@export var burrow_max_seconds: float = 2.5
## Metres past the commander it comes up, on the side away from where it dug in.
@export var rise_behind: float = 1.4
@export var rise_warning: float = 0.75
@export var rise_radius: float = 1.9
@export var rise_damage: float = 2.0
@export var rise_knockback: float = 3.0
@export var burrow_recover: float = 0.7
@export var burrow_cooldown: float = 8.0
## Game seconds between the burrows of any two miners.
@export var burrow_gap: float = 3.0
