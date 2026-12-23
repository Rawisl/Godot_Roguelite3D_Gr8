class_name CaveBroodData
extends EnemyData

## The cocoon and rift of the underground map (levels/cave/brood.gd).

@export var fall_seconds: float = 1.5
@export var cocoon_seconds: float = 14.0
## A rift's health over the cocoon's.
@export var rift_hp_factor: float = 3.5
## A warder (the two-headed giant) this close shields the source.
@export var ward_radius: float = 9.0
@export var ward_taken_mult: float = 0.4
