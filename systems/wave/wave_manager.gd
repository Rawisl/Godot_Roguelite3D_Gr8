class_name WaveManager
extends Node

## Wave FSM (PREP - COMBAT, or PREP - BOSS_INTRO - BOSS_COMBAT) and Spawner.
## A wave is cleared once none of its units is alive or queued; the wave gold is paid then and the
## next PREP starts right away, until next_wave_requested starts the next wave.
## Supports queue-based spawning, spawn_zone placement, spawn_grace, group scheduling and queue
## throttling. Waves 1 to victory_wave take their units and scale from the WaveScript, the same for
## every run; later waves draw their units from the WaveTable with an RNG of the run seed and scale
## by the ScaleConfig. Every schedule is stretched so the last unit spawns no sooner than the
## wave's spawn duration.
## A scripted boss wave sends the boss its WaveScript boss row names; other boss waves send boss_data.
##
# TODO(kiezroth): add the wave clock (spawn_duration + wave_clock_extra), the opening countdown, early calls during COMBAT, wave_warning and the post-boss PREP timer; pass the clock's remaining time as seconds_left of prep_started
# TODO(kiezroth): once waves can overlap, run the straggler clock per wave label, append each new wave to the spawn queue instead of rebuilding it, and keep current_wave as the latest wave that started
# TODO(kiezroth): when the boss spawns mid-wave, count the pending boss as a queued unit of its wave
# TODO(Ender-Via): when kill gold moves to the last hit, drop the wave gold and prestige buffer paid in _clear_wave
# TODO(Rawisl): when saving moves to wave start and boss death, drop the record_wave_summary call in _finish_wave_clear

signal wave_fsm_state_changed(new_state: Enums.WaveState, old_state: Enums.WaveState)

## The run seed of RunState, so the waves of a run follow its seed. The export is only used
## when there is no RunState (test scenes).
@export var run_seed: int = 0:
	get:
		var rs := _get_run_state()
		return rs.run_seed if rs != null else _fallback_run_seed
	set(value):
		_fallback_run_seed = value
		var rs := _get_run_state()
		if rs != null:
			rs.run_seed = value
var _fallback_run_seed: int = 0
## Every unit type the spawner can send, by EnemyData id. The boss is spawned on its own.
@export var enemy_scenes: Dictionary[StringName, PackedScene] = {
	&"grunt": preload("res://entities/enemy/grunt.tscn"),
	&"archer": preload("res://entities/enemy/archer.tscn"),
	&"brute": preload("res://entities/enemy/brute.tscn"),
	&"sniper": preload("res://entities/enemy/sniper.tscn"),
	&"rider": preload("res://entities/enemy/rider.tscn"),
	&"assassin": preload("res://entities/enemy/assassin.tscn"),
	&"suicide_squad": preload("res://entities/enemy/suicide_squad.tscn"),
	&"captain": preload("res://entities/enemy/captain.tscn"),
	&"knight": preload("res://entities/enemy/knight.tscn"),
	&"undead": preload("res://entities/enemy/undead.tscn"),
}
@export var bulwark_scene: PackedScene = preload("res://entities/enemy/bulwark.tscn")
@export var boss_data: BossData = preload("res://data/bosses/bulwark_boss.tres")
## Scene of every boss a WaveScript boss row can name, by BossData id. A boss wave whose rows name
## none of them sends bulwark_scene with the id of boss_data.
@export var boss_scenes: Dictionary[StringName, PackedScene] = {
	&"bulwark": preload("res://entities/enemy/bulwark.tscn"),
	&"skeletal_centipede": preload("res://entities/enemy/skeletal_centipede.tscn"),
}
@export var scale_config: ScaleConfig = preload("res://data/config/scale_config.tres")
@export var wave_table: WaveTable = preload("res://data/waves/wave_table.tres")
## Units, spawn duration and scale of waves 1 to victory_wave.
@export var wave_script: WaveScript = preload("res://data/waves/wave_script.tres")

const FALLBACK_ENEMY_ID := &"grunt"

@export var spawn_interval: float = 0.6
@export var default_wave_1_count: int = 8
@export var enable_victory_screen: bool = true

var _intro_timer: float = 0.0
var _victory_handled: bool = false
var _waiting_victory_continue: bool = false
var _wave_clear_pending: bool = false

var _fallback_current_wave: int = 1
var current_wave: int:
	get:
		var rs := _get_run_state()
		return rs.wave_index if rs != null else _fallback_current_wave
	set(value):
		_fallback_current_wave = value
		var rs := _get_run_state()
		if rs != null:
			rs.wave_index = value

var wave_state: Enums.WaveState = Enums.WaveState.PREP

var spawn_queue: Array[PackedScene] = []
var _spawn_delays: Array[float] = []
## Wave label of each spawn_queue entry, in the same order.
var _spawn_waves: Array[int] = []
## Main map units this manager spawned that may still be alive.
var _wave_units: Array[Enemy] = []
var _latest_started_wave: int = 0
var _next_wave_available: bool = false
var _next_spawn_delay: float = 0.6

var _fallback_enemies_alive: int = 0
var enemies_alive: int:
	get:
		var rs := _get_run_state()
		return rs.enemies_alive if rs != null else _fallback_enemies_alive
	set(value):
		_fallback_enemies_alive = value
		var rs := _get_run_state()
		if rs != null:
			rs.enemies_alive = value

var total_wave_enemies: int = 0

var _fallback_waves_cleared: int = 0
var waves_cleared: int:
	get:
		var rs := _get_run_state()
		return rs.waves_cleared if rs != null else _fallback_waves_cleared
	set(value):
		_fallback_waves_cleared = value
		var rs := _get_run_state()
		if rs != null:
			rs.waves_cleared = value

var spawn_timer: float = 0.0

