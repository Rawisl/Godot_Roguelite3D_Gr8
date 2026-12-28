class_name SpiderRiderData
extends EnemyData

## The spider rider (levels/cave/enemies/spider_rider.gd): how it keeps its distance, and its elite arrow.

## The commander this close is kept at a distance.
@export var kite_range: float = 11.0
## Nearer than this it backs away as it shoots; further off it closes in.
@export var keep_distance: float = 9.0
## Share of its speed it keeps walking backwards.
@export var backpedal_speed: float = 0.75
@export_group("Elite: deadly arrow")
## Game seconds before the first one, and between two of one rider.
@export var deadly_first: float = 2.5
@export var deadly_cooldown: float = 9.0
## Game seconds between two of any riders.
@export var deadly_gap: float = 4.0
## The aim follows the commander, then no longer turns.
@export var deadly_track: float = 0.9
@export var deadly_lock: float = 0.4
@export var deadly_recover: float = 0.4
@export var deadly_reach: float = 15.0
@export var deadly_width: float = 1.0
@export var deadly_speed: float = 42.0
## Share of the commander's full HP it takes, whatever its armour and the wave.
@export var deadly_hp_share: float = 0.15
## What it does to a unit, as a multiple of the rider's attack damage.
@export var deadly_unit_damage: float = 3.0
