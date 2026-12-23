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
