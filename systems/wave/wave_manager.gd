class_name WaveManager
extends Node

## Wave FSM (PREP - COMBAT, and on a boss wave COMBAT - BOSS_INTRO - BOSS_COMBAT) and Spawner.
## The waves follow each other on a clock: an opening countdown, then each normal wave gives itself
## its spawn duration plus GameConfig.wave_clock_extra before the next one spawns, even with units
## left, so waves can overlap. next_wave_requested calls the next wave early. A boss wave has no
## clock. A wave is cleared once none of its units or an earlier wave's is alive or queued; a PREP
## starts only when the map is empty, with a timer of its own after a boss wave.
## Supports queue-based spawning, spawn_zone placement, spawn_grace, group scheduling and queue
## throttling. Waves 1 to victory_wave take their units and scale from the WaveScript, the same for
## every run; later waves draw their units from the WaveTable with an RNG of the run seed and scale
## by the ScaleConfig. Every schedule is stretched so the last unit spawns no sooner than the
## wave's spawn duration.
## A boss wave sends up to GameConfig.boss_escort_count units in small groups for as long as its boss lives, never
## more than boss_escort_max_alive at once. The boss comes out behind the intro with the first group, now and then
## a kill brings a unit out beside it, and what is left of the wave vanishes when it dies.
## Which waves bring a boss, and which one, is drawn for each run (BossSchedule).
## From curse_min_wave a normal wave may draw one curse card, which its spawned units carry.
##
# TODO(Ender-Via): when kill gold moves to the last hit, drop the wave gold and prestige buffer paid in _clear_wave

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
## Units spawned this run, so each one gets its own seeded RNG for the 70/30 hero rolls.
var _spawn_serial: int = 0
## Wave cycle: game seconds since the cycle's first flag, whether a cycle runs, units spawned per
## wave label, and the flag already called early (0 = none).
var cycle_elapsed: float = 0.0
var _cycle_active: bool = false
var _flag_spawned: Dictionary[int, int] = {}
var _early_called_for: int = 0
## Latest wave whose PREP reward (prestige and heals) was paid, by a clean map or a flag called early.
var _prep_reward_wave: int = 0
## Cycle background stream (see _tick_cycle_stream).
var _stream_timer: float = 0.0
var _stream_pool: Dictionary = {}
## Flag spawn orders (1-based, per wave) that come out elite, by wave. Filled as a wave is queued.
var _elite_slots: Dictionary[int, Array] = {}
## Share of the kill rewards a flag unit of a wave pays (gold, XP, prestige, Mithril chance), by wave.
var _reward_scales: Dictionary[int, Vector4] = {}
var _stream_sent: Dictionary[int, int] = {}
## Units in the composition of a flag, by wave, so the stream does not build the wave again each tick.
var _flag_unit_counts: Dictionary[int, int] = {}
## The boss waves of the run and what they were worked out from (get_boss_schedule).
var _schedule: Dictionary[int, StringName] = {}
var _schedule_key: Array = []
var _stream_rng: RandomNumberGenerator = null
## The arena's units and bosses, for a map that sets no scenes of its own. main.tscn names this script, so they load with
## the arena; anything else that asks for them gets them read on the spot.
const ARENA_UNITS := "res://levels/arena/arena_units.gd"
@export var arena_units: GDScript:
	get:
		if arena_units == null:
			arena_units = load(ARENA_UNITS)
		return arena_units
## Every unit type the spawner can send, by EnemyData id. The boss is spawned on its own. Empty: those of arena_units.
@export var enemy_scenes: Dictionary[StringName, PackedScene] = {}:
	get:
		if enemy_scenes.is_empty():
			enemy_scenes = arena_units.UNITS.duplicate()
		return enemy_scenes
@export var bulwark_scene: PackedScene:
	get:
		if bulwark_scene == null:
			bulwark_scene = arena_units.BOSSES[&"bulwark"]
		return bulwark_scene
@export var boss_data: BossData = preload("res://data/bosses/bulwark_boss.tres")
## Scene of every boss a WaveScript boss row can name, by BossData id. A boss wave whose rows name
## none of them sends bulwark_scene with the id of boss_data.
@export var boss_scenes: Dictionary[StringName, PackedScene] = {}:
	get:
		if boss_scenes.is_empty():
			boss_scenes = arena_units.BOSSES.duplicate()
		return boss_scenes
## The hidden boss that comes after the last wave's victory (WAVE ???). Not in boss_scenes, so no
## WaveScript row sends it; an endless boss wave can roll it (is_hidden_boss_wave). An empty
## hidden_boss_id keeps the old flow: the last wave's victory screen is the real one and PREP follows.
@export var hidden_boss_id: StringName = &"necromancer"
@export var hidden_boss_scene: PackedScene:
	get:
		if hidden_boss_scene == null and hidden_boss_id == &"necromancer":
			hidden_boss_scene = arena_units.HIDDEN_BOSS
		return hidden_boss_scene
## Game seconds of the screen glitch between the fake victory and the hidden boss's intro.
@export var hidden_glitch_time: float = 1.5
@export var scale_config: ScaleConfig = preload("res://data/config/scale_config.tres")
@export var wave_table: WaveTable = preload("res://data/waves/wave_table.tres")
## Units, spawn duration and scale of waves 1 to victory_wave.
var practice_combat := false
var hazard_practice_spawn := Vector3.INF
@export var wave_script: WaveScript = preload("res://data/waves/wave_script.tres")
## Curse cards a wave can draw, each equally likely.
@export var curse_cards: Array[WaveModifierData] = [
	preload("res://data/waves/curse_swift.tres"),
	preload("res://data/waves/curse_armored.tres"),
]

const FALLBACK_ENEMY_ID := &"grunt"
## The boss of the beginner run.
const GUIDED_BOSS := &"gatebreaker"
## Metres round a portal its units appear in.
const PORTAL_SPREAD := 1.4
## Real seconds the last boss is seen to fall where no film follows it.
const LAST_FALL_SECONDS := 2.8

@export var spawn_interval: float = 0.6
@export var default_wave_1_count: int = 8
@export var enable_victory_screen: bool = true
## The film of the win before its panel (WinningOutro). The game scene turns it on; it shows only with
## the victory screen, and in the modes that have one (GameModeData.has_win_film).
@export var enable_winning_outro: bool = false
## Off: no wave starts on a timer and the next wave button only shows in PREP.
@export var wave_clock_enabled: bool = true

## The beginner run (BeginnerRun) shapes its waves with these; a normal run leaves them alone.
## Waves up to this one have no clock: the guide starts the next one once the map is clean.
var guided_last_wave: int = 0
## Boss waves set by hand, wave -> entry, in place of the ones the seed draws (tests, debug scenes).
var fixed_bosses: Dictionary[int, StringName] = {}
## Boss wave the guide fixes: its boss is GUIDED_BOSS, with its HP multiplied by guided_boss_hp_mult. 0 for none.
var guided_boss_wave: int = 0
var guided_boss_hp_mult: float = 1.0
## Stops the clock and refuses the next wave button; start_guided_wave still starts the wave.
var clock_held: bool = false
## Keep the call button usable while the tutorial waits for a deliberate early start.
var wait_for_early_call := false

## What wave_timer counts down to the next wave; NONE during a boss wave.
enum Clock { NONE, OPENING, WAVE, POST_BOSS }
## Steps of the hidden boss fight after the last wave's victory: the fake victory screen, the glitch,
## the fight, and done (the real victory has been announced).
enum HiddenWave { NONE, FAKE_VICTORY, GLITCH, FIGHT, DONE }
var hidden_wave: HiddenWave = HiddenWave.NONE
var _hidden_glitch_left: float = 0.0

## Slack for the float error of summed frame times.
const TIME_EPSILON := 0.0001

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

## The queued units. spawn_queue, _spawn_delays, _spawn_waves and _spawn_group_starts run in parallel:
## only _append_wave_to_queue adds to them, _clear_spawn_queue empties them and _pop_spawn_entry takes the
## front unit, so the four stay in step. Tests may fill spawn_queue alone; the others then fall back.
var spawn_queue: Array[PackedScene] = []
## Delay before each queued unit. The front one is taken when its unit comes up, one ahead of the pop.
var _spawn_delays: Array[float] = []
## Wave label of each spawn_queue entry, in the same order.
var _spawn_waves: Array[int] = []
## True for each spawn_queue entry that opens a spawn group, in the same order. A group comes out of
## one spawn zone, drawn when its first unit spawns; an entry without a flag opens its own group.
var _spawn_group_starts: Array[bool] = []
## Spawn zone of the group coming out now, and the wave it was drawn for.
var _group_zone: Area3D = null
var _group_zone_wave: int = -1
## Zones of a wave no group has come out of yet, by wave.
var _unopened_zones: Dictionary[int, Array] = {}
## The portal that group comes out of instead, null for the zone.
var _group_portal: Node3D = null
## Number of the spawn group the last queued unit came out with, 1 for the first of its wave.
var spawn_group: int = 0
var _spawn_group_wave: int = -1
## Main map units this manager spawned that may still be alive.
var _wave_units: Array[Enemy] = []
var _latest_started_wave: int = 0
var _next_wave_available: bool = false
var _next_spawn_delay: float = 0.6
## True while _next_spawn_delay is already counting for the head of the queue.
var _spawn_delay_armed: bool = false

var _clock: Clock = Clock.NONE
## Game seconds left on the running clock.
var wave_timer: float = 0.0
## Game seconds since the latest normal wave started.
var wave_elapsed: float = 0.0
## Last second wave_warning was sent for.
var _warned_second: int = 0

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
## Every spawn zone of the level, sorted by name so the lane draw is stable, and the main
## one (group spawn_zone_main, else the first). Empty without a level: spawn_point is used.
var _spawn_zones: Array[Area3D] = []
var _main_zone: Area3D = null
## The wave whose lane was last announced on wave_lane_chosen.
var _lane_sent_for: int = -1
## Wave -> the zone names said on wave_lane_chosen, until the wave has spawned its last unit.
var _lanes_said: Dictionary[int, Array] = {}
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
## EnemyData by id for types the WaveTable does not list.
var _enemy_data_cache: Dictionary = {}

const XP_TRACKER_SCRIPT := preload("res://systems/xp/xp_tracker.gd")
const BOSS_TIMER_SCRIPT := preload("res://systems/wave/boss_timer.gd")

# Clear time tracking
var _combat_timer: float = 0.0
var _first_enemy_spawned: bool = false
## Wave label -> {age, marked, frenzy, capped}; age is the game seconds since that wave's last spawn.
var _stragglers: Dictionary = {}
var _is_run_lost: bool = false
var _boss_defeated_this_wave: bool = false
## The boss died and its reward waits for the end of the frame, after a same-frame loss.
var _boss_reward_pending: bool = false
var _boss_enraged_this_wave: bool = false
var _boss_instance: Enemy = null
## Every kind of boss that fell in this run, however it fell: scene path -> {scene, look (the wave the last one of it
## came with, which sets its looks)}.
var _beaten_bosses: Dictionary[String, Dictionary] = {}
## Every kind of unit that was killed in this run, each once (keys of enemy_scenes).
var _beaten_kinds: Array[StringName] = []
var _boss_reward_position := Vector3.INF
## Where the last boss fell, INF before any did.
var boss_fell_at := Vector3.INF
## Boss wave whose boss has not come out yet, 0 when none. It counts as a queued unit of that wave.
var _boss_pending_wave: int = 0
## Units of the boss wave that must spawn before its boss, and how many have.
var _boss_escorts_needed: int = 0
var _boss_escorts_spawned: int = 0

var _xp_tracker: Node = null
## Side room that runs alongside the arena.
var hazard_trial: HazardTrial = null
var _boss_timer: Node = null


func _ready() -> void:
	add_to_group(&"wave_manager")
	EventBus.next_wave_requested.connect(_on_next_wave_requested)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.fortress_destroyed.connect(_on_run_lost)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.boss_enraged.connect(_on_boss_enraged)
	_setup_xp_tracker()
	_setup_boss_timer()
	_setup_hazard_trial()
	_setup_chest_drops()
	EventBus.victory_continue_requested.connect(_on_victory_continue_requested)
	EventBus.hidden_victory_closed.connect(_on_hidden_victory_closed)
	EventBus.boss_summon_requested.connect(_on_boss_summon_requested)
	TimeManager.boss_intro_finished.connect(_on_boss_intro_finished)
	_setup_container.call_deferred()
	_fallback_waves_cleared = maxi(0, current_wave - 1)
	if CoopMode.is_client():
		return
	start_prep()
	# The HUD is not ready yet on the first PREP; tell it again once it is.
	_send_wave_preview.call_deferred()
	_announce_opening_prep.call_deferred()


func _exit_tree() -> void:
	if wave_state == Enums.WaveState.BOSS_INTRO:
		TimeManager.cancel_boss_intro()
	if TimeManager.boss_intro_finished.is_connected(_on_boss_intro_finished):
		TimeManager.boss_intro_finished.disconnect(_on_boss_intro_finished)
	if EventBus.next_wave_requested.is_connected(_on_next_wave_requested):
		EventBus.next_wave_requested.disconnect(_on_next_wave_requested)
	if EventBus.enemy_died.is_connected(_on_enemy_died):
		EventBus.enemy_died.disconnect(_on_enemy_died)
	if EventBus.fortress_destroyed.is_connected(_on_run_lost):
		EventBus.fortress_destroyed.disconnect(_on_run_lost)
	if EventBus.boss_defeated.is_connected(_on_boss_defeated):
		EventBus.boss_defeated.disconnect(_on_boss_defeated)
	if EventBus.boss_enraged.is_connected(_on_boss_enraged):
		EventBus.boss_enraged.disconnect(_on_boss_enraged)
	if EventBus.victory_continue_requested.is_connected(_on_victory_continue_requested):
		EventBus.victory_continue_requested.disconnect(_on_victory_continue_requested)
	if EventBus.hidden_victory_closed.is_connected(_on_hidden_victory_closed):
		EventBus.hidden_victory_closed.disconnect(_on_hidden_victory_closed)
	if EventBus.boss_summon_requested.is_connected(_on_boss_summon_requested):
		EventBus.boss_summon_requested.disconnect(_on_boss_summon_requested)


func _on_boss_defeated() -> void:
	if _boss_defeated_this_wave:
		return
	_boss_defeated_this_wave = true
	_boss_reward_position = _boss_instance.global_position if is_instance_valid(_boss_instance) else Vector3.INF
	boss_fell_at = _boss_reward_position
	if is_instance_valid(_boss_instance) and _boss_instance.can_change_sides() and not _boss_instance.scene_file_path.is_empty():
		_beaten_bosses[_boss_instance.scene_file_path] = {"scene": load(_boss_instance.scene_file_path), "look": _boss_instance.spawn_wave}
	_boss_instance = null
	# Pay at the end of the frame: a Fortress or commander that falls in the same frame
	# cancels it, whichever signal arrives first.
	_boss_reward_pending = true
	_settle_boss_reward.call_deferred()
	var fighting := wave_state == Enums.WaveState.COMBAT or wave_state == Enums.WaveState.BOSS_COMBAT
	if fighting and is_boss_wave(current_wave):
		_end_boss_wave_units()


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


## The death of a boss ends its wave: nothing more spawns and every other unit on the map vanishes without
## reward. The dying boss refuses the cull and clears the wave with its own death.
func _end_boss_wave_units() -> void:
	_clear_spawn_queue()
	for enemy in _wave_units.duplicate():
		if is_instance_valid(enemy) and not enemy.is_dead:
			enemy.go_with_boss()


## Boss reward paid the frame the boss dies: boss gold in full whoever
## killed it, boss prestige, boss_mithril_drop. The Enrage cut touches gold and prestige, not
## Mithril. A loss in the same frame wins over it: nothing is paid.
## Pays a boss reward still waiting, unless the run is lost. Runs once per boss death.
func _settle_boss_reward() -> void:
	if not _boss_reward_pending:
		return
	_boss_reward_pending = false
	_pay_boss_reward()
	_boss_reward_position = Vector3.INF


func _pay_boss_reward() -> void:
	if _check_run_lost():
		return
	var gold: int = _boss_gold_amount()
	var gold_mgr := get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
	if gold_mgr != null:
		gold_mgr.add(gold, false)
		if gold > 0 and _boss_reward_position.is_finite():
			EventBus.kill_gold_paid.emit(gold, _boss_reward_position)
	if gold > 0:
		EventBus.gold_delta.emit(gold)
	_prestige_pending += _boss_prestige_amount()
	EventBus.prestige_pending_changed.emit(_prestige_pending)
	# A closed game settles the run with the boss prestige included.
	_record_run_progress()
	var rs := _get_run_state()
	if rs != null:
		var drop: int = _mode().boss_mithril_drop
		rs.add_mithril(drop if drop >= 0 else GameConfig.boss_mithril_drop)
	var chests := _mode().chests_of_hidden_boss() if _hidden_boss_out() else _mode().boss_chests(current_wave)
	if chests > 0 and _boss_reward_position.is_finite():
		EventBus.boss_chests_dropped.emit(_boss_reward_position, _mode().boss_chest_id, chests)
	EventBus.boss_reward_paid.emit(current_wave)


## Boss gold: table gold, Enrage cut, gold bonus, rounded down once.
func _boss_gold_amount(wave_num: int = -1) -> int:
	var wave: int = current_wave if wave_num < 0 else wave_num
	var boss_gold: float = GameConfig.wave_rewards.get_boss_gold(wave)
	if _shares_wave_rewards(wave):
		boss_gold = _wave_worth(wave).x * GameConfig.wave_rewards.get_gold_mult(wave) * GameConfig.boss_gold_share * GameConfig.boss_reward_share
	return WaveRewardTable.floor_gold(boss_gold * _boss_reward_mult() * (1.0 + _gold_pct_total()) * _mode().gold_mult)


## Boss prestige added when the boss dies, rounded down after the Enrage cut.
func _boss_prestige_amount() -> int:
	return WaveRewardTable.floor_gold(float(GameConfig.boss_prestige) * _boss_reward_mult())


func _setup_xp_tracker() -> void:
	_xp_tracker = get_tree().get_first_node_in_group(&"xp_tracker")
	if _xp_tracker == null:
		_xp_tracker = XP_TRACKER_SCRIPT.new()
		_xp_tracker.name = "XpTracker"
		add_child(_xp_tracker)


func _setup_chest_drops() -> void:
	var drops := ChestDropManager.new()
	drops.name = "ChestDropManager"
	add_child(drops)
	var swords := SwordDropManager.new()
	swords.name = "SwordDropManager"
	add_child(swords)


func _setup_hazard_trial() -> void:
	hazard_trial = HazardTrial.new()
	hazard_trial.name = "HazardTrial"
	hazard_trial.wave_manager = self
	add_child(hazard_trial)


func get_xp_tracker() -> Node:
	return _xp_tracker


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

	_collect_spawn_zones()
	var sz := _main_zone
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


func _collect_spawn_zones() -> void:
	_spawn_zones.clear()
	_unopened_zones.clear()
	_main_zone = null
	for node in get_tree().get_nodes_in_group(&"spawn_zone"):
		var zone := node as Area3D
		if zone != null:
			_spawn_zones.append(zone)
	_spawn_zones.sort_custom(func(a: Area3D, b: Area3D) -> bool: return String(a.name) < String(b.name))
	for zone in _spawn_zones:
		if zone.is_in_group(&"spawn_zone_main"):
			_main_zone = zone
			break
	if _main_zone == null and not _spawn_zones.is_empty():
		_main_zone = _spawn_zones[0]


## The spawn zone a wave uses: the main one for waves 1 to GameConfig.lane_main_only_waves, boss
## waves and a level with one zone; otherwise one zone drawn by an RNG seeded from run_seed and
## the wave, so the same run_seed gives the same lanes.
func get_wave_zone(wave_num: int) -> Area3D:
	var cluster := _cluster_zones(wave_num)
	if not cluster.is_empty():
		return cluster[0]
	var zones: Array[Area3D] = []
	for zone in _spawn_zones:
		if is_instance_valid(zone):
			zones.append(zone)
	if zones.size() <= 1 or wave_num <= GameConfig.lane_main_only_waves or is_boss_wave(wave_num):
		return _main_zone if is_instance_valid(_main_zone) else (zones[0] if not zones.is_empty() else null)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "lane", wave_num])
	return zones[rng.randi_range(0, zones.size() - 1)]


## Every spawn zone a wave uses, drawn from run_seed and the wave: as many as ScaleConfig.wave_lanes says, or at
## least endless_min_lanes past victory_wave, where a boss wave keeps one. A boss wave always has the main zone,
## which its boss comes out of. A wave with one zone uses get_wave_zone.
func get_wave_zones(wave_num: int) -> Array[Area3D]:
	var cluster := _cluster_zones(wave_num)
	if not cluster.is_empty():
		return cluster
	var zones: Array[Area3D] = []
	for zone in _spawn_zones:
		if is_instance_valid(zone):
			zones.append(zone)
	var cfg := _scale_config()
	var endless: bool = wave_num > GameConfig.victory_wave
	var lanes := Vector2i(cfg.endless_min_lanes, zones.size()) if endless else cfg.get_lane_range(wave_num)
	if endless and is_boss_wave(wave_num):
		lanes = Vector2i.ONE
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "lanes", wave_num])
	var low: int = clampi(lanes.x, 1, maxi(1, zones.size()))
	var count: int = rng.randi_range(low, clampi(lanes.y, low, maxi(1, zones.size())))
	if count <= 1:
		var single: Array[Area3D] = []
		var zone := get_wave_zone(wave_num)
		if zone != null:
			single.append(zone)
		return single
	for i in range(zones.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var swap := zones[i]
		zones[i] = zones[j]
		zones[j] = swap
	if is_boss_wave(wave_num) and zones.has(_main_zone):
		zones.erase(_main_zone)
		zones.push_front(_main_zone)
	zones.resize(count)
	return zones


## The zones the mode sends this wave through: the neighbours its block of waves drew
## (GameModeData.lane_clusters), or one of them alone. Drawn from run_seed. Empty in a mode without clusters.
func _cluster_zones(wave_num: int) -> Array[Area3D]:
	var names := _block_lanes(wave_num)
	var rng := RandomNumberGenerator.new()
	var mode := _mode()
	# One lane for the whole block, so waves that run into each other share it.
	var is_early := wave_num <= mode.single_lane_last_wave
	rng.seed = hash([run_seed, "lone_lane", _block_of(wave_num) if is_early else wave_num])
	if names.size() > 1 and (is_early or rng.randf() < mode.single_lane_chance):
		names = PackedStringArray([names[rng.randi_range(0, names.size() - 1)]])
	var zones: Array[Area3D] = []
	for lane in names:
		for zone in _spawn_zones:
			if is_instance_valid(zone) and String(zone.name) == lane:
				zones.append(zone)
	return zones


## The lanes open to every wave of the block wave_num lies in; each block draws others than the one before.
func _block_lanes(wave_num: int) -> PackedStringArray:
	var mode := _mode()
	var count := mode.lane_clusters.size()
	if count == 0:
		return PackedStringArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "cluster"])
	var drawn := rng.randi_range(0, count - 1)
	for i in _block_of(wave_num):
		drawn = (drawn + rng.randi_range(mini(1, count - 1), count - 1)) % count
	return mode.lane_clusters[drawn]


func _block_of(wave_num: int) -> int:
	return maxi(0, wave_num - 1) / maxi(1, _mode().lane_block_waves)


## The zone the boss of a wave comes out of: the middle one of the wave's cluster, or either of two;
## the main zone in a mode without clusters and for the hidden boss.
func get_boss_zone(wave_num: int) -> Area3D:
	var cluster := _cluster_zones(wave_num)
	if cluster.is_empty() or (_hidden_boss_out() and wave_num == GameConfig.victory_wave):
		return _main_zone
	if cluster.size() % 2 == 1:
		return cluster[cluster.size() / 2]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "boss_lane", wave_num])
	return cluster[cluster.size() / 2 - rng.randi_range(0, 1)]


## The zone of the wave a spawn point lies in, get_wave_zone when it lies in none of them.
func _wave_zone_at(wave_num: int, point: Vector3) -> Area3D:
	for zone in get_wave_zones(wave_num):
		if is_in_zone(zone, point):
			return zone
	return get_wave_zone(wave_num)


## Name of the wave's spawn zone, as sent on wave_lane_chosen; empty without zones.
func get_wave_lane(wave_num: int) -> StringName:
	var zone := get_wave_zone(wave_num)
	return StringName(zone.name) if zone != null else &""


## Announces the lane of `wave_num` once, so the map lights the warning of the next wave.
func _announce_lane(wave_num: int) -> void:
	if wave_num == _lane_sent_for or _spawn_zones.is_empty():
		return
	_lane_sent_for = wave_num
	for zone in get_wave_zones(wave_num):
		_say_lane(wave_num, StringName(zone.name))


func _say_lane(wave_num: int, lane: StringName) -> void:
	var said: Array = _lanes_said.get_or_add(wave_num, [])
	if not said.has(lane):
		said.append(lane)
	EventBus.wave_lane_chosen.emit(wave_num, lane)


## [wave, zone name] of every lane said for a wave that still has units to send. A co-op server tells it in the state of
## the run, so a player who comes in late sees the same warnings.
func get_lit_lanes() -> Array:
	var lit := []
	for wave_num: int in _lanes_said.keys():
		if wave_num <= _latest_started_wave and not has_queued_units(wave_num):
			_lanes_said.erase(wave_num)
			continue
		for lane: StringName in _lanes_said[wave_num]:
			lit.append([wave_num, lane])
	return lit


## The lane curve of a zone: its "lane" metadata, else the curve that starts nearest to it.
func get_zone_lane_curve(zone: Area3D) -> Path3D:
	if zone == null:
		return null
	if zone.has_meta(&"lane"):
		var path := zone.get_node_or_null(zone.get_meta(&"lane")) as Path3D
		if path != null:
			return path
	var best: Path3D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group(&"lane_curve"):
		var path := node as Path3D
		if path == null or path.curve == null or path.curve.point_count < 2:
			continue
		var start := path.to_global(path.curve.get_point_position(0))
		var d := Vector2(start.x - zone.global_position.x, start.z - zone.global_position.z).length()
		if d < best_d:
			best_d = d
			best = path
	return best


## Half extents of a zone's box on the ground plane; the default size without a box.
func _zone_half_extents(zone: Area3D) -> Vector3:
	if zone != null:
		var col := zone.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col != null and col.shape is BoxShape3D:
			return (col.shape as BoxShape3D).size * 0.5
	return spawn_zone_half_extents


## A random point inside the spawn zone of `wave_num`, rolled on the wave RNG.
func _random_point_in_wave_zone(wave_num: int) -> Vector3:
	return _random_point_in_zone(_pick_wave_zone(wave_num))


## One of the wave's spawn zones, drawn on the wave RNG when it has more than one. Each of them is taken once before
## any comes again, so a wave comes out of every lane it lit.
func _pick_wave_zone(wave_num: int) -> Area3D:
	var rng: RandomNumberGenerator = _wave_rng if _wave_rng != null else RandomNumberGenerator.new()
	var zones := get_wave_zones(wave_num)
	if zones.size() <= 1:
		return get_wave_zone(wave_num)
	if not _unopened_zones.has(wave_num):
		_unopened_zones[wave_num] = zones.duplicate()
	var unopened: Array = _unopened_zones[wave_num].filter(func(zone: Variant) -> bool: return zones.has(zone))
	if unopened.is_empty():
		return zones[rng.randi_range(0, zones.size() - 1)]
	var picked: Area3D = unopened.pop_at(rng.randi_range(0, unopened.size() - 1))
	_unopened_zones[wave_num] = unopened
	return picked


## A random point inside `zone`, rolled on the wave RNG; around spawn_point without a zone.
func _random_point_in_zone(zone: Area3D) -> Vector3:
	var rng: RandomNumberGenerator = _wave_rng if _wave_rng != null else RandomNumberGenerator.new()
	var centre := spawn_point
	var half := spawn_zone_half_extents
	if zone != null:
		centre = zone.global_position
		centre.y = 0.0
		half = _zone_half_extents(zone)
	var offset_x: float = rng.randf_range(-half.x + 0.5, half.x - 0.5)
	var offset_z: float = rng.randf_range(-half.z + 0.5, half.z - 0.5)
	return centre + Vector3(offset_x, 0.0, offset_z)


## True when `point` is inside the box of `zone` on the ground plane.
static func is_in_zone(zone: Area3D, point: Vector3) -> bool:
	if zone == null:
		return false
	var col := zone.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null or not (col.shape is BoxShape3D):
		return false
	var local := col.global_transform.affine_inverse() * point
	var half := (col.shape as BoxShape3D).size * 0.5
	return absf(local.x) <= half.x and absf(local.z) <= half.z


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
	return _scale_config().get_spawn_duration(wave_num + _scale_config().endless_wave_offset)


## hp, dmg and speed multipliers of a wave as (x, y, z): the WaveScript for scripted waves (the
## ScaleConfig formula with a warning when the script lacks them), the ScaleConfig after.
func get_wave_mults(wave_num: int) -> Vector3:
	if is_scripted_wave(wave_num):
		if wave_script.has_mults(wave_num):
			return Vector3(wave_script.get_hp_mult(wave_num), wave_script.get_dmg_mult(wave_num), wave_script.get_speed_mult(wave_num))
		push_warning("WaveScript has no multipliers for wave %d; using the ScaleConfig formula." % wave_num)
	var cfg := _scale_config()
	var last: int = GameConfig.victory_wave
	if wave_script != null and wave_num > last and wave_script.has_mults(last):
		# Endless waves climb from the last scripted wave every wave.
		var past: int = wave_num - last
		return Vector3(cfg.get_endless_hp_mult(wave_script.get_hp_mult(last), past),
				cfg.get_endless_dmg_mult(wave_script.get_dmg_mult(last), past),
				cfg.get_speed_mult(wave_num + cfg.endless_wave_offset))
	return Vector3(cfg.get_hp_mult(wave_num), cfg.get_dmg_mult(wave_num), cfg.get_speed_mult(wave_num))


## Applies the scale of a wave and of the game mode to a unit about to spawn. Immutable while it lives.
func apply_wave_scale_to(enemy: Enemy, wave_num: int, hp_factor: float = 1.0, damage_factor: float = 1.0) -> void:
	var mults := get_wave_mults(wave_num)
	var mode := _mode()
	mults.x *= hp_factor * mode.enemy_hp_mult
	if not enemy.data is BossData and wave_num >= 1 and wave_num <= mode.unit_hp_by_wave.size():
		mults.x *= mode.unit_hp_by_wave[wave_num - 1]
	mults.y *= damage_factor
	if enemy.data != null and mode.limits_speed():
		enemy.mode_speed_limit = mode.speed_limit(enemy.data.id, get_enemy_data(FALLBACK_ENEMY_ID).move_speed)
	enemy.apply_wave_scale(mults.x, mults.y, mults.z, wave_num, _scale_config())


func _scale_config() -> ScaleConfig:
	return scale_config if scale_config != null else ScaleConfig.new()


## PREP before wave current_wave, with the opening countdown: the start of a run, and the jump of a
## debug tool or a test to another wave.
func start_prep() -> void:
	var old_state := wave_state
	wave_state = Enums.WaveState.PREP
	_latest_started_wave = current_wave - 1
	_remove_leftover_units()
	_wave_units.clear()
	_build_spawn_queue_for_wave(current_wave)

	# Reset per-wave tracking
	_wave_gold_base = 0.0
	_wave_prestige = 0
	_combat_timer = 0.0
	_first_enemy_spawned = false
	_boss_defeated_this_wave = false
	_boss_enraged_this_wave = false
	_boss_instance = null
	_set_pending_boss(0)
	_reset_straggler_clock()
	wave_elapsed = 0.0
	_cycle_active = false
	cycle_elapsed = 0.0
	_flag_spawned.clear()
	_elite_slots.clear()
	_reward_scales.clear()
	_early_called_for = 0
	_prep_reward_wave = current_wave - 1
	_stream_timer = 0.0
	_stream_pool.clear()
	_stream_sent.clear()
	_flag_unit_counts.clear()
	_set_clock(Clock.OPENING, GameConfig.opening_countdown)

	if hazard_trial != null:
		hazard_trial.reset()
	var rs := _get_run_state()
	if rs != null:
		rs.hazard_used = false

	wave_fsm_state_changed.emit(wave_state, old_state)
	# Before PREP is announced, so the PREP alerts already know whether a boss is coming.
	_send_wave_preview()
	EventBus.state_changed.emit(&"PREP", StringName(Enums.WaveState.keys()[old_state]))
	_refresh_next_wave_available()


## The PREP a clean map earns between two waves. The wave clock keeps running; after a boss wave,
## which has none, the post-boss timer starts.
func _enter_prep(cleared: int, prep_gain: int) -> void:
	var old_state := wave_state
	wave_state = Enums.WaveState.PREP
	_latest_started_wave = maxi(_latest_started_wave, cleared)
	_boss_defeated_this_wave = false
	_boss_enraged_this_wave = false
	_boss_instance = null
	if is_boss_wave(cleared):
		_set_clock(Clock.POST_BOSS, GameConfig.post_boss_prep)

	wave_fsm_state_changed.emit(wave_state, old_state)
	_send_wave_preview()
	EventBus.state_changed.emit(&"PREP", StringName(Enums.WaveState.keys()[old_state]))
	_refresh_next_wave_available()
	EventBus.prep_started.emit(cleared, prep_gain, _clock_seconds_left())


func is_boss_wave(w: int = -1) -> bool:
	var wave_num := current_wave if w < 0 else w
	if practice_combat:
		return wave_num == 3
	if wave_num > GameConfig.victory_wave:
		return BossSchedule.is_endless_boss_wave(wave_num)
	return get_boss_schedule().has(wave_num)


## The curse card of a wave, or null. It depends only on the run seed and the wave number, so it
## is fixed before the wave spawns and stays the same after a load. Its own RNG stream leaves the
## spawn positions and compositions untouched. Boss waves never draw one. The chance climbs on
## every normal wave that drew none (get_curse_chance). A game mode can open them earlier at a flat chance.
func get_wave_curse(wave_num: int) -> WaveModifierData:
	var mode := _mode()
	var first: int = mode.curse_min_wave if mode.curse_min_wave > 0 else GameConfig.curse_min_wave
	if wave_num < first or is_boss_wave(wave_num) or curse_cards.is_empty():
		return null
	var rng := _curse_rng(wave_num)
	if rng.randf() >= get_curse_chance(wave_num):
		return null
	return curse_cards[rng.randi_range(0, curse_cards.size() - 1)]


## Chance of a curse card on a wave: curse_chance on the first normal wave from curse_min_wave and
## after a wave that drew one; each normal wave that drew none adds a step drawn from its own RNG,
## up to curse_chance_max. Worked out again from the run seed, so nothing needs saving.
func get_curse_chance(wave_num: int) -> float:
	var flat := _mode().curse_flat_chance
	if flat >= 0.0:
		return flat
	var chance: float = GameConfig.curse_chance
	for w in range(GameConfig.curse_min_wave, wave_num):
		if is_boss_wave(w):
			continue
		var rng := _curse_rng(w)
		if rng.randf() < chance:
			chance = GameConfig.curse_chance
		else:
			var step := rng.randf_range(GameConfig.curse_chance_step_min, GameConfig.curse_chance_step_max)
			chance = minf(GameConfig.curse_chance_max, chance + step)
	return chance


func _curse_rng(wave_num: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, wave_num, "curse"])
	return rng


## Id of the curse card of a wave, &"" when it has none.
func get_wave_curse_id(wave_num: int) -> StringName:
	var curse := get_wave_curse(wave_num)
	return curse.id if curse != null else &""


func _on_next_wave_requested() -> void:
	if CoopMode.is_client():
		CoopMode.ask(CoopProtocol.Ask.NEXT_WAVE)
		return
	var rs := _get_run_state()
	if rs != null and rs.is_training:
		return
	if wave_state != Enums.WaveState.PREP and wave_state != Enums.WaveState.COMBAT:
		return
	if not _next_wave_available or _waiting_victory_continue:
		return
	_start_next_wave()


## The wave after the latest one that started, or current_wave while it has not started yet.
func _upcoming_wave() -> int:
	return current_wave + 1 if current_wave <= _latest_started_wave else current_wave


func _start_next_wave() -> void:
	current_wave = _upcoming_wave()
	start_combat()


## The guide starts the upcoming wave, a held clock or not.
func start_guided_wave() -> void:
	if wave_state == Enums.WaveState.PREP:
		_start_next_wave()


## Gives the PREP now running this many game seconds.
func restart_prep_clock(seconds: float) -> void:
	if wave_state != Enums.WaveState.PREP:
		return
	_set_clock(Clock.POST_BOSS, seconds)
	_refresh_next_wave_available()


func _is_guided_wave(wave_num: int) -> bool:
	return guided_last_wave > 0 and wave_num <= guided_last_wave


## Queues a wave behind what is still waiting and restarts the clock. False when it already started.
func _mark_wave_started(wave_num: int) -> bool:
	if wave_num <= _latest_started_wave:
		return false
	_latest_started_wave = wave_num
	_sync_spawn_waves(wave_num)
	if not _spawn_waves.has(wave_num):
		_append_wave_to_queue(wave_num)
	_boss_defeated_this_wave = false
	_boss_enraged_this_wave = false
	_boss_instance = null
	_set_pending_boss(wave_num if is_boss_wave(wave_num) else 0)
	wave_elapsed = 0.0
	if is_boss_wave(wave_num) or _is_guided_wave(wave_num):
		_cycle_active = false
		_set_clock(Clock.NONE, 0.0)
	elif uses_wave_cycle():
		_set_clock(Clock.WAVE, _cycle_time_to_next(wave_num))
	else:
		_set_clock(Clock.WAVE, get_spawn_duration(wave_num) + GameConfig.wave_clock_extra)
	_record_run_progress()
	return true


## Writes the run flag of a run that a closed game would have to settle: when a wave starts to
## spawn and when its boss dies. A failed write does not hold the run back.
func _record_run_progress() -> void:
	var rs := _get_run_state()
	if rs != null and (rs.is_tutorial or rs.is_training):
		return
	var start_wave: int = rs.start_wave if rs != null else 1
	var start_mult: float = rs.start_mult if rs != null else 1.0
	SaveManager.record_run_progress(waves_cleared, _prestige_pending, start_wave, start_mult, _mode().id)


func _set_clock(clock: Clock, seconds: float) -> void:
	_clock = clock
	wave_timer = seconds
	_warned_second = ceili(GameConfig.wave_warning_window) + 1


func _clock_seconds_left() -> float:
	return wave_timer if wave_clock_enabled and _clock != Clock.NONE and not clock_held else 0.0


## Advances the wave clock by game seconds. It stands during the boss intro and the victory screen, and the opening countdown also waits for the tutorial.
func _tick_clock(delta: float) -> void:
	if not wave_clock_enabled or _is_run_lost or _waiting_victory_continue:
		return
	if wave_state == Enums.WaveState.BOSS_INTRO:
		return
	var held: bool = clock_held or wait_for_early_call or _clock == Clock.NONE or (_clock == Clock.OPENING and _is_tutorial_locked())
	if not held:
		if _clock == Clock.WAVE:
			wave_elapsed += delta
			if _cycle_active:
				cycle_elapsed += delta
		wave_timer = maxf(wave_timer - delta, 0.0)
		_check_cycle_early_advance()
		_send_wave_warning()
		if wave_timer <= TIME_EPSILON:
			_start_next_wave()
			return
	_refresh_next_wave_available()


## Once for each whole second left inside the warning window.
func _send_wave_warning() -> void:
	var seconds: int = ceili(wave_timer - TIME_EPSILON)
	if seconds < 1 or seconds >= _warned_second:
		return
	if seconds > ceili(GameConfig.wave_warning_window):
		return
	_warned_second = seconds
	EventBus.wave_warning.emit(_upcoming_wave(), seconds)


func _is_tutorial_locked() -> bool:
	for node in get_tree().get_nodes_in_group(&"tutorial"):
		if node.has_method(&"is_wave_locked") and node.is_wave_locked():
			return true
	return false


func _can_call_next_wave() -> bool:
	if _waiting_victory_continue or clock_held or is_hidden_wave_active():
		return false
	if not wave_clock_enabled:
		return wave_state == Enums.WaveState.PREP
	if wave_state == Enums.WaveState.BOSS_INTRO:
		return false
	match _clock:
		Clock.OPENING, Clock.POST_BOSS:
			return wave_state == Enums.WaveState.PREP
		Clock.WAVE:
			if uses_wave_cycle():
				# In a cycle the button only skips the warning of a flag or boss called early.
				return is_flag_called_early()
			return wave_elapsed >= GameConfig.next_wave_min_age - TIME_EPSILON
	return false


## True from the moment the latest flag is called early (_call_left of its units are left) until the
## next flag or the boss starts.
func is_flag_called_early() -> bool:
	return uses_wave_cycle() and _clock == Clock.WAVE and _early_called_for != 0 		and _early_called_for == _latest_started_wave


## True when normal waves run on the 5-minute cycle instead of their own clocks.
func uses_wave_cycle() -> bool:
	return GameConfig.wave_cycle_enabled and wave_clock_enabled \
			and not _is_guided_wave(_latest_started_wave)


## Flag of wave_num in its cycle: 0 for the first normal wave after a boss, counting up to the next boss.
func cycle_flag(wave_num: int) -> int:
	var flag := 0
	while wave_num - flag > 1 and not is_boss_wave(wave_num - flag - 1):
		flag += 1
	return flag


## Game seconds from the start of the cycle of normal wave wave_num to the wave after it.
func _cycle_time_after(wave_num: int) -> float:
	var step := GameConfig.cycle_boss_seconds if is_boss_wave(wave_num + 1) else GameConfig.cycle_flag_seconds
	return cycle_flag(wave_num) * GameConfig.cycle_flag_seconds + step


## Starts the cycle clock at the flag's time when this flag opens a cycle (or a run joins one
## midway), and returns the game seconds until the next flag or the boss.
func _cycle_time_to_next(wave_num: int) -> float:
	var flag := cycle_flag(wave_num)
	if flag == 0 or not _cycle_active:
		_cycle_active = true
		cycle_elapsed = flag * GameConfig.cycle_flag_seconds
	var next_time := _cycle_time_after(wave_num)
	# Capped, so the seconds saved by early clears do not pile onto the next flag.
	var wait: float = minf(next_time - cycle_elapsed, GameConfig.cycle_max_flag_wait)
	return maxf(wait, GameConfig.cycle_early_warning)


