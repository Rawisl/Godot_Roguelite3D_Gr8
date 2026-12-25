class_name SwordFeel
extends Resource
## How the commander's heavy sword swings are felt: hit 4 and the finisher, hit 7.

## Real seconds the whole game holds still as the swing lands (TimeManager.hit_stop).
@export_range(0.0, 0.15) var hit4_stop: float = 0.075
@export_range(0.0, 0.15) var finisher_stop: float = 0.14
## Trauma sent to the camera (EventBus.screen_shake_requested) as it lands, and for a finisher that hits nothing.
@export_range(0.0, 1.0) var hit4_shake: float = 0.36
@export_range(0.0, 1.0) var finisher_shake: float = 0.48
@export_range(0.0, 1.0) var finisher_miss_shake: float = 0.3
## Share of the shakes kept while "Reduce flashing" is on; there is no hit stop then.
@export_range(0.0, 1.0) var reduced_share: float = 0.5
