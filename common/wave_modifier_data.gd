class_name WaveModifierData
extends Resource

## A curse card: one change every unit of a wave carries.

@export var id: StringName
@export var name_key: StringName
@export var desc_key: StringName
@export var icon: Texture2D
## Multiplies the move speed of the unit.
@export var speed_mult: float = 1.0
## Damage taken factor against hits that do not come from the commander.
@export var taken_mult_other: float = 1.0
## Damage taken factor against hits from the commander.
@export var taken_mult_commander: float = 1.0
