class_name SpiderRiderData
extends EnemyData

## The spider rider (levels/cave/enemies/spider_rider.gd): how it keeps its distance and leaps away.

## The commander this close is kept at a distance.
@export var kite_range: float = 11.0
@export var keep_distance: float = 7.5
@export var leap_within: float = 3.5
@export var leap_distance: float = 6.0
@export var leap_flight: float = 0.45
@export var leap_cooldown: float = 4.0
