class_name RunStatsRecorder
extends Node
## Numbers of a run, for balancing. Waves overlap, so a wave's counts are what happened from its
## start to the start of the next one; damage dealt, kills and spawns go to the wave the unit came in.
##
## Per wave: commander_level, xp_gained, gold_earned, gold_spent, card_gold, fortress_taken,
## towers_taken, hero_taken, commander_hp_min, commander_max_hp, hero_damage, tower_damage,
## hero_kills, tower_kills, spawned, stuck_culls, hard_cap_culls, deaths, cards_bought and
## cards_active / cards_passive / cards_stat / cards_tower, swaps, rerolls, potions_bought,
## potions_used, repairs, full_repairs, skill_casts, dodges, top_tower_level, clear_s (game seconds
## from the wave's start to its clear), and on a boss wave boss_alive_s (seconds from the boss's spawn
## to its death) and boss_enraged. Per run: fortress_taken_by and hero_taken_by, the damage taken
## by unit type.
##
## At the end of a run that may write the save, the run goes into LOG_PATH as one JSON line, and
## for a signed-in player it is also queued and sent to the server (BalanceLogUpload). The
## wave bot (tests/wave_bot.gd) keeps the same rows, so a player line and a bot line compare one to
## one in tests/wave_bot_export.py.

const LOG_DIR := "user://balance_logs"
const LOG_PATH := "user://balance_logs/runs.jsonl"
## Seconds between two looks for new towers to count.
const TOWER_SCAN := 1.0

## False keeps the rows in memory only (tests, the wave bot).
var write_log: bool = true
## Sends the runs of a signed-in player; tests swap in one with a fake API.
var upload: BalanceLogUpload = BalanceLogUpload.new()

var _rows: Dictionary = {}  # wave index -> row
var _row: Dictionary = {}  # row of the latest wave that started
var _started_at: Dictionary = {}  # wave index -> game time of its start
var _taken_by: Dictionary = {"fortress_taken_by": {}, "hero_taken_by": {}}
var _gold_seen: int = 0
var _rerolls_seen: int = 0
var _potions_seen: int = 0
var _full_repair_seen: bool = false
var _last_spend: int = 0
var _wallet: int = -1  # gold at the last change, -1 before the first
var _held: Array[StringName] = []  # slotted skills before the latest pick, to tell a swap
var _hooked: Dictionary = {}  # instance id -> true for the health components counted
var _tower_scan_left: float = 0.0
var _boss_wave: int = 0
var _boss_spawned_at: float = -1.0
var _boss_enraged: bool = false
var _running: bool = false


func _ready() -> void:
	add_to_group(&"run_stats_recorder")
	EventBus.run_started.connect(_on_run_started)
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.xp_gained.connect(func(amount: float, _from_commander: bool) -> void: add(&"xp_gained", amount))
	EventBus.commander_died.connect(func() -> void: add(&"deaths", 1))
	EventBus.commander_hp_changed.connect(_on_commander_hp_changed)
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.enemy_spawned.connect(_on_enemy_spawned)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.stuck_event_logged.connect(_on_stuck_logged)
	EventBus.boss_enraged.connect(func() -> void: _boss_enraged = true)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.potion_used.connect(func() -> void: add(&"potions_used", 1))
	EventBus.fortress_repaired.connect(func(_amount: int, _charges: int) -> void: add(&"repairs", 1))
	EventBus.skill_cast.connect(func(_id: StringName, _slot: int, _lv: int, _o: Vector3, _r: float) -> void: add(&"skill_casts", 1))
	EventBus.skill_cooldown_changed.connect(_on_cooldown_changed)
	EventBus.supplies_changed.connect(_on_supplies_changed)


func _physics_process(delta: float) -> void:
	if not _running:
		return
	_count_gold_and_rerolls()
	_watch_full_repair()
	_tower_scan_left -= delta
	if _tower_scan_left <= 0.0:
		_tower_scan_left = TOWER_SCAN
		_hook_health()


## Rows of the waves that started, in wave order.
func get_waves() -> Array[Dictionary]:
	var keys := _rows.keys()
	keys.sort()
	var result: Array[Dictionary] = []
	for wave in keys:
		result.append(_rows[wave])
	return result


## Damage taken by unit type over the run: {"fortress_taken_by": {id: hp}, "hero_taken_by": {...}}.
func get_taken_by() -> Dictionary:
	return _taken_by


## Adds to a count of the latest wave that started.
func add(key: StringName, amount: float) -> void:
	_add_to(_row, key, amount)


func _add_to(row: Dictionary, key: StringName, amount: float) -> void:
	if row.is_empty():
		return
	row[key] = float(row.get(key, 0.0)) + amount


## The row of the wave a unit came in, or the latest one.
func _row_of(wave: int) -> Dictionary:
	return _rows.get(wave, _row)


