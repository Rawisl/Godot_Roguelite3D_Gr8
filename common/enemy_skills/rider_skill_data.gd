class_name RiderSkillData
extends EnemySkillData

## A straight charge, a turn, then a fan slash; an elite brings a phantom.

@export var min_range: float = 3.5
@export var aim_time: float = 0.5
@export var charge_length: float = 12.0
@export var charge_width: float = 3.1
@export var charge_speed: float = 14.0
@export var charge_damage: float = 1.0
@export var charge_knockback: float = 3.0
## It gives up the slash when it cannot get back in this long.
@export var turn_time_max: float = 2.5
@export var slash_reach: float = 4.8
@export var slash_arc_deg: float = 170.0
@export var slash_windup: float = 0.45
@export var slash_damage: float = 1.0
## Share of the charge ridden when the phantom appears where it began.
@export var phantom_at: float = 0.5
@export var phantom_windup: float = 0.6
@export var phantom_damage: float = 0.7
@export var recover: float = 0.4