## Flag units of wave_num alive on the main map (the background stream is not counted).
func _alive_of_wave(wave_num: int) -> int:
	var n := 0
	for e in _wave_units:
		if is_instance_valid(e) and not e.is_dead and e.spawn_wave == wave_num and not e.has_meta(&"cycle_stream"):
			n += 1
	return n


## True once wave_num has spawned all its flag units and at most _call_left of them are left, the ones a unit still holds
## (Enemy.units_held) counted. Before a boss, none of them may be one that walks past the commander: with everyone
## busy at the boss it would have the Fortress to itself.
func _is_flag_cleared(wave_num: int) -> bool:
	if has_queued_units(wave_num):
		return false
	var total: int = _flag_spawned.get(wave_num, 0)
	if total <= 0:
		return false
	if is_boss_wave(wave_num + 1) and _has_runner_left(wave_num):
		return false
	return _alive_of_wave(wave_num) + _held_of_wave(wave_num) <= _call_left(total)


## Units of that wave that are still to come out of another one.
func _held_of_wave(wave_num: int) -> int:
	var held := 0
	for e in _wave_units:
		if is_instance_valid(e) and not e.is_dead and e.spawn_wave == wave_num:
			held += e.units_held()
	return held


## Whether a unit of that wave that walks past the commander (EnemyData.ignores_hero) is alive.
func _has_runner_left(wave_num: int) -> bool:
	for e in _wave_units:
		if is_instance_valid(e) and not e.is_dead and e.spawn_wave == wave_num and e.data != null and e.data.ignores_hero:
			return true
	return false


## Units left of a flag of `total` that call the next one: the mode's own number or GameConfig.cycle_call_left. Never more
## than half, so a small flag is not called before it has fought.
func _call_left(total: int) -> int:
	var own: int = _mode().cycle_call_left
	return mini(own if own >= 0 else GameConfig.cycle_call_left, floori(total * 0.5))


## Calls the next flag (or the boss) early once the latest flag has spawned all its units and
## only _call_left of them are alive. The rest walk on into the next flag. Before the boss, the game
## seconds still left until the boss time pay the early clear bonus.
func _check_cycle_early_advance() -> void:
	if not uses_wave_cycle() or _clock != Clock.WAVE or not _cycle_active:
		return
	var w := _latest_started_wave
	if w <= 0 or is_boss_wave(w) or _early_called_for == w:
		return
	if not _is_flag_cleared(w):
		return
	var boss_next := is_boss_wave(w + 1)
	var warning: float = GameConfig.cycle_boss_warning if boss_next else GameConfig.cycle_early_warning
	if wave_timer <= warning:
		return
	_early_called_for = w
	_pay_flag_prep_reward(w)
	if boss_next:
		_pay_cycle_bonus(wave_timer - warning, w + 1)
	_set_clock(Clock.WAVE, warning)
	_refresh_next_wave_available()


## A flag called early never leaves a clean map, so it pays the PREP reward itself: the prestige
## of the flag and the heals of the commander and the towers. Once per wave.
func _pay_flag_prep_reward(w: int) -> void:
	if w <= _prep_reward_wave or _check_run_lost():
		return
	_prep_reward_wave = w
	var gain: int = PrestigeCalc.wave_clear_prestige(w)
	_prestige_pending += gain
	EventBus.prestige_pending_changed.emit(_prestige_pending)
	EventBus.cycle_flag_reward.emit(w, gain)
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.flag_cleared",
			{"wave": cycle_flag(w) + 1, "prestige": gain})


## Early clear bonus: gold and Mithril for the seconds left before the boss time.
func _pay_cycle_bonus(seconds_left: float, boss_wave: int) -> void:
	if seconds_left <= 0.0 or _check_run_lost():
		return
	var cycle_no: int = BossSchedule.order_of(boss_wave, get_boss_schedule())
	var gold: int = mini(GameConfig.cycle_bonus_gold_cap,
			floori(GameConfig.cycle_bonus_gold_per_sec * float(cycle_no) * seconds_left))
	gold = WaveRewardTable.floor_gold(float(gold) * _mode().gold_mult)
	var mithril: int = mini(GameConfig.cycle_bonus_mithril_cap,
			floori(GameConfig.cycle_bonus_mithril_per_min * seconds_left / 60.0))
	var gold_mgr := get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
	if gold_mgr != null and gold > 0:
		gold_mgr.add(gold, false)
		EventBus.gold_delta.emit(gold)
	var rs := _get_run_state()
	if rs != null and mithril > 0:
		rs.add_mithril(mithril)
	CoopMode.tell(["bonus", gold, mithril])
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.cycle_bonus",
			{"gold": gold, "mithril": mithril, "seconds": floori(seconds_left)})


func _refresh_next_wave_available() -> void:
	_set_next_wave_available(_can_call_next_wave())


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
	EventBus.prep_started.emit(waves_cleared, 0, _clock_seconds_left())


## Puts the boss marker in the zone this wave's boss comes out of, before the camera looks there.
## Only in a mode with clusters: elsewhere the level places it.
func _place_boss_marker() -> void:
	if _mode().lane_clusters.is_empty():
		return
	var marker := get_tree().get_first_node_in_group(&"boss_spawn_point") as Node3D
	var zone := get_boss_zone(current_wave)
	if marker != null and zone != null:
		marker.global_position = zone.global_position * Vector3(1.0, 0.0, 1.0)


## Freezes the battle to present the boss of the running wave.
func start_boss_intro() -> void:
	_place_boss_marker()
	var old_state := wave_state
	wave_state = Enums.WaveState.BOSS_INTRO
	# Before the state is announced, so every listener already sees the frozen battle.
	TimeManager.begin_boss_intro()
	if wave_state != old_state:
		wave_fsm_state_changed.emit(wave_state, old_state)
		EventBus.state_changed.emit(&"BOSS_INTRO", StringName(Enums.WaveState.keys()[old_state]))
	EventBus.boss_intro_started.emit(get_boss_id(), current_wave)
	_refresh_next_wave_available()


func _on_boss_intro_finished() -> void:
	if wave_state == Enums.WaveState.BOSS_INTRO:
		_end_boss_intro()


## The fight goes on with the boss on the map; the wave itself started long before.
func _end_boss_intro() -> void:
	var old_state := wave_state
	wave_state = Enums.WaveState.BOSS_COMBAT
	wave_fsm_state_changed.emit(wave_state, old_state)
	EventBus.state_changed.emit(&"BOSS_COMBAT", StringName(Enums.WaveState.keys()[old_state]))
	_refresh_next_wave_available()


## Starts the upcoming spawns of wave current_wave. A boss wave opens like any other: its boss
## waits for the first group of its escorts.
func start_combat() -> void:
	wait_for_early_call = false
	var old_state := wave_state
	var is_boss: bool = is_boss_wave(current_wave)
	var is_new_wave := _mark_wave_started(current_wave)
	wave_state = Enums.WaveState.COMBAT
	# A wave starting on top of another one leaves the state as it was.
	if wave_state != old_state:
		wave_fsm_state_changed.emit(wave_state, old_state)
		EventBus.state_changed.emit(&"COMBAT", StringName(Enums.WaveState.keys()[old_state]))
	if hazard_trial != null:
		if not practice_combat:
			hazard_trial.roll_event(current_wave)
	EventBus.wave_started.emit(current_wave, is_boss)
	# The next wave's lane is fixed the moment this one starts spawning.
	_announce_lane(current_wave + 1)
	_refresh_next_wave_available()
	if is_new_wave:
		_send_wave_preview()

	_sync_spawn_waves(current_wave)
	_prune_wave_units()
	total_wave_enemies = _wave_units.size() + spawn_queue.size() + (1 if _boss_pending_wave > 0 else 0)
	enemies_alive = _wave_units.size()
	if _wave_units.is_empty():
		_combat_timer = 0.0
		_first_enemy_spawned = false

	# Units of an earlier wave still queued keep their running delay.
	if not _spawn_delay_armed:
		_retry_elapsed = 0.0
		spawn_timer = 0.0
		if not _spawn_delays.is_empty():
			_next_spawn_delay = _spawn_delays.pop_front()
		else:
			_next_spawn_delay = wave_table.group_spawn_delay_min if wave_table != null else spawn_interval
		_spawn_delay_armed = not spawn_queue.is_empty()

	EventBus.enemy_count_changed.emit(enemies_alive, _queued_count(), total_wave_enemies)
	# A boss wave without other units has nothing to wait for.
	if _boss_pending_wave > 0 and _boss_escorts_needed == 0:
		_release_pending_boss()


## Holds back the boss of wave_num until the first group of that wave has spawned, so they come out
## together; 0 drops any boss still waiting.
func _set_pending_boss(wave_num: int) -> void:
	_boss_pending_wave = wave_num
	_boss_escorts_needed = _group_size_at(_spawn_waves.find(wave_num)) if wave_num > 0 else 0
	_boss_escorts_spawned = 0


## Units left of the spawn group the queue entry at index belongs to, from that entry on; 0 for no entry.
func _group_size_at(index: int) -> int:
	if index < 0 or index >= spawn_queue.size():
		return 0
	var size := 1
	while index + size < _spawn_group_starts.size() and not _spawn_group_starts[index + size]:
		size += 1
	return size


## Units of an earlier wave still in the queue do not bring the boss closer.
func _count_boss_escort(label: int) -> void:
	if _boss_pending_wave == 0 or label != _boss_pending_wave:
		return
	_boss_escorts_spawned += 1
	if _boss_escorts_spawned >= _boss_escorts_needed:
		_release_pending_boss()


## The intro goes first, so the boss health bar is already hidden when the boss appears.
func _release_pending_boss() -> void:
	var wave_num := _boss_pending_wave
	start_boss_intro()
	_boss_pending_wave = 0
	_spawn_boss(wave_num)
	EventBus.enemy_count_changed.emit(enemies_alive, _queued_count(), total_wave_enemies)


## The wave's spawn schedule: one entry per unit ({id, scene, is_ranged, group_index, delay}),
## delay being the game seconds after the previous spawn. Waves 1 to victory_wave take their units
## from the WaveScript and do not depend on the run seed; later waves are drawn with an RNG of the
## run seed and the wave. The boss is not in the list: it spawns on its own with the first group.
## A boss wave keeps GameConfig.boss_escort_count units at most.
## count_mult < 0 takes get_count_mult(wave_num); 1.0 gives the WaveScript counts as written.
func generate_wave_composition(wave_num: int, p_run_seed: int = 0, count_mult: float = -1.0) -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	if (practice_combat and wave_num >= 3) or (hazard_practice_spawn.is_finite() and is_boss_wave(wave_num)):
		return units
	if count_mult < 0.0:
		count_mult = get_count_mult(wave_num)
	if is_scripted_wave(wave_num):
		units = _scripted_units(wave_num, count_mult)
	elif wave_num > GameConfig.victory_wave:
		units = _endless_units(wave_num, p_run_seed)
	else:
		units = _generated_units(wave_num, p_run_seed)
	if units.is_empty():
		push_warning("Wave %d has 0 enemies. Forced minimum 1 Grunt." % wave_num)
		var fallback := _unit_entry(FALLBACK_ENEMY_ID)
		if not fallback.is_empty():
			units.append(fallback)
	if is_boss_wave(wave_num):
		units = _escorts_of(units)
	_drop_past_cap(units)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([p_run_seed, wave_num, "schedule"])
	return _schedule_units(units, wave_num, rng)


## The escorts of a boss wave: as many as the wave has units of its own, at most GameConfig.boss_escort_count, in the
## wave's mix. The boss counts as one of its wave_max_enemy_types types, so the types with the fewest units make room for
## it. A type that walks past the commander keeps boss_escort_ignore_max units, and the other types fill the gap. The
## list is in the order they come out: the ones that walk past the commander one a group, from boss_ignore_from_group on.
func _escorts_of(units: Array[Dictionary]) -> Array[Dictionary]:
	var counts := {}
	var entries := {}
	for unit in units:
		counts[unit.id] = int(counts.get(unit.id, 0)) + 1
		entries[unit.id] = unit
	while counts.size() > maxi(1, GameConfig.wave_max_enemy_types - 1):
		var fewest: StringName = counts.keys()[0]
		for id: StringName in counts:
			if counts[id] <= counts[fewest]:
				fewest = id
		counts.erase(fewest)
	var count := mini(GameConfig.boss_escort_count, units.size())
	var passing: Array[StringName] = []
	var facing: Array[StringName] = []
	for id: StringName in counts:
		var data := get_enemy_data(id)
		if data == null or not data.ignores_hero:
			facing.append(id)
			continue
		for i in mini(counts[id], GameConfig.boss_escort_ignore_max):
			passing.append(id)
	# With nobody to face the commander, the mix stays as it is.
	if facing.is_empty():
		facing.assign(counts.keys())
		passing.clear()
	# Each place goes to the type furthest behind its share of the wave, so the mix is even from first to last.
	var escorts: Array[Dictionary] = []
	var sent := {}
	while escorts.size() < count - passing.size():
		var next := facing[0]
		for id in facing:
			if (int(sent.get(id, 0)) + 1) * int(counts[next]) < (int(sent.get(next, 0)) + 1) * int(counts[id]):
				next = id
		sent[next] = int(sent.get(next, 0)) + 1
		escorts.append(entries[next])
	for i in passing.size():
		escorts.insert(mini((GameConfig.boss_ignore_from_group + i) * GameConfig.boss_group_size, escorts.size()), entries[passing[i]])
	return escorts


## Takes the cheapest units out until the wave holds GameConfig.wave_max_units, and keeps one of every type.
func _drop_past_cap(units: Array[Dictionary]) -> void:
	var counts := {}
	for unit in units:
		counts[unit.id] = int(counts.get(unit.id, 0)) + 1
	while units.size() > maxi(1, GameConfig.wave_max_units):
		var cheapest := -1
		for i in range(units.size() - 1, -1, -1):
			if counts[units[i].id] > 1 and (cheapest == -1 or _spawn_cost(units[i].id) < _spawn_cost(units[cheapest].id)):
				cheapest = i
		if cheapest == -1:
			return
		counts[units[cheapest].id] -= 1
		units.remove_at(cheapest)


func _spawn_cost(enemy_id: StringName) -> int:
	var data := get_enemy_data(enemy_id)
	return data.spawn_cost if data != null else 0


