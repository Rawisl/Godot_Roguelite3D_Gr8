class_name XpTracker
extends Node

## Tracks Commander XP, leveling and commander-vs-tower XP contributions. A level up gives no reward
## pick: the reward cards are always on the HUD and are paid in gold. pending_picks stays 0 and is
## only kept for the signals that still carry it.

const DEFAULT_STATS: CharacterStats = preload("res://data/config/commander_stats.tres")
## Where the level curve (xp_base, xp_step) comes from.
@export var stats: CharacterStats = DEFAULT_STATS

var commander_level: int = 0
var level_cap: int = MetaUpgrades.get_commander_level_cap()
var xp: float = 0.0
var pending_picks: int = 0

## Cached XP values by enemy/boss id (dynamically populated from EnemyData/BossData)
var _xp_value_cache: Dictionary = {}

## Cumulative XP across the entire run
var total_xp_from_commander: float = 0.0
var total_xp_from_towers: float = 0.0

## Per-wave XP tracking for wave summary
var wave_xp_commander: float = 0.0
var wave_xp_towers: float = 0.0
## Wave of the latest wave_started; picks the XP multiplier row.
var _reward_wave: int = 1


func _init() -> void:
	_seed_xp_cache()


func _ready() -> void:
	add_to_group(&"xp_tracker")
	_sync_run_level_cap()
	EventBus.enemy_spawned.connect(_on_enemy_spawned)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.run_started.connect(_on_run_started)
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.wave_started.connect(_on_wave_started.unbind(1))
	# Emit initial state deferred so HUD gets it
	_emit_xp_changed.call_deferred()


func _exit_tree() -> void:
	if EventBus.enemy_spawned.is_connected(_on_enemy_spawned):
		EventBus.enemy_spawned.disconnect(_on_enemy_spawned)
	if EventBus.enemy_died.is_connected(_on_enemy_died):
		EventBus.enemy_died.disconnect(_on_enemy_died)
	if EventBus.run_started.is_connected(_on_run_started):
		EventBus.run_started.disconnect(_on_run_started)
	if EventBus.reward_picked.is_connected(_on_reward_picked):
		EventBus.reward_picked.disconnect(_on_reward_picked)
	if EventBus.wave_started.is_connected(_on_wave_started.unbind(1)):
		EventBus.wave_started.disconnect(_on_wave_started.unbind(1))


func _seed_xp_cache() -> void:
	# Explicit map of known IDs to ensure no ID collision if a tres has default values
	var default_paths := {
		&"grunt": "res://data/enemies/grunt.tres",
		&"archer": "res://data/enemies/archer.tres",
		&"brute": "res://data/enemies/brute.tres",
		&"bulwark": "res://data/enemies/bulwark.tres",
	}
	for target_id in default_paths:
		var p: String = default_paths[target_id]
		if ResourceLoader.exists(p):
			var res = load(p)
			if res != null and "xp_value" in res:
				_xp_value_cache[target_id] = res.xp_value
	var boss_path := "res://data/bosses/bulwark_boss.tres"
	if ResourceLoader.exists(boss_path):
		var b_res = load(boss_path)
		if b_res != null and "id" in b_res and "xp_value" in b_res:
			_xp_value_cache[b_res.id] = b_res.xp_value


func _on_enemy_spawned(enemy: Node) -> void:
	if enemy != null and "data" in enemy and enemy.data != null:
		var edata = enemy.data
		if "id" in edata and "xp_value" in edata:
			_xp_value_cache[edata.id] = edata.xp_value


func _sync_run_level_cap() -> void:
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	if run_state != null and run_state.commander_level_cap > 0:
		level_cap = run_state.commander_level_cap


func _on_run_started() -> void:
	_sync_run_level_cap()
	reset(false)
	_apply_start_level()
	# Publish after every HUD listener has processed run_started.
	_emit_xp_changed.call_deferred()


## The "start level" meta item: the run begins at that level.
func _apply_start_level() -> void:
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	if run_state == null or run_state.get_start_level() <= 0:
		return
	commander_level = mini(run_state.get_start_level(), level_cap)
	_announce_start_level.call_deferred()


