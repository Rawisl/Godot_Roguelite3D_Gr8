class_name UndeadSkillData
extends EnemySkillData

## A scythe thrown straight out and back.

@export var min_range: float = 2.5
@export var windup: float = 0.5
## It turns this far behind where the commander stood.
@export var overshoot: float = 1.5
## Average speed; it leaves the hand and comes back to it twice as fast, and all but stops at the far end.
@export var speed: float = 9.0
@export var blade_radius: float = 0.8
## At most one hit out and one back.
@export var damage: float = 1.0
