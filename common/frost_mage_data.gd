class_name FrostMageData
extends EnemyData

## The frost mage (levels/cave/enemies/frost_mage.gd): its ranged spell and its blink. Damage is a
## multiple of its attack damage.

@export var cast_range: float = 10.0
@export var stand: float = 7.0
@export var blink_within: float = 3.5
@export var blink_distance: float = 7.0
@export var blink_cooldown: float = 5.0
@export var spell_warning: float = 1.1
@export var spell_radius: float = 2.0
@export var spell_damage: float = 1.5
@export var spell_slow: float = 0.35
@export var spell_slow_seconds: float = 1.5
@export var spell_cooldown: float = 3.0
@export var bolt_seconds: float = 0.45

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