## {id, scene, is_ranged} of a unit type, or {} when the spawner has no scene for it.
func _unit_entry(enemy_id: StringName) -> Dictionary:
	var scene := get_enemy_scene(enemy_id)
	if scene == null:
		return {}
	var data := get_enemy_data(enemy_id)
	return {"id": enemy_id, "scene": scene, "is_ranged": data != null and data.is_ranged}


## Id of the boss wave w sends (current_wave when w < 0), the id of boss_data for a wave without one.
func get_boss_id(w: int = -1) -> StringName:
	var wave_num: int = current_wave if w < 0 else w
	if _hidden_boss_out() and wave_num == GameConfig.victory_wave:
		return hidden_boss_id
	if wave_num > GameConfig.victory_wave and is_boss_wave(wave_num):
		return _endless_boss_id(wave_num)
	var entry := get_boss_entry(wave_num)
	if entry != &"" and not practice_combat:
		return BossLooks.body_of(entry)
	return boss_data.id if boss_data != null else &"bulwark"


## The boss waves of this run up to the victory wave, wave -> entry (BossSchedule).
func get_boss_schedule() -> Dictionary[int, StringName]:
	if not fixed_bosses.is_empty():
		return fixed_bosses
	var key := [run_seed, _mode().id, guided_boss_wave, GameConfig.victory_wave]
	if key != _schedule_key:
		_schedule_key = key
		_schedule = BossSchedule.build(run_seed, _mode(), guided_boss_wave, GUIDED_BOSS)
	return _schedule


## The entry of the boss of wave w: a boss id or a look (BossLooks); empty for a wave without a scheduled boss.
func get_boss_entry(w: int) -> StringName:
	return get_boss_schedule().get(w, &"")


## Scene of the boss wave w sends (current_wave when w < 0), bulwark_scene when boss_scenes has none.
func get_boss_scene(w: int = -1) -> PackedScene:
	var wave_num: int = current_wave if w < 0 else w
	if _hidden_boss_out() and wave_num == GameConfig.victory_wave:
		return hidden_boss_scene
	if is_hidden_boss_wave(wave_num):
		return hidden_boss_scene
	var scene: PackedScene = boss_scenes.get(get_boss_id(w))
	return scene if scene != null else bulwark_scene


## The units the WaveScript lists for a wave, escorts included and the boss left out. A type the
## spawner cannot send is skipped with an error.
func _scripted_units(wave_num: int, count_mult: float = 1.0) -> Array[Dictionary]:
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
		var count: int = int(entry.get("count", 0))
		if count > 0:
			count = maxi(count, int(round(float(count) * count_mult)))
		for i in range(count):
			units.append(unit)
	return units


## How many times its WaveScript units a wave sends: ScaleConfig.enemy_count_mult on waves 1 to
## victory_wave, 1 elsewhere and on the beginner run's own waves.
func get_count_mult(wave_num: int) -> float:
	if not is_scripted_wave(wave_num) or _is_guided_wave(wave_num):
		return 1.0
	return maxf(_scale_config().enemy_count_mult, 1.0) * _mode().enemy_count_mult


## Share of its kill rewards each flag unit of wave_num pays, as (gold, XP, prestige, Mithril
## chance): the wave's total at 1x over its total at get_count_mult, so a grown wave pays what it
## paid before, times the WaveScript's own share of the wave (get_reward_share). Vector4.ONE when the wave did not
## grow. Up to the victory wave an escort of a boss wave pays the gold a unit of a normal wave at that place pays, and
## the escorts share what the boss leaves of the rest (_escort_reward_scale).
func get_reward_scale(wave_num: int) -> Vector4:
	if _reward_scales.has(wave_num):
		return _reward_scales[wave_num]
	if _shares_wave_rewards(wave_num):
		_reward_scales[wave_num] = _escort_reward_scale(wave_num)
		return _reward_scales[wave_num]
	# Past the victory wave the boss has rewards of its own: its units pay the gold of any unit there, and little else.
	if wave_num > GameConfig.victory_wave and is_boss_wave(wave_num):
		var left := 1.0 - GameConfig.boss_reward_share
		return Vector4(1.0, left, left, left)
	_reward_scales[wave_num] = _plain_reward_scale(wave_num)
	return _reward_scales[wave_num]


## Share of its kill rewards a flag unit of wave_num pays when no boss comes. Counted on the WaveScript units, so it
## reads the same whether or not a boss is on the wave. The units the mode itself adds pay in full.
func _plain_reward_scale(wave_num: int) -> Vector4:
	var own := _mode().enemy_count_mult
	if not is_scripted_wave(wave_num) or _is_guided_wave(wave_num) or is_equal_approx(get_count_mult(wave_num), own):
		return Vector4.ONE
	var units := _scripted_units(wave_num, own)
	var more := _scripted_units(wave_num, get_count_mult(wave_num))
	_drop_past_cap(units)
	_drop_past_cap(more)
	var base := _reward_totals(units)
	var grown := _reward_totals(more)
	var result := Vector4.ONE
	for i in range(4):
		if grown[i] > 0.0:
			result[i] = minf(base[i] / grown[i], 1.0)
	return result * wave_script.get_reward_share(wave_num)


## True for a boss wave whose rewards are those of a normal wave at its place.
func _shares_wave_rewards(wave_num: int) -> bool:
	return is_scripted_wave(wave_num) and is_boss_wave(wave_num) and not practice_combat


## What the units of a boss wave would have paid at 1x, had no boss come.
func _wave_worth(wave_num: int) -> Vector4:
	return _reward_totals(_scripted_units(wave_num, _mode().enemy_count_mult)) * wave_script.get_reward_share(wave_num)


## An escort of a boss wave pays the gold the same unit pays on a normal wave at its place. The XP, the prestige and
## the Mithril chance are what the boss leaves, shared by all of them: the XP by boss_xp_share, the other two by
## GameConfig.boss_reward_share.
func _escort_reward_scale(wave_num: int) -> Vector4:
	var left := 1.0 - GameConfig.boss_reward_share
	var share := Vector4(0.0, 1.0 - GameConfig.boss_xp_share, left, left)
	var worth := _wave_worth(wave_num) * share
	var sent := _reward_totals(generate_wave_composition(wave_num, run_seed))
	var result := Vector4(_plain_reward_scale(wave_num).x, 1.0, 1.0, 1.0)
	for i in range(1, 4):
		if sent[i] > 0.0:
			result[i] = minf(worth[i] / sent[i], 1.0)
	return result


## Sum over the units of their kill rewards at 1x: gold, XP, prestige, Mithril chance.
func _reward_totals(units: Array[Dictionary]) -> Vector4:
	var total := Vector4.ZERO
	for unit in units:
		var data := get_enemy_data(unit.id)
		if data == null:
			continue
		total += Vector4(data.gold_reward, data.xp_value, data.prestige_reward,
				GameConfig.mithril_drop_pct_basic if data.basic_mithril else GameConfig.mithril_drop_pct_other)
	return total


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


## Units of an endless wave (past victory_wave): one type of tier C, endless_b_types of tier B and
## one or two of tier A, with the budget split between the tiers by the ScaleConfig shares, so the
## wave is mostly B and A units. The unit list is shuffled, so a boss wave's escorts are a mix.
func _endless_units(wave_num: int, p_run_seed: int) -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	var cfg := _scale_config()
	var table: WaveTable = wave_table if wave_table != null else WaveTable.new()
	var is_boss: bool = is_boss_wave(wave_num)
	var budget: int = cfg.get_endless_budget(wave_num + cfg.endless_wave_offset)
	if is_boss:
		budget = maxi(1, int(floor(float(budget) * table.escort_budget_ratio)))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([p_run_seed, wave_num, "endless"])

	var by_tier: Dictionary = {&"C": [] as Array[WaveGroup], &"B": [] as Array[WaveGroup], &"A": [] as Array[WaveGroup]}
	for g in table.groups:
		if g == null or g.enemy == null or not by_tier.has(g.tier) or wave_num + cfg.endless_wave_offset < g.min_wave:
			continue
		if get_enemy_scene(g.enemy.id) == null:
			continue
		(by_tier[g.tier] as Array[WaveGroup]).append(g)

	var max_types: int = maxi(1, GameConfig.wave_max_enemy_types - (1 if is_boss else 0))
	var want_a: int = rng.randi_range(1, maxi(1, cfg.endless_a_types_max))
	var want_b: int = maxi(1, cfg.endless_b_types)
	while want_a + want_b + 1 > max_types and want_a > 1:
		want_a -= 1
	while want_a + want_b + 1 > max_types and want_b > 1:
		want_b -= 1
	var types: Dictionary = {
		&"C": _pick_endless_types(by_tier[&"C"], 1, rng),
		&"B": _pick_endless_types(by_tier[&"B"], want_b, rng),
		&"A": _pick_endless_types(by_tier[&"A"], want_a, rng),
	}

	var counts: Dictionary = {}
	var left: int = 0
	var shares: Dictionary = {&"A": cfg.endless_share_a, &"B": cfg.endless_share_b, &"C": cfg.endless_share_c}
	for tier in [&"A", &"B"]:
		var amount: int = int(floor(float(budget) * float(shares[tier]))) + left
		left = _spend_endless_budget(types[tier], amount, wave_num, rng, counts, units)
	_spend_endless_budget(types[&"C"], int(floor(float(budget) * float(shares[&"C"]))), wave_num, rng, counts, units,
			false, cfg.endless_c_max_units)
	# What the tiers could not spend goes to A and B past their per-wave caps; C never takes it.
	for tier in [&"A", &"B"]:
		left = _spend_endless_budget(types[tier], left, wave_num, rng, counts, units, true)

	for i in range(units.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var swap := units[i]
		units[i] = units[j]
		units[j] = swap
	return units


## count types of a tier drawn by endless weight without repeats.
func _pick_endless_types(groups: Array[WaveGroup], count: int, rng: RandomNumberGenerator) -> Array[WaveGroup]:
	var pool: Array[WaveGroup] = groups.duplicate()
	var picked: Array[WaveGroup] = []
	while picked.size() < count and not pool.is_empty():
		var g := _pick_by_weight(pool, rng, true)
		picked.append(g)
		pool.erase(g)
	return picked


## Draws units of types by endless weight while they fit amount and their cap, and returns what is left.
## max_per_wave is lifted when past_caps is true; the Brute rule of get_max_allowed always holds.
## unit_cap > 0 limits every type to that many units.
func _spend_endless_budget(types: Array[WaveGroup], amount: int, wave_num: int, rng: RandomNumberGenerator,
		counts: Dictionary, units: Array[Dictionary], past_caps: bool = false, unit_cap: int = -1) -> int:
	var mult: int = maxi(1, _scale_config().endless_max_per_wave_mult)
	while true:
		var candidates: Array[WaveGroup] = []
		for g in types:
			if g.enemy.spawn_cost > amount:
				continue
			var cap: int = g.get_max_allowed(wave_num)
			if g.max_per_wave > 0 and g.enemy.id != &"brute":
				cap = 999999 if past_caps else g.max_per_wave * mult
			if unit_cap > 0:
				cap = mini(cap, unit_cap)
			if int(counts.get(g.enemy.id, 0)) >= cap:
				continue
			candidates.append(g)
		if candidates.is_empty():
			break
		var selected := _pick_by_weight(candidates, rng, true)
		amount -= selected.enemy.spawn_cost
		counts[selected.enemy.id] = int(counts.get(selected.enemy.id, 0)) + 1
		units.append(_unit_entry(selected.enemy.id))
	return amount


## True when the hidden boss takes the place of the boss of an endless boss wave: the first boss wave
## of its block whose roll falls under endless_hidden_boss_chance. Worked out from the run seed, so
## the preview, the spawn and a resumed run agree.
func is_hidden_boss_wave(wave_num: int) -> bool:
	if not _hidden_wave_enabled() or wave_num <= GameConfig.victory_wave or not is_boss_wave(wave_num):
		return false
	var block: int = maxi(1, _scale_config().endless_hidden_boss_block)
	var first: int = wave_num - (wave_num - GameConfig.victory_wave - 1) % block
	for w in range(first, wave_num):
		if is_boss_wave(w) and _rolls_hidden_boss(w):
			return false
	return _rolls_hidden_boss(wave_num)


func _rolls_hidden_boss(wave_num: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, wave_num, "endless_hidden_boss"])
	return rng.randf() < _scale_config().endless_hidden_boss_chance


## The boss an endless boss wave sends: the hidden boss when the wave rolled it, else one of
## endless_boss_ids, each equally likely.
func _endless_boss_id(wave_num: int) -> StringName:
	if is_hidden_boss_wave(wave_num):
		return hidden_boss_id
	var ids: Array[StringName] = []
	for id in _scale_config().endless_boss_ids:
		if boss_scenes.has(id):
			ids.append(id)
	if ids.is_empty():
		return boss_data.id if boss_data != null else &"bulwark"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, wave_num, "endless_boss"])
	return ids[rng.randi_range(0, ids.size() - 1)]


## True when the boss of an endless boss wave comes out big. Never the hidden boss: its hit boxes do
## not follow its size.
func is_big_boss(wave_num: int) -> bool:
	if wave_num <= GameConfig.victory_wave or not is_boss_wave(wave_num) or is_hidden_boss_wave(wave_num):
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, wave_num, "endless_boss_big"])
	return rng.randf() < _scale_config().endless_boss_big_chance


## Flag spawn orders (1-based) of wave_num that come out elite, out of unit_count flag units. A wave
## up to victory_wave that is not a boss wave takes elite_per_wave_min..max of them, all in the last
## elite_tail_share of its units so they close the wave: that tail is cut into as many equal slices
## and each slice gets one at a random place, so two elites never land back to back. Boss waves, endless waves (they roll a share
## instead, _rolls_elite) the beginner run's own waves and the tutorial and training runs get none. Seeded by the run seed and
## the wave, so a reload or a replay of the seed picks the same units.
func get_elite_slots(wave_num: int, unit_count: int) -> Array[int]:
	var slots: Array[int] = []
	if practice_combat and wave_num == 2:
		for i in unit_count:
			slots.append(i + 1)
		return slots
	if wave_num <= 0 or wave_num > GameConfig.victory_wave or is_boss_wave(wave_num) or unit_count <= 0:
		return slots
	var rs := _get_run_state()
	if _is_guided_wave(wave_num) or (rs != null and (rs.is_tutorial or rs.is_training)):
		return slots
	var cfg := _scale_config()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, wave_num, "elite_slots"])
	var lo_count: int = maxi(cfg.elite_per_wave_min, 0)
	var count: int = mini(rng.randi_range(lo_count, maxi(lo_count, cfg.elite_per_wave_max)), unit_count)
	var tail: int = clampi(ceili(float(unit_count) * clampf(cfg.elite_tail_share, 0.0, 1.0)), count, unit_count)
	var first: int = unit_count - tail
	for i in range(count):
		var start: int = first + floori(float(i * tail) / count)
		var end: int = first + floori(float((i + 1) * tail) / count)
		slots.append(rng.randi_range(start, end - 1) + 1)
	return slots


