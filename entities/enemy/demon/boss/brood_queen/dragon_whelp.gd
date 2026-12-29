class_name DragonWhelp
extends DemonEnemy
## A young dragon: it flutters at the commander, bites and spits a short cone of fire. Its mother may cover it for a
## while, when nothing hurts it and a ring shows it, and leads it along when she flies.

## Game seconds a place in her wake holds without being told again.
const TRAIL_HOLD := 0.3
## End of its snout in the head's own space, and the game seconds its fire pours.
const SNOUT := Vector3(0.0, -0.04, 0.4)
const BREATH_TIME := 0.25

## Its cover was struck, or is over.
signal cover_struck
signal cover_over

## Game seconds nothing hurts it.
var guard_left := 0.0

var _trail_point := Vector3.ZERO
var _trail_left := 0.0
var _trail_haste := 1.0
var _snout: Marker3D

@onready var _guard_ring := get_node_or_null(^"GuardRing") as Node3D
@onready var _ward := get_node_or_null(^"Ward") as BroodWard


func guard(seconds: float) -> void:
	guard_left = maxf(guard_left, seconds)
	_show_guard()


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	if guard_left > 0.0 and not is_dead and _ward != null:
		var info := damage_input as DamageInfo
		var from := info.source as Node3D if info != null else null
		if info == null or not info.is_dot:
			_ward.struck_from(from.global_position if is_instance_valid(from) else global_position + Vector3.BACK)
			cover_struck.emit()
	return super(damage_input, p_damage_type)


func is_invulnerable() -> bool:
	return guard_left > 0.0 or super()


## Its mother's cover goes with the rest of what keeps hits off it.
func break_guard(seconds: float) -> bool:
	var had := super(seconds)
	if had and guard_left > 0.0:
		guard_left = 0.0
		cover_over.emit()
		_show_guard()
	return had


## A place to fly to, at haste times its own speed. Told again every tick for as long as it is to follow.
func trail(point: Vector3, haste: float) -> void:
	_trail_point = point
	_trail_haste = haste
	_trail_left = TRAIL_HOLD


func is_trailing() -> bool:
	return _trail_left > 0.0


func _update_timers(delta: float) -> void:
	super(delta)
	_trail_left = maxf(0.0, _trail_left - delta)
	if guard_left <= 0.0:
		return
	guard_left = maxf(0.0, guard_left - delta)
	if guard_left <= 0.0:
		cover_over.emit()
	_show_guard()


func _show_guard() -> void:
	if _guard_ring != null:
		_guard_ring.visible = guard_left > 0.0
	if _ward == null:
		return
	if guard_left > 0.0:
		_ward.raise_up()
	else:
		_ward.break_up()


func _run_errand(_delta: float) -> bool:
	if not is_trailing():
		return false
	walk_to(_trail_point)
	return true


func _may_blow() -> bool:
	return not is_trailing() and super()


func _move_speed() -> float:
	return super() * (_trail_haste if is_trailing() else 1.0)


func _show_windup(seconds: float) -> void:
	charge_on("Head", seconds, 0.7, SNOUT)


func _show_burst() -> void:
	super()
	var head := find_child("Head", true, false) as Node3D
	if head == null:
		return
	if _snout == null:
		_snout = Marker3D.new()
		head.add_child(_snout)
		_snout.position = SNOUT
	BroodBreath.pour(get_parent(), _snout, _blow_area, look_of_fx(), BREATH_TIME, 0.12)


func _play_death_anim() -> void:
	guard_left = 0.0
	_show_guard()
	super()


## It belongs to its mother, who counts it.
func can_change_sides() -> bool:
	return false
