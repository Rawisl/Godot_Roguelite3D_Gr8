class_name CaveShieldBossData
extends CaveTwoHeadBossData

## Khiên Mộ, the cave's wave 15 boss (levels/cave/enemies/boss_shield.gd): frontal block, bash, charge,
## quake, leap and the rock pillars. Damage numbers are multiples of the boss's attack damage.

@export var block_arc: float = 140.0
@export var block_taken_mult: float = 0.2
@export var dazed_taken_mult: float = 1.5
@export var dazed_seconds: float = 3.2
@export var spark_gap: float = 0.2
@export var shield_bash_reach: float = 4.0
@export var shield_bash_arc: float = 140.0
@export var shield_bash_warning: float = 0.8
@export var shield_bash_damage: float = 1.1
@export var shield_charge_min: float = 4.0
@export var shield_charge_max: float = 22.0
@export var shield_charge_reach: float = 18.0
@export var shield_charge_width: float = 3.0
@export var shield_charge_warning: float = 1.1
@export var shield_charge_speed: float = 13.0
@export var shield_charge_damage: float = 1.6
@export var shield_charge_hit: float = 2.0
@export var shield_charge_cooldown: float = 8.0

## Stamps when the commander stays behind it.
@export var quake_radius: float = 4.4
@export var quake_warning: float = 1.3
@export var quake_cooldown: float = 9.0

## The leap: metres it picks it from, the ring it lands, seconds crouched and in the air.
@export var leap_min: float = 5.5
@export var leap_max: float = 14.0
@export var leap_radius: float = 3.2
@export var leap_crouch: float = 0.75
@export var leap_flight: float = 0.6
@export var leap_height: float = 4.5
@export var leap_damage: float = 1.3
@export var leap_knockback: float = 6.0
@export var leap_cooldown: float = 11.0
@export var pillars: int = 4
@export var pillar_ring: float = 7.5
