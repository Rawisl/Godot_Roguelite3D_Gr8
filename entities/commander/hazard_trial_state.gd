class_name HazardTrialState
extends Node
## The commander's side of the Hazard room fight. The fight uses the commander's real HP, stats,
## cooldowns and status: nothing is copied and nothing is restored on the way out, so damage taken
## in the room stays and a fall in the room is a real fall (HazardTrial sends it down outside).
## This node only tracks being in the room and cuts actions that must not carry across the move.
## Child of the commander.

var _commander: CharacterBody3D
var _run_state: RunState
var _in_room := false
## True from the fall until the pillars are up: the commander stands still like the room boss.
var _held := false
## Where the held commander turns to face: the room boss. INF when nothing is set.
var hold_face := Vector3.INF


func _ready() -> void:
	_commander = get_parent() as CharacterBody3D
	EventBus.hazard_trial_entered.connect(_on_entered)
	EventBus.hazard_trial_exited.connect(_on_exited)
	EventBus.run_ended.connect(_on_run_ended)


func _exit_tree() -> void:
	_clear()


func is_in_room() -> bool:
	return _in_room


## True while the commander waits in the room for the pillars to rise.
func is_held() -> bool:
	return _in_room and _held


## HazardTrial lets the commander go together with the room boss once the pillars are up.
func set_hold(hold: bool) -> void:
	_held = hold and _in_room


func _on_entered(wave_index: int, _enemy_types: Array) -> void:
	if _in_room:
		return
	_run_state = get_tree().get_first_node_in_group(&"run_state") as RunState
	if _run_state != null:
		# Marks the room for RunState's own checks (no weapon wear, no repair).
		_run_state.hazard_session = {"wave": wave_index}
	_in_room = true
	_held = true
	_cut_actions()
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if enemy is Enemy and not enemy.in_hazard_room:
			enemy.release_commander_aggro()


func _on_exited(_result: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void:
	restore_outside()


## Called by HazardTrial right after it moved the commander back, before the arena boss or the
## fall are settled. Safe to call twice.
func restore_outside() -> void:
	if not _in_room:
		return
	# Room actions must not finish later against enemies outside the room.
	_cut_actions()
	_commander.velocity = Vector3.ZERO
	_commander._knockback_velocity = Vector3.ZERO
	_clear()


func _cut_actions() -> void:
	if _commander.town_supplies != null:
		_commander.town_supplies.cancel_cast()
	_commander._knockback_velocity = Vector3.ZERO
	_commander._knockback_decay = 0.0
	_commander._pull_velocity = Vector3.ZERO
	_commander._pull_decay = 0.0
	if _commander.is_dodging:
		_commander._end_dodge()
	_commander._interrupt_attack()
	_commander._interrupt_skill()


func _on_run_ended(_end_type: StringName, _summary: Dictionary) -> void:
	_clear()


func _clear() -> void:
	if _in_room and is_instance_valid(_run_state):
		_run_state.hazard_session.clear()
	_in_room = false
	_held = false
	hold_face = Vector3.INF
