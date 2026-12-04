class_name HazardTrialState
extends Node

const CHAIN_LIGHTNING := preload("res://data/weapons/chain_lightning.tres")

const COMMANDER_FIELDS: Array[StringName] = [
	&"_dodge_cooldown_timer", &"_battle_cry_cd_timer", &"_battle_cry_active_timer",
	&"is_dead",
]

var _commander: CharacterBody3D
var _run_state: RunState
var _in_room := false
var _damage_taken := 0


func _ready() -> void:
	_commander = get_parent() as CharacterBody3D
	EventBus.hazard_trial_entered.connect(_on_entered)
	EventBus.hazard_trial_exited.connect(_on_exited)
	EventBus.run_ended.connect(_on_run_ended)
	_commander.health.damaged.connect(_on_damaged)


func _exit_tree() -> void:
	_clear()


func is_in_room() -> bool:
	return _in_room


## Heals the HP waiting outside the room by a share of its max, leaving the room copy alone.
func heal_outside(share: float) -> void:
	if not _in_room or not is_instance_valid(_run_state) or _run_state.hazard_session.is_empty():
		return
	var saved := _run_state.hazard_session
	if saved["hp"] <= 0.0:
		return
	saved["hp"] = minf(float(saved["max_hp"]), saved["hp"] + floorf(float(saved["max_hp"]) * share))


## Level gains from the running match update the outside snapshot.
func apply_outside_level(level: int) -> void:
	var saved := _run_state.hazard_session
	var outside := StatBlock.new(_commander.stats)
	outside.import_state(saved["stats"])
	_commander.apply_level_modifiers(outside, level)
	var new_max := outside.get_max_hp()
	saved["hp"] = clampf(saved["hp"] + maxi(0, new_max - int(saved["max_hp"])), 0.0, new_max)
	saved["max_hp"] = new_max
	saved["stats"] = outside.export_state()


func _on_damaged(amount: int, _info: DamageInfo) -> void:
	if _in_room:
		_damage_taken += amount


func _on_entered(_wave_index: int, _enemy_types: Array) -> void:
	if _in_room:
		return
	_run_state = get_tree().get_first_node_in_group(&"run_state") as RunState
	if _run_state == null:
		push_warning("HazardTrialState requires a RunState before entering the room")
		return
	var fields := {}
	for field in COMMANDER_FIELDS:
		fields[field] = _commander.get(field)
	_run_state.hazard_session = {
		"hp": _commander.health.get_precise_hp(),
		"max_hp": _commander.health.max_hp,
		"dot_remainder": _commander.health.dot_remainder,
		"stats": _commander.stat_block.export_state(),
		"skills": _commander.skill_runner.export_state(),
		"fields": fields,
		"status": _commander.status.export_state(),
		"mode_cooldown": _commander._mode_switch.cooldown_left,
		"chain_cd": _run_state.chain_cd,
	}
	_damage_taken = 0
	# Reward cards picked in the room are for the commander outside: they wait until leaving.
	_commander.skill_runner.hold_picks = true
	_commander._stat_applier.hold_picks = true
	_in_room = true
	var heal_channel := _commander.get_node_or_null(^"HealChannel") as HealChannel
	if heal_channel != null:
		heal_channel.cancel()
	if _commander.is_dodging:
		_commander._end_dodge()
	_commander._interrupt_attack()
	_commander._interrupt_skill()
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if enemy is Enemy and not enemy.in_hazard_room:
			enemy.release_commander_aggro()


func _on_exited(_result: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void:
	restore_outside()


func restore_outside() -> void:
	if not _in_room:
		return
	if is_instance_valid(_run_state) and not _run_state.hazard_session.is_empty():
		var saved := _run_state.hazard_session
		# Room actions must not finish later against enemies outside the room.
		if _commander.is_dodging:
			_commander._end_dodge()
		_commander._interrupt_attack()
		_commander._interrupt_skill()
		_commander._mode_switch.reset()
		_commander.velocity = Vector3.ZERO
		_commander._knockback_velocity = Vector3.ZERO
		_commander._hit_reaction_timer = 0.0
		_commander._post_action_timer = 0.0
		for field in COMMANDER_FIELDS:
			_commander.set(field, saved["fields"][field])
		_run_state.chain_cd = saved["chain_cd"]
		# Effects taken in the room stay in the room (CMB-16).
		_commander.status.import_state(saved["status"])
		_commander.stat_block.import_state(saved["stats"])
		# The snapshot still holds the modifiers of the weapon taken in; a change made in the room
		# stays, so the one in hand now is applied over them.
		_commander._apply_weapon(_run_state.equipped_weapon)
		_commander.skill_runner.import_state(saved["skills"])
		# Outside HP minus the room penalty, restored before the held picks land, so a max HP card
		# raises the restored maximum instead of being undone by it.
		var penalty := floori(GameConfig.hazard_hp_penalty_pct * _damage_taken)
		var outside_hp := maxf(1.0, float(saved["hp"]) - penalty)
		_commander.health.restore_state(outside_hp, saved["max_hp"], saved["dot_remainder"])
		_commander._stat_applier.hold_picks = false
		_commander.skill_runner.hold_picks = false
		EventBus.skill_cooldown_changed.emit(&"chain_lightning", _run_state.chain_cd, CHAIN_LIGHTNING.get_param(&"chain_cooldown"))
		_commander._mode_switch.cooldown_left = saved["mode_cooldown"]
		EventBus.skill_cooldown_changed.emit(&"dodge", _commander._dodge_cooldown_timer,
			_commander.get_stat(&"dodge_cooldown", 1.5))
		EventBus.skill_cooldown_changed.emit(&"battle_cry", _commander._battle_cry_cd_timer,
			_commander.get_stat(&"skill_cooldown", 12.0))
		EventBus.mode_switch_cooldown_started.emit(_commander._mode_switch.cooldown_left)
		_commander._refresh_aura()
	_clear()


func _on_run_ended(_end_type: StringName, _summary: Dictionary) -> void:
	_clear()


func _clear() -> void:
	if _in_room and is_instance_valid(_commander):
		_commander._stat_applier.hold_picks = false
		_commander.skill_runner.hold_picks = false
	if _in_room:
		if is_instance_valid(_run_state):
			_run_state.hazard_session.clear()
	_in_room = false
	_damage_taken = 0