func _on_run_started() -> void:
	_rows.clear()
	_row = {}
	_started_at.clear()
	_taken_by = {"fortress_taken_by": {}, "hero_taken_by": {}}
	_hooked.clear()
	_boss_spawned_at = -1.0
	_boss_enraged = false
	_last_spend = 0
	var gold_manager := get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
	_wallet = gold_manager.gold if gold_manager != null else -1
	var rs := _run_state()
	_gold_seen = rs.run_gold_earned if rs != null else 0
	_rerolls_seen = rs.skill_state.rerolls_used if rs != null else 0
	_held = _slotted(rs)
	var supplies := _supplies()
	_potions_seen = supplies.potions if supplies != null else 0
	_full_repair_seen = supplies.repair_used if supplies != null else false
	_running = true
	_hook_health()
	# Runs a lost connection kept back go out now.
	if write_log and SaveManager.can_write:
		upload.flush()


func _on_wave_started(index: int, _is_boss: bool) -> void:
	_count_gold_and_rerolls()
	_row = _rows.get(index, {"wave": index})
	_rows[index] = _row
	_started_at[index] = TimeManager.game_time
	var commander := get_tree().get_first_node_in_group(&"commander")
	var health: HealthComponent = commander.get(&"health") if commander != null else null
	if health != null:
		_row["commander_hp_min"] = health.hp
		_row["commander_max_hp"] = health.max_hp


func _on_wave_cleared(index: int) -> void:
	# The boss reward is paid the frame its wave clears: count it before the level is read.
	_count_gold_and_rerolls()
	var row: Dictionary = _rows.get(index, {})
	if row.is_empty():
		return
	if _started_at.has(index):
		row["clear_s"] = snappedf(TimeManager.game_time - float(_started_at[index]), 0.1)
	var tracker := get_tree().get_first_node_in_group(&"xp_tracker")
	if tracker != null:
		row["commander_level"] = int(tracker.get(&"commander_level"))
	var top := 0
	for node in get_tree().get_nodes_in_group(&"tower"):
		var tower := node as Tower
		if tower != null:
			top = maxi(top, tower.level)
	row["top_tower_level"] = top


func _on_commander_hp_changed(hp: int, max_hp: int) -> void:
	if _row.is_empty():
		return
	_row["commander_hp_min"] = mini(int(_row.get("commander_hp_min", hp)), hp)
	_row["commander_max_hp"] = maxi(int(_row.get("commander_max_hp", max_hp)), max_hp)


## Gold the wallet lost since the last change; a card pick right after it pays for the card.
func _on_gold_changed(gold: int) -> void:
	var before := _wallet
	_wallet = gold
	if before < 0 or gold >= before:
		return
	_last_spend = before - gold
	add(&"gold_spent", _last_spend)


func _on_reward_picked(card_id: StringName, slot_kind: StringName, _new_level: int) -> void:
	add(&"cards_bought", 1)
	var kind := "tower" if String(card_id).begins_with("tower_upgrade") else String(slot_kind).to_lower()
	add(StringName("cards_" + kind), 1)
	add(&"card_gold", _last_spend)
	_last_spend = 0
	# A held skill that left its slot was pushed out by this card.
	var now := _slotted(_run_state())
	for id in _held:
		if not now.has(id):
			add(&"swaps", 1)
			break
	_held = now


func _on_enemy_spawned(enemy: Node) -> void:
	var unit := enemy as Enemy
	if unit == null:
		return
	_add_to(_row_of(unit.spawn_wave), &"spawned", 1)
	if unit.health != null and not unit.health.damaged.is_connected(_on_unit_damaged):
		unit.health.damaged.connect(_on_unit_damaged.bind(unit.spawn_wave))
	if unit.is_boss():
		_boss_wave = unit.spawn_wave
		_boss_spawned_at = TimeManager.game_time
		_boss_enraged = false


## Damage dealt to a unit, split between the commander (sword, skills, its burns) and the towers.
func _on_unit_damaged(amount: int, info: DamageInfo, wave: int) -> void:
	if amount <= 0 or info == null or info.damage_type == Enums.DamageType.TRUE:
		return
	if info.is_from_commander():
		_add_to(_row_of(wave), &"hero_damage", amount)
	elif not (is_instance_valid(info.source) and info.source is Enemy):
		_add_to(_row_of(wave), &"tower_damage", amount)


func _on_enemy_died(_id: StringName, wave: int, _gold: int, _xp: float, _mithril: int, _pos: Vector3,
		killer: StringName, _hit: bool, in_hazard: bool) -> void:
	if in_hazard:
		return
	if killer == &"HERO":
		_add_to(_row_of(wave), &"hero_kills", 1)
	elif killer == &"TOWER":
		_add_to(_row_of(wave), &"tower_kills", 1)


