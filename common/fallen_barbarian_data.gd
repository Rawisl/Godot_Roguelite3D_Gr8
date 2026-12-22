class_name FallenBarbarianData
extends EnemyData

## The fallen barbarian (levels/cave/enemies/fallen_barbarian.gd): its whirl and chop. Damage is a
## multiple of its attack damage.

@export var spin_range: float = 2.7
@export var spin_radius: float = 3.2
@export var windup: float = 0.8
@export var spin_seconds: float = 0.9
@export var spin_hits: int = 2
@export var spin_damage: float = 0.65
## From the end of the whirl to the chop landing.
@export var chop_wait: float = 0.28
@export var chop_damage: float = 1.1
@export var chop_knockback: float = 4.0
@export var recover: float = 0.65
@export var spin_cooldown: float = 5.0
