class_name FallenBarbarianData
extends EnemyData

## The fallen barbarian (levels/cave/enemies/fallen_barbarian.gd): its whirl, the chop that ends it and the split
## the chop sends on. Damage is a multiple of its attack damage.

## It winds up with the commander this close, and bores in on them as it whirls.
@export var spin_range: float = 5.0
@export var spin_radius: float = 2.8
@export var windup: float = 0.8
@export var spin_seconds: float = 1.2
@export var spin_hits: int = 3
@export var spin_damage: float = 0.45
## Metres a second as it whirls: slower than the commander runs.
@export var spin_advance: float = 4.8
## From the end of the whirl to the chop landing: the axe goes up, and the split's strip turns red.
@export var chop_wait: float = 0.55
@export var chop_damage: float = 1.1
@export var chop_knockback: float = 4.0
## The split runs on from the edge of the chop.
@export var split_reach: float = 7.0
@export var split_width: float = 1.6
@export var split_speed: float = 20.0
@export var split_damage: float = 0.9
@export var split_knockback: float = 3.0
@export var recover: float = 0.75
@export var spin_cooldown: float = 5.0

@export_group("Elite: berserk")
## Under this share of its HP it whirls after the commander without a stop.
@export var berserk_below_hp: float = 0.5
@export var berserk_range: float = 9.0
@export var berserk_windup: float = 1.0
@export var berserk_seconds: float = 4.0
## Metres a second as it whirls: slower than the commander runs.
@export var berserk_speed: float = 4.6
@export var berserk_radius: float = 2.6
@export var berserk_tick: float = 0.5
@export var berserk_damage: float = 0.6
## Dizzy from it afterwards: it stands there and does nothing.
@export var dizzy_seconds: float = 2.0
@export var berserk_cooldown: float = 12.0