## level_up goes out once so the commander takes its stats. A level up only raises the max HP, and
## the run filled the commander at level 0, so the gained HP is filled here.
func _announce_start_level() -> void:
	EventBus.level_up.emit(commander_level, pending_picks)
	var commander := get_tree().get_first_node_in_group(&"commander")
	var health := commander.get(&"health") as HealthComponent if commander != null else null
	if health != null:
		health.heal_fractional(health.max_hp)


func reset(publish_state: bool = true) -> void:
	commander_level = 0
	xp = 0.0
	pending_picks = 0
	_reward_wave = 1
	total_xp_from_commander = 0.0
	total_xp_from_towers = 0.0
	wave_xp_commander = 0.0
	wave_xp_towers = 0.0
	if publish_state:
		_emit_xp_changed()


func _on_wave_started(wave_index: int) -> void:
	_reward_wave = wave_index
	wave_xp_commander = 0.0
	wave_xp_towers = 0.0


func _on_reward_picked(_card_id: StringName, _slot_kind: StringName, _new_level: int) -> void:
	pending_picks = maxi(0, pending_picks - 1)
	_emit_xp_changed()


func get_xp_value_for_enemy(enemy_type: StringName) -> int:
	if _xp_value_cache.has(enemy_type):
		return int(_xp_value_cache[enemy_type])
	# Dynamic fallback if not yet spawned or cached
	var p := "res://data/enemies/%s.tres" % String(enemy_type)
	if ResourceLoader.exists(p):
		var res = load(p)
		if res != null and "id" in res and "xp_value" in res:
			_xp_value_cache[res.id] = res.xp_value
			return res.xp_value
	return 1


func _on_enemy_died(_enemy_type: StringName, _wave_label: int, _gold: int, xp_reward: float, _mithril: int, _pos: Vector3, killer_source: StringName, hit_by_commander: bool, _in_hazard: bool) -> void:
	# A cull or a self-destruct is no kill and grants no XP.
	if killer_source == &"OTHER":
		return
	_add_xp(xp_reward, true, hit_by_commander)


## XP of one kill: xp_value of the type, times xp_commander_pct when the commander hit the unit
## (xp_tower_only_pct otherwise), times the XP multiplier of the running wave.
func get_kill_xp(enemy_type: StringName, hit_by_commander: bool) -> float:
	var base_xp: int = get_xp_value_for_enemy(enemy_type)
	var mult: float = GameConfig.xp_commander_pct if hit_by_commander else GameConfig.xp_tower_only_pct
	return float(base_xp) * mult * GameConfig.wave_rewards.get_xp_mult(_reward_wave)


func add_xp(amount: float) -> float:
	return _add_xp(amount, false, true)


func _add_xp(amount: float, from_wave: bool, from_commander: bool) -> float:
	if amount <= 0.0 or not is_finite(amount) or commander_level >= level_cap:
		return 0.0
	var remaining := amount
	var to_next := _xp_to_next_level()
	while to_next > 0.0 and remaining >= to_next - xp:
		remaining -= to_next - xp
		xp = 0.0
		commander_level += 1
		_emit_xp_changed()
		EventBus.level_up.emit(commander_level, pending_picks)
		to_next = _xp_to_next_level()
	if commander_level >= level_cap:
		amount -= remaining
	else:
		xp += remaining

	if from_wave:
		if from_commander:
			total_xp_from_commander += amount
			wave_xp_commander += amount
		else:
			total_xp_from_towers += amount
			wave_xp_towers += amount
	EventBus.xp_gained.emit(amount, from_commander)
	_emit_xp_changed()
	return amount


func _xp_to_next_level() -> float:
	if commander_level >= level_cap:
		return 0.0
	var curve := stats if stats != null else DEFAULT_STATS
	return float(curve.get_xp_to_level(commander_level + 1))


func _emit_xp_changed() -> void:
	EventBus.xp_changed.emit(xp, commander_level, _xp_to_next_level(), pending_picks)
