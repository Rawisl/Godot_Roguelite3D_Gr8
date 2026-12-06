class_name TowerLevelData
extends Resource

@export var max_hp: int = 100
@export var damage: int = 0
@export var attack_range: float = 8.0
@export var fire_rate: float = 1.0 # shots per second (instead attack_interval)
@export var splash_radius: float = 0.0
@export var aggro_weight: float = 1.0
## Arrows one volley fires (Arrow tower), spaced volley_gap seconds apart.
@export var arrows_per_volley: int = 1
@export var volley_gap: float = 0.12
## Scale of the shell model (Cannon tower).
@export var projectile_scale: float = 1.0