var spawn_point: Vector3 = Vector3(14.0, 0.0, 0.0)
var spawn_zone_half_extents: Vector3 = Vector3(6.0, 2.0, 8.0)
var enemy_container: Node3D = null

var _wave_rng: RandomNumberGenerator = null
var _retry_elapsed: float = 0.0
var _last_candidate_pos: Vector3 = Vector3.ZERO

var _fallback_wave_gold_base: float = 0.0
var _wave_gold_base: float:
	get:
		var rs := _get_run_state()
		return rs.wave_gold_base if rs != null else _fallback_wave_gold_base
	set(value):
		_fallback_wave_gold_base = value
		var rs := _get_run_state()
		if rs != null:
			rs.wave_gold_base = value

var _fallback_wave_prestige: int = 0
var _wave_prestige: int:
	get:
		var rs := _get_run_state()
		return rs.wave_prestige_buffer if rs != null else _fallback_wave_prestige
	set(value):
		_fallback_wave_prestige = value
		var rs := _get_run_state()
		if rs != null:
			rs.wave_prestige_buffer = value
var _fallback_prestige_pending: int = 0
var _prestige_pending: int:
	get:
		var rs := _get_run_state()
		return rs.prestige_pending if rs != null else _fallback_prestige_pending
	set(value):
		_fallback_prestige_pending = value
		var rs := _get_run_state()
		if rs != null:
			rs.prestige_pending = value
var _kills_by_type: Dictionary = {}
## Enemy id -> count of the spawn queue built for the coming wave.
var _queue_plan: Dictionary = {}
## EnemyData by id for types the WaveTable does not list.
var _enemy_data_cache: Dictionary = {}

const XP_TRACKER_SCRIPT := preload("res://systems/xp/xp_tracker.gd")
const BOSS_TIMER_SCRIPT := preload("res://systems/wave/boss_timer.gd")

# Clear time tracking
var _combat_timer: float = 0.0
var _clear_time: float = 0.0
var _first_enemy_spawned: bool = false
## Game seconds since the wave's last enemy spawned. Negative while enemies are still queued.
var _since_last_spawn: float = -1.0
var _stragglers_marked: bool = false
var _frenzy_sent: bool = false
var _hard_cap_reached: bool = false
var _is_run_lost: bool = false
var _boss_defeated_this_wave: bool = false
var _boss_enraged_this_wave: bool = false
var _boss_instance: Enemy = null

var _xp_tracker: Node = null
## The Hazard Trial of each PREP: picks the group, runs the room and pays it out.
var hazard_trial: HazardTrial = null
var _boss_timer: Node = null


func _ready() -> void:
	add_to_group(&"wave_manager")
	EventBus.next_wave_requested.connect(_on_next_wave_requested)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.fortress_destroyed.connect(_on_run_lost)
	EventBus.commander_died.connect(_on_run_lost)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.boss_enraged.connect(_on_boss_enraged)
	_setup_xp_tracker()
	_setup_boss_timer()
	_setup_hazard_trial()
	EventBus.victory_continue_requested.connect(_on_victory_continue_requested)
	_setup_container.call_deferred()
	_fallback_waves_cleared = maxi(0, current_wave - 1)
	start_prep()
	# The HUD is not ready yet on the first PREP; tell it again once it is.
	_send_wave_preview.call_deferred()
	_announce_opening_prep.call_deferred()


func _exit_tree() -> void:
	if _waiting_victory_continue:
		TimeManager.release_pause(TimeManager.REASON_VICTORY)
	if EventBus.next_wave_requested.is_connected(_on_next_wave_requested):
		EventBus.next_wave_requested.disconnect(_on_next_wave_requested)
	if EventBus.enemy_died.is_connected(_on_enemy_died):
		EventBus.enemy_died.disconnect(_on_enemy_died)
	if EventBus.fortress_destroyed.is_connected(_on_run_lost):
		EventBus.fortress_destroyed.disconnect(_on_run_lost)
	if EventBus.commander_died.is_connected(_on_run_lost):
		EventBus.commander_died.disconnect(_on_run_lost)
	if EventBus.boss_defeated.is_connected(_on_boss_defeated):
		EventBus.boss_defeated.disconnect(_on_boss_defeated)
	if EventBus.boss_enraged.is_connected(_on_boss_enraged):
		EventBus.boss_enraged.disconnect(_on_boss_enraged)
	if EventBus.victory_continue_requested.is_connected(_on_victory_continue_requested):
		EventBus.victory_continue_requested.disconnect(_on_victory_continue_requested)


func _on_boss_defeated() -> void:
	# A boss in the Hazard Trial room is not the wave's boss: no flag, no number, no clear reward.
	if wave_state == Enums.WaveState.HAZARD_TRIAL:
		return
	if _boss_defeated_this_wave:
		return
	_boss_defeated_this_wave = true
	_boss_instance = null
	# Floating "+xx" only; the wallet gets the same amount when the wave is cleared.
	var shown: int = _boss_gold_amount()
	if shown > 0:
		EventBus.gold_delta.emit(shown)
	var fighting := wave_state == Enums.WaveState.COMBAT or wave_state == Enums.WaveState.BOSS_COMBAT
	if fighting and current_wave == GameConfig.victory_wave and not _victory_handled:
		_end_victory_wave_units()


func _on_boss_enraged() -> void:
	# An Enrage that arrives after the boss died does not cut the reward.
	if _boss_defeated_this_wave:
		return
	_boss_enraged_this_wave = true


## 1.0, or enrage_reward_mult when the boss enraged this wave.
func _boss_reward_mult() -> float:
	return GameConfig.enrage_reward_mult if _boss_enraged_this_wave else 1.0


## Gold bonus percent applied to wave gold and boss gold: the meta shop upgrade of this run.
func _gold_pct_total() -> float:
	var rs := _get_run_state()
	return rs.gold_pct_meta if rs != null else 0.0


