class_name PerfectRhythmPassive
extends PassiveEffect
## Perfect Rhythm: a swing pressed within `window` game seconds after the last swing ended (a press kept in the
## input buffer counts as on time) lands as a perfect blow: that swing deals `perfect_mult` more sword damage.
## Pressing too early during the last swing (a press the buffer dropped) breaks the rhythm for the next one.

const MATERIAL := preload("res://art/materials/passive_rhythm.tres")
const FLASH_RADIUS := 0.9
## Game seconds the bonus stays after the blade lands, so the swing's own hits all get it.
const HOLD_AFTER_STRIKE := 0.05

## Perfect blows struck while held, for the tests.
var perfect_count := 0
var _hold_left := 0.0


func on_swing_started(swing: Dictionary) -> void:
	if not is_perfect(swing):
		_clear()
		return
	perfect_count += 1
	_hold_left = float(swing.get("strike_in", 0.0)) + HOLD_AFTER_STRIKE
	var block := stat_block()
	if block != null:
		block.set_mul(&"sword_damage", data.id, value(&"perfect_mult"))
	var who := caster()
	if who != null:
		PassiveFx.flash(who, who.global_position + Vector3.UP * 1.0, FLASH_RADIUS, MATERIAL)
		EventBus.sfx_requested.emit(&"sword_hit_armor", who.global_position, -1)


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
