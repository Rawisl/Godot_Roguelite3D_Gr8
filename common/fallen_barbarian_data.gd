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
