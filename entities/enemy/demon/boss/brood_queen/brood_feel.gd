class_name BroodFeel
extends Node
## Gives the Brood Queen's blows their weight: shakes the camera, holds the game still for a moment when one of them
## meets something, and lets it rumble on under what lasts. Her numbers are BroodQueenData.feel.
## One blow is one shake, however much it hits: a shake lifts the camera to its own strength, it is never added to what is
## left of the one before. Further from the commander it is weaker.

## The camera's name for a heavy shake (CameraRig).
const HEAVY := &"skill_impact"
const LIGHT := &"boss"
## What the camera forgets of a shake in a real second, heavy and light.
const DECAY := Vector2(1.2, 2.0)
## Less than this is not worth a request.
const LEAST := 0.04
## Game seconds between two lifts of a rumble, and from the blow to the stop: its first stroke is seen by then.
const RUMBLE_STEP := 0.08
const STOP_AFTER := 0.045
## Metres from the commander up to which a shake is felt in full, from which on it is weak, and where it ends.
const NEAR := 14.0
const FAR := 34.0
const NOWHERE := 60.0
const FAR_SHARE := 0.35
## Share of a shake that is left with "Reduce flashing"; the game never stops then.
const REDUCED := 0.5

var _queen: BroodQueen
## Trauma the last shake left, and the real second it was asked for.
var _level := 0.0
var _level_at := 0.0
var _level_decay := DECAY.y
var _rumble := 0.0
var _rumble_left := 0.0
var _next_lift := 0.0
## Game seconds until the game stops, below 0 for never, and the real seconds it will.
var _stop_in := -1.0
var _stop_for := 0.0


func _init(queen: BroodQueen) -> void:
	name = "Feel"
	_queen = queen


## Plays what is felt of a blow. met: it hit something.
func play(blow: StringName, met: bool = false) -> void:
	var impact := _queen.brood().feel.get(blow) as BroodImpact
	if impact == null or not is_inside_tree():
		return
	_lift(impact.shake, impact.is_heavy)
	if impact.rumble > 0.0:
		_rumble = impact.rumble
		_rumble_left = impact.rumble_for
		_next_lift = RUMBLE_STEP
	if met and impact.stop > 0.0 and not _is_reduced():
		_stop_for = impact.stop
		_stop_in = STOP_AFTER


## The move was cut short: nothing rumbles on, nothing stops any more.
func let_go() -> void:
	_rumble_left = 0.0
	_stop_in = -1.0


## Trauma the camera has left of the last shake.
func level() -> float:
	return maxf(0.0, _level - (TimeManager.real_time - _level_at) * _level_decay)


## Brings the camera up to a strength; one that shakes harder already is left alone.
func _lift(strength: float, is_heavy: bool) -> void:
	strength *= _nearness() * (REDUCED if _is_reduced() else 1.0)
	var missing := strength - level()
	if missing < LEAST:
		return
	_level = strength
	_level_at = TimeManager.real_time
	_level_decay = DECAY.x if is_heavy else DECAY.y
	EventBus.screen_shake_requested.emit(missing, HEAVY if is_heavy else LIGHT)


func _nearness() -> float:
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	if hero == null or not hero.is_inside_tree():
		return FAR_SHARE
	var gap := _queen.global_position.distance_to(hero.global_position)
	if gap > NOWHERE:
		return 0.0
	return lerpf(1.0, FAR_SHARE, smoothstep(NEAR, FAR, gap))


static func _is_reduced() -> bool:
	return GameState.get_setting(&"reduce_flash", false) == true


func _physics_process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(_queen)
	if _stop_in >= 0.0:
		_stop_in -= delta
		if _stop_in < 0.0:
			TimeManager.hit_stop(_stop_for)
	if _rumble_left <= 0.0:
		return
	_rumble_left -= delta
	_next_lift -= delta
	if _next_lift <= 0.0:
		_next_lift = RUMBLE_STEP
		_lift(_rumble, false)
