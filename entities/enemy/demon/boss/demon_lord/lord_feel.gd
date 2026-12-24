class_name LordFeel
extends Node
## Gives the moments of the Demon Lord's fight their weight: a shake of the camera as a blow lands, a moment of stillness once it is
## seen to land, and a smaller shake after the heaviest. Moments on top of each other are one, as strong as the strongest.
## The lord calls strike() with the name of the moment; how hard each is stands in a LordFeelData.

## Trauma a stronger moment adds at the least.
const LEAST := 0.01

var _config: LordFeelData
var _boss: Node3D
## Seconds since the last moment that was felt, its weight and the trauma it sent.
var _since := 100.0
var _felt := -1
var _sent := 0.0
## Game seconds until the hit stop and the second shake, below 0 for none, and how strong each will be.
var _stop_in := -1.0
var _stop_for := 0.0
var _after_in := -1.0
var _after := 0.0


func _init(boss: Node3D, config: LordFeelData) -> void:
	name = "Feel"
	_boss = boss
	_config = config


## Something heavy happens at a point. hurt tells whether the commander bled; harder moves it up that many weights.
func strike(beat: StringName, at: Vector3, hurt: bool = true, harder: int = 0) -> void:
	if _config == null or not _config.beats.has(beat):
		return
	if not hurt and _config.needs_hit.has(beat):
		return
	var share := _share_at(at)
	if share <= 0.0:
		return
	var weight := mini(_config.beats[beat] + harder, LordFeelData.Weight.FINAL)
	_shake(weight, _config.shake[weight] * share)
	_hold(_config.hit_stop[weight] * share * (1.0 if hurt else _config.miss_share))
	if _config.aftershock[weight] > 0.0:
		_after_in = _config.aftershock_delay
		_after = _config.aftershock[weight] * share


## Full near the commander, whom the camera follows, and nothing far off.
func _share_at(at: Vector3) -> float:
	var who := get_tree().get_first_node_in_group(&"commander") as Node3D
	if who == null:
		return 0.0
	var gap := Vector2(at.x - who.global_position.x, at.z - who.global_position.z).length()
	return 1.0 - smoothstep(_config.near, _config.far, gap)


func _shake(weight: int, trauma: float) -> void:
	var more := trauma
	if _since < _config.min_gap:
		if weight <= _felt:
			return
		# Only what it is stronger by than the one that is still felt; never nothing, for it may be the first impact shake.
		more = maxf(trauma - _sent, LEAST)
	_felt = weight
	_sent = maxf(trauma, _sent) if _since < _config.min_gap else trauma
	_since = 0.0
	_send(more, weight >= _config.impact_from)


func _send(trauma: float, is_impact: bool) -> void:
	if _is_reduced():
		trauma *= _config.reduced_shake_scale
	EventBus.screen_shake_requested.emit(trauma, &"boss_impact" if is_impact else &"boss")


func _hold(seconds: float) -> void:
	if seconds <= 0.0 or _is_reduced():
		return
	if _stop_in < 0.0:
		_stop_in = _config.stop_delay
		_stop_for = 0.0
	_stop_for = maxf(_stop_for, seconds)


func _is_reduced() -> bool:
	return GameState.get_setting(&"reduce_flash", false) == true


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(_boss)
	_since += delta
	if _stop_in >= 0.0:
		_stop_in -= delta
		if _stop_in < 0.0:
			TimeManager.hit_stop(_stop_for)
	if _after_in >= 0.0:
		_after_in -= delta
		if _after_in < 0.0:
			_send(_after, true)
