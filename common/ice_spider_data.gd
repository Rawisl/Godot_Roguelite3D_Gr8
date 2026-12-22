class_name IceSpiderData
extends EnemyData

## The ice spider (levels/cave/enemies/spider.gd): its pack, its leap and its bite. Damage is a
## multiple of its attack damage.

@export var pack_size: int = 3
## Spiders this close count as one pack.
@export var pack_radius: float = 10.0
## The ring forms once the commander is this close.
@export var hunt_range: float = 9.0
@export var ring_radius: float = 3.4
@export var ring_turn: float = 0.5
@export var leap_warning: float = 0.6
@export var leap_flight: float = 0.35
@export var leap_cooldown: float = 2.5
## Quiet time between two leaps of one pack.
@export var pack_gap: float = 0.8
@export var bite_radius: float = 1.2
@export var bite_damage: float = 1.0
@export var bite_slow: float = 0.3
@export var bite_slow_seconds: float = 1.0
