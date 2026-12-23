class_name CaptainSkillData
extends EnemySkillData

## Fire bombs; an elite throws a cluster bomb every other time.

## Closer than this it fights with its blade.
@export var min_range: float = 0.0
## From the throw to the landing.
@export var throw_time: float = 0.0
@export var bomb_radius: float = 0.0
@export var bomb_damage: float = 0.0
@export var fire_seconds: float = 0.0
@export var fire_tick: float = 0.0
## Of its blow, each tick.
@export var fire_damage: float = 0.0
## Blast of the big bomb of a cluster.
@export var cluster_bomb_radius: float = 0.0
@export var cluster_count: int = 0
## How far the small bombs land from the big one.
@export var cluster_spread: float = 0.0
@export var cluster_radius: float = 0.0
@export var cluster_delay: float = 0.0
## Seconds from the first small blast to the last: they go off round the circle.
@export var cluster_ripple: float = 0.0
@export var cluster_damage: float = 0.0
## Small bombs of one cluster that can hurt the commander, where their circles overlap.
@export var cluster_max_hits: int = 0
@export var recover: float = 0.0
