class_name HauntedArmourData
extends EnemyData

## The haunted armour (levels/cave/enemies/haunted_armour.gd): its shield and how slowly it turns.

## Degrees of the front the shield covers.
@export var block_arc_deg: float = 150.0
@export var block_taken_mult: float = 0.2
## Radians a second.
@export var turn_rate: float = 1.5

@export_group("Elite: shields for allies")
## Allies it shields at a time, the nearest first.
@export var ward_allies: int = 2
@export var ward_radius: float = 7.0
@export var ward_windup: float = 0.5
@export var ward_cooldown: float = 6.0
