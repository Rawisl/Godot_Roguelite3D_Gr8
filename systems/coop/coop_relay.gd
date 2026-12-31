class_name CoopRelay
extends Node
## Carries the EventBus signals of the server's run to the clients, where the HUD, the effects, the sounds
## and the economy take them like those of a normal run. A unit in the arguments travels as its id.
## Left out: what a client's own systems send anyway (HP of the Fortress, towers, gold, XP), and what
## belongs to one commander.

const SIGNALS: Array[StringName] = [
	&"wave_started", &"wave_cleared", &"next_wave_available_changed", &"wave_warning", &"wave_lane_chosen", &"prep_started",
	&"cycle_flag_reward", &"state_changed", &"wave_preview_ready", &"fortress_damaged", &"fortress_low_hp", &"enemy_exploded",
	&"enemy_count_changed", &"straggler_marker_shown", &"frenzy_started", &"telegraph_started", &"melee_telegraph_started",
	&"band_telegraph_started", &"telegraph_cancelled", &"telegraph_updated", &"telegraph_turned", &"boss_spawned",
	&"boss_intro_started", &"boss_hp_changed", &"boss_phase_changed", &"boss_slam_impacted", &"bulwark_sfx", &"boss_defeated",
	&"alert_requested", &"screen_shake_requested", &"sfx_requested", &"run_ended", &"dark_seals_changed",
	&"camera_kick_requested",
]
const SWING_SIGNALS: Array[StringName] = [&"melee_telegraph_started", &"telegraph_cancelled", &"telegraph_updated"]
## Marks a unit among the arguments; its id follows.
const UNIT := "@unit"

signal caught(index: int, args: Array)

## While true nothing is passed on (CoopScenery).
var muted := false

## Maps a unit to its id and back.
var id_of: Callable
var unit_of: Callable


## Server: starts listening.
func listen() -> void:
	for i in SIGNALS.size():
		EventBus.connect(SIGNALS[i], func(...args: Array) -> void: _catch(i, args))


func _catch(index: int, args: Array) -> void:
	if muted:
		return
	# The cone of a common swing goes out with the swing itself (CoopProtocol.Kind.SWING).
	if not args.is_empty() and args[0] is StringName and args[0] == Enemy.SWING_MARK and SIGNALS[index] in SWING_SIGNALS:
		return
	var plain := []
	for value: Variant in args:
		plain.append(_pack(value))
	# Its only reader is the server's own save.
	if SIGNALS[index] == &"run_ended":
		plain[1] = {}
	caught.emit(index, plain)


func _pack(value: Variant) -> Variant:
	if value is Object:
		return [UNIT, id_of.call(value) if is_instance_valid(value) else 0]
	return value


## Client: sends the signal on this side. False when it names a unit that is not here.
func replay(index: int, args: Array) -> bool:
	if index >= SIGNALS.size():
		return false
	var whole: Array = [SIGNALS[index]]
	for value: Variant in args:
		if value is Array and value.size() == 2 and value[0] is String and value[0] == UNIT:
			var unit: Node = unit_of.call(value[1])
			if unit == null:
				return false
			whole.append(unit)
		else:
			whole.append(value)
	EventBus.emit_signal.callv(whole)
	return true
