class_name BossFeelPlayer
extends Node
## Makes the blows of a boss felt: holds the game still for a moment and shakes the camera in a rhythm, from the numbers in a
## BossFeel. Child of the boss; any boss can have one. What follows a blow runs on game time, so it waits out the hit stop.
## A blow far from the commander is felt less, and only one that is near or took HP stops the game.

## Shakes of a heavy blow go to the camera under this name (CameraRig.add_impact_shake), the rest under the other.
const HEAVY := &"skill_impact"
const LIGHT := &"boss"

var feel: BossFeel

## Shakes still to come: [game seconds, trauma, source].
var _due: Array[Array] = []
var _pulsing: BossFeelCue
var _pulse_age := 0.0
var _to_pulse := 0.0
## Real seconds the game is to hold still for, asked for in _process.
var _stop := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


## A moment of the fight. has_hit: it took HP off the commander. share scales its shakes.
func play(cue_id: StringName, has_hit: bool = false, share: float = 1.0) -> void:
	var cue := feel.find_cue(cue_id) if feel != null else null
	if cue == null or not is_inside_tree():
		return
	var reach := 1.0 if has_hit else _nearness()
	var force := share * reach * (1.0 if has_hit else cue.miss_share)
	for i in cue.shakes.size():
		var after := cue.shake_times[i] if i < cue.shake_times.size() else 0.0
		if after <= 0.0:
			_shake(cue.shakes[i] * force, HEAVY if cue.heavy else LIGHT)
		else:
			_due.append([after, cue.shakes[i] * force, HEAVY if cue.heavy else LIGHT])
	var stop := cue.stop_hit if has_hit else cue.stop_ground if reach >= 1.0 else 0.0
	if not _is_reduced():
		_stop = maxf(_stop, stop)


## A tremor that goes on, stronger as it does if the cue says so, until calm().
func rumble(cue_id: StringName) -> void:
	_pulsing = feel.find_cue(cue_id) if feel != null else null
	_pulse_age = 0.0
	_to_pulse = 0.0


func calm() -> void:
	_pulsing = null


## The move is cut short: nothing more comes of it.
func hush() -> void:
	_due.clear()
	calm()


func _process(delta: float) -> void:
	# A boss strikes in the physics step. A stop asked for there is over at once: TimeManager divides the delta of that frame,
	# made at full speed, by the speed of the stop. Here it has had its turn already.
	if _stop > 0.0:
		TimeManager.hit_stop(_stop)
		_stop = 0.0
	delta *= TimeManager.arena_scale_for(self)
	for i in range(_due.size() - 1, -1, -1):
		_due[i][0] -= delta
		if _due[i][0] <= 0.0:
			_shake(_due[i][1], _due[i][2])
			_due.remove_at(i)
	if _pulsing == null:
		return
	_pulse_age += delta
	_to_pulse -= delta
	if _to_pulse > 0.0:
		return
	_to_pulse = maxf(_pulsing.pulse_gap, 0.05)
	_shake(lerpf(_pulsing.pulse_from, _pulsing.pulse_to, clampf(_pulse_age / maxf(_pulsing.pulse_grow, 0.01), 0.0, 1.0)) * _nearness(), LIGHT)


func _shake(trauma: float, source: StringName) -> void:
	if _is_reduced():
		trauma *= feel.reduced_share
	if trauma > 0.01:
		EventBus.screen_shake_requested.emit(trauma, source)


## 1 near the commander, falling to far_share.
func _nearness() -> float:
	var body := get_parent() as Node3D
	var who := get_tree().get_first_node_in_group(&"commander") as Node3D
	if body == null or who == null:
		return 1.0
	var metres := Vector2(body.global_position.x - who.global_position.x, body.global_position.z - who.global_position.z).length()
	return lerpf(1.0, feel.far_share, smoothstep(feel.near, feel.far, metres))


func _is_reduced() -> bool:
	return GameState.get_setting(&"reduce_flash", false) == true
