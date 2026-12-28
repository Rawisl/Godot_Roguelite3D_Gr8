class_name IceBatData
extends EnemyData

## The ice bat (levels/cave/enemies/bat.gd): how it hangs on towers, slows them and comes down.

## Bats one tower can carry, and how much a tower is slowed with that many on it: all of them put
## it out.
@export var per_tower: int = 3
@export var slow_by_count: Array[float] = [0.3, 0.6, 0.95]

## Flat distance under a tower at which the climb starts.
@export var under_tower: float = 1.4
@export var climb_seconds: float = 0.9

## Seconds on a tower before it must come down, and how long it then stays low. The second pair is
## for a perch no tower can shoot.
@export var hang_seconds: float = 7.0
@export var rest_seconds: float = 3.5
@export var unshot_hang_seconds: float = 4.0
@export var unshot_rest_seconds: float = 5.0

## The commander this close to the tower draws the swoop to itself.
@export var swoop_at_hero: float = 12.0

## How far out from the tower it rests otherwise.
@export var rest_out: float = 4.0

## Called by the taunt, it flies this much faster.
@export var lured_speed: float = 1.3

@export_group("Elite: scream")
## Under a tower, before it climbs, it draws breath this long and sends a wave of sound up at it: that tower and
## those this near are out for a while. Stunned, shoved or called away before that, it screams at nothing.
@export var scream_windup: float = 1.0
@export var scream_radius: float = 6.0
@export var scream_slow: float = 0.95
@export var scream_seconds: float = 3.0
## Game seconds between the screams of any two bats.
@export var scream_gap: float = 6.0
