class_name BossFeelPlayer
extends Node
## Makes the blows of a boss felt: holds the game still for a moment, shakes and shoves the camera, all from the numbers in a
## BossFeel. Every DemonBoss has one (DemonBoss.feel). What follows a blow runs on game time, so it waits out the hit stop.
## Blows that fall together are felt as the strongest of them: a blow lifts the camera to its own strength and is never added
## to what is left of the one before. Only the later shakes of one cue come on top.

## Shakes of a heavy blow go to the camera under this name (CameraRig.IMPACT_SOURCES), the rest under the other.
const HEAVY := &"boss_impact"
const LIGHT := &"boss"
## Trauma the camera forgets in a real second, of a heavy shake and of a light one (CameraRig).
const HEAVY_DECAY := 1.2
const LIGHT_DECAY := 2.0
## A shake that adds less than this is not worth a request.
const LEAST := 0.01

var feel: BossFeel

## Shakes still to come: [game seconds, trauma, source, whether it is the first of its cue].
var _due: Array[Array] = []
var _pulsing: BossFeelCue
var _pulse_age := 0.0
var _to_pulse := 0.0
var _pulse_share := 1.0
## Game seconds until the game holds still, below 0 for never, and the real seconds it will.
var _stop_in := -1.0
var _stop_for := 0.0
## Trauma the last shake left, and the real second it was asked for.
var _level := 0.0
var _level_at := 0.0
var _level_decay := LIGHT_DECAY


func _init(numbers: BossFeel = null) -> void:
	name = "Feel"
	feel = numbers
	process_mode = Node.PROCESS_MODE_PAUSABLE


## A moment of the fight, at a point of the world (at the boss when none is given). has_hit: it took HP off the commander.
## share scales its shakes, way is where the blow went.
func play(cue_id: StringName, has_hit: bool = false, at: Vector3 = Vector3.INF, share: float = 1.0, way: Vector3 = Vector3.ZERO) -> void:
	var cue := feel.find_cue(cue_id) if feel != null else null
	if cue == null or not is_inside_tree():
		return
	var gap := _gap_to(at)
	var reach := _share_at(gap)
	if reach <= 0.0:
		return
	var force := share * reach * (1.0 if has_hit else cue.miss_share) * _calmness()
	if feel.moves_camera(cue_id):
		_move_camera(cue, force, share * reach, way)
	_stop_after(cue.stop_after, cue.stop_hit if has_hit else cue.stop_ground if gap <= feel.ground_stop_reach else 0.0)


func _move_camera(cue: BossFeelCue, force: float, pulse_share: float, way: Vector3) -> void:
	for i in cue.shakes.size():
		_shake_after(cue.shake_times[i] if i < cue.shake_times.size() else 0.0, cue.shakes[i] * force, HEAVY if cue.heavy else LIGHT, i == 0)
	if cue.push != 0.0 or cue.lift != 0.0:
		_shove((way.normalized() * cue.push + Vector3.UP * cue.lift) * force)
	if cue.pulse_for > 0.0:
		_start_pulses(cue, cue.pulse_gap, pulse_share)


## A tremor that goes on, stronger as it does if the cue says so, until calm().
func rumble(cue_id: StringName) -> void:
	var cue := feel.find_cue(cue_id) if feel != null else null
	if cue != null and feel.moves_camera(cue_id):
		_start_pulses(cue, 0.0, _share_at(_gap_to(Vector3.INF)))


func calm() -> void:
	_pulsing = null


## The move is cut short: nothing more comes of it.
func hush() -> void:
	_due.clear()
	_stop_in = -1.0
	calm()


## Trauma the camera has left of the last shake.
func level() -> float:
	return maxf(0.0, _level - (TimeManager.real_time - _level_at) * _level_decay)


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	if _stop_in >= 0.0:
		_stop_in -= delta
		if _stop_in < 0.0:
			TimeManager.hit_stop(_stop_for)
	for shake: Array in _due.duplicate():
		shake[0] -= delta
		if shake[0] <= 0.0:
			_due.erase(shake)
			_shake(shake[1], shake[2], shake[3])
	if _pulsing != null:
		_tick_pulses(delta)


func _start_pulses(cue: BossFeelCue, first_in: float, share: float) -> void:
	_pulsing = cue
	_pulse_age = 0.0
	_to_pulse = first_in
	_pulse_share = share


func _tick_pulses(delta: float) -> void:
	_pulse_age += delta
	if _pulsing.pulse_for > 0.0 and _pulse_age > _pulsing.pulse_for:
		calm()
		return
	_to_pulse -= delta
	if _to_pulse > 0.0:
		return
	_to_pulse = maxf(_pulsing.pulse_gap, 0.05)
	var grown := clampf(_pulse_age / maxf(_pulsing.pulse_grow, 0.01), 0.0, 1.0)
	_shake(lerpf(_pulsing.pulse_from, _pulsing.pulse_to, grown) * _pulse_share * _calmness(), LIGHT, true)


## Two stops that wait are one: the sooner, as long as the longer.
func _stop_after(seconds: float, stop: float) -> void:
	if stop <= 0.0 or _is_reduced():
		return
	_stop_for = maxf(_stop_for, stop) if _stop_in >= 0.0 else stop
	_stop_in = minf(_stop_in, seconds) if _stop_in >= 0.0 else seconds


func _shake_after(seconds: float, trauma: float, source: StringName, is_first: bool) -> void:
	if seconds <= 0.0:
		_shake(trauma, source, is_first)
	else:
		_due.append([seconds, trauma, source, is_first])


func _shove(push: Vector3) -> void:
	EventBus.camera_kick_requested.emit(push)


## The camera adds up what it is sent: the first shake of a cue only gets what it has over what is left of the last one.
func _shake(trauma: float, source: StringName, is_first: bool) -> void:
	var left := level()
	var more := trauma - left if is_first else trauma
	if more < LEAST:
		return
	_level = minf(left + more, 1.0)
	_level_at = TimeManager.real_time
	_level_decay = HEAVY_DECAY if source == HEAVY else LIGHT_DECAY
	EventBus.screen_shake_requested.emit(more, source)


## Metres on the ground from the commander, 0 without one.
func _gap_to(at: Vector3) -> float:
	var body := get_parent() as Node3D
	var who := get_tree().get_first_node_in_group(&"commander") as Node3D
	if body == null or who == null:
		return 0.0
	var from := at if at.is_finite() else body.global_position
	return Vector2(from.x - who.global_position.x, from.z - who.global_position.z).length()


## 1 near the commander, falling to far_share.
func _share_at(gap: float) -> float:
	return lerpf(1.0, feel.far_share, smoothstep(feel.near, feel.far, gap))


func _calmness() -> float:
	return feel.reduced_share if _is_reduced() else 1.0


func _is_reduced() -> bool:
	return GameState.get_setting(&"reduce_flash", false) == true
