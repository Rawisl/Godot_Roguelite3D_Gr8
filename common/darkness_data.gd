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

@export_group("Dark shell")
## Damage the shell of a demon takes, as a share of its max HP.
@export var shell_share: float = 0.3

@export_group("Soul lamps")
## Metres a burning lamp lights around itself. Its light burns the shells off.
@export var lamp_light: float = 20.0
## Black spots the commander can carry, and the game seconds a lamp burns on one.
@export var carry_most: int = 10
@export var spot_burn: float = 2.0
## Game seconds of fire a lamp holds, and those left from which on its flame falters.
@export var lamp_most: float = 30.0
@export var lamp_low: float = 5.0
## Metres from the commander to a spot it picks up and to a lamp it feeds, and the game seconds between two spots fed.
@export var pick_reach: float = 1.6
@export var feed_reach: float = 2.8
@export var feed_interval: float = 0.12
## Metres from which a Mana Leech drinks from a burning lamp, once, and the game seconds of fire that costs.
@export var leech_reach: float = 3.0
@export var leech_drink: float = 6.0