## True when the unit about to spawn for an endless wave is an elite. Each wave rolls its own elite
## share in [endless_elite_chance_min, endless_elite_chance_max]; the unit rolls against it.
func _rolls_elite(wave_num: int, serial: int) -> bool:
	if wave_num <= GameConfig.victory_wave or is_boss_wave(wave_num):
		return false
	var cfg := _scale_config()
	var share_rng := RandomNumberGenerator.new()
	share_rng.seed = hash([run_seed, wave_num, "elite_share"])
	var share: float = share_rng.randf_range(cfg.endless_elite_chance_min, cfg.endless_elite_chance_max)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, wave_num, "elite", serial])
	return rng.randf() < share


func _is_intro_wave(g: WaveGroup, wave_num: int) -> bool:
	return g.intro_count > 0 and g.min_wave == wave_num


func _pick_by_weight(groups: Array[WaveGroup], rng: RandomNumberGenerator, endless: bool = false) -> WaveGroup:
	var total_weight: float = 0.0
	for g in groups:
		total_weight += maxf(g.get_endless_weight() if endless else g.weight, 0.0)
	var roll: float = rng.randf_range(0.0, total_weight)
	var accum: float = 0.0
	for g in groups:
		accum += maxf(g.get_endless_weight() if endless else g.weight, 0.0)
		if roll <= accum:
			return g
	return groups[groups.size() - 1]


## Splits the units into groups of 4-5 (WaveTable.get_group_count), melee before ranged in each
## group, group_spawn_delay_min/max (0.2 s) between units and group_pause between groups. When the
## last unit would spawn before the wave's spawn duration, the pauses between groups grow evenly so
## it spawns right at it. A single group is not stretched: it comes out together, with no unit held
## back to walk alone at the end. A longer schedule is kept. A boss wave comes in groups of
## GameConfig.boss_group_size, boss_group_interval apart, and is not stretched.
func _schedule_units(units: Array[Dictionary], wave_num: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if units.is_empty():
		return result
	var boss_wave := is_boss_wave(wave_num)
	var table: WaveTable = wave_table if wave_table != null else WaveTable.new()
	var group_count: int = table.get_group_count(wave_num, units.size())
	var pause: float = table.group_pause
	if boss_wave:
		group_count = ceili(float(units.size()) / float(maxi(1, GameConfig.boss_group_size)))
		pause = GameConfig.boss_group_interval

	var groups: Array[Array] = []
	for g in range(group_count):
		groups.append([])
	# Melee before ranged. A normal wave deals them out with one counter for both, so no group is left empty (an
	# empty group would take a share of the stretch below and end the schedule early); a boss wave keeps the order
	# of the list, its groups as even as they get.
	var unit_index := 0
	for ranged in [false, true]:
		for i in units.size():
			if units[i].is_ranged != ranged:
				continue
			groups[floori(float(i * group_count) / units.size()) if boss_wave else unit_index % group_count].append(units[i])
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
				delay = pause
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
	if missing > 0.0 and group_count > 1 and not boss_wave:
		var extra: float = missing / float(group_count - 1)
		for i in range(1, result.size()):
			if result[i].group_index != result[i - 1].group_index:
				result[i].delay += extra
	return result


func _build_spawn_queue_for_wave(wave_num: int) -> void:
	_clear_spawn_queue()
	_append_wave_to_queue(wave_num)


## Adds a wave behind the units already queued, which keep their place.
func _append_wave_to_queue(wave_num: int) -> void:
	_wave_rng = RandomNumberGenerator.new()
	_wave_rng.seed = hash([run_seed, wave_num])

	var queued := 0
	var last_group := -1
	for item in generate_wave_composition(wave_num, run_seed):
		var scene := item.scene as PackedScene
		if scene != null:
			var group: int = int(item.get("group_index", 0))
			spawn_queue.append(scene)
			_spawn_waves.append(wave_num)
			_spawn_delays.append(float(item.delay))
			_spawn_group_starts.append(queued == 0 or group != last_group)
			last_group = group
			queued += 1
	_elite_slots[wave_num] = get_elite_slots(wave_num, queued)


func _send_wave_preview() -> void:
	var wave_num := _upcoming_wave()
	_announce_lane(wave_num)
	EventBus.wave_preview_ready.emit(wave_num, get_wave_plan(wave_num), is_boss_wave(wave_num), get_wave_curse_id(wave_num))


## What a wave brings, by enemy id, plus the boss on a boss wave; the upcoming wave when wave_num
## < 0. Taken from the same seeded composition the spawn queue is built from.
func get_wave_plan(wave_num: int = -1) -> Dictionary:
	var wave: int = _upcoming_wave() if wave_num < 0 else wave_num
	var plan := {}
	if is_boss_wave(wave):
		plan[get_boss_id(wave)] = 1
	for item in generate_wave_composition(wave, run_seed):
		var id: StringName = item.get("id", &"")
		plan[id] = int(plan.get(id, 0)) + 1
	return plan


func _physics_process(delta: float) -> void:
	if CoopMode.is_client():
		wave_timer = maxf(0.0, wave_timer - delta)
		return
	# The wave clock and the spawner are arena time: slow while the fight runs in the Hazard room.
	delta *= TimeManager.arena_scale
	if hidden_wave == HiddenWave.GLITCH:
		_tick_hidden_glitch(delta)
	match wave_state:
		Enums.WaveState.PREP:
			_tick_clock(delta)

		Enums.WaveState.COMBAT, Enums.WaveState.BOSS_COMBAT:
			if _first_enemy_spawned:
				_combat_timer += delta
			spawn_timer += delta
			if spawn_timer >= _next_spawn_delay and not spawn_queue.is_empty() and _has_room_for_next():
				_try_spawn_next_enemy()
			_update_straggler_clock(delta)
			_tick_cycle_stream(delta)
			_tick_clock(delta)


## Whether the front unit of the queue may come out: fewer than max_alive on the map and, on a boss wave, room for
## the rest of its group under boss_escort_max_alive. Units of an older wave do not take that room.
func _has_room_for_next() -> bool:
	var boss_out := 1 if is_instance_valid(_boss_instance) else 0
	if enemies_alive - boss_out >= GameConfig.max_alive:
		return false
	var label: int = _spawn_waves[0] if not _spawn_waves.is_empty() else _latest_started_wave
	if not is_boss_wave(label):
		return true
	var alive := _alive_of_wave(label) - boss_out
	return alive == 0 or alive + _group_size_at(0) <= GameConfig.boss_escort_max_alive


func _reset_straggler_clock() -> void:
	_stragglers.clear()


## A unit of wave_num just joined the map: that wave's straggler clock starts over.
func _restart_straggler_clock(wave_num: int) -> void:
	_stragglers[wave_num] = {"age": 0.0, "marked": false, "frenzy": false, "capped": false}


## Per wave, once its last enemy has spawned: a marker on the stragglers, then FRENZY, then the hard
## cap, which removes every unit of the wave that is not a boss so it always ends. The clock runs
## from the last spawn and is not reset when a unit is sent back to the spawn zone.
func _update_straggler_clock(delta: float) -> void:
	for wave_num: int in _stragglers.keys():
		if _spawn_waves.has(wave_num):
			continue
		var clock: Dictionary = _stragglers[wave_num]
		clock.age += delta
		if not clock.marked and clock.age >= GameConfig.straggler_marker_time:
			clock.marked = true
			for enemy in _units_of_wave(wave_num):
				enemy.mark_straggler()
		if not clock.frenzy and clock.age >= GameConfig.frenzy_time:
			clock.frenzy = true
			for enemy in _units_of_wave(wave_num):
				enemy.enter_frenzy()
		if not clock.capped and clock.age >= GameConfig.wave_hard_cap:
			clock.capped = true
			for enemy in _units_of_wave(wave_num):
				enemy.cull(&"HARD_CAP")


## Game seconds since the last spawn of a wave, -1 when none spawned or some are still queued.
func straggler_age(wave_num: int) -> float:
	if not _stragglers.has(wave_num) or _spawn_waves.has(wave_num):
		return -1.0
	return _stragglers[wave_num].age


## Living spawner units of one wave.
func _units_of_wave(wave_num: int) -> Array[Enemy]:
	var result: Array[Enemy] = []
	for enemy in _wave_units:
		if is_instance_valid(enemy) and not enemy.is_dead and enemy.spawn_wave == wave_num:
			result.append(enemy)
	return result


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


## A random point in a spawn zone, for a unit sent back to walk the lane again: the zone of
## `wave_num`, the running wave when it is below 1.
func random_spawn_zone_point(wave_num: int = -1) -> Vector3:
	return _random_point_in_wave_zone(wave_num if wave_num >= 1 else _latest_started_wave)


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

	# The whole wave comes out of its own lanes, each group out of one of them: the zone is drawn
	# when a group's first unit comes up (not again while it waits for room) and kept for the rest.
	var next_label: int = _spawn_waves[0] if not _spawn_waves.is_empty() else _latest_started_wave
	var opens_group: bool = _spawn_group_starts[0] if not _spawn_group_starts.is_empty() else true
	if _retry_elapsed <= 0.0 and (opens_group or _group_zone_wave != next_label or not is_instance_valid(_group_zone)):
		_group_zone = _pick_wave_zone(next_label)
		_group_zone_wave = next_label
		_group_portal = _pick_portal(next_label)
	var candidate_pos: Vector3 = _random_point_in_zone(_group_zone if is_instance_valid(_group_zone) else null)
	if is_instance_valid(_group_portal):
		candidate_pos = _portal_point(_group_portal)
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

	var entry := _pop_spawn_entry()
	var scene := entry.scene as PackedScene
	var label: int = entry.wave
	if scene == null:
		return

	var enemy := scene.instantiate() as Enemy
	if enemy == null:
		return
	if label != _spawn_group_wave:
		_spawn_group_wave = label
		spawn_group = 1
	elif entry.opens:
		spawn_group += 1
	_place_next_of_wave(enemy, spawn_pos, label)
	if is_instance_valid(_group_portal):
		# Out of the portal it stands on that lane at once, with no spawn zone to walk out of.
		enemy.lane_path = _group_portal.get(&"lane")
		enemy.spawn_zone_area = null
		enemy.spawn_grace = false
		enemy.is_in_spawn_zone = false
		enemy.change_state(Enums.EnemyState.ADVANCE)
	_count_boss_escort(label)


## A portal opened for this wave (group wave_portal) that the group about to spawn comes out of, by the
## chance the portal gives; null for the spawn zone. Boss waves come in by their lanes.
func _pick_portal(wave_num: int) -> Node3D:
	if is_boss_wave(wave_num):
		return null
	var open: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(&"wave_portal"):
		if node.call(&"serves", wave_num) and _is_block_lane(node.get(&"lane") as Path3D, wave_num):
			open.append(node as Node3D)
	if open.is_empty() or _wave_rng.randf() >= float(open[0].get(&"share")):
		return null
	var picked := open[_wave_rng.randi_range(0, open.size() - 1)]
	_light_portal_lane(picked.get(&"lane") as Path3D, wave_num)
	return picked


## Whether a lane is one of those open to the wave's block; any lane is in a mode without clusters.
func _is_block_lane(lane: Path3D, wave_num: int) -> bool:
	var names := _block_lanes(wave_num)
	if names.is_empty():
		return true
	for zone in _spawn_zones:
		if is_instance_valid(zone) and names.has(String(zone.name)) and get_zone_lane_curve(zone) == lane:
			return true
	return false


## A portal may bring the wave onto the lane beside its own: that one is announced too.
func _light_portal_lane(lane: Path3D, wave_num: int) -> void:
	for zone in _spawn_zones:
		if is_instance_valid(zone) and get_zone_lane_curve(zone) == lane and not get_wave_zones(wave_num).has(zone):
			_say_lane(wave_num, StringName(zone.name))


func _portal_point(portal: Node3D) -> Vector3:
	var spread := Vector2.from_angle(_wave_rng.randf() * TAU) * _wave_rng.randf_range(0.2, PORTAL_SPREAD)
	return portal.global_position + Vector3(spread.x, 0.0, spread.y)


## Places enemy as the next unit of wave_num, with its reward and elite place. extra is a unit on
## top of the wave's own: it pays nothing and is no elite.
func _place_next_of_wave(enemy: Enemy, spawn_pos: Vector3, wave_num: int, extra := false) -> void:
	_flag_spawned[wave_num] = _flag_spawned.get(wave_num, 0) + 1
	var elite: bool = not extra and _elite_slots.get(wave_num, []).has(_flag_spawned[wave_num])
	enemy.reward_scale = Vector4.ZERO if extra else get_reward_scale(wave_num)
	_place_spawned_unit(enemy, spawn_pos, wave_num, elite)


## Puts a unit of wave_num on the map at spawn_pos without the queue (a cocoon's rift, a rush), set
## up, counted and paid like a queued one; extra as in _place_next_of_wave. Null when scene is no Enemy.
func spawn_wave_unit(scene: PackedScene, wave_num: int, spawn_pos: Vector3, extra := false) -> Enemy:
	var enemy := scene.instantiate() as Enemy
	if enemy == null:
		return null
	total_wave_enemies += 1
	_place_next_of_wave(enemy, spawn_pos, wave_num, extra)
	return enemy


## Puts one of the wave's own units, taken off the spawn queue before, on the field as the spawner would: the
## Inferno's wagons let their riders out this way.
func spawn_held_unit(scene: PackedScene, at: Vector3, wave_num: int) -> Enemy:
	var enemy := scene.instantiate() as Enemy
	_flag_spawned[wave_num] = _flag_spawned.get(wave_num, 0) + 1
	enemy.reward_scale = get_reward_scale(wave_num)
	total_wave_enemies += 1
	_place_spawned_unit(enemy, at, wave_num, _elite_slots.get(wave_num, []).has(_flag_spawned[wave_num]))
	return enemy


## Picks the wave's elites again among the units still in its queue, for a mode that has taken some of them off it.
func repick_elite_slots(wave_num: int) -> void:
	var out: int = _flag_spawned.get(wave_num, 0)
	_elite_slots[wave_num] = get_elite_slots(wave_num, queued_units(wave_num).size()).map(
			func(slot: int) -> int: return slot + out)


## The scenes of wave_num still in the queue, front first.
func queued_units(wave_num: int) -> Array[PackedScene]:
	_sync_spawn_waves(wave_num)
	var result: Array[PackedScene] = []
	for i in spawn_queue.size():
		if _spawn_waves[i] == wave_num:
			result.append(spawn_queue[i])
	return result


## Takes units of wave_num off the queue for a caller that brings them in itself: picks are their
## places in queued_units(wave_num). The wave stops counting them until they come back through
## register_wave_unit or spawn_wave_unit. Each takes its own delay with it. A group that loses its
## first unit hands its start and pause to its next one, so pauses stay between groups, and the
## wave's first unit left comes when its front one would have, unless that one was the last of a group already
## coming out: the next group keeps its pause. Nothing is taken from a wave whose
## boss still waits for it.
func take_queued_units(wave_num: int, picks: Array[int]) -> Array[PackedScene]:
	var taken: Array[PackedScene] = []
	if picks.is_empty() or wave_num == _boss_pending_wave:
		return taken
	_sync_spawn_waves(wave_num)
	# One delay per queued unit: once the spawner is armed, the front unit's is held apart.
	var delays: Array[float] = []
	if _spawn_delay_armed:
		delays.append(_next_spawn_delay)
	delays.append_array(_spawn_delays)

	var kept: Array[PackedScene] = []
	var kept_waves: Array[int] = []
	var kept_starts: Array[bool] = []
	var kept_delays: Array[float] = []
	var place := -1
	var wave_opening := -1.0
	var opening_starts := true
	var opened := false
	# The pause of a group whose first unit was taken, waiting for the group's next; -1 for none.
	var lead := -1.0
	for i in spawn_queue.size():
		var starts: bool = _spawn_group_starts[i] if i < _spawn_group_starts.size() else true
		var delay: float = delays[i] if i < delays.size() else spawn_interval
		if starts:
			lead = -1.0
		var mine := _spawn_waves[i] == wave_num
		if mine:
			place += 1
			if place == 0:
				wave_opening = delay
				opening_starts = starts
			if picks.has(place):
				taken.append(spawn_queue[i])
				if starts:
					lead = delay
				continue
		if lead >= 0.0:
			starts = true
			delay = lead
			lead = -1.0
		if mine and not opened:
			opened = true
			if opening_starts or not starts:
				delay = wave_opening
		kept.append(spawn_queue[i])
		kept_waves.append(_spawn_waves[i])
		kept_starts.append(starts)
		kept_delays.append(delay)

	total_wave_enemies -= taken.size()
	if kept.is_empty():
		_clear_spawn_queue()
		return taken
	spawn_queue.assign(kept)
	_spawn_waves.assign(kept_waves)
	_spawn_group_starts.assign(kept_starts)
	if _spawn_delay_armed:
		_next_spawn_delay = kept_delays.pop_front()
	_spawn_delays.assign(kept_delays)
	return taken


## Spawner setup shared by the queue and the cycle stream: lane, wave scale, elite, curse,
## bookkeeping. elite is true for a flag unit get_elite_slots picked; a mode can make every unit one.
func _place_spawned_unit(enemy: Enemy, spawn_pos: Vector3, label: int, elite: bool = false) -> void:
	enemy.position = spawn_pos
	enemy.spawn_grace = true
	enemy.is_in_spawn_zone = true
	var zone := _wave_zone_at(label, spawn_pos)
	enemy.spawn_zone_area = zone
	enemy.lane_path = get_zone_lane_curve(zone)

	# Apply wave scale factors at spawn time. Immutable while alive.
	var cfg := _scale_config()
	if elite or _mode().all_elite:
		apply_wave_scale_to(enemy, label, cfg.elite_hp_mult, cfg.elite_damage_mult)
		enemy.elite_fortress_factor = cfg.elite_fortress_damage_mult / maxf(0.01, cfg.elite_damage_mult)
		enemy.make_elite(cfg.elite_size)
	elif _rolls_elite(label, _spawn_serial + 1):
		apply_wave_scale_to(enemy, label, cfg.endless_elite_hp_mult, cfg.endless_elite_damage_mult)
		enemy.elite_fortress_factor = cfg.elite_fortress_damage_mult / maxf(0.01, cfg.endless_elite_damage_mult)
		enemy.make_elite(cfg.endless_elite_size)
	else:
		apply_wave_scale_to(enemy, label)
	_spawn_serial += 1
	enemy.hero_rng.seed = hash([run_seed, "hero", _spawn_serial])
	# Only spawner units carry a card; the Hazard Trial scales its units without one.
	var curse := get_wave_curse(label)
	if curse != null:
		enemy.apply_curse(curse)

	if enemy_container != null and is_instance_valid(enemy_container):
		enemy_container.add_child(enemy)
	else:
		add_child(enemy)

	_wave_units.append(enemy)
	_restart_straggler_clock(label)
	_first_enemy_spawned = true
	enemies_alive += 1
	EventBus.enemy_spawned.emit(enemy)
	EventBus.enemy_count_changed.emit(enemies_alive, _queued_count(), total_wave_enemies)


## The cycle's background stream: lone units walking in after the flag's groups. Only a share of
## the flags has one (has_cycle_stream, GameConfig.cycle_trickle_chance); the rest come out in
## groups only. Stops cycle_spawn_stop seconds before a boss, at wave_max_units, on boss waves and once the running flag is cleared, so
## the player can empty the map before the next flag.
func _tick_cycle_stream(delta: float) -> void:
	if not uses_wave_cycle() or not _cycle_active or _clock != Clock.WAVE:
		return
	var w := _latest_started_wave
	if w <= 0 or is_boss_wave(w) or not has_cycle_stream(w):
		return
	if _flag_units_sent(w) >= GameConfig.wave_max_units:
		return
	if is_boss_wave(w + 1) and cycle_elapsed >= _cycle_time_after(w) - GameConfig.cycle_spawn_stop:
		return
	if _is_flag_cleared(w):
		_stream_timer = 0.0
		return
	_stream_timer += delta
	if _stream_timer < GameConfig.cycle_trickle_interval:
		return
	if _wave_units.size() >= GameConfig.cycle_trickle_max_alive:
		return
	var pos := _random_point_in_wave_zone(w)
	if _is_position_occupied(pos, wave_table.spawn_overlap_radius if wave_table != null else 1.0):
		return
	var scene := _pick_stream_scene(w)
	if scene == null:
		return
	var enemy := scene.instantiate() as Enemy
	if enemy == null:
		return
	_stream_timer = 0.0
	enemy.set_meta(&"cycle_stream", true)
	_stream_sent[w] = int(_stream_sent.get(w, 0)) + 1
	total_wave_enemies += 1
	_place_spawned_unit(enemy, pos, w)


## Units flag wave_num has sent or still has queued, its lone stream units with them.
func _flag_units_sent(wave_num: int) -> int:
	if not _flag_unit_counts.has(wave_num):
		_flag_unit_counts[wave_num] = generate_wave_composition(wave_num, run_seed).size()
	return _flag_unit_counts[wave_num] + int(_stream_sent.get(wave_num, 0))


## True when flag wave_num sends lone stream units after its groups: a roll of
## GameConfig.cycle_trickle_chance seeded from run_seed and the wave, so a run replays the same.
func has_cycle_stream(wave_num: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "stream_roll", wave_num])
	return rng.randf() < GameConfig.cycle_trickle_chance


