class_name CaveBossData
extends BossData

## A cave boss (levels/cave/enemies/cave_boss.gd): what every cave boss shares on top of BossData.

## From this wave on a boss is the commander's duel: it takes only tower_taken_mult of what the
## towers deal, so a run strong in towers does not melt it (playtest: the last boss fell in 33 s).
@export var tower_shy_from_wave: int = 15
@export var tower_taken_mult: float = 0.6
