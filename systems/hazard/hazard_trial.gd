class_name HazardTrial
extends Node
## One side-room visit at a time. The event follows the arena wave, while the active visit
## keeps the wave data it entered with. Room units never count toward arena wave progress.

const CLEARED := &"CLEARED"
const LEFT := &"LEFT"
const DIED := &"DIED"

## Why entering is refused.
const REASON_STATE := &"hud.hazard.state"
const REASON_PAUSED := &"hud.hazard.paused"
const REASON_DIALOG := &"hud.hazard.dialog"
const REASON_FRONTLINE := &"hud.hazard.frontline"
const REASON_USED := &"hud.hazard.used"
const REASON_NO_ROOM := &"hud.hazard.no_room"

var wave_manager: WaveManager
var _offered_wave := 0
var _offered_multiplier := 0
var _offered_group: Array[Dictionary] = []
var _reward_mult := 1
var _mithril_rng := RandomNumberGenerator.new()
var _next_fortress_alert := 0.0

var _active := false
var _entry_pending := false
var _wave := 0
var _units: Array[Enemy] = []
var _done: Dictionary = {}  # instance id -> true once the unit is done
var _kills := 0
var _gold := 0
var _mithril := 0
var _xp := 0.0
var _died := false
var _won := false
var _left := false
var _settle_queued := false
var _commander: Node3D
var _commander_return := Transform3D.IDENTITY


func _ready() -> void:
	EventBus.hazard_leave_requested.connect(_on_leave_requested)
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.fortress_hp_changed.connect(_on_fortress_hp_changed)


func request_entry() -> void:
	if _entry_pending or _offered_group.is_empty() or entry_refusal() != &"":
		return
	_entry_pending = true
	var wave := _offered_wave
	var room := _room()
	EventBus.hazard_trial_crossing_started.emit(_find_commander().global_position)
	# The version that reveals the other world needs one frame to capture the arena.
	if room.reveal_arena_during_entry:
		await get_tree().process_frame
	if not _entry_pending:
		return
	_entry_pending = false
	if wave != _offered_wave or not enter():
		EventBus.hazard_trial_crossing_cancelled.emit()


func _exit_tree() -> void:
	_disconnect_commander()


func is_active() -> bool:
	return _active


func reset_offer() -> void:
	_cancel_pending_entry()
	_offered_wave = 0
	_offered_group.clear()
	_next_fortress_alert = 0.0
	EventBus.hazard_trial_offered.emit(0, 0, 0, [])


## Each started wave gets one offer. Updating it never changes an ongoing room visit.
func offer(wave: int) -> void:
	if wave <= 0 or wave == _offered_wave:
		return
	_offered_wave = wave
	var rs := _run_state()
	if rs != null:
		rs.hazard_used = false
	_offered_multiplier = reward_multiplier(wave)
	_offered_group = build_group(wave)
	EventBus.hazard_trial_offered.emit(wave, _offered_multiplier, _offered_group.size(), _group_ids(_offered_group))


func reward_multiplier(wave: int) -> int:
	return _wave_rng(wave, "hazard").randi_range(GameConfig.hazard_mult_min, GameConfig.hazard_mult_max)


func group_size(multiplier: int) -> int:
	var steps := maxi(1, GameConfig.hazard_mult_max - GameConfig.hazard_mult_min)
	var fraction := float(multiplier - GameConfig.hazard_mult_min) / steps
	return roundi(lerpf(GameConfig.hazard_group_min, GameConfig.hazard_group_max, fraction))


