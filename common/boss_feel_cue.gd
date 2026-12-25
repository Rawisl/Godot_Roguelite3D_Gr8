class_name BossFeelCue
extends Resource
## How one moment of a boss's fight is felt, whatever is seen of it: how long the game holds still, a rhythm of camera
## shakes and a shove of the camera. BossFeelPlayer plays it. Moments that weigh the same can share one cue.

@export_group("Hit stop")
## Real seconds the whole game holds still (TimeManager.hit_stop) when the blow only strikes the ground, and when it takes HP
## off the commander. 0 for none, as for a blow that comes many times in a row.
@export_range(0.0, 0.15) var stop_ground: float = 0.0
@export_range(0.0, 0.15) var stop_hit: float = 0.0
## Game seconds from the moment to its hit stop: the blade is down and the first of the fire is out by then.
@export_range(0.0, 0.3) var stop_after: float = 0.0

@export_group("Shakes")
## Trauma of each shake, and the game seconds after the moment it comes at: the blow, then what follows it. What is seen of
## it grows with its square: 0.3 is a tremble, 0.6 a blow.
@export var shakes: PackedFloat32Array = []
@export var shake_times: PackedFloat32Array = []
## The large slow shake of a heavy blow, which holds through a hit stop, instead of a plain tremor.
@export var heavy: bool = false
## Share of the shakes left when the blow touched nobody.
@export_range(0.0, 1.0) var miss_share: float = 1.0

@export_group("Shove")
## Metres the camera is shoved along the way of the blow, and up (below 0 down), before it springs back.
@export var push: float = 0.0
@export var lift: float = 0.0

@export_group("Rumble")
## Pulses of a tremor: trauma of the first and of the last, the game seconds from the one to the other and between two of
## them. It goes on for pulse_for game seconds after play(), or with 0 there from rumble() to calm().
@export var pulse_from: float = 0.0
@export var pulse_to: float = 0.0
@export var pulse_grow: float = 1.0
@export var pulse_gap: float = 0.34
@export var pulse_for: float = 0.0


## Trauma of its first shake.
func strength(has_hit: bool) -> float:
	return shakes[0] * (1.0 if has_hit else miss_share) if not shakes.is_empty() else 0.0