## A random unit of the flag's own composition, so the stream matches the flag in kind and power.
func _pick_stream_scene(wave_num: int) -> PackedScene:
	if not _stream_pool.has(wave_num):
		var pool: Array[PackedScene] = []
		for item in generate_wave_composition(wave_num, run_seed):
			if item.scene != null:
				pool.append(item.scene)
		_stream_pool[wave_num] = pool
	var scenes: Array[PackedScene] = _stream_pool[wave_num]
	if scenes.is_empty():
		return null
	if _stream_rng == null:
		_stream_rng = RandomNumberGenerator.new()
		_stream_rng.seed = hash([run_seed, "stream"])
	return scenes[_stream_rng.randi_range(0, scenes.size() - 1)]


## Counts a unit placed on the main map from outside the spawner (a debug summon) as part of the
## running wave, so it holds back the clear and is not removed at the next PREP.
func register_wave_unit(enemy: Enemy) -> void:
	_wave_units.append(enemy)
	_restart_straggler_clock(enemy.spawn_wave)
	enemies_alive += 1
	total_wave_enemies += 1


func has_beaten_boss() -> bool:
	return not _beaten_bosses.is_empty()


## A boss to be called back by Ma Kiếm, of one of the kinds that fell in this run, each as likely as the others: null
## when none did.
func make_beaten_boss(rng: RandomNumberGenerator, damage_mult: float) -> Enemy:
	if _beaten_bosses.is_empty():
		return null
	var one: Dictionary = _beaten_bosses.values()[rng.randi_range(0, _beaten_bosses.size() - 1)]
	return _make_ally(one["scene"], int(one["look"]), damage_mult, false)


## A unit to fight for the commander, of a kind that was killed in this run, each as likely as the others: null when
## none was yet that can fight for it.
func make_ally_unit(rng: RandomNumberGenerator, elite: bool, damage_mult: float) -> Enemy:
	var kinds := _beaten_kinds.duplicate()
	while not kinds.is_empty():
		var kind: StringName = kinds.pop_at(rng.randi_range(0, kinds.size() - 1))
		var unit := _make_ally(enemy_scenes[kind], current_wave, damage_mult, elite)
		if unit == null:
			continue
		if unit.can_change_sides():
			return unit
		# Some of what a wave sends does not walk and fight: another kind comes in its place.
		unit.free()
	return null


## It has the HP of the running wave. HP grows far faster than damage over a run, so its blows grow with the HP: an
## ally takes the same share off its own kind in every wave.
func _make_ally(scene: PackedScene, look_wave: int, damage_mult: float, elite: bool) -> Enemy:
	var unit := scene.instantiate() as Enemy
	if unit == null:
		return null
	unit.is_ally = true
	var cfg := _scale_config()
	var mults := get_wave_mults(maxi(current_wave, 1))
	var hp := mults.x * _mode().enemy_hp_mult
	unit.apply_wave_scale(hp * (cfg.elite_hp_mult if elite else 1.0), hp * damage_mult * (cfg.elite_damage_mult if elite else 1.0),
			mults.z, look_wave, cfg)
	if elite:
		unit.make_elite(cfg.elite_size)
	return unit


## Takes a unit off the wave's count: it does not hold the clear back any more. Its death, or enemy_died sent for
## it, brings the numbers up to date.
func forget_unit(enemy: Enemy) -> void:
	_wave_units.erase(enemy)


func _on_enemy_died(enemy_type: StringName, _wave_label: int, _gold: int, _xp: float, _mithril: int, _pos: Vector3, killer: StringName, _hit_by_commander: bool, _in_hazard: bool) -> void:
	if killer != &"OTHER" and enemy_scenes.has(enemy_type) and not _beaten_kinds.has(enemy_type):
		_beaten_kinds.append(enemy_type)
	if CoopMode.is_client():
		return
	# The kill already paid its gold and prestige; the wave only counts who is left.
	_prune_wave_units()
	enemies_alive = _wave_units.size()
	EventBus.enemy_count_changed.emit(enemies_alive, _queued_count(), total_wave_enemies)
	if not _wave_clear_pending:
		# A lethal hit in the same frame invalidates the clear and its rewards.
		_wave_clear_pending = true
		_finish_wave_clear.call_deferred()


func _prune_wave_units() -> void:
	for i in range(_wave_units.size() - 1, -1, -1):
		if not is_instance_valid(_wave_units[i]) or _wave_units[i].is_dead:
			_wave_units.remove_at(i)


## Empties the queue and every list that runs beside it.
func _clear_spawn_queue() -> void:
	spawn_queue.clear()
	_spawn_delays.clear()
	_spawn_waves.clear()
	_spawn_group_starts.clear()
	_spawn_delay_armed = false


## Takes the front unit off the queue with its wave label. The lists beside it lose their front entry
## too; once the queue is empty they are cleared, so nothing stale is left for the next wave.
func _pop_spawn_entry() -> Dictionary:
	var scene := spawn_queue.pop_front() as PackedScene
	var label: int = _spawn_waves.pop_front() if not _spawn_waves.is_empty() else _latest_started_wave
	var opens: bool = _spawn_group_starts.pop_front() if not _spawn_group_starts.is_empty() else false
	if spawn_queue.is_empty():
		_clear_spawn_queue()
	return {"scene": scene, "wave": label, "opens": opens}


## Keeps one label per queued unit; entries put into spawn_queue directly get wave_num.
func _sync_spawn_waves(wave_num: int) -> void:
	while _spawn_waves.size() < spawn_queue.size():
		_spawn_waves.append(wave_num)
	_spawn_waves.resize(spawn_queue.size())


## Units still to come, the waiting boss among them.
func _queued_count() -> int:
	return spawn_queue.size() + (1 if _boss_pending_wave > 0 else 0)


## True while a unit labelled wave_num still waits in the spawn queue. The lane warning asks it
## when a unit spawns, so a wave's lane goes out as soon as that wave has finished spawning even
## when the next wave, started early, still fills the shared queue.
func has_queued_units(wave_num: int) -> bool:
	for i in spawn_queue.size():
		# An entry without a label spawns as the latest started wave (see _spawn_enemy_at).
		var label: int = _spawn_waves[i] if i < _spawn_waves.size() else _latest_started_wave
		if label == wave_num:
			return true
	return false


## True while a unit of wave_num or of an earlier wave is alive, still queued, or its boss waits.
func _has_units_up_to(wave_num: int) -> bool:
	if _boss_pending_wave > 0 and _boss_pending_wave <= wave_num:
		return true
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
	return _is_run_lost