func _wave_rng(wave: int, stream: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([wave_manager.run_seed, stream, wave])
	return rng


## Draws from the wave roster, reserving one place for the boss when present.
func build_group(wave: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if wave_manager == null:
		return result
	var counts: Dictionary = {}  # id -> count
	var scenes: Dictionary = {}  # id -> scene
	var order: Array[StringName] = []
	for item in wave_manager.generate_wave_composition(wave, wave_manager.run_seed):
		var id: StringName = item.get("id", &"")
		var scene := item.get("scene") as PackedScene
		if id == &"" or scene == null:
			continue
		if not counts.has(id):
			order.append(id)
			scenes[id] = scene
		counts[id] = int(counts.get(id, 0)) + 1
	var rng := _wave_rng(wave, "hazard")
	var places := group_size(rng.randi_range(GameConfig.hazard_mult_min, GameConfig.hazard_mult_max))
	var boss_scene: PackedScene = wave_manager.get_boss_scene(wave)
	if wave_manager.is_boss_wave(wave) and boss_scene != null:
		result.append({"id": wave_manager.get_boss_id(wave), "scene": boss_scene, "boss": true})
		places -= 1
	if order.is_empty():
		return result
	var picked: Array[StringName] = []
	for id in order:
		if picked.size() >= places:
			break
		picked.append(id)
	var total := 0
	for id in order:
		total += int(counts[id])
	while picked.size() < places:
		var roll := rng.randi_range(1, total)
		for id in order:
			roll -= int(counts[id])
			if roll <= 0:
				picked.append(id)
				break
	for id in picked:
		result.append({"id": id, "scene": scenes[id], "boss": false})
	return result


## Empty when the room can be entered now, otherwise why not.
func entry_refusal() -> StringName:
	if wave_manager == null or _offered_wave == 0 or _active:
		return REASON_STATE
	if TimeManager.is_paused or get_tree().paused or wave_manager.wave_state == Enums.WaveState.BOSS_INTRO:
		return REASON_PAUSED
	if wave_manager.wave_state not in [Enums.WaveState.COMBAT, Enums.WaveState.BOSS_COMBAT]:
		return REASON_STATE
	var rs := _run_state()
	if rs == null or rs.is_run_ended():
		return REASON_STATE
	if rs.hazard_used:
		return REASON_USED
	var commander := _find_commander()
	if commander == null or bool(commander.get(&"is_commander_mode")):
		return REASON_FRONTLINE
	var health := commander.get(&"health") as HealthComponent
	if health == null or not health.is_alive():
		return REASON_STATE
	var mode_switch := commander.get_node_or_null(^"ModeSwitch") as ModeSwitch
	var weapon_swap := commander.get_node_or_null(^"WeaponSwap") as WeaponSwap
	if (mode_switch != null and mode_switch.is_busy()) or (weapon_swap != null and weapon_swap.is_wheel_open()):
		return REASON_DIALOG
	if ScreenManager.has_dialog() or get_tree().has_group(&"frees_cursor"):
		return REASON_DIALOG
	if _room() == null:
		return REASON_NO_ROOM
	return &""


## Enters the room when the rules allow it. False and nothing changes otherwise.
func enter() -> bool:
	if entry_refusal() != &"":
		return false
	if _offered_group.is_empty():
		return false
	var room := _room()
	_wave = _offered_wave
	_reward_mult = _offered_multiplier
	_mithril_rng = _wave_rng(_wave, "hazard_mithril")
	_reset_tally()
	_active = true
	_move_commander_in(room)
	var group := _offered_group.duplicate()
	EventBus.hazard_trial_entered.emit(_wave, _group_ids(group))
	_spawn_group(room, group)
	_send_progress()
	return true


## The leave button. The result is settled at the end of the frame.
func request_leave() -> void:
	if not _active or TimeManager.is_paused or get_tree().paused:
		return
	_left = true
	_queue_settle()


func _on_leave_requested() -> void:
	request_leave()


## Rewards are already in RunState if the run ends during a visit.
func _on_run_ended(_end_type: StringName, _summary: Dictionary) -> void:
	_cancel_pending_entry()
	if not _active:
		return
	_active = false
	_disconnect_commander()
	_clear_units()


func _cancel_pending_entry() -> void:
	if _entry_pending:
		_entry_pending = false
		EventBus.hazard_trial_crossing_cancelled.emit()


func _reset_tally() -> void:
	_units.clear()
	_done.clear()
	_kills = 0
	_gold = 0
	_mithril = 0
	_xp = 0.0
	_died = false
	_won = false
	_left = false
	_settle_queued = false


func _move_commander_in(room: HazardRoom) -> void:
	_commander = _find_commander()
	if _commander == null:
		return
	_commander_return = _commander.global_transform
	var spawn := room.get_commander_spawn()
	if spawn != null:
		_commander.global_position = spawn.global_position
		_commander.reset_physics_interpolation()
	if _commander is CharacterBody3D:
		(_commander as CharacterBody3D).velocity = Vector3.ZERO
	var health := _commander.get(&"health") as HealthComponent
	if health != null and not health.died.is_connected(_on_commander_died):
		health.died.connect(_on_commander_died)


func _move_commander_out() -> void:
	_disconnect_commander()
	if not is_instance_valid(_commander):
		return
	_commander.global_transform = _commander_return
	_commander.reset_physics_interpolation()
	if _commander is CharacterBody3D:
		(_commander as CharacterBody3D).velocity = Vector3.ZERO


func _disconnect_commander() -> void:
	if not is_instance_valid(_commander):
		return
	var health := _commander.get(&"health") as HealthComponent
	if health != null and health.died.is_connected(_on_commander_died):
		health.died.disconnect(_on_commander_died)


## The group at the pads of the room, the boss on the large pad. Same data and wave scale as
## the units of this wave outside. They go straight for the commander.
func _spawn_group(room: HazardRoom, group: Array[Dictionary]) -> void:
	var boss_pad := room.get_boss_spawn()
	# With a boss on the large pad the others share the remaining pads.
	var pads := room.get_enemy_spawns()
	if not group.is_empty() and group[0]["boss"] and pads.size() > 1:
		pads.erase(boss_pad)
	var pad_index := 0
	var hp_factor := 1.0 + GameConfig.hazard_hp_mult_step * (_reward_mult - 1)
	var damage_factor := 1.0 + GameConfig.hazard_damage_mult_step * (_reward_mult - 1)
	for entry in group:
		var unit := (entry["scene"] as PackedScene).instantiate() as Enemy
		if unit == null:
			continue
		var pad: Marker3D = boss_pad
		var row := 0
		if not entry["boss"] and not pads.is_empty():
			pad = pads[pad_index % pads.size()]
			row = floori(float(pad_index) / pads.size())
			pad_index += 1
		unit.in_hazard_room = true
		if &"in_hazard_trial" in unit:
			unit.set(&"in_hazard_trial", true)
		unit.spawn_grace = false
		unit.is_in_spawn_zone = false
		wave_manager.apply_wave_scale_to(unit, _wave, hp_factor, damage_factor)
		add_child(unit)
		if pad != null:
			unit.global_transform = pad.global_transform
			if row > 0 and is_instance_valid(_commander):
				unit.global_position = pad.global_position.move_toward(_commander.global_position, row * room.extra_spawn_spacing)
		unit.change_state(Enums.EnemyState.ADVANCE)
		unit.state_changed.connect(_on_unit_state_changed.bind(unit))
		unit.tree_exiting.connect(_on_unit_gone.bind(unit))
		_units.append(unit)
		EventBus.enemy_spawned.emit(unit)


func _on_unit_state_changed(new_state: Enums.EnemyState, _old: Enums.EnemyState, unit: Enemy) -> void:
	if new_state != Enums.EnemyState.DEAD:
		return
	# A unit that blew itself up is done but was not killed: no gold, no XP, no kill.
	if unit.self_destructed:
		_mark_done(unit, false)
	# A killed Captain pays now but is done only once its blast went off.
	elif unit.blast_pending:
		_count_kill(unit)
		_send_progress()
		unit.blast_done.connect(_mark_done.bind(unit, false), CONNECT_ONE_SHOT)
	else:
		_mark_done(unit, true)


## A unit freed without dying (removed by its own code) is done but is not a kill.
func _on_unit_gone(unit: Enemy) -> void:
	if _active and not unit.is_dead:
		_mark_done(unit, false)


func _count_kill(unit: Enemy) -> void:
	var rs := _run_state()
	if not _active or rs == null or rs.is_run_ended() or wave_manager._check_run_lost() or unit.data == null:
		return
	_kills += 1
	var base_gold := GameConfig.wave_rewards.get_boss_gold(_wave) if unit.is_boss() \
		else GameConfig.wave_rewards.get_kill_gold(unit.data.gold_reward, _wave, false)
	var gold_manager := get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
	if gold_manager != null:
		_gold += gold_manager.add_kill_gold(base_gold * _reward_mult * (1.0 + wave_manager._gold_pct_total()), true)
	var xp := _xp_for(unit)
	var tracker := wave_manager.get_xp_tracker() as XpTracker
	if tracker != null:
		_xp += tracker.add_xp(xp)
	if not unit.is_boss():
		var basic: bool = unit.data.id in [&"grunt", &"archer"]
		var chance := GameConfig.mithril_drop_pct_basic if basic else GameConfig.mithril_drop_pct_other
		if _mithril_rng.randf() < minf(1.0, chance * _reward_mult):
			rs.add_mithril(1)
			_mithril += 1


func _mark_done(unit: Enemy, killed: bool) -> void:
	if not _active:
		return
	var id := unit.get_instance_id()
	if _done.has(id):
		return
	_done[id] = true
	if killed:
		_count_kill(unit)
	_send_progress()
	if _done.size() >= _units.size():
		_won = true
		_queue_settle()


func _xp_for(unit: Enemy) -> float:
	var base := 0
	if unit.data != null and &"xp_value" in unit.data:
		base = int(unit.data.get(&"xp_value"))
	return float(base) * GameConfig.xp_commander_pct * GameConfig.wave_rewards.get_xp_mult(_wave) * _reward_mult


func _on_commander_died() -> void:
	if not _active:
		return
	_died = true
	_queue_settle()


func _queue_settle() -> void:
	if _settle_queued:
		return
	_settle_queued = true
	_settle.call_deferred()


## End of frame: one result, DIED over CLEARED over LEFT.
func _settle() -> void:
	_settle_queued = false
	if not _active:
		return
	var result := LEFT
	if _died:
		result = DIED
	elif _won:
		result = CLEARED
	elif not _left:
		return
	_finish(result)


func _finish(result: StringName) -> void:
	_active = false
	_clear_units()
	var rs := _run_state()
	if rs != null:
		rs.hazard_used = true
	_move_commander_out()
	if is_instance_valid(_commander):
		var state := _commander.get_node_or_null(^"HazardTrialState") as HazardTrialState
		if state != null:
			state.restore_outside()
		# A fall in the room is a fall like any other, paid and revived once the visit is over.
		if result == DIED and _commander.has_method(&"die"):
			_commander.call(&"die")
	EventBus.hazard_trial_exited.emit(result, _kills, _gold, _xp, _mithril)


func _on_fortress_hp_changed(hp: int, _max_hp: int, delta: int) -> void:
	if not _active or delta >= 0 or hp <= 0 or TimeManager.game_time < _next_fortress_alert:
		return
	_next_fortress_alert = TimeManager.game_time + GameConfig.hazard_fortress_alert_cooldown
	EventBus.hazard_fortress_attacked.emit()


func _send_progress() -> void:
	EventBus.hazard_trial_progress.emit(_units.size() - _done.size(), _units.size(), _gold, _xp)


func _clear_units() -> void:
	for unit in _units:
		if is_instance_valid(unit):
			if unit.tree_exiting.is_connected(_on_unit_gone):
				unit.tree_exiting.disconnect(_on_unit_gone)
			unit.queue_free()
	_units.clear()


func _group_ids(group: Array[Dictionary]) -> Array:
	return group.map(func(entry: Dictionary) -> StringName: return entry["id"])


func _find_commander() -> Node3D:
	return get_tree().get_first_node_in_group(&"commander") as Node3D


func _room() -> HazardRoom:
	return get_tree().get_first_node_in_group(&"hazard_room") as HazardRoom


func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState
