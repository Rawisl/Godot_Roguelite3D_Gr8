class_name FrostArcherData
extends EnemyData

## The frost archer (levels/cave/enemies/frost_archer.gd). Damage is a multiple of its attack damage.

@export_group("Elite: fan of ice arrows")
## The commander this close is shot at.
@export var fan_range: float = 9.0
@export var fan_warning: float = 1.0
## Between one arrow and the next.
@export var fan_angle_deg: float = 24.0
@export var fan_reach: float = 11.0
@export var fan_width: float = 1.4
@export var fan_speed: float = 20.0
@export var fan_damage: float = 1.8
@export var fan_slow: float = 0.35
@export var fan_slow_seconds: float = 1.5
@export var fan_cooldown: float = 7.0
## Game seconds between the fans of any two archers.
@export var fan_gap: float = 2.5
