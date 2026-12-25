class_name TownState
extends Node
## The commander's visit to the fortress quarter: going in and out through the gate, what the
## visit allows. Walking through the open gateway (TownGate) is the way in and out. Inside, the
## commander only walks and dodges, and nothing outside can touch it. Child of the commander.

## Gate refusals. The gate prompt hides on any of them.
const REASON_NONE := &""
const REASON_WAVE := &"hud.town.locked"
const REASON_UNAVAILABLE := &"UNAVAILABLE"
const STATE_PREP := &"PREP"
## A walking commander is taken through the gate once this far past its line,
const CROSS_MARGIN := 0.05
## and only this near it: a commander set down anywhere else did not walk through.
const CROSS_REACH := 2.0

var in_town: bool = false
## True while town_state_changed announces a walk through the gate, not a jump across it.
var crossed_on_foot: bool = false
## Keeps the gate shut both ways while the beginner run needs the commander on this side.
var gate_held: bool = false
## The survival challenge keeps the gate open to the arena at every moment.
var challenge_open: bool = false

var _commander: CharacterBody3D
## Game seconds of the landing animation still to run; no input is taken meanwhile.
var _landing_left: float = 0.0


func _ready() -> void:
	_commander = get_parent() as CharacterBody3D
	EventBus.town_gate_requested.connect(try_use_gate)
	EventBus.run_started.connect(reset)


func _physics_process(delta: float) -> void:
	_landing_left = maxf(0.0, _landing_left - delta)
	_walk_through_gate()


func _walk_through_gate() -> void:
	var area := TownArea.find(get_tree())
	if area == null or area.gate == null:
		return
	if not is_gate_open():
		area.gate.keep_to_side(_commander, in_town)
		return
	var offset := area.gate.offset_of(_commander.global_position)
	var past := -offset.x if in_town else offset.x
	if past <= CROSS_MARGIN or past > CROSS_REACH or absf(offset.y) > area.gate.half_width:
		return
	if gate_refusal() != REASON_NONE:
		return
	if in_town:
		leave(true)
	else:
		enter(_commander.global_position, true)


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
	if gate_held or TimeManager.is_paused or get_tree().paused or ScreenManager.has_dialog():
		return REASON_UNAVAILABLE
	if _commander.is_dead or _commander.is_in_hazard_room():
		return REASON_UNAVAILABLE
	if in_town:
		return REASON_UNAVAILABLE if is_landing() else REASON_NONE
	if _commander.is_stunned:
		return REASON_UNAVAILABLE
	return REASON_NONE if is_open_to_arena() else REASON_WAVE


## A flag called early opens the gate until shortly after the next flag starts (GameConfig.town_gate_linger); once
## inside, the commander may stay and shop for as long as it likes while that flag runs.
func _flag_called_early() -> bool:
	var manager := get_tree().get_first_node_in_group(&"wave_manager")
	return manager != null and manager.has_method(&"is_town_call_open") and manager.is_town_call_open()


## True while the gate lets the commander through from its side: the barrier is down. Unlike
## gate_refusal() it ignores what only holds for a moment, such as a pause or a stun.
func is_gate_open() -> bool:
	if gate_held:
		return false
	return in_town or is_open_to_arena()


## True while anyone may walk in from the arena: between waves, or once a flag is called early.
func is_open_to_arena() -> bool:
	return not gate_held and (challenge_open or _commander.get_wave_state() == STATE_PREP or _flag_called_early())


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


## Puts the commander inside the quarter at the given spot and drops everything it was doing. A
## commander that walked in (on_foot) keeps its stride and its dodge.
func enter(at: Vector3, on_foot: bool = false) -> void:
	_commander.drop_actions(on_foot)
	in_town = true
	if not on_foot:
		_commander.global_position = at
		_commander.velocity = Vector3.ZERO
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if enemy.has_method(&"release_commander_aggro"):
			enemy.release_commander_aggro()
	_commander.refresh_aura()
	_announce(on_foot)


## Back to the arena: on a free spot in front of the gate, or where it is when it walked out.
func leave(on_foot: bool = false) -> void:
	if not in_town:
		return
	if not on_foot:
		_commander.drop_actions()
		var locator := _commander.get_node_or_null(^"DeployLocator") as DeployLocator
		if locator != null:
			_commander.global_position = locator.find_deploy_position()
		_commander.velocity = Vector3.ZERO
	in_town = false
	_landing_left = 0.0
	_commander.refresh_aura()
	_announce(on_foot)


func _announce(on_foot: bool) -> void:
	crossed_on_foot = on_foot
	EventBus.town_state_changed.emit(in_town)
	crossed_on_foot = false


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
	challenge_open = false
	if not in_town:
		return
	in_town = false
	EventBus.town_state_changed.emit(in_town)
