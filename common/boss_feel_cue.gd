class_name BossFeelCue
extends Resource
## How one moment of a boss's fight is felt, whatever is seen of it: how long the game holds still, and a rhythm of camera
## shakes. BossFeelPlayer plays it.

@export var id: StringName

@export_group("Hit stop")
## Real seconds the whole game holds still (TimeManager.hit_stop) when the blow only strikes the ground, and when it takes HP
## off the commander. 0 for none.
@export_range(0.0, 0.15) var stop_ground: float = 0.0
@export_range(0.0, 0.15) var stop_hit: float = 0.0

@export_group("Shakes")
## Trauma of each shake, and the game seconds after the moment it comes at: the blow, then what follows it.
@export var shakes: PackedFloat32Array = []
@export var shake_times: PackedFloat32Array = []
## The large slow shake of a heavy blow, which holds through a hit stop, instead of a plain tremor.
@export var heavy: bool = false
## Share of the shakes left when the blow touched nobody.
@export_range(0.0, 1.0) var miss_share: float = 1.0

@export_group("Rumble")
## Pulses of a tremor that goes on until it is told to stop: trauma of the first and of the last, and the game seconds from
## the one to the other. Keep a pulse under 1.2 times the gap, or they pile up.
@export var pulse_from: float = 0.0
@export var pulse_to: float = 0.0
@export var pulse_grow: float = 1.0
@export var pulse_gap: float = 0.34
