class_name SnowTrollData
extends EnemyData

## The snow troll (levels/cave/enemies/snow_troll.gd): its frenzy and how it heals. Damage is a
## multiple of its attack damage. The moments its blows land stay with the clips, in the script.

@export var frenzy_range: float = 5.5
@export var roar_seconds: float = 0.9
@export var pounds: int = 2
@export var pound_step: float = 1.8
@export var pound_ahead: float = 1.3
@export var pound_radius: float = 1.9
@export var pound_damage: float = 0.7
@export var smash_ahead: float = 1.8
@export var smash_radius: float = 2.6
@export var smash_damage: float = 1.3
@export var smash_knockback: float = 5.0
@export var recover: float = 0.55
@export var frenzy_cooldown: float = 7.0
## Seconds unhurt before it heals.
@export var regen_after: float = 3.0
## Share of its full health a second.
@export var regen_rate: float = 0.06
