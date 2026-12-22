class_name DarknessData
extends Resource
## Numbers of the darkness rule, read from data/config/darkness.tres.

## Metres the commander lights around itself.
@export var commander_light: float = 10.0
## Metres a tower lights around itself. It is also the farthest any tower shoots on a dark map,
## whatever its level or its bonuses.
@export var tower_light: float = 8.0
## Game seconds a boss stays in the dark before even its silhouette is lost.
@export var boss_lost_after: float = 3.0
## From this wave on the whole map is lit and nothing is checked any more. 0 never lights it.
@export var lit_from_wave: int = 31