## Killing the boss of the victory wave wins the run: every other unit is removed without reward
## and nothing more spawns. The dying boss refuses the cull and ends the wave with its own death.
func _end_victory_wave_units() -> void:
	spawn_queue.clear()
	_spawn_delays.clear()
	_spawn_waves.clear()
	for enemy in _wave_units.duplicate():
		if is_instance_valid(enemy) and not enemy.is_dead:
			enemy.cull(&"VICTORY")


## Boss gold paid when the wave is cleared and shown when the boss dies: table gold, Enrage cut, gold bonus, rounded down once.
func _boss_gold_amount(wave_num: int = -1) -> int:
	var wave: int = current_wave if wave_num < 0 else wave_num
	var boss_gold: float = GameConfig.wave_rewards.get_boss_gold(wave)
	return WaveRewardTable.floor_gold(boss_gold * _boss_reward_mult() * (1.0 + _gold_pct_total()))


## Boss prestige added when the wave is cleared, rounded down after the Enrage cut.
func _boss_prestige_amount() -> int:
	return WaveRewardTable.floor_gold(float(GameConfig.boss_prestige) * _boss_reward_mult())


func _setup_xp_tracker() -> void:
	_xp_tracker = get_tree().get_first_node_in_group(&"xp_tracker")
	if _xp_tracker == null:
		_xp_tracker = XP_TRACKER_SCRIPT.new()
		_xp_tracker.name = "XpTracker"
		add_child(_xp_tracker)


func _setup_hazard_trial() -> void:
	hazard_trial = HazardTrial.new()
	hazard_trial.name = "HazardTrial"
	hazard_trial.wave_manager = self
	add_child(hazard_trial)


func get_xp_tracker() -> Node:
	return _xp_tracker


## PREP to HAZARD_TRIAL for the room. Nothing of the wave is reset: the same PREP goes on after.
func enter_hazard_state() -> void:
	var old_state := wave_state
	wave_state = Enums.WaveState.HAZARD_TRIAL
	wave_fsm_state_changed.emit(wave_state, old_state)
	EventBus.state_changed.emit(&"HAZARD_TRIAL", StringName(Enums.WaveState.keys()[old_state]))


## Back to the same PREP after the room, without anything a new PREP does again (spawn queue,
## per-wave tallies, the room being used, the group offer).
func leave_hazard_state() -> void:
	if wave_state != Enums.WaveState.HAZARD_TRIAL:
		return
	var old_state := wave_state
	wave_state = Enums.WaveState.PREP
	wave_fsm_state_changed.emit(wave_state, old_state)
	EventBus.state_changed.emit(&"PREP", StringName(Enums.WaveState.keys()[old_state]))


func _setup_boss_timer() -> void:
	_boss_timer = get_tree().get_first_node_in_group(&"boss_timer")
	if _boss_timer == null:
		_boss_timer = BOSS_TIMER_SCRIPT.new()
		_boss_timer.name = "BossTimer"
		add_child(_boss_timer)


func _setup_container() -> void:
	if enemy_container == null:
		var gameplay_enemy := get_tree().get_first_node_in_group(&"enemy_container") as Node3D
		if gameplay_enemy != null:
			enemy_container = gameplay_enemy
		else:
			var root := get_tree().current_scene
			if root != null:
				var candidate := root.find_child("Enemy", true, false) as Node3D
				if candidate != null:
					enemy_container = candidate

	var sz := get_tree().get_first_node_in_group(&"spawn_zone") as Area3D
	if sz == null:
		var root := get_tree().current_scene
		if root != null:
			sz = root.find_child("SpawnZone", true, false) as Area3D
	if sz != null:
		spawn_point = sz.global_position
		spawn_point.y = 0.0
		var col := sz.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col != null and col.shape is BoxShape3D:
			var box := col.shape as BoxShape3D
			spawn_zone_half_extents = box.size * 0.5


func get_enemy_scene(enemy_id: StringName) -> PackedScene:
	return enemy_scenes.get(enemy_id) as PackedScene


## The EnemyData of a unit type: from the WaveTable when it lists the type, else from data/enemies.
func get_enemy_data(enemy_id: StringName) -> EnemyData:
	if wave_table != null:
		for g in wave_table.groups:
			if g != null and g.enemy != null and g.enemy.id == enemy_id:
				return g.enemy
	if _enemy_data_cache.has(enemy_id):
		return _enemy_data_cache[enemy_id]
	var path := "res://data/enemies/%s.tres" % enemy_id
	var data: EnemyData = load(path) as EnemyData if ResourceLoader.exists(path) else null
	_enemy_data_cache[enemy_id] = data
	return data


## Waves 1 to victory_wave follow the WaveScript; later waves are generated.
func is_scripted_wave(wave_num: int) -> bool:
	return wave_script != null and wave_num >= 1 and wave_num <= GameConfig.victory_wave


## The wave's spawn duration in game seconds: the WaveScript for scripted waves (the ScaleConfig
## formula with a warning when the script lacks it), the ScaleConfig from victory_wave + 1.
func get_spawn_duration(wave_num: int) -> float:
	if is_scripted_wave(wave_num):
		if wave_script.has_spawn_duration(wave_num):
			return wave_script.get_spawn_duration(wave_num)
		push_warning("WaveScript has no spawn duration for wave %d; using the ScaleConfig formula." % wave_num)
	return _scale_config().get_spawn_duration(wave_num)


## hp, dmg and speed multipliers of a wave as (x, y, z): the WaveScript for scripted waves (the
## ScaleConfig formula with a warning when the script lacks them), the ScaleConfig after.
func get_wave_mults(wave_num: int) -> Vector3:
	if is_scripted_wave(wave_num):
		if wave_script.has_mults(wave_num):
			return Vector3(wave_script.get_hp_mult(wave_num), wave_script.get_dmg_mult(wave_num), wave_script.get_speed_mult(wave_num))
		push_warning("WaveScript has no multipliers for wave %d; using the ScaleConfig formula." % wave_num)
	var cfg := _scale_config()
	return Vector3(cfg.get_hp_mult(wave_num), cfg.get_dmg_mult(wave_num), cfg.get_speed_mult(wave_num))


