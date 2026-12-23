class_name UndeadSkillData
extends EnemySkillData

## A scythe thrown out along one half circle and back along the other.

@export var min_range: float = 2.5
@export var windup: float = 0.5
## The far end of the circle lies this far behind the commander.
@export var overshoot: float = 1.0
@export var speed: float = 9.0
@export var blade_radius: float = 0.8
## At most one hit out and one back.
@export var damage: float = 1.0
