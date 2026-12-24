class_name LordFeelData
extends Resource
## How hard the moments of the Demon Lord's fight land (LordFeel): every moment has a weight, and a weight has one camera shake and
## one hit stop, so blows that are alike feel alike. All of it is tuned in demon_lord_feel.tres.

enum Weight { LIGHT, MEDIUM, HEAVY, HUGE, FINAL }

## Moment -> its Weight: 0 light, 1 medium, 2 heavy, 3 huge, 4 the end of something. One that is not here is not felt.
@export var beats: Dictionary[StringName, int] = {}
## Moments that are only felt when they hurt the commander: a blade through empty air strikes nothing.
@export var needs_hit: Array[StringName] = []

@export_group("By weight")
## Trauma sent to the camera (EventBus.screen_shake_requested).
@export var shake: PackedFloat32Array = PackedFloat32Array([0.35, 0.5, 0.45, 0.6, 0.75])
## From this weight on it is an impact shake: larger, slower, and it holds through the hit stop.
@export var impact_from: Weight = Weight.HEAVY
## Real seconds the game holds still (TimeManager.hit_stop, which never holds longer than its own cap).
@export var hit_stop: PackedFloat32Array = PackedFloat32Array([0.0, 0.045, 0.075, 0.105, 0.14])
## Trauma of the second, smaller shake, as the ground settles.
@export var aftershock: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.18, 0.25])

@export_group("Timing")
## Game seconds from the blow to its hit stop: the steel is down and the first of the fire is out by then, and that is
## the picture that is held.
@export var stop_delay: float = 0.035
@export var aftershock_delay: float = 0.24
## Game seconds in which a weaker moment is swallowed by a stronger one.
@export var min_gap: float = 0.15

@export_group("Share")
## Hit stop that is left of a blow into the ground that hurt nobody.
@export_range(0.0, 1.0) var miss_share: float = 0.5
## Metres from the commander it is felt in full, and at all.
@export var near: float = 14.0
@export var far: float = 34.0
## Shake that is left with "Reduce flashing" on; the hit stop is off then.
@export_range(0.0, 1.0) var reduced_shake_scale: float = 0.5
