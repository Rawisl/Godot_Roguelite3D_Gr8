class_name CaveTwoHeadBossData
extends CaveBossData

## The cave's two-headed bosses (levels/cave/enemies/two_head_boss.gd): the Jailer, the Shield and the
## Priest. Their walk and their shared swing.

## Metres a second the walking clip covers at speed 1.
@export var walk_speed: float = 2.0

## The swing: metres, degrees, seconds of warning and share of the data's damage.
@export var swing_reach: float = 4.2
@export var swing_arc: float = 200.0
@export var swing_warning: float = 0.75
@export var swing_damage: float = 1.0
@export var swing_knockback: float = 9.0