## Applies the scale of a wave to a unit about to spawn. Immutable while it lives.
func apply_wave_scale_to(enemy: Enemy, wave_num: int) -> void:
	var mults := get_wave_mults(wave_num)
	enemy.apply_wave_scale(mults.x, mults.y, mults.z, wave_num, _scale_config())


func _scale_config() -> ScaleConfig:
	return scale_config if scale_config != null else ScaleConfig.new()


func start_prep() -> void:
	var old_state := wave_state
	wave_state = Enums.WaveState.PREP
	_remove_leftover_units()
	_wave_units.clear()
	_build_spawn_queue_for_wave(current_wave)

	# Reset per-wave tracking
	_wave_gold_base = 0.0
	_wave_prestige = 0
	_kills_by_type.clear()
	_combat_timer = 0.0
	_clear_time = 0.0
	_first_enemy_spawned = false
	_boss_defeated_this_wave = false
	_boss_enraged_this_wave = false
	_boss_instance = null

	var rs := _get_run_state()
	if rs != null:
		rs.hazard_used = false

	wave_fsm_state_changed.emit(wave_state, old_state)
	# Before PREP is announced, so the PREP alerts already know whether a boss is coming.
	_send_wave_preview()
	EventBus.state_changed.emit(&"PREP", StringName(Enums.WaveState.keys()[old_state]))
	_set_next_wave_available(true)
	if hazard_trial != null:
		# Deferred: on the first PREP the HUD gate is not ready yet when the wave manager is.
		hazard_trial.offer.call_deferred(current_wave)


func is_boss_wave(w: int = -1) -> bool:
	var wave_num := current_wave if w < 0 else w
	return (wave_num > 0 and wave_num % GameConfig.boss_wave_interval == 0)


func _on_next_wave_requested() -> void:
	if wave_state != Enums.WaveState.PREP or not _next_wave_available or _waiting_victory_continue:
		return
	if is_boss_wave(current_wave):
		start_boss_intro()
	else:
		start_combat()


func _set_next_wave_available(available: bool) -> void:
	if _next_wave_available == available:
		return
	_next_wave_available = available
	EventBus.next_wave_available_changed.emit(available)


## The PREP that opens a run has no cleared wave to reward. Sent deferred, with the button state
## again, because listeners are not ready yet when the wave manager is.
func _announce_opening_prep() -> void:
	if wave_state != Enums.WaveState.PREP:
		return
	EventBus.next_wave_available_changed.emit(_next_wave_available)
	EventBus.prep_started.emit(waves_cleared, 0, 0.0)


func start_boss_intro() -> void:
	var old_state := wave_state
	wave_state = Enums.WaveState.BOSS_INTRO
	_intro_timer = GameConfig.boss_intro_duration
	TimeManager.set_time_scale(1)
	wave_fsm_state_changed.emit(wave_state, old_state)
	EventBus.state_changed.emit(&"BOSS_INTRO", StringName(Enums.WaveState.keys()[old_state]))
	EventBus.boss_intro_started.emit(get_boss_id(), current_wave)
	_set_next_wave_available(false)


func start_combat() -> void:
	var old_state := wave_state
	var is_boss: bool = is_boss_wave(current_wave)
	wave_state = Enums.WaveState.BOSS_COMBAT if is_boss else Enums.WaveState.COMBAT
	wave_fsm_state_changed.emit(wave_state, old_state)
	EventBus.state_changed.emit(&"BOSS_COMBAT" if is_boss else &"COMBAT", StringName(Enums.WaveState.keys()[old_state]))
	_latest_started_wave = current_wave
	EventBus.wave_started.emit(current_wave, is_boss)
	_set_next_wave_available(false)

	if spawn_queue.is_empty():
		_build_spawn_queue_for_wave(current_wave)
	_sync_spawn_waves(current_wave)
	total_wave_enemies = spawn_queue.size()
	_prune_wave_units()
	enemies_alive = _wave_units.size()
	_retry_elapsed = 0.0
	spawn_timer = 0.0
	_combat_timer = 0.0
	_first_enemy_spawned = false
	_reset_straggler_clock()

	if is_boss:
		_spawn_boss()

	if not _spawn_delays.is_empty():
		_next_spawn_delay = _spawn_delays.pop_front()
	else:
		_next_spawn_delay = wave_table.group_spawn_delay_min if wave_table != null else spawn_interval

	EventBus.enemy_count_changed.emit(enemies_alive, spawn_queue.size(), total_wave_enemies)


## The wave's spawn schedule: one entry per unit ({id, scene, is_ranged, group_index, delay}),
## delay being the game seconds after the previous spawn. Waves 1 to victory_wave take their units
## from the WaveScript and do not depend on the run seed; later waves are drawn with an RNG of the
## run seed and the wave. The boss is not in the list: it spawns on its own at second 0.
func generate_wave_composition(wave_num: int, p_run_seed: int = 0) -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	if is_scripted_wave(wave_num):
		units = _scripted_units(wave_num)
	else:
		units = _generated_units(wave_num, p_run_seed)
	if units.is_empty():
		push_warning("Wave %d has 0 enemies. Forced minimum 1 Grunt." % wave_num)
		var fallback := _unit_entry(FALLBACK_ENEMY_ID)
		if not fallback.is_empty():
			units.append(fallback)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([p_run_seed, wave_num, "schedule"])
	return _schedule_units(units, wave_num, rng)


