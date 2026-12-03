class_name WaveModifierData
extends Resource

## A curse card: one change every unit of a wave carries.

@export var id: StringName
@export var name_key: StringName
@export var desc_key: StringName
@export var icon: Texture2D
## Colour of the aura under every unit carrying this card (MOD-05); see art/palette.md.
@export var marker_color: Color = Color(0.61, 0.42, 0.89, 0.9)
## Multiplies the move speed of the unit.
@export var speed_mult: float = 1.0
## Damage taken factor against hits that do not come from the commander.
@export var taken_mult_other: float = 1.0
## Damage taken factor against hits from the commander.
@export var taken_mult_commander: float = 1.0
