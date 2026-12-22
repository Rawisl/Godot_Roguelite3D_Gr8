class_name DragonWhelp
extends DemonEnemy
## A young dragon: it flutters at the commander, bites and spits a short cone of fire. Its mother may cover it for a
## while, when nothing hurts it and a ring shows it, and leads it along when she flies.

## Game seconds a place in her wake holds without being told again.
const TRAIL_HOLD := 0.3
## Times its own speed while it keeps up with her.
const TRAIL_SPEED := 1.8

## Game seconds nothing hurts it.
var guard_left := 0.0

var _trail_point := Vector3.ZERO
var _trail_left := 0.0

@onready var _guard_ring := get_node_or_null(^"GuardRing") as Node3D


func guard(seconds: float) -> void:
	guard_left = maxf(guard_left, seconds)
	_show_guard()


func is_invulnerable() -> bool:
	return guard_left > 0.0 or super()


## A place to fly to. Told again every tick for as long as it is to follow.
func trail(point: Vector3) -> void:
	_trail_point = point
	_trail_left = TRAIL_HOLD


func is_trailing() -> bool:
	return _trail_left > 0.0


func _update_timers(delta: float) -> void:
	super(delta)
	_trail_left = maxf(0.0, _trail_left - delta)
	if guard_left <= 0.0:
		return
	guard_left = maxf(0.0, guard_left - delta)
	_show_guard()


func _show_guard() -> void:
	if _guard_ring != null:
		_guard_ring.visible = guard_left > 0.0


func _run_errand(_delta: float) -> bool:
	if not is_trailing():
		return false
	walk_to(_trail_point)
	return true


func _may_blow() -> bool:
	return not is_trailing() and super()


func _move_speed() -> float:
	return super() * (TRAIL_SPEED if is_trailing() else 1.0)


func _play_death_anim() -> void:
	if _guard_ring != null:
		_guard_ring.visible = false
	super()
