class_name SniperSkillData
extends EnemySkillData

## A charged shot: the aim follows the commander, locks, then fires straight.

## The aim follows the commander.
@export var track_time: float = 0.0
## The direction no longer changes.
@export var lock_time: float = 0.0
@export var reach: float = 0.0
@export var width: float = 0.0
@export var damage: float = 0.0
@export var recover: float = 0.0
