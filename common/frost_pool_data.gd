class_name FrostPoolData
extends Resource

## The frozen ground a big slime or the ice golem leaves (levels/cave/enemies/frost_pool.gd).

## Metres across from the middle, unless whoever leaves it says otherwise.
@export var radius: float = 2.6
## Game seconds before it has melted away.
@export var seconds: float = 6.0
## Share off the commander's speed while it stands on it.
@export var slow: float = 0.35
