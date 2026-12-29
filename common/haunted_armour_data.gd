class_name HauntedArmourData
extends EnemyData

## The haunted armour (levels/cave/enemies/haunted_armour.gd): its shield and how slowly it turns.

## Degrees of the front the shield covers.
@export var block_arc_deg: float = 150.0
@export var block_taken_mult: float = 0.2
## Radians a second.
@export var turn_rate: float = 1.5

@export_group("Elite: soul shield")
## Blows the raised shield drinks before it can throw them back, and the game seconds between two that count.
@export var soul_charges: int = 4
@export var soul_charge_gap: float = 0.4
## Full, it throws them at a commander this close.
@export var soul_range: float = 8.0
## Game seconds between two throws of any armours.
@export var soul_gap: float = 2.5
@export var soul_windup: float = 0.8
@export var soul_reach: float = 11.0
@export var soul_width: float = 2.4
@export var soul_speed: float = 17.0
## Multiple of its attack damage.
@export var soul_damage: float = 1.7
@export var soul_knockback: float = 8.0
## Its shield hangs at its side this long after the throw.
@export var soul_open_seconds: float = 3.0