## Clears the waves in order and, once the map is empty, starts a PREP.
func _finish_wave_clear() -> void:
	_wave_clear_pending = false
	if _check_run_lost():
		_boss_reward_pending = false
		return
	# The boss is paid before its wave is cleared and the PREP starts.
	_settle_boss_reward()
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
	var map_clean: bool = fighting and _wave_units.is_empty() and spawn_queue.is_empty() and _boss_pending_wave == 0

	var prep_gain: int = 0
	if any_cleared and map_clean and cleared > _prep_reward_wave:
		_prep_reward_wave = cleared
		prep_gain = PrestigeCalc.wave_clear_prestige(cleared)
		_prestige_pending += prep_gain
		EventBus.prestige_pending_changed.emit(_prestige_pending)
	if not map_clean:
		return

	var won: bool = cleared_before < GameConfig.victory_wave and cleared >= GameConfig.victory_wave
	if won and is_hidden_wave_ahead():
		_begin_fake_victory()
		return
	if hidden_wave == HiddenWave.FIGHT:
		if _boss_defeated_this_wave:
			_finish_hidden_wave()
		return
	if is_hidden_wave_active():
		return
	_enter_prep(cleared, prep_gain)
	if won and not _victory_handled:
		_announce_victory()


## Marks one wave cleared. Kills and the boss were paid when they died; the only wave
## reward left is the PREP prestige, paid by _finish_wave_clear when the map is clean.
func _clear_wave(wave_num: int, _latest: int) -> void:
	waves_cleared = wave_num
	_stragglers.erase(wave_num)

	var rs := _get_run_state()
	# With a hidden boss to come, the run is only won once it falls (_finish_hidden_wave).
	if rs != null and wave_num == GameConfig.victory_wave and not is_hidden_wave_ahead():
		rs.victory_reached = true

	EventBus.wave_cleared.emit(wave_num)


func _announce_victory() -> void:
	_victory_handled = true
	if _mode().id == GameModeData.CAMPAIGN:
		SaveManager.mark_campaign_done()
	if _mode().ends_at_victory:
		_end_won_run()
		return
	# Taken now, so the seconds before the film do not count into the time of the win.
	var snapshot := GameState.run_snapshot()
	# The panel was up before the hidden boss already (VictoryScreen shows it once): the run goes straight on.
	var goes_on := hidden_wave == HiddenWave.DONE and not _mode().has_win_film
	if enable_victory_screen and not goes_on:
		_waiting_victory_continue = true
		_refresh_next_wave_available()
		if enable_winning_outro:
			await _see_the_win()
	EventBus.run_victory.emit(GameConfig.victory_wave, snapshot)


## Co-op server: draws the opening wave again after the rules of the mode changed. Only before it has come.
func rebuild_first_wave() -> void:
	if wave_state != Enums.WaveState.PREP or current_wave <= _latest_started_wave:
		return
	_reward_scales.clear()
	_build_spawn_queue_for_wave(current_wave)
	_send_wave_preview()


## Whether the next wave can be called now.
func can_call_next_wave() -> bool:
	return _next_wave_available and not _waiting_victory_continue


## Co-op client: what the server's wave manager stands at. The signals it sends come on their own, but
## whether a wave can be called was said before anybody was in the room, so that is told again here.
func follow(state: Dictionary) -> void:
	current_wave = state["wave"]
	waves_cleared = state["cleared"]
	enemies_alive = state["alive"]
	total_wave_enemies = state["total"]
	wave_state = state["state"]
	if int(state["started"]) > _latest_started_wave:
		# As _mark_wave_started: each boss pays this player, not only the first.
		_boss_defeated_this_wave = false
		_boss_enraged_this_wave = false
	_latest_started_wave = state["started"]
	_clock = state["clock"]
	_early_called_for = state["early"]
	_set_next_wave_available(state["can_call"])
	if absf(wave_timer - float(state["timer"])) > 0.5:
		wave_timer = state["timer"]


## The other end of follow().
func get_followed() -> Dictionary:
	return {"wave": current_wave, "cleared": waves_cleared, "alive": enemies_alive, "total": total_wave_enemies, "state": wave_state,
		"started": _latest_started_wave, "clock": _clock, "early": _early_called_for, "can_call": _next_wave_available, "timer": wave_timer}


## A mode without endless waves: its last boss falls, then the run is over and RunEnd shows the win.
func _end_won_run() -> void:
	_waiting_victory_continue = true
	EventBus.victory_hold_changed.emit(true)
	_refresh_next_wave_available()
	if enable_winning_outro:
		await _see_the_win()
	var rs := _get_run_state()
	if rs != null:
		rs.end_run(GameState.VICTORY)


## For the debug tools: the victory wave counts as cleared and the win is announced as if its boss had
## just fallen. The winning film is skipped.
func debug_win_run() -> void:
	if _victory_handled:
		return
	_clear_spawn_queue()
	_remove_leftover_units()
	_wave_units.clear()
	enemies_alive = 0
	current_wave = GameConfig.victory_wave
	wave_state = Enums.WaveState.PREP
	_clear_wave(GameConfig.victory_wave, GameConfig.victory_wave)
	var rs := _get_run_state()
	if rs != null:
		rs.victory_reached = true
	var film := enable_winning_outro
	enable_winning_outro = false
	_announce_victory()
	enable_winning_outro = film


## Loaded here, so a scene without the film does not pull its models in.
func _play_winning_outro() -> void:
	var battlefield := get_tree().current_scene
	var fortress := battlefield.find_child("Fortress", true, false) as Node3D if battlefield else null
	# A map without a gate brings a film of its own, about what the group fortress holds there.
	var film: PackedScene = null
	if battlefield != null and battlefield.has_meta(GameState.WIN_FILM):
		film = battlefield.get_meta(GameState.WIN_FILM)
		fortress = get_tree().get_first_node_in_group(&"fortress") as Node3D
	if fortress == null:
		return
	if film == null:
		film = load("res://ui/screens/winning_outro.tscn")
	var outro := film.instantiate() as WinningOutro
	battlefield.add_child(outro)
	await outro.play(fortress)


## The film of the mode; without one the last boss is only seen to fall.
func _see_the_win() -> void:
	if _mode().has_win_film:
		await _play_winning_outro()
	else:
		await TimeManager.wait_pausable_real(LAST_FALL_SECONDS)


func _on_victory_continue_requested() -> void:
	if not _waiting_victory_continue:
		return
	_waiting_victory_continue = false
	_refresh_next_wave_available()


func _spawn_boss(wave_num: int) -> void:
	var scene := get_boss_scene(wave_num)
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
	var boss_zone := get_boss_zone(wave_num)
	if boss_zone != null and boss_zone != _main_zone:
		boss_pos = boss_zone.global_position
	if hazard_practice_spawn.is_finite():
		boss_pos = hazard_practice_spawn
	boss_pos.y = 0.0

	boss_inst.position = boss_pos
	boss_inst.spawn_grace = true
	boss_inst.is_in_spawn_zone = true
	boss_inst.lane_path = get_zone_lane_curve(boss_zone)
	if not _mode().lane_clusters.is_empty():
		boss_inst.spawn_zone_area = boss_zone

	if practice_combat and boss_inst is BossEnemy:
		boss_inst.practice_boss = true
	if boss_inst is BossEnemy:
		var boss_mode := _mode()
		if not is_equal_approx(boss_mode.boss_size, 1.0):
			(boss_inst as BossEnemy).set_size(boss_mode.boss_size)
		if boss_mode.all_elite:
			(boss_inst as BossEnemy).mark_elite()
	var boss_hp_factor: float = boss_hp_scale(wave_num)
	if is_big_boss(wave_num):
		var cfg := _scale_config()
		boss_hp_factor *= cfg.endless_boss_big_hp_mult
		boss_inst.scale = Vector3.ONE * cfg.endless_boss_big_size
	apply_wave_scale_to(boss_inst, wave_num, boss_hp_factor, boss_dmg_scale(wave_num))
	if _shares_wave_rewards(wave_num) and boss_inst.data != null and boss_inst.data.xp_value > 0:
		boss_inst.reward_scale.y = _wave_worth(wave_num).y * GameConfig.boss_xp_share / float(boss_inst.data.xp_value)

	if enemy_container != null and is_instance_valid(enemy_container):
		enemy_container.add_child(boss_inst)
	else:
		add_child(boss_inst)

	if hazard_practice_spawn.is_finite():
		boss_inst.spawn_grace = false
		boss_inst.is_in_spawn_zone = false
		boss_inst.change_state(Enums.EnemyState.ADVANCE)
	_boss_instance = boss_inst
	_wave_units.append(boss_inst)
	_restart_straggler_clock(wave_num)
	_first_enemy_spawned = true
	enemies_alive += 1
	EventBus.enemy_spawned.emit(boss_inst)
	EventBus.boss_spawned.emit()


## Extra HP factor of the boss of wave_num, from GameConfig.boss_hp_scale (or the mode's own) by wave, the boss
## itself (GameConfig.boss_hp_by_look, for the scheduled ones up to the victory wave) and the game mode. The hidden boss
## comes without escorts after the victory wave, so it takes the factor of the bosses past it.
func boss_hp_scale(wave_num: int) -> float:
	var mode := _mode()
	var factors := mode.boss_hp_scale if not mode.boss_hp_scale.is_empty() else GameConfig.boss_hp_scale
	if _hidden_boss_out() and wave_num == GameConfig.victory_wave:
		return _boss_factor(factors, wave_num + 1) * mode.boss_hp_mult
	var by_look: float = GameConfig.boss_hp_by_look.get(get_boss_entry(wave_num), 1.0)
	var factor := _boss_factor(factors, wave_num) * by_look * mode.boss_hp_mult
	return factor * guided_boss_hp_mult if wave_num > 0 and wave_num == guided_boss_wave else factor


## Extra damage factor of the boss of wave_num, from GameConfig.boss_dmg_scale by wave.
func boss_dmg_scale(wave_num: int) -> float:
	return _boss_factor(GameConfig.boss_dmg_scale, wave_num)


func _boss_factor(factors: Array[float], wave_num: int) -> float:
	var index: int = maxi(0, wave_num - 1)
	if index < factors.size():
		return factors[index]
	# Endless boss waves keep the last boss's factor.
	return factors[factors.size() - 1] if not factors.is_empty() else 1.0


func _on_run_lost() -> void:
	_is_run_lost = true


func advance_to_next_wave() -> void:
	current_wave += 1
	start_prep()


func _get_run_state() -> RunState:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(&"run_state") as RunState


func _mode() -> GameModeData:
	return GameModeData.of_run(get_tree() if is_inside_tree() else null)


#region Hidden boss (WAVE ???)
func _hidden_wave_enabled() -> bool:
	return hidden_boss_id != &"" and hidden_boss_scene != null and not CoopMode.is_on()


## True while the last wave's victory still has the hidden boss after it.
func is_hidden_wave_ahead() -> bool:
	return _hidden_wave_enabled() and hidden_wave == HiddenWave.NONE


## The run is won, or seems to be before the hidden boss: from the fall of the boss until its victory screen is closed.
func is_showing_victory() -> bool:
	return _waiting_victory_continue or hidden_wave == HiddenWave.FAKE_VICTORY


## From the fake victory to the real one: no next wave, no PREP.
func is_hidden_wave_active() -> bool:
	return hidden_wave == HiddenWave.FAKE_VICTORY or hidden_wave == HiddenWave.GLITCH or hidden_wave == HiddenWave.FIGHT


func _hidden_boss_out() -> bool:
	return hidden_wave == HiddenWave.GLITCH or hidden_wave == HiddenWave.FIGHT


## The last wave's victory screen shows as usual, but it is not the win: nothing is recorded yet.
func _begin_fake_victory() -> void:
	hidden_wave = HiddenWave.FAKE_VICTORY
	_refresh_next_wave_available()
	EventBus.hidden_victory_shown.emit(GameState.run_snapshot())
	if not enable_victory_screen:
		_on_hidden_victory_closed()


## The fake victory screen closed: the screen glitches, the wave reads WAVE ???, the boss comes.
func _on_hidden_victory_closed() -> void:
	if hidden_wave != HiddenWave.FAKE_VICTORY:
		return
	hidden_wave = HiddenWave.GLITCH
	_hidden_glitch_left = hidden_glitch_time
	EventBus.hidden_wave_started.emit(hidden_glitch_time)
	if _hidden_glitch_left <= 0.0:
		_start_hidden_fight()


func _tick_hidden_glitch(delta: float) -> void:
	_hidden_glitch_left -= delta
	if _hidden_glitch_left <= 0.0:
		_start_hidden_fight()


## The hidden boss's intro, then the fight. No Enrage timer and no escorts: only its summons.
func _start_hidden_fight() -> void:
	if hidden_wave != HiddenWave.GLITCH:
		return
	hidden_wave = HiddenWave.FIGHT
	_boss_defeated_this_wave = false
	_boss_enraged_this_wave = false
	start_boss_intro()
	_spawn_boss(current_wave)
	EventBus.enemy_count_changed.emit(enemies_alive, _queued_count(), total_wave_enemies)


## The hidden boss fell and the map is clean: this is the real victory, then PREP and endless.
func _finish_hidden_wave() -> void:
	hidden_wave = HiddenWave.DONE
	var rs := _get_run_state()
	if rs != null:
		rs.victory_reached = true
	EventBus.hidden_wave_ended.emit()
	_enter_prep(waves_cleared, 0)
	if not _victory_handled:
		_announce_victory()


## Units the hidden boss summons, spawned where it asks and fighting at once: they did not walk in, so
## no spawn grace, even when the spot lies in a spawn zone. Ignored outside its fight, after the
## last wave's victory or on an endless boss wave.
func _on_boss_summon_requested(enemy_ids: Array[StringName], positions: Array[Vector3]) -> void:
	var endless_fight := is_hidden_boss_wave(current_wave) and is_instance_valid(_boss_instance) \
			and not _boss_defeated_this_wave
	if hidden_wave != HiddenWave.FIGHT and not endless_fight:
		return
	for i in enemy_ids.size():
		var scene := get_enemy_scene(enemy_ids[i])
		if scene == null:
			continue
		var enemy := scene.instantiate() as Enemy
		if enemy == null:
			continue
		enemy.add_to_group(&"necro_summon")
		var at: Vector3 = positions[i] if i < positions.size() else spawn_point
		total_wave_enemies += 1
		_place_spawned_unit(enemy, at, current_wave)
		enemy.spawn_grace = false
		enemy.is_in_spawn_zone = false
		enemy.change_state(Enums.EnemyState.ADVANCE)
#endregion
