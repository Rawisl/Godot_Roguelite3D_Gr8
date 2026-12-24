class_name UndeadSkillData
extends EnemySkillData

## A scythe thrown straight out and back.

@export var min_range: float = 0.0
@export var windup: float = 0.0
## It turns this far behind where the commander stood.
@export var overshoot: float = 0.0
## Average speed; it leaves the hand and comes back to it twice as fast, and all but stops at the far end.
@export var speed: float = 0.0
@export var blade_radius: float = 0.0
## At most one hit out and one back.
@export var damage: float = 0.0
