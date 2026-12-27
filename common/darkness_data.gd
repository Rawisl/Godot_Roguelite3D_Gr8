class_name DarknessData
extends Resource
## Numbers of the darkness rule, read from data/config/darkness.tres.

## Metres the commander lights around itself.
@export var commander_light: float = 10.0
## Metres a tower lights around itself. It shoots farther than that, into the dark too.
@export var tower_light: float = 8.0
## Metres a tower shoots on this map, by its type and level, in place of TowerLevelData.attack_range.
@export var tower_ranges: Dictionary[StringName, PackedFloat32Array] = {
	&"arrow": PackedFloat32Array([14.0, 16.0, 20.0]),
	&"cannon": PackedFloat32Array([12.0, 14.0, 16.0]),
}
## Game seconds a boss stays in the dark before even its silhouette is lost.
@export var boss_lost_after: float = 3.0

@export_group("Dark shell")
## Damage the shell of a demon takes, as a share of its max HP.
@export var shell_share: float = 0.3
## Game seconds a demon stands still when its shell breaks, worn through or burnt off.
@export var shell_flinch: float = 0.5

@export_group("Soul lamps")
## Metres a full lamp lights around itself, and the little flame of one without fire. Between them the light follows
## the fire left. Only a fed lamp burns shells off.
@export var lamp_light: float = 24.0
## The foot of a lamp is 1.2 m wide and the edge of a light fades over more than a metre: 3 leaves 1 m lit round it.
@export var lamp_rest: float = 3.0
## How the light grows with the fire: 1 is in step with it, less grows fast at first. The lanes are 15 m and more from a
## lamp, so that a few spots already have to reach them.
@export var lamp_growth: float = 0.5
## Soul flames of dead demons the commander can carry, and the game seconds a lamp burns on one.
@export var carry_most: int = 15
@export var spot_burn: float = 8.0
## Game seconds of fire a lamp holds, and those left from which on its flame falters.
@export var lamp_most: float = 64.0
@export var lamp_low: float = 10.0
## Share of its speed an enemy loses in the light of a burning lamp; bosses do not.
@export_range(0.0, 0.95) var lamp_slow: float = 0.15
## Game seconds the light of a full lamp takes to draw in when its fire goes all at once. It burns no shells meanwhile.
@export var lamp_fade: float = 1.5
## Metres from the commander to a spot it picks up and to a lamp it feeds, and the game seconds between two spots fed.
@export var pick_reach: float = 1.6
@export var feed_reach: float = 2.8
@export var feed_interval: float = 0.12
## Metres from which a Mana Leech drinks from a burning lamp, once, and the game seconds of fire that costs.
@export var leech_reach: float = 3.0
@export var leech_drink: float = 12.0

@export_group("Tower revival")
## Souls that bring a fallen tower back, and the metres from the commander to the middle of its rubble they are given
## from: the islands of rock keep the commander 3.5 m off.
@export var revive_souls: int = 100
@export var revive_reach: float = 5.0

@export_group("Lamp burst")
## Game seconds of fire a lamp needs before the commander can burst it.
@export var burst_least: float = 24.0
## What the burst of a full lamp takes off a boss in its light at once, as a share of max HP. A lamp with less fire does
## less, in step with the fire.
@export var burst_boss_share: float = 0.03
## Share of max HP that burns off everything else over burst_burn_seconds, in step with the fire too.
@export_range(0.0, 1.0) var burst_burn_share: float = 0.3
@export var burst_burn_seconds: float = 3.0
## Game seconds any burst stuns; bosses are not stunned.
@export var burst_stun: float = 4.0
