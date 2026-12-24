class_name AssassinSkillData
extends EnemySkillData

## A dash that cuts what it passes; an elite dashes twice.

@export var dash_length: float = 0.0
@export var dash_width: float = 0.0
@export var dash_time: float = 0.0
@export var windup: float = 0.0
@export var damage: float = 0.0
@export var elite_dashes: int = 1
@export var elite_next_windup: float = 0.0
## Each dash of an elite.
@export var elite_damage: float = 0.0
@export var recover: float = 0.0
