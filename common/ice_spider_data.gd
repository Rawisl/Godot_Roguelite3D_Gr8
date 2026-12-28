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

@export_group("Elite: web")
## Game seconds before the first web, and between two of one spider.
@export var web_first: float = 0.8
@export var web_cooldown: float = 9.0
## Game seconds between two webs of any spiders, so a pack of elites does not cover the ground.
@export var web_gap: float = 4.0
@export var web_range: float = 9.0
@export var web_windup: float = 0.7
@export var web_flight: float = 0.45
@export var web_radius: float = 1.7
## Game seconds an empty web lies on the ground.
@export var web_seconds: float = 8.0
## Sword swings that tear it.
@export var web_cuts: int = 2
## It lets go by itself after holding the commander this long.
@export var web_hold_max: float = 6.0
## Share off the speed of a unit, which a web only slows.
@export var web_unit_slow: float = 0.7
