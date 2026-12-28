class_name IceBonesData
extends EnemyData

## Ice bones (levels/cave/enemies/ice_bones.gd): the chill its blows stack on the commander.

## The blow that brings the stacks to this freezes.
@export var chill_stacks: int = 3
## Game seconds the stacks last.
@export var chill_seconds: float = 4.0
@export var slow_per_stack: float = 0.15
@export var freeze_seconds: float = 0.8

@export_group("Elite: stands up again")
## Killed the first time it falls into a pile of bones and stands up after this long with this share of its HP.
@export var rise_seconds: float = 3.0
@export var rise_hp: float = 0.5
## Swings at the pile that finish it for good.
@export var pile_cuts: int = 3
