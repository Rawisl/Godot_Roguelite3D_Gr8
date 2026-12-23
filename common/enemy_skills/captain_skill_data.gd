class_name CaptainSkillData
extends EnemySkillData

## Fire bombs; an elite throws a cluster bomb every other time.

## Closer than this it fights with its blade.
@export var min_range: float = 4.0
## From the throw to the landing.
@export var throw_time: float = 0.9
@export var bomb_radius: float = 4.0
@export var bomb_damage: float = 1.0
@export var fire_seconds: float = 3.0
@export var fire_tick: float = 0.5
## Of its blow, each tick.
@export var fire_damage: float = 0.15
## Blast of the big bomb of a cluster.
@export var cluster_bomb_radius: float = 4.0
@export var cluster_count: int = 6
## How far the small bombs land from the big one.
@export var cluster_spread: float = 4.5
@export var cluster_radius: float = 2.0
@export var cluster_delay: float = 0.6
## Seconds from the first small blast to the last: they go off round the circle.
@export var cluster_ripple: float = 0.15
@export var cluster_damage: float = 0.6
@export var recover: float = 0.5
