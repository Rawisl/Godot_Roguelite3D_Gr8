class_name PerfectRhythmPassive
extends PassiveEffect
## Perfect Rhythm: a swing pressed within `window` game seconds after the last swing ended (a press kept in the
## input buffer counts as on time) lands as a perfect blow: that swing deals `perfect_mult` more sword damage.
## Pressing too early during the last swing (a press the buffer dropped) breaks the rhythm for the next one.
## After a swing that hit, a beat ring by the hilt shrinks to the moment the next swing is on time and flashes
## then. A perfect swing turns it gold, runs gold up the blade, rings the chest, and its hit flashes hard with a
## very short hit stop.

## The blade light: seconds to run up the blade, and seconds it stays after the blade lands.
const BLADE_RUN := 0.06
const BLADE_AFTER := 0.15
## Seconds before the beat a press is already kept (CommanderInput's buffer): the beat ring shows from then.
const BUFFER_LEAD := 0.15
## The combo's last swing: no beat ring after it (the combo starts again).
const FINISHER := 7
## Game seconds the bonus stays after the blade lands, so the swing's own hits all get it.
const HOLD_AFTER_STRIKE := 0.05

## Perfect blows struck while held, for the tests.
var perfect_count := 0
var _hold_left := 0.0
## The swing being played: its blade lands strike_in after it starts and it ends length after.
var _swing := {}


func on_swing_started(swing: Dictionary) -> void:
	_swing = swing
	if not is_perfect(swing):
		_clear()
		return
	perfect_count += 1
	var strike := float(swing.get("strike_in", 0.0))
	_hold_left = strike + HOLD_AFTER_STRIKE
	var block := stat_block()
	if block != null:
		block.set_mul(&"basic_attack_damage", data.id, value(&"perfect_mult"))
	var look := fx()
	if look != null:
		look.request_swing(look.rhythm_color, 1.3, 50, BLADE_RUN, strike + BLADE_AFTER)
		look.rhythm_perfect()


func on_sword_hit(_combo_step: int, _direction: Vector3, targets: Array) -> void:
	var look := fx()
	if look == null or _swing.is_empty():
		return
	if _hold_left > 0.0 and not targets.is_empty() and is_instance_valid(targets[0]):
		var target: Node3D = targets[0]
		look.rhythm_impact(target.global_position + Vector3.UP * 1.0, target.has_method(&"is_boss") and target.call(&"is_boss"))
		var who := caster()
		if who != null:
			EventBus.sfx_requested.emit(&"sword_hit_armor", who.global_position, -1)
	if int(_swing.get("combo_step", 0)) == FINISHER:
		return
	# This runs when the blade lands; the beat is when the swing ends.
	var beat := maxf(float(_swing.get("length", 0.0)) - float(_swing.get("strike_in", 0.0)), 0.0)
	look.rhythm_cue(maxf(beat - BUFFER_LEAD, 0.0), beat, beat + value(&"window"))


func is_perfect(swing: Dictionary) -> bool:
	var gap := float(swing.get("rhythm_gap", -1.0))
	return gap >= 0.0 and gap <= value(&"window") and not bool(swing.get("rushed", false))


func on_removed() -> void:
	_clear()


func _physics_process(delta: float) -> void:
	if _hold_left <= 0.0:
		return
	_hold_left -= delta
	if _hold_left <= 0.0:
		_clear()


func _clear() -> void:
	_hold_left = 0.0
	var block := stat_block()
	if block != null:
		block.clear_source(data.id)
