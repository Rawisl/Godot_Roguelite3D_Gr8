class_name CaveAnchorData
extends EnemyData

## The cocoons and crystals a cave boss leans on (levels/cave/enemies/cave_anchor.gd).

@export var cocoon_seconds: float = 12.0
@export var hatchlings: int = 2
## Game seconds a crystal stands, and with it the shell of its boss, when nobody breaks it.
@export var crystal_seconds: float = 30.0
## How much a crystal slows the tower it holds.
@export var lock_pct: float = 0.95