## {id, scene, is_ranged} of a unit type, or {} when the spawner has no scene for it.
func _unit_entry(enemy_id: StringName) -> Dictionary:
	var scene := get_enemy_scene(enemy_id)
	if scene == null:
		return {}
	var data := get_enemy_data(enemy_id)
	return {"id": enemy_id, "scene": scene, "is_ranged": data != null and data.is_ranged}


## Id of the boss wave w sends (current_wave when w < 0): the WaveScript row of that wave naming a
## boss of boss_scenes on a scripted wave, the id of boss_data otherwise.
func get_boss_id(w: int = -1) -> StringName:
	var wave_num: int = current_wave if w < 0 else w
	if is_scripted_wave(wave_num):
		for entry in wave_script.get_wave(wave_num):
			var id: StringName = entry.get("enemy_type", &"")
			if boss_scenes.has(id):
				return id
	return boss_data.id if boss_data != null else &"bulwark"


## Scene of the boss wave w sends (current_wave when w < 0), bulwark_scene when boss_scenes has none.
func get_boss_scene(w: int = -1) -> PackedScene:
	var scene: PackedScene = boss_scenes.get(get_boss_id(w))
	return scene if scene != null else bulwark_scene


## The units the WaveScript lists for a wave, escorts included and the boss left out. A type the
## spawner cannot send is skipped with an error.
func _scripted_units(wave_num: int) -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	var entries := wave_script.get_wave(wave_num)
	if entries.is_empty():
		push_error("WaveScript has no units for wave %d." % wave_num)
		return units
	for entry in entries:
		var id: StringName = entry.get("enemy_type", &"")
		if boss_scenes.has(id) or id == get_boss_id(wave_num):
			continue
		var unit := _unit_entry(id)
		if unit.is_empty():
			push_error("WaveScript wave %d lists '%s', which the spawner has no scene for." % [wave_num, id])
			continue
		for i in range(int(entry.get("count", 0))):
			units.append(unit)
	return units


## Units of a generated wave: the budget of the ScaleConfig (escort_budget_ratio of it on a boss
## wave), a set of at most wave_max_enemy_types types (the boss counts as one) drawn by weight, the
## intro counts of types new on this wave first, then units drawn by weight within the set.
func _generated_units(wave_num: int, p_run_seed: int) -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	if wave_num <= 0:
		return units
	var table: WaveTable = wave_table if wave_table != null else WaveTable.new()
	var budget: int = _scale_config().get_budget(wave_num)
	var is_boss: bool = is_boss_wave(wave_num)
	if is_boss:
		budget = maxi(1, int(floor(float(budget) * table.escort_budget_ratio)))

	var rng := RandomNumberGenerator.new()
	rng.seed = hash([p_run_seed, wave_num])

	var eligible: Array[WaveGroup] = []
	for g in table.groups:
		if g == null or g.enemy == null or get_enemy_scene(g.enemy.id) == null:
			continue
		if wave_num < g.min_wave:
			continue
		# Waves 1 and 2 only have Grunts.
		if wave_num <= 2 and g.enemy.id != FALLBACK_ENEMY_ID:
			continue
		eligible.append(g)
	if eligible.is_empty():
		return units

	# The type set: types new on this wave first, then drawn by weight without repeats.
	var max_types: int = maxi(1, GameConfig.wave_max_enemy_types - (1 if is_boss else 0))
	var type_set: Array[WaveGroup] = []
	for g in eligible:
		if _is_intro_wave(g, wave_num) and type_set.size() < max_types:
			type_set.append(g)
	var pool: Array[WaveGroup] = []
	for g in eligible:
		if not type_set.has(g):
			pool.append(g)
	while type_set.size() < max_types and not pool.is_empty():
		var picked := _pick_by_weight(pool, rng)
		type_set.append(picked)
		pool.erase(picked)

	var counts: Dictionary = {}  # id -> count
	for g in type_set:
		if not _is_intro_wave(g, wave_num):
			continue
		for i in range(g.intro_count):
			if budget < g.enemy.spawn_cost:
				break
			budget -= g.enemy.spawn_cost
			counts[g.enemy.id] = int(counts.get(g.enemy.id, 0)) + 1
			units.append(_unit_entry(g.enemy.id))

	while true:
		var candidates: Array[WaveGroup] = []
		for g in type_set:
			var id: StringName = g.enemy.id
			# On its intro wave a new type keeps exactly its intro count.
			if _is_intro_wave(g, wave_num):
				continue
			if g.enemy.spawn_cost > budget:
				continue
			if int(counts.get(id, 0)) >= g.get_max_allowed(wave_num):
				continue
			if id == &"archer":
				var projected_ratio: float = float(int(counts.get(id, 0)) + 1) / float(units.size() + 1)
				if projected_ratio > table.archer_max_ratio:
					continue
			candidates.append(g)
		if candidates.is_empty():
			break
		var selected := _pick_by_weight(candidates, rng)
		budget -= selected.enemy.spawn_cost
		counts[selected.enemy.id] = int(counts.get(selected.enemy.id, 0)) + 1
		units.append(_unit_entry(selected.enemy.id))
	return units


func _is_intro_wave(g: WaveGroup, wave_num: int) -> bool:
	return g.intro_count > 0 and g.min_wave == wave_num


func _pick_by_weight(groups: Array[WaveGroup], rng: RandomNumberGenerator) -> WaveGroup:
	var total_weight: float = 0.0
	for g in groups:
		total_weight += maxf(g.weight, 0.0)
	var roll: float = rng.randf_range(0.0, total_weight)
	var accum: float = 0.0
	for g in groups:
		accum += maxf(g.weight, 0.0)
		if roll <= accum:
			return g
	return groups[groups.size() - 1]


