class_name EffectJolt
extends RefCounted
## Shakes an effect where it lies instead of the screen: a blow gives it a tremor and a shove along its way, and offset()
## says how far off its place the effect is drawn now. It runs on real time, so the effect trembles through a hit stop.
## Reduced motion leaves it still.

## Metres a tremor of strength 1 throws the effect, swings a second, and the strength lost a second.
const REACH := 0.34
const PACE := 17.0
const DECAY := 2.2
## How fast it comes back from a shove, and the most it is shoved, in metres.
const PULL := 13.0
const MOST_SHOVE := 0.35

var _strength := 0.0
var _shove := Vector3.ZERO
var _last := 0.0


## Blows that fall together are felt as the strongest of them.
func hit(strength: float) -> void:
	if GameState.get_setting(&"reduced_motion", false) == true:
		return
	_wake()
	_strength = minf(maxf(_strength, strength), 1.0)


func shove(push: Vector3) -> void:
	if GameState.get_setting(&"reduced_motion", false) == true or push.length() < _shove.length():
		return
	_wake()
	_shove = push.limit_length(MOST_SHOVE)


func offset() -> Vector3:
	if not is_moving():
		return Vector3.ZERO
	var now := TimeManager.real_time
	var step := clampf(now - _last, 0.0, 0.1)
	_last = now
	_strength = maxf(_strength - DECAY * step, 0.0)
	_shove *= exp(-PULL * step)
	if _shove.length() < 0.005:
		_shove = Vector3.ZERO
	var turn := now * TAU * PACE
	return _shove + Vector3(sin(turn), 0.6 * sin(turn * 1.3 + 0.5), sin(turn * 0.83 + 2.1)) * REACH * _strength


func is_moving() -> bool:
	return _strength > 0.0 or _shove != Vector3.ZERO


func _wake() -> void:
	if not is_moving():
		_last = TimeManager.real_time
