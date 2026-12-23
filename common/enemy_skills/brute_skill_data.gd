class_name BruteSkillData
extends EnemySkillData

## A shield that takes one blow of the commander and answers with a shock line.

@export var guard_time: float = 3.0
@export var guard_arc_deg: float = 180.0
## How fast it comes round to face the commander behind its shield.
@export var guard_turn_deg: float = 90.0
@export var counter_windup: float = 1.0
@export var line_length: float = 8.0
@export var line_width: float = 2.0
@export var line_damage: float = 1.5
@export var line_knockback: float = 4.0
@export var recover: float = 0.6
