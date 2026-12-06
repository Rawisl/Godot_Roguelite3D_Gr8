class_name HealChannel
extends Node
## Heal-at-station channel, no key needed. While the commander is in range of a station that
## still has HP, HP flows from the station into the commander until full, until the commander
## leaves the range, or until the station runs dry or is destroyed; moving, attacking, dodging
## and being stunned do not stop it. A hit stops it and blocks healing for heal_interrupt_time
## of game time, each new hit restarting the wait; healing then resumes on its own.
## DEPLETED means this channel drained the store to 0; DESTROYED means the station died
## between drains (enemy damage, Overload), so the HUD does not report it as drained.
##
## A station is any Node3D in the "heal_station" group with: slot_id (StringName),
## hp (float), is_alive() and drain(amount: float). The station may be freed at any time.

const IDLE := &"IDLE"
const HEALING := &"HEALING"
const CANCELLED := &"CANCELLED"
const DEPLETED := &"DEPLETED"
const DESTROYED := &"DESTROYED"

const EPSILON := 0.000001
## States with no station to heal from; every other wave state, PREP included, allows it.
const BLOCKED_STATES: Array[StringName] = [&"HAZARD_TRIAL", &"BOSS_INTRO", &"SUMMARY", &"REWARD_PICK"]

var phase: StringName = IDLE

var _commander: Node
var _source: Node3D
var _source_slot: StringName = &""
var _interrupt_left: float = 0.0


func _ready() -> void:
	_commander = get_parent()
	_commander.health.damaged.connect(_on_damaged)
	_commander.health.died.connect(cancel)
	EventBus.commander_mode_changed.connect(func(_mode: StringName) -> void: cancel())
	EventBus.state_changed.connect(_on_wave_state_changed)
	EventBus.pause_changed.connect(func(_paused: bool) -> void: cancel())
	var reporter := HealStatusReporter.new()
	reporter.name = "HealStatusReporter"
	add_child(reporter)


## A wave starting or ending does not break the channel; entering the Hazard Trial does.
func _on_wave_state_changed(new_state: StringName, _old_state: StringName) -> void:
	if new_state in BLOCKED_STATES:
		cancel()


func get_source() -> Node3D:
	return _source if is_instance_valid(_source) else null


func get_heal_rate() -> float:
	return _stat(&"heal_rate_base", 10.0) + _stat(&"heal_rate_add", 0.0)


## Game seconds left before healing may resume after the last hit.
func get_interrupt_left() -> float:
	return _interrupt_left


## Stops the channel. It starts again on its own once nothing blocks it.
func cancel() -> void:
	if phase == IDLE:
		return
	_finish(CANCELLED)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel()


func _physics_process(delta: float) -> void:
	_interrupt_left = maxf(0.0, _interrupt_left - delta)
	if _interrupt_left <= EPSILON:
		_interrupt_left = 0.0
	if _commander.is_dead:
		cancel()
		return

	if phase == HEALING:
		_tick_healing(delta)
	elif get_block_reason().is_empty():
		_start_healing()


func _on_damaged(_amount: int, _info: DamageInfo) -> void:
	_interrupt_left = _stat(&"heal_interrupt_time", 3.0)
	cancel()


## The source stays locked until the channel ends.
func _start_healing() -> void:
	_source = _find_source()
	_source_slot = _source.slot_id
	phase = HEALING
	EventBus.heal_state_changed.emit(HEALING, _source_slot, 1.0)


func _tick_healing(delta: float) -> void:
	# Died since the last drain, so something else took it down.
	if not _source_alive():
		_finish(DESTROYED)
		return
	if not _in_range(_source):
		_finish(IDLE)
		return

	var health: HealthComponent = _commander.health
	var missing := health.max_hp - health.get_precise_hp()
	if missing <= EPSILON:
		_finish(IDLE)
		return

	var rate := get_heal_rate()
	var k := rate / _stat(&"heal_drain_rate", 20.0)
	# Only the part the commander can actually use is taken from the station.
	var amount := minf(minf(rate * delta, missing), _source.hp * k)
	_source.drain(amount / k)
	health.heal_fractional(amount)

	if not _source_alive():
		_finish(DEPLETED)
	elif health.max_hp - health.get_precise_hp() <= EPSILON:
		_finish(IDLE)


## False once the station is freed (sold, destroyed) or out of HP.
func _source_alive() -> bool:
	return is_instance_valid(_source) and _source.is_alive()


## First reason healing cannot run right now, or an empty name when it can.
func get_block_reason() -> StringName:
	if _commander.is_commander_mode:
		return &"COMMANDER_MODE"
	if _commander.is_in_town():
		return &"IN_TOWN"
	if _commander.is_in_hazard_room() or _commander.get_wave_state() in BLOCKED_STATES:
		return &"WAVE_STATE"
	if get_tree().paused:
		return &"PAUSED"
	var health: HealthComponent = _commander.health
	if health.get_precise_hp() >= health.max_hp:
		return &"FULL_HP"
	if _interrupt_left > 0.0:
		return &"UNDER_ATTACK"
	if _find_source() == null:
		return &"NO_STATION_IN_RANGE"
	return &""


## Nearest living station in range, the lower slot_id on a tie.
func _find_source() -> Node3D:
	var best: Node3D = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(&"heal_station"):
		var station := node as Node3D
		if station == null or not station.is_alive() or not _in_range(station):
			continue
		var distance := _flat_distance(station)
		var closer := distance < best_distance - EPSILON
		var tied := absf(distance - best_distance) <= EPSILON
		if closer or (tied and best != null and String(station.slot_id) < String(best.slot_id)):
			best = station
			best_distance = distance
	return best


func _in_range(station: Node3D) -> bool:
	return _flat_distance(station) <= _stat(&"heal_range", 3.0)


func _flat_distance(station: Node3D) -> float:
	var from: Vector3 = _commander.global_position
	var to := station.global_position
	return Vector2(from.x - to.x, from.z - to.z).length()


## Back to IDLE; result is what subscribers are told (IDLE, CANCELLED, DEPLETED or DESTROYED).
func _finish(result: StringName) -> void:
	var source_id := _source_slot
	phase = IDLE
	_source = null
	_source_slot = &""
	EventBus.heal_state_changed.emit(result, source_id, 0.0)


func _stat(stat_name: StringName, fallback: float) -> float:
	return _commander.get_stat(stat_name, fallback)
