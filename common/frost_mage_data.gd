class_name FrostMageData
extends EnemyData

## The frost mage (levels/cave/enemies/frost_mage.gd): its chain of ice, the shards it flicks between two, and its
## blink. Damage is a multiple of its attack damage.

@export var cast_range: float = 10.0
@export var stand: float = 7.0
@export var blink_within: float = 3.5
@export var blink_distance: float = 7.0
@export var blink_cooldown: float = 4.5
@export var spell_warning: float = 1.0
@export var spell_radius: float = 1.7
@export var spell_damage: float = 1.1
@export var spell_slow: float = 0.35
@export var spell_slow_seconds: float = 1.5
@export var spell_cooldown: float = 2.6
## Circles of one spell, the seconds between two of them, and how far ahead of a running commander the later ones
## are laid, in seconds of its run.
@export var spell_marks: int = 3
@export var spell_mark_gap: float = 0.35
@export var spell_lead: float = 0.55
## Game seconds between the spells of any two mages.
@export var spell_gap: float = 1.2
@export var bolt_seconds: float = 0.45

@export_group("Shards between spells")
@export var shard_interval: float = 1.1
@export var shard_speed: float = 14.0
@export var shard_reach: float = 13.0
@export var shard_width: float = 0.7
@export var shard_damage: float = 0.55
@export var shard_slow: float = 0.25
@export var shard_slow_seconds: float = 0.8

@export_group("Elite: blizzard")
## Game seconds before the first blizzard, and between two of one mage.
@export var storm_first: float = 2.0
@export var storm_cooldown: float = 10.0
## Game seconds between two blizzards of any mages.
@export var storm_gap: float = 3.0
## The commander this close: the blizzard comes down on the mage itself, else on the commander.
@export var storm_near_within: float = 4.5
@export var storm_warning: float = 1.2
@export var storm_seconds: float = 4.0
@export var storm_tick: float = 0.5
@export var storm_far_radius: float = 2.8
@export var storm_near_radius: float = 4.8
## Damage of each tick.
@export var storm_far_damage: float = 0.3
@export var storm_near_damage: float = 0.55
@export var storm_slow: float = 0.3
