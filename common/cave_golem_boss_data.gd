class_name CaveGolemBossData
extends CaveBossData

## The cave's golems (levels/cave/enemies/ice_golem.gd): Băng Thạch, and the moves Tinh Thạch and Chủ Vực
## keep from it.

## Metres, at size 1.
@export var slam_ahead: float = 2.0
@export var slam_radius: float = 2.1
@export var slam_pick: float = 3.1
@export var sweep_reach: float = 3.6
@export var sweep_arc: float = 210.0
@export var erupt_pick: float = 7.5
@export var throw_min: float = 5.0
@export var throw_max: float = 20.0
@export var throw_radius: float = 2.0

## The boulder flies flat and hard: metres a second along the ground, and how long at least and most.
@export var throw_speed: float = 17.0
@export var throw_flight_min: float = 0.42
@export var throw_flight_max: float = 0.85
@export var rock_gravity: float = 24.0
@export var rock_radius: float = 0.75

## Clip second it breaks the boulder out of the floor.
@export var throw_tear: float = 0.42

## Outer edge of each ring, in the order they go off.
@export var erupt_rings: Array[float] = [3.2, 5.6, 8.0]

## Blows as shares of the data's damage.
@export var slam_damage: float = 1.5
@export var sweep_damage: float = 1.0
@export var throw_damage: float = 1.1
@export var erupt_damage: float = 1.2
@export var throw_cooldown: float = 8.0
@export var erupt_cooldown: float = 15.0
