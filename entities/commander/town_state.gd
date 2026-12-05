class_name TownState
extends Node
## The commander's visit to the fortress quarter: going in and out through the gate, what the
## visit allows and the arena overview used to manage the defences from inside. Inside, the
## commander only walks and dodges, and nothing outside can touch it. Child of the commander.

## Gate refusals. Only REASON_WAVE is shown on the gate prompt; the others hide it.
const REASON_NONE := &""
const REASON_WAVE := &"hud.town.locked"
const REASON_UNAVAILABLE := &"UNAVAILABLE"
const DENIED_TOWN := &"TOWN"
const STATE_PREP := &"PREP"

var in_town: bool = false
## True while the camera shows the arena for management; the commander stands still.
var overview: bool = false

var _commander: CharacterBody3D
## Game seconds of the landing animation still to run; no input is taken meanwhile.
var _landing_left: float = 0.0


func _ready() -> void:
	_commander = get_parent() as CharacterBody3D
	EventBus.town_gate_requested.connect(try_use_gate)
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.run_started.connect(reset)


func _physics_process(delta: float) -> void:
	_landing_left = maxf(0.0, _landing_left - delta)


## True when the node's commander may not touch the towers or the Fortress: it is down, or it is
## inside while a wave is on the map. Panels and the build service ask here.
static func is_management_locked(tree: SceneTree) -> bool:
	if tree == null:
		return false
	var commander := tree.get_first_node_in_group(&"commander")
	return commander != null and commander.has_method(&"is_management_locked") and commander.is_management_locked()


func is_landing() -> bool:
	return _landing_left > 0.0


func lock_input(seconds: float) -> void:
	_landing_left = maxf(0.0, seconds)


## Management from inside is open only on a clean map: PREP.
func can_manage() -> bool:
	return in_town and not _commander.is_dead and _commander.get_wave_state() == STATE_PREP


## Why the gate cannot be used now, REASON_NONE when it can. The distance is not checked here.
func gate_refusal() -> StringName:
	if TimeManager.is_paused or get_tree().paused or ScreenManager.has_dialog():
		return REASON_UNAVAILABLE
	if _commander.is_dead or _commander.is_commander_mode or _commander.is_in_hazard_room():
		return REASON_UNAVAILABLE
	if in_town:
		return REASON_UNAVAILABLE if overview or is_landing() else REASON_NONE
	if _commander.is_stunned or _commander.is_deploying or _commander.is_recalling():
		return REASON_UNAVAILABLE
	return REASON_NONE if _commander.get_wave_state() == STATE_PREP else REASON_WAVE


## True when the commander stands where the gate can be used from its side.
func is_near_gate() -> bool:
	var area := TownArea.find(get_tree())
	return area != null and area.is_at_gate(_commander.global_position, in_town)


## The gate key: walks through when in reach and allowed. False when nothing happened.
func try_use_gate() -> bool:
	if not is_near_gate() or gate_refusal() != REASON_NONE:
		return false
	if in_town:
		leave()
	else:
		var area := TownArea.find(get_tree())
		enter(area.entry_point.global_position if area.entry_point != null else _commander.global_position)
	return true


## Puts the commander inside the quarter at the given spot and drops everything it was doing.
func enter(at: Vector3) -> void:
	var switch := _commander.get_node_or_null(^"ModeSwitch") as ModeSwitch
	if switch != null:
		switch.reset()
	var channel := _commander.get_node_or_null(^"HealChannel") as HealChannel
	if channel != null:
		channel.cancel()
	_commander.drop_actions()
	in_town = true
	overview = false
	_commander.global_position = at
	_commander.velocity = Vector3.ZERO
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if enemy.has_method(&"release_commander_aggro"):
			enemy.release_commander_aggro()
	_commander.refresh_aura()
	EventBus.town_state_changed.emit(in_town, overview)


## Back to the arena, on a free spot in front of the gate.
func leave() -> void:
	if not in_town:
		return
	_commander.drop_actions()
	var switch := _commander.get_node_or_null(^"ModeSwitch") as ModeSwitch
	if switch != null:
		_commander.global_position = switch.find_deploy_position()
	_commander.velocity = Vector3.ZERO
	in_town = false
	overview = false
	_landing_left = 0.0
	_commander.refresh_aura()
	EventBus.town_state_changed.emit(in_town, overview)


## The mode key inside the quarter: the arena overview and back.
func toggle_overview() -> void:
	if not in_town:
		return
	if overview:
		_set_overview(false)
	elif can_manage():
		_set_overview(true)
	else:
		EventBus.mode_switch_denied.emit(DENIED_TOWN, 0.0)


## Keeps the commander inside the outline after a step or a dodge.
func clamp_position() -> void:
	var area := TownArea.find(get_tree())
	if area == null:
		return
	var held := area.clamp_point(_commander.global_position)
	if not held.is_equal_approx(_commander.global_position):
		_commander.global_position = held


func reset() -> void:
	_landing_left = 0.0
	if not in_town:
		return
	in_town = false
	overview = false
	EventBus.town_state_changed.emit(in_town, overview)


func _set_overview(on: bool) -> void:
	if overview == on:
		return
	overview = on
	EventBus.town_state_changed.emit(in_town, overview)


## A new wave closes the overview; the commander may stay inside.
func _on_state_changed(new_state: StringName, _old_state: StringName) -> void:
	if new_state != STATE_PREP:
		_set_overview(false)
