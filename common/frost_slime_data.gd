class_name FrostSlimeData
extends EnemyData

## The big frost slime (levels/cave/enemies/slime.gd).

@export_group("Elite: swallows allies")
## Allies it holds at most.
@export var swallow_max: int = 2
@export var swallow_radius: float = 4.0
@export var swallow_seconds: float = 0.9
## Share of its full HP a swallowed ally gives back.
@export var swallow_heal: float = 0.3
## It only swallows once this much of its HP is left.
@export var swallow_below_hp: float = 0.75
@export var swallow_cooldown: float = 6.0
