class_name DragonFeel
extends RefCounted
## How hard the blows of the Chained Dragon are felt: a beat of the camera, and for the heavy ones a moment in which the whole
## game holds still. How heavy each is, and what a weight does, stands in ChainedDragonData.

## Trauma an impact shake of the camera loses in a second (CameraRig.impact_decay).
const SETTLES := 1.2

var _dragon: ChainedDragonBase
## What is left of its last shake, and when that was, in real seconds.
var _shaken := 0.0
var _shaken_at := 0.0


func _init(dragon: ChainedDragonBase) -> void:
	_dragon = dragon


## A blow or beat lands. hit: on somebody, not only on the ground. gain: times its shake.
func weigh(cue: StringName, hit: bool = false, gain: float = 1.0) -> void:
	var mine := _dragon.own()
	var weight := mine.weight_of(cue, hit)
	if weight <= 0:
		return
	var calm: bool = GameState.get_setting(&"reduce_flash", false) == true
	_shake(mine.weight_shakes[weight] * gain * (mine.calm_shake if calm else 1.0))
	if not calm and (hit or (weight >= mine.ground_stop_from and _is_near())):
		TimeManager.hit_stop(mine.weight_stops[weight])


## Only what this shake has over the one still going: the camera adds up what it is sent.
func _shake(wanted: float) -> void:
	var now := TimeManager.real_time
	var left := maxf(0.0, _shaken - (now - _shaken_at) * SETTLES)
	var more := minf(wanted, 1.0) - left
	if more <= 0.0:
		return
	_shaken = left + more
	_shaken_at = now
	EventBus.screen_shake_requested.emit(more, &"skill_impact")


## A blow on the ground far from the commander does not hold up the player's game.
func _is_near() -> bool:
	var who := _dragon.hero()
	return who != null and _dragon.gap_to(who) <= _dragon.own().ground_stop_reach