## Splits the units into clamp(2 + floor(w/5), 2, 6) groups, melee before ranged in each group,
## 0.4-0.8 s between units and group_pause between groups. When the last unit would spawn before
## the wave's spawn duration, the pauses between groups grow evenly so it spawns right at it; a
## single group moves only its last unit. A longer schedule is kept.
func _schedule_units(units: Array[Dictionary], wave_num: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if units.is_empty():
		return result
	var table: WaveTable = wave_table if wave_table != null else WaveTable.new()
	var group_count: int = clampi(2 + int(floor(float(maxi(wave_num, 0)) / 5.0)), 2, 6)
	group_count = mini(group_count, units.size())

	var groups: Array[Array] = []
	for g in range(group_count):
		groups.append([])
	# One counter for melee then ranged, so no group is left empty (an empty group would take a
	# share of the stretch below and end the schedule early).
	var unit_index := 0
	for unit in units:
		if not unit.is_ranged:
			groups[unit_index % group_count].append(unit)
			unit_index += 1
	for unit in units:
		if unit.is_ranged:
			groups[unit_index % group_count].append(unit)
			unit_index += 1

	var total: float = 0.0
	for g_idx in range(group_count):
		var grp: Array = groups[g_idx]
		for m_idx in range(grp.size()):
			var unit: Dictionary = grp[m_idx]
			var delay: float
			if g_idx == 0 and m_idx == 0:
				delay = 0.0
			elif m_idx == 0:
				delay = table.group_pause
			else:
				delay = rng.randf_range(table.group_spawn_delay_min, table.group_spawn_delay_max)
			total += delay
			result.append({
				"id": unit.id,
				"scene": unit.scene,
				"is_ranged": unit.is_ranged,
				"group_index": g_idx,
				"delay": delay
			})

	var missing: float = get_spawn_duration(wave_num) - total
	if missing > 0.0:
		if group_count > 1:
			var extra: float = missing / float(group_count - 1)
			for i in range(1, result.size()):
				if result[i].group_index != result[i - 1].group_index:
					result[i].delay += extra
		else:
			result[result.size() - 1].delay += missing
	return result


func _build_spawn_queue_for_wave(wave_num: int) -> void:
	spawn_queue.clear()
	_spawn_delays.clear()
	_spawn_waves.clear()

	_wave_rng = RandomNumberGenerator.new()
	_wave_rng.seed = hash([run_seed, wave_num])

	var composition := generate_wave_composition(wave_num, run_seed)
	_queue_plan.clear()
	for item in composition:
		var scene := item.scene as PackedScene
		if scene != null:
			spawn_queue.append(scene)
			_spawn_waves.append(wave_num)
			_spawn_delays.append(float(item.delay))
			var id: StringName = item.get("id", &"")
			_queue_plan[id] = int(_queue_plan.get(id, 0)) + 1


func _send_wave_preview() -> void:
	EventBus.wave_preview_ready.emit(current_wave, get_wave_plan(), is_boss_wave(current_wave), &"")


## What the wave brings, by enemy id: the queue just built, plus the boss on a boss wave. The
## preview shows exactly what will spawn.
func get_wave_plan() -> Dictionary:
	var plan := {}
	if is_boss_wave(current_wave):
		plan[get_boss_id()] = 1
	plan.merge(_queue_plan)
	return plan


func _physics_process(delta: float) -> void:
	match wave_state:
		Enums.WaveState.PREP:
			pass

		Enums.WaveState.BOSS_INTRO:
			_intro_timer -= delta
			if _intro_timer <= 0.0:
				start_combat()

		Enums.WaveState.COMBAT, Enums.WaveState.BOSS_COMBAT:
			if _first_enemy_spawned:
				_combat_timer += delta
			spawn_timer += delta
			if spawn_timer >= _next_spawn_delay and not spawn_queue.is_empty():
				var non_boss_count: int = enemies_alive - (1 if (_boss_instance != null and is_instance_valid(_boss_instance)) else 0)
				if non_boss_count < GameConfig.max_alive:
					_try_spawn_next_enemy()
			_update_straggler_clock(delta)


func _reset_straggler_clock() -> void:
	_since_last_spawn = -1.0
	_stragglers_marked = false
	_frenzy_sent = false
	_hard_cap_reached = false


## Once the last enemy of the wave has spawned: a marker on the stragglers, then FRENZY, then the
## hard cap, which removes every unit left that is not a boss so the wave always ends. The clock
## runs from the last spawn and is not reset when a unit is sent back to the spawn zone.
func _update_straggler_clock(delta: float) -> void:
	if not _first_enemy_spawned or not spawn_queue.is_empty():
		return
	_since_last_spawn = maxf(_since_last_spawn, 0.0) + delta
	if not _stragglers_marked and _since_last_spawn >= GameConfig.straggler_marker_time:
		_stragglers_marked = true
		for enemy in _wave_enemies():
			enemy.mark_straggler()
	if not _frenzy_sent and _since_last_spawn >= GameConfig.frenzy_time:
		_frenzy_sent = true
		for enemy in _wave_enemies():
			enemy.enter_frenzy()
	if not _hard_cap_reached and _since_last_spawn >= GameConfig.wave_hard_cap:
		_hard_cap_reached = true
		for enemy in _wave_enemies():
			enemy.cull(&"HARD_CAP")


## A unit still alive when PREP starts should not exist (the wave ends only with none left). It is
## removed with no reward and no kill and the removal is logged. Hazard Trial units are not the
## wave's.
func _remove_leftover_units() -> void:
	if not is_inside_tree():
		return
	for enemy in _wave_enemies():
		if enemy.in_hazard_room:
			continue
		push_warning("WaveManager: %s still alive at the PREP of wave %d, removed without reward." % [enemy.data.id if enemy.data != null else &"?", current_wave])
		if not enemy.cull(&"PREP_LEFTOVER"):
			enemy.queue_free()


## Living units of the wave, the boss included; each unit decides what applies to it.
func _wave_enemies() -> Array[Enemy]:
	var result: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy != null and is_instance_valid(enemy) and not enemy.is_dead:
			result.append(enemy)
	return result


## A random point in the spawn zone, for a unit sent back to walk the lane again.
func random_spawn_zone_point() -> Vector3:
	var rng: RandomNumberGenerator = _wave_rng if _wave_rng != null else RandomNumberGenerator.new()
	var offset_x: float = rng.randf_range(-spawn_zone_half_extents.x + 0.5, spawn_zone_half_extents.x - 0.5)
	var offset_z: float = rng.randf_range(-spawn_zone_half_extents.z + 0.5, spawn_zone_half_extents.z - 0.5)
	return spawn_point + Vector3(offset_x, 0.0, offset_z)


func _is_position_occupied(pos: Vector3, min_dist: float = 1.0) -> bool:
	if not is_inside_tree():
		return false
	var enemies := get_tree().get_nodes_in_group(&"enemy")
	for e in enemies:
		var e3d := e as Node3D
		if e3d != null and is_instance_valid(e3d) and not e3d.is_queued_for_deletion():
			if "is_dead" in e3d and e3d.is_dead:
				continue
			var diff := e3d.global_position - pos
			diff.y = 0.0
			if diff.length() < min_dist:
				return true
	return false


## Position candidate rolled via RNG in spawn_zone.
## If occupied within overlap radius, retry; after timeout, force spawn at the last attempted position.
func _try_spawn_next_enemy() -> void:
	if spawn_queue.is_empty():
		return

	var rng: RandomNumberGenerator = _wave_rng if _wave_rng != null else RandomNumberGenerator.new()
	var offset_x: float = rng.randf_range(-spawn_zone_half_extents.x + 0.5, spawn_zone_half_extents.x - 0.5)
	var offset_z: float = rng.randf_range(-spawn_zone_half_extents.z + 0.5, spawn_zone_half_extents.z - 0.5)
	var candidate_pos: Vector3 = spawn_point + Vector3(offset_x, 0.0, offset_z)
	_last_candidate_pos = candidate_pos

	var overlap_r: float = wave_table.spawn_overlap_radius if wave_table != null else 1.0
	var retry_delay: float = wave_table.spawn_retry_delay if wave_table != null else 0.2
	var retry_timeout: float = wave_table.spawn_retry_timeout if wave_table != null else 3.0

	if _is_position_occupied(candidate_pos, overlap_r):
		if _retry_elapsed < retry_timeout:
			_retry_elapsed += retry_delay
			# Delay next attempt
			spawn_timer = maxf(0.0, _next_spawn_delay - retry_delay)
			return

	# Position accepted or forced after timeout
	_retry_elapsed = 0.0
	_spawn_enemy_at(candidate_pos)

	# Advance to next enemy's delay
	spawn_timer = 0.0
	if not _spawn_delays.is_empty():
		_next_spawn_delay = _spawn_delays.pop_front()
	else:
		_next_spawn_delay = wave_table.group_spawn_delay_min if wave_table != null else spawn_interval


func _spawn_enemy_at(spawn_pos: Vector3) -> void:
	if spawn_queue.is_empty():
		return

	var scene := spawn_queue.pop_front() as PackedScene
	var label: int = _latest_started_wave
	if not _spawn_waves.is_empty():
		label = _spawn_waves.pop_front()
	if scene == null:
		return

	var enemy := scene.instantiate() as Enemy
	if enemy == null:
		return

	enemy.position = spawn_pos
	enemy.spawn_grace = true
	enemy.is_in_spawn_zone = true

	# Apply wave scale factors at spawn time. Immutable while alive.
	apply_wave_scale_to(enemy, label)

	if enemy_container != null and is_instance_valid(enemy_container):
		enemy_container.add_child(enemy)
	else:
		add_child(enemy)

	_wave_units.append(enemy)
	_first_enemy_spawned = true
	enemies_alive += 1
	EventBus.enemy_spawned.emit(enemy)
	EventBus.enemy_count_changed.emit(enemies_alive, spawn_queue.size(), total_wave_enemies)


## Counts a unit placed on the main map from outside the spawner (a debug summon) as part of the
## running wave, so it holds back the clear and is not removed at the next PREP.
func register_wave_unit(enemy: Enemy) -> void:
	_wave_units.append(enemy)
	enemies_alive += 1
	total_wave_enemies += 1


func _on_enemy_died(enemy_type: StringName, _pos: Vector3, gold_base: float, prestige: int, is_cull: bool, _hit_by_commander: bool = false) -> void:
	if not is_cull:
		var type_key := String(enemy_type)
		_kills_by_type[type_key] = _kills_by_type.get(type_key, 0) + 1
		_wave_gold_base += gold_base
		_wave_prestige += prestige

	_prune_wave_units()
	enemies_alive = _wave_units.size()
	EventBus.enemy_count_changed.emit(enemies_alive, spawn_queue.size(), total_wave_enemies)
	if not _wave_clear_pending:
		_clear_time = _combat_timer
		# A lethal hit in the same frame invalidates the clear and its rewards.
		_wave_clear_pending = true
		_finish_wave_clear.call_deferred()


func _prune_wave_units() -> void:
	for i in range(_wave_units.size() - 1, -1, -1):
		if not is_instance_valid(_wave_units[i]) or _wave_units[i].is_dead:
			_wave_units.remove_at(i)


## Keeps one label per queued unit; entries put into spawn_queue directly get wave_num.
func _sync_spawn_waves(wave_num: int) -> void:
	while _spawn_waves.size() < spawn_queue.size():
		_spawn_waves.append(wave_num)
	_spawn_waves.resize(spawn_queue.size())


## True while a unit of wave_num or of an earlier wave is alive or still queued.
func _has_units_up_to(wave_num: int) -> bool:
	for enemy in _wave_units:
		if enemy.spawn_wave <= wave_num:
			return true
	for label in _spawn_waves:
		if label <= wave_num:
			return true
	return false


func _check_run_lost() -> bool:
	var fort := get_tree().get_first_node_in_group(&"fortress")
	if fort != null and "health" in fort and fort.health != null and fort.health.hp <= 0:
		_is_run_lost = true

	var cmd := get_tree().get_first_node_in_group(&"commander")
	if cmd != null and "health" in cmd and cmd.health != null and cmd.health.hp <= 0:
		_is_run_lost = true
	return _is_run_lost


## Clears the waves in order and, once the map is empty, starts the next PREP.
func _finish_wave_clear() -> void:
	_wave_clear_pending = false
	if _check_run_lost():
		return
	var fighting := wave_state == Enums.WaveState.COMBAT or wave_state == Enums.WaveState.BOSS_COMBAT
	var latest: int = maxi(_latest_started_wave, current_wave) if fighting else _latest_started_wave
	_prune_wave_units()
	_sync_spawn_waves(latest)

	var cleared_before: int = waves_cleared
	for wave_num in range(cleared_before + 1, latest + 1):
		if _has_units_up_to(wave_num):
			break
		_clear_wave(wave_num, latest)
	var cleared: int = waves_cleared
	var any_cleared: bool = cleared > cleared_before
	var map_clean: bool = fighting and _wave_units.is_empty() and spawn_queue.is_empty()

	var prep_gain: int = 0
	if any_cleared and map_clean:
		prep_gain = PrestigeCalc.wave_clear_prestige(cleared)
		_prestige_pending += prep_gain
		EventBus.prestige_pending_changed.emit(_prestige_pending)
	if any_cleared:
		# Save before the PREP is announced; a failed write does not hold the run back.
		var rs := _get_run_state()
		var start_wave: int = rs.start_wave if rs != null else 1
		var start_mult: float = rs.start_mult if rs != null else 1.0
		SaveManager.record_wave_summary(cleared, _prestige_pending, start_wave, start_mult)
	if not map_clean:
		return

	advance_to_next_wave()
	EventBus.prep_started.emit(cleared, prep_gain, 0.0)
	var won: bool = cleared_before < GameConfig.victory_wave and cleared >= GameConfig.victory_wave
	if won and not _victory_handled:
		_announce_victory()


## Pays one cleared wave. The gold and boss flags tallied since the last PREP are paid once.
func _clear_wave(wave_num: int, latest: int) -> void:
	waves_cleared = wave_num
	var boss_killed: bool = _boss_defeated_this_wave and wave_num == latest

	var total_gold_gain: int = WaveRewardTable.floor_gold(_wave_gold_base * (1.0 + _gold_pct_total()))
	if boss_killed:
		total_gold_gain += _boss_gold_amount(wave_num)
	_wave_gold_base = 0.0
	# false: each kill and the boss already showed its "+xx"
	var gold_mgr := get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
	if gold_mgr != null:
		gold_mgr.add(total_gold_gain, false)

	# Boss prestige is paid here, after the run-lost check
	if boss_killed:
		_wave_prestige += _boss_prestige_amount()
	_prestige_pending += _wave_prestige
	_wave_prestige = 0
	EventBus.prestige_pending_changed.emit(_prestige_pending)

	var rs := _get_run_state()
	if rs != null and wave_num == GameConfig.victory_wave:
		rs.victory_reached = true
	if boss_killed:
		_grant_boss_weapon(rs, wave_num)

	EventBus.wave_cleared.emit(wave_num)


## Grants the boss weapon of a wave to the run; &"" when nothing drops.
func _grant_boss_weapon(rs: RunState, wave_num: int) -> StringName:
	if rs == null:
		return &""
	if not GameConfig.weapon_drop_waves.has(wave_num):
		return &""
	var id := WeaponDrop.pick(rs.run_seed, wave_num, rs.owned_weapons, GameConfig.boss_drop_weapons)
	if not rs.grant_weapon(id):
		return &""
	return id


func _announce_victory() -> void:
	_victory_handled = true
	if enable_victory_screen:
		_waiting_victory_continue = true
		TimeManager.request_pause(TimeManager.REASON_VICTORY)
	EventBus.run_victory.emit(GameConfig.victory_wave, GameState.run_snapshot())


func _on_victory_continue_requested() -> void:
	if not _waiting_victory_continue:
		return
	_waiting_victory_continue = false
	TimeManager.release_pause(TimeManager.REASON_VICTORY)


func _spawn_boss() -> void:
	var scene := get_boss_scene()
	if scene == null:
		return
	var boss_inst := scene.instantiate() as Enemy
	if boss_inst == null:
		return

	var boss_sp := get_tree().get_first_node_in_group(&"boss_spawn_point") as Node3D
	if boss_sp == null:
		var root := get_tree().current_scene
		if root != null:
			boss_sp = root.find_child("BossSpawnPoint", true, false) as Node3D
	var boss_pos: Vector3 = boss_sp.global_position if boss_sp != null else spawn_point
	boss_pos.y = 0.0

	boss_inst.position = boss_pos
	boss_inst.spawn_grace = true
	boss_inst.is_in_spawn_zone = true

	apply_wave_scale_to(boss_inst, current_wave)

	if enemy_container != null and is_instance_valid(enemy_container):
		enemy_container.add_child(boss_inst)
	else:
		add_child(boss_inst)

	_boss_instance = boss_inst
	_wave_units.append(boss_inst)
	_first_enemy_spawned = true
	enemies_alive += 1
	total_wave_enemies += 1
	EventBus.enemy_spawned.emit(boss_inst)
	EventBus.boss_spawned.emit()


func _on_run_lost() -> void:
	_is_run_lost = true


func advance_to_next_wave() -> void:
	current_wave += 1
	start_prep()


func _get_run_state() -> RunState:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(&"run_state") as RunState
