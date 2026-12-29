class_name StatusComponent
extends RefCounted
## Timed status effects of one owner: they never stack, a new hit only refreshes.
## Time is game time: the owner calls tick() from its own physics step.
## Every start, refresh and end is announced through EventBus.status_effect_changed.

const SLOW := &"SLOW"
const STUN := &"STUN"
## The commander swings slower, held by whatever weighs it down.
const ATTACK_SLOW := &"ATTACK_SLOW"
const FIRE_SLOW := &"FIRE_SLOW"
## Tower slows held by a cave source while it stays: bats hanging on it, a crystal's lock. Each has
## its own id, so one source going does not leave another's strength behind.
const BAT_SLOW := &"BAT_SLOW"
const CRYSTAL_LOCK := &"CRYSTAL_LOCK"

const TARGET_COMMANDER := &"COMMANDER"
const TARGET_TOWER := &"TOWER"

var target_kind: StringName
## Slot id of a tower; empty for the commander.
var target_id: StringName = &""

## effect id -> {"strength": float, "left": float, "immunity": float}
var _effects: Dictionary = {}
## effect id -> seconds during which a new one is refused.
var _immunity: Dictionary = {}


func _init(p_target_kind: StringName, p_target_id: StringName = &"") -> void:
	target_kind = p_target_kind
	target_id = p_target_id


## Starts or refreshes an effect. The strongest strength is kept; the time left grows to
## the new duration only when that is longer, and never past max_duration.
## immunity is how long the effect is refused after it ends. False while immune.
func apply(id: StringName, strength: float, duration: float, max_duration: float, immunity: float = 0.0) -> bool:
	var wanted := clampf(duration, 0.0, max_duration)
	if wanted <= 0.0 or immunity_left(id) > 0.0:
		return false
	var effect: Dictionary = _effects.get(id, {"strength": 0.0, "left": 0.0, "immunity": 0.0})
	effect["strength"] = maxf(effect["strength"], strength)
	effect["left"] = minf(maxf(effect["left"], wanted), max_duration)
	effect["immunity"] = immunity
	_effects[id] = effect
	_announce(id, true, effect["left"])
	return true


## Sets an effect held by a source that renews it while it lasts. Unlike apply() the strength is
## replaced, so it can step down, and a renewal at the same strength stays quiet: only a start or a
## change of strength is announced. It ends duration after the last renewal.
func hold(id: StringName, strength: float, duration: float) -> void:
	if duration <= 0.0 or strength <= 0.0:
		remove(id)
		return
	var effect: Dictionary = _effects.get(id, {})
	var changed := effect.is_empty() or not is_equal_approx(effect["strength"], strength)
	_effects[id] = {"strength": strength, "left": maxf(duration, effect.get("left", 0.0)), "immunity": 0.0}
	if changed:
		_announce(id, true, duration)


func tick(delta: float) -> void:
	for id: StringName in _immunity.keys():
		_immunity[id] -= delta
		if _immunity[id] <= 0.0:
			_immunity.erase(id)
	for id: StringName in _effects.keys():
		var effect: Dictionary = _effects[id]
		effect["left"] -= delta
		if effect["left"] > 0.0:
			continue
		_effects.erase(id)
		if effect["immunity"] > 0.0:
			_immunity[id] = effect["immunity"]
		_announce(id, false, 0.0)


func has(id: StringName) -> bool:
	return _effects.has(id)


func strength(id: StringName) -> float:
	return _effects[id]["strength"] if _effects.has(id) else 0.0


func time_left(id: StringName) -> float:
	return _effects[id]["left"] if _effects.has(id) else 0.0


func immunity_left(id: StringName) -> float:
	return _immunity.get(id, 0.0)


## Direct write of the time left, without the rules of apply(). 0 ends the effect with no immunity.
func set_time_left(id: StringName, seconds: float, immunity: float = 0.0) -> void:
	if seconds <= 0.0:
		remove(id)
		return
	if not _effects.has(id):
		_effects[id] = {"strength": 0.0, "left": seconds, "immunity": immunity}
		_announce(id, true, seconds)
		return
	_effects[id]["left"] = seconds


func set_immunity_left(id: StringName, seconds: float) -> void:
	if seconds > 0.0:
		_immunity[id] = seconds
	else:
		_immunity.erase(id)


## Ends one effect now. No immunity follows.
func remove(id: StringName) -> void:
	if _effects.erase(id):
		_announce(id, false, 0.0)


func clear() -> void:
	_immunity.clear()
	for id: StringName in _effects.keys():
		remove(id)


func export_state() -> Dictionary:
	return {"effects": _effects.duplicate(true), "immunity": _immunity.duplicate()}


## Puts back a state from export_state(). Listeners hear every effect that ends or comes back.
func import_state(state: Dictionary) -> void:
	var saved: Dictionary = state.get("effects", {})
	for id: StringName in _effects.keys():
		if not saved.has(id):
			remove(id)
	_effects = saved.duplicate(true)
	_immunity = (state.get("immunity", {}) as Dictionary).duplicate()
	for id: StringName in _effects:
		_announce(id, true, _effects[id]["left"])


func _announce(id: StringName, active: bool, duration: float) -> void:
	EventBus.status_effect_changed.emit(target_kind, target_id, id, active, duration)