## Tier 4 is a stuck unit removed, tier 0 a unit removed by the wave's hard cap.
func _on_stuck_logged(tier: int, _type: StringName, _pos: Vector3, wave: int) -> void:
	if tier == 4:
		_add_to(_row_of(wave), &"stuck_culls", 1)
	elif tier == 0:
		_add_to(_row_of(wave), &"hard_cap_culls", 1)


func _on_cooldown_changed(skill_id: StringName, remaining: float, total: float) -> void:
	# The dodge sends its full cooldown once, when it starts.
	if skill_id == &"dodge" and total > 0.0 and is_equal_approx(remaining, total):
		add(&"dodges", 1)


func _on_supplies_changed(potions: int, _scrolls: int) -> void:
	if potions > _potions_seen:
		add(&"potions_bought", potions - _potions_seen)
	_potions_seen = potions


func _watch_full_repair() -> void:
	var supplies := _supplies()
	if supplies == null:
		return
	if supplies.repair_used and not _full_repair_seen:
		add(&"full_repairs", 1)
	_full_repair_seen = supplies.repair_used


func _on_boss_defeated() -> void:
	var row: Dictionary = _rows.get(_boss_wave, _row)
	if _boss_spawned_at >= 0.0 and not row.is_empty():
		row["boss_alive_s"] = snappedf(TimeManager.game_time - _boss_spawned_at, 0.1)
		row["boss_enraged"] = 1.0 if _boss_enraged else 0.0
	_boss_spawned_at = -1.0


func _on_run_ended(end_type: StringName, summary: Dictionary) -> void:
	_count_gold_and_rerolls()
	_running = false
	if not write_log or not SaveManager.can_write:
		return
	var waves := get_waves()
	var run := {
		"source": "player",
		"version": str(ProjectSettings.get_setting("application/config/version", "")),
		"recorded_at": Time.get_datetime_string_from_system(true),
		"seed": int(summary.get("run_seed", 0)),
		"result": String(end_type),
		"waves_cleared": int(summary.get("waves_cleared", 0)),
		"fortress_taken_by": _taken_by["fortress_taken_by"],
		"hero_taken_by": _taken_by["hero_taken_by"],
		"waves": waves,
	}
	var line := JSON.stringify(run)
	DirAccess.make_dir_recursive_absolute(LOG_DIR)
	var file := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE if FileAccess.file_exists(LOG_PATH) else FileAccess.WRITE)
	if file == null:
		Log.warn("balance", "RunStatsRecorder: cannot write %s" % LOG_PATH)
	else:
		file.seek_end()
		file.store_line(line)
		file.close()
	if upload.queue(run):
		upload.flush()


func _count_gold_and_rerolls() -> void:
	var rs := _run_state()
	if rs == null:
		return
	if rs.run_gold_earned > _gold_seen:
		add(&"gold_earned", rs.run_gold_earned - _gold_seen)
	_gold_seen = rs.run_gold_earned
	var rerolls: int = rs.skill_state.rerolls_used
	if rerolls > _rerolls_seen:
		add(&"rerolls", rerolls - _rerolls_seen)
	_rerolls_seen = rerolls


## Counts the damage taken by the commander, the Fortress and every tower standing; for the
## commander and the Fortress also by unit type over the run.
func _hook_health() -> void:
	for group: StringName in [&"commander", &"fortress", &"tower"]:
		var key: StringName = &"hero_taken" if group == &"commander" else (&"fortress_taken" if group == &"fortress" else &"towers_taken")
		for node in get_tree().get_nodes_in_group(group):
			var health := node.get(&"health") as HealthComponent
			if health == null or _hooked.has(health.get_instance_id()):
				continue
			_hooked[health.get_instance_id()] = true
			health.damaged.connect(_on_structure_damaged.bind(key))


func _on_structure_damaged(amount: int, info: DamageInfo, key: StringName) -> void:
	add(key, amount)
	var by_key := "fortress_taken_by" if key == &"fortress_taken" else ("hero_taken_by" if key == &"hero_taken" else "")
	if by_key == "":
		return
	var unit := info.source as Enemy if info != null else null
	var id := String(unit.data.id) if unit != null and unit.data != null else "other"
	var by: Dictionary = _taken_by[by_key]
	by[id] = int(by.get(id, 0)) + amount


func _slotted(rs: RunState) -> Array[StringName]:
	var result: Array[StringName] = []
	if rs == null:
		return result
	for id in rs.skill_state.active + rs.skill_state.passive:
		if id != &"":
			result.append(id)
	return result


func _supplies() -> TownSupplies:
	var commander := get_tree().get_first_node_in_group(&"commander") if is_inside_tree() else null
	return commander.get(&"town_supplies") as TownSupplies if commander != null else null


func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState if is_inside_tree() else null
