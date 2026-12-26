class_name RunState
extends Node

## In-memory runtime state container for the active run session.
## Tracks progress, economy, weapons, health, upgrades, and run statistics.
## Does not write any state to persistent disk storage during the run.

## The base sword: owned and equipped at the start of every run.
const BASE_WEAPON := &"sword_base"
## The run scene. Only a RunState inside it (or inside the tutorial scene) starts a run by itself.
const RUN_SCENE := RunLoader.RUN_SCENE
## StatBlock source of the meta shop upgrade on the commander's max HP.
const META_SOURCE := &"meta"
const WEAPON_DATA_PATH := "res://data/weapons/%s.tres"
## Id of the weapon change cooldown on skill_cooldown_changed and weapon_swap_denied.
const SWAP_COOLDOWN_ID := &"weapon_swap"

# Why a weapon change or a weapon repair is refused. BLOCK_NONE = it is allowed.
const BLOCK_NONE := &""
const BLOCK_RUN_ENDED := &"RUN_ENDED"
const BLOCK_NOT_OWNED := &"NOT_OWNED"
const BLOCK_BROKEN := &"BROKEN"
const BLOCK_PAUSED := &"PAUSED"
const BLOCK_BOSS_INTRO := &"BOSS_INTRO"
const BLOCK_EQUIPPED := &"EQUIPPED"
const BLOCK_COOLDOWN := &"COOLDOWN"
const BLOCK_NO_DURABILITY := &"NO_DURABILITY"
const BLOCK_HAZARD := &"HAZARD"
const BLOCK_FULL := &"FULL"
const BLOCK_NO_MITHRIL := &"NO_MITHRIL"

# --- Progress ---
var wave_index: int = 1
var waves_cleared: int = 0
var run_elapsed: float = 0.0
var run_seed: int = 0
var start_wave: int = 1
var start_mult: float = 1.0
var victory_reached: bool = false
## Chests picked up in this run by chest type (SkillCollection chest ids). The run end puts them in the
## account's stock.
var run_chests: Dictionary[StringName, int] = {}
## Survival challenge result: the multiplier reached and the seconds lived, 0 outside the challenge.
var survival_multiplier: float = 0.0
var survival_time: float = 0.0
## The rules of the mode being played (RunConfig.mode).
var mode: GameModeData = GameModeData.load_mode(GameModeData.ENDLESS)
## The guided first run (RunConfig.tutorial): it records nothing in the save.
var is_tutorial: bool = false
## The beginner run: guided until its last guided wave, otherwise a real run.
var is_beginner: bool = false
## The lessons this account never came to may show up in this run (RunConfig.late_lessons).
var has_late_lessons: bool = false
## The training room (RunConfig.training): no waves, and it records nothing in the save either.
var is_training: bool = false

# --- Economy ---
var gold: int = 0
var mithril: int = 0
var prestige_pending: int = 0
var wave_gold_base: float = 0.0
var wave_prestige_buffer: int = 0
## One Mithril drop generator per wave, made on the first draw of that wave.
var _mithril_rngs: Dictionary = {}
## Gold bonus from the meta shop, added to wave gold and boss gold.
var gold_pct_meta: float = 0.0
## Free tower placements of this run, locked at run loading; BuildService counts them down.
var tower_placements: int = GameConfig.tower_placements_base

# --- Hazard Trial ---
var hazard_used: bool = false
var hazard_session: Dictionary = {}

# --- Weapons ---
var owned_weapons: Array[StringName] = [BASE_WEAPON]
var equipped_weapon: StringName = BASE_WEAPON
## Rage of Ma Kiếm since it last called its units up: enemies it cut or an active skill hit (Commander writes it).
var sword_rage: int = 0
## Durability left, by weapon id. A weapon without an entry is full; the base sword has none.
var weapon_durability: Dictionary[StringName, int] = {}
## Seconds of game time until the player may change weapon again.
var weapon_swap_cd: float = 0.0
## The sword each wave left; a wave leaves only one.
var boss_weapon_by_wave: Dictionary[int, StringName] = {}
## Swords stuck in the ground that the commander has not pulled out yet.
var dropped_weapons: Array[StringName] = []

# --- Fortress & Emergency Repair ---
var fortress_hp: int = 1000
var fortress_max_hp: int = 1000
var emg_repair_charges: int = 3
var emg_repair_cd: float = 0.0
var emg_repair_heal_pct: float = 0.20

# --- Commander ---
var commander_hp: float = 100.0
var commander_max_hp: float = 100.0
var heal_phase: StringName = &"IDLE"
var heal_hold: float = 0.0

# --- Skill & XP ---
var xp: float = 0.0
var commander_level_cap: int = 0
var commander_level: int = 0
var pending_picks: int = 0
## The one skill state of the run. RewardService and SkillRunner use this instance when a RunState
## is in the tree; the fields below read and write through it.
var skill_state := RunSkillState.new()
var active_slots: Array[StringName]:
	get: return skill_state.active
var passive_slots: Array[StringName]:
	get: return skill_state.passive
## Levels of the slotted skills and stacks of the stat cards, by id.
var stat_stacks: Dictionary[StringName, int]:
	get: return skill_state.levels
	set(value): skill_state.levels.assign(value)
## Picks used this run, skips included.
var reward_picks_used: int:
	get: return skill_state.picks_used
var rerolls_left: int = 1

# --- Towers & Slots ---
var tower_slots: Dictionary = {}

# --- Run Statistics ---
var run_kills: int = 0
var run_commander_kills: int = 0
var run_gold_earned: int = 0
var run_bosses_defeated: int = 0
var damage_by_tower_type: Dictionary = {}

# --- Wave & Boss ---
var enemies_alive: int = 0
var boss_timer: float = 0.0
var boss_phase: StringName = &""
var boss_enraged: bool = false

# --- Internal Runtime Control ---
var _current_state: StringName = &""
var _pending_fortress_destroyed: bool = false
var _run_is_ended: bool = false
var _run_started: bool = false
var _configured: bool = false
## The config the run started from. Its values are the ones put on the scene at the start: the
## effective fields above follow the Fortress and the commander once they report their HP.
var _config: RunConfig = null


## Reads the run config before any other node of the run scene is ready, so the wave manager,
## the gold and the commander start from the values of this run.
func _enter_tree() -> void:
	if not _configured and _is_in_run_scene() and SaveManager.repository != null:
		init_from_config(RunLoader.take())


func _ready() -> void:
	add_to_group(&"run_state")
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.prep_started.connect(_on_prep_started)
	EventBus.fortress_destroyed.connect(_on_fortress_destroyed)
	EventBus.fortress_hp_changed.connect(_on_fortress_hp_changed)
	EventBus.commander_hp_changed.connect(_on_commander_hp_changed)
	EventBus.emergency_repair_state_changed.connect(_on_emergency_repair_state_changed)
	EventBus.run_started.connect(_on_run_started)
	EventBus.xp_changed.connect(_on_xp_changed)
	_start_main_scene_run.call_deferred()


func _start_main_scene_run() -> void:
	if not _is_in_run_scene():
		return
	if not _configured:
		init_from_config(RunLoader.take())
	apply_to_scene()
	start_run()


func _is_in_run_scene() -> bool:
	if not is_inside_tree():
		return false
	var scene := get_tree().current_scene
	return scene != null and RunLoader.is_run_scene(scene.scene_file_path) and scene.is_ancestor_of(self)


## RunLoading may call this after initialization; direct main launches use the same path.
func start_run() -> void:
	if _run_started:
		return
	_run_started = true
	if not is_tutorial and not is_training:
		SaveManager.record_run_start(start_wave, start_mult, mode.id)
	EventBus.run_started.emit()


func _exit_tree() -> void:
	if EventBus.state_changed.is_connected(_on_state_changed.unbind(1)):
		EventBus.state_changed.disconnect(_on_state_changed.unbind(1))
	if EventBus.enemy_died.is_connected(_on_enemy_died):
		EventBus.enemy_died.disconnect(_on_enemy_died)
	if EventBus.boss_defeated.is_connected(_on_boss_defeated):
		EventBus.boss_defeated.disconnect(_on_boss_defeated)
	if EventBus.prep_started.is_connected(_on_prep_started):
		EventBus.prep_started.disconnect(_on_prep_started)
	if EventBus.fortress_destroyed.is_connected(_on_fortress_destroyed):
		EventBus.fortress_destroyed.disconnect(_on_fortress_destroyed)
	if EventBus.fortress_hp_changed.is_connected(_on_fortress_hp_changed):
		EventBus.fortress_hp_changed.disconnect(_on_fortress_hp_changed)
	if EventBus.commander_hp_changed.is_connected(_on_commander_hp_changed):
		EventBus.commander_hp_changed.disconnect(_on_commander_hp_changed)
	if EventBus.emergency_repair_state_changed.is_connected(_on_emergency_repair_state_changed):
		EventBus.emergency_repair_state_changed.disconnect(_on_emergency_repair_state_changed)
	if EventBus.run_started.is_connected(_on_run_started):
		EventBus.run_started.disconnect(_on_run_started)
	if EventBus.xp_changed.is_connected(_on_xp_changed):
		EventBus.xp_changed.disconnect(_on_xp_changed)


func _process(delta: float) -> void:
	# Real time of the whole run, so x2/x3 finishes sooner: every state counts, every pause (boss
	# intro included) does not. delta arrives multiplied by Engine.time_scale.
	if not _run_is_ended and not TimeManager.is_paused:
		run_elapsed += TimeManager.real_seconds(delta)
	if weapon_swap_cd > 0.0 and not TimeManager.is_paused and _current_state != &"BOSS_INTRO":
		weapon_swap_cd = maxf(0.0, weapon_swap_cd - delta)


## Commander level a run starts at, from the run config; 0 without one.
func get_start_level() -> int:
	return _config.start_level if _config != null else 0


## Meta level of the skill cards by card id, from the run config; empty without one.
func get_skill_meta_levels() -> Dictionary[StringName, int]:
	return _config.skill_meta_levels if _config != null else {}


## Gold a run starts with: the loaded run config (meta upgrades), else the game default.
func get_starting_gold() -> int:
	return _config.starting_gold if _config != null else GameConfig.starting_gold


func init_from_config(config: RunConfig) -> void:
	if config == null:
		return
	_config = config
	commander_level_cap = config.commander_level_cap
	wave_index = config.start_wave
	start_wave = config.start_wave
	start_mult = config.start_mult
	mode = config.mode
	# Chapter replays use the real arena but must never count as a scored run.
	is_tutorial = (config.tutorial and config.beginner) or (is_inside_tree() and get_tree().current_scene != null \
			and get_tree().current_scene.scene_file_path == RunLoader.TUTORIAL_SCENE)
	is_training = is_inside_tree() and get_tree().current_scene != null \
			and get_tree().current_scene.scene_file_path == RunLoader.TRAINING_SCENE
	is_beginner = config.beginner
	has_late_lessons = config.late_lessons
	waves_cleared = maxi(0, config.start_wave - 1)
	gold = config.starting_gold
	run_seed = config.run_seed
	_mithril_rngs.clear()
	fortress_hp = config.fortress_max_hp
	fortress_max_hp = config.fortress_max_hp
	commander_hp = config.commander_max_hp
	commander_max_hp = config.commander_max_hp
	emg_repair_heal_pct = config.emg_repair_heal_pct
	gold_pct_meta = config.gold_pct_meta
	tower_placements = config.tower_placements
	emg_repair_charges = GameConfig.emg_repair_charges_start
	emg_repair_cd = 0.0
	xp = 0.0
	commander_level = 0
	pending_picks = 0
	skill_state.reset()
	skill_state.free_picks_granted = config.free_cards
	skill_state.pool = config.skill_pool.duplicate()
	rerolls_left = config.rerolls_per_run
	mithril = 0
	owned_weapons = [BASE_WEAPON]
	equipped_weapon = BASE_WEAPON
	sword_rage = 0
	weapon_durability.clear()
	weapon_swap_cd = 0.0
	boss_weapon_by_wave.clear()
	dropped_weapons.clear()
	hazard_used = false
	hazard_session = {}
	victory_reached = false
	run_chests.clear()
	survival_multiplier = 0.0
	survival_time = 0.0
	_configured = true


## Puts the run config on the Fortress, the commander and Emergency repair,
## full HP on both. Called once before the run starts; nodes that are missing are skipped.
func apply_to_scene() -> void:
	var fortress_max := _config.fortress_max_hp if _config != null else fortress_max_hp
	var commander_max := _config.commander_max_hp if _config != null else commander_max_hp
	var heal_pct := _config.emg_repair_heal_pct if _config != null else emg_repair_heal_pct
	var fortress := get_tree().get_first_node_in_group(&"fortress")
	var fortress_health := fortress.get(&"health") as HealthComponent if fortress != null else null
	if fortress_health != null:
		# hp first: set_max_hp is what tells the HUD.
		fortress_health.hp = fortress_max
		fortress_health.set_max_hp(fortress_max)
	var commander := get_tree().get_first_node_in_group(&"commander")
	if commander == null:
		return
	var block := commander.get(&"stat_block") as StatBlock
	var health := commander.get(&"health") as HealthComponent
	if block != null and health != null:
		block.set_add(&"commander_max_hp", META_SOURCE, commander_max - block.get_base(&"commander_max_hp"))
		health.hp = block.get_max_hp()
		health.set_max_hp(block.get_max_hp())
		# The commander sends its starting HP deferred, and when it is spawned after this node that
		# stale value arrives after the one above; send the real one again after it.
		EventBus.commander_hp_changed.emit.call_deferred(health.hp, health.max_hp)
	var repair := commander.get_node_or_null(^"EmergencyRepair")
	if repair != null and &"heal_bonus_pct" in repair:
		repair.set(&"heal_bonus_pct", maxf(0.0, heal_pct - GameConfig.emg_repair_base_heal_pct))


## Adds a weapon to the run at full durability and sends weapon_gained. False (and no signal)
## when the id is empty or the weapon is already owned.
func grant_weapon(id: StringName) -> bool:
	if id == &"" or owned_weapons.has(id):
		return false
	owned_weapons.append(id)
	var max_value := get_max_durability(id)
	if max_value > 0:
		weapon_durability[id] = max_value
	EventBus.weapon_gained.emit(id)
	if max_value > 0:
		EventBus.weapon_durability_changed.emit(id, get_durability(id), max_value)
	return true


## Puts weapons in the pack without a gain: no drop card, alert or guide page. For the training
## room.
func lend_weapons(ids: Array[StringName]) -> void:
	for id in ids:
		if id == &"" or owned_weapons.has(id):
			continue
		owned_weapons.append(id)
		var max_value := get_max_durability(id)
		if max_value > 0:
			weapon_durability[id] = max_value
	EventBus.weapons_lent.emit(owned_weapons.duplicate())


## 0 when the weapon never wears out (the base sword, any sword of a mode whose swords last) or has no data. A
## practice lesson plays on the campaign's map but has its worn sword to mend.
func get_max_durability(id: StringName) -> int:
	if mode.swords_never_wear and not is_tutorial and not is_training:
		return 0
	var path := WEAPON_DATA_PATH % id
	var data := load(path) as WeaponData if ResourceLoader.exists(path) else null
	return int(data.get_param(&"max_durability")) if data != null else 0


func get_durability(id: StringName) -> int:
	return weapon_durability.get(id, get_max_durability(id))


## Wears or mends an owned weapon to this many points.
func set_weapon_durability(id: StringName, value: int) -> void:
	if not owned_weapons.has(id):
		return
	var max_value := get_max_durability(id)
	weapon_durability[id] = clampi(value, 0, max_value)
	EventBus.weapon_durability_changed.emit(id, weapon_durability[id], max_value)


func is_weapon_broken(id: StringName) -> bool:
	return get_max_durability(id) > 0 and get_durability(id) <= 0


## Why the player cannot change to this weapon now. BLOCK_NONE when they can.
func equip_block_reason(id: StringName) -> StringName:
	if _run_is_ended:
		return BLOCK_RUN_ENDED
	if not owned_weapons.has(id):
		return BLOCK_NOT_OWNED
	if is_weapon_broken(id):
		return BLOCK_BROKEN
	if TimeManager.has_pause_reason(TimeManager.REASON_USER):
		return BLOCK_PAUSED
	if get_current_state() == &"BOSS_INTRO":
		return BLOCK_BOSS_INTRO
	if id == equipped_weapon:
		return BLOCK_EQUIPPED
	if weapon_swap_cd > 0.0:
		return BLOCK_COOLDOWN
	return BLOCK_NONE


## A change made by the player: in any wave state, then the change cooldown runs. False and
## nothing changes when equip_block_reason is not BLOCK_NONE.
func equip_weapon(id: StringName) -> bool:
	if equip_block_reason(id) != BLOCK_NONE:
		return false
	weapon_swap_cd = GameConfig.weapon_swap_cooldown
	_set_equipped(id)
	EventBus.skill_cooldown_changed.emit(SWAP_COOLDOWN_ID, weapon_swap_cd, GameConfig.weapon_swap_cooldown)
	return true


func clear_weapon_swap_cooldown() -> void:
	weapon_swap_cd = 0.0
	EventBus.skill_cooldown_changed.emit(SWAP_COOLDOWN_ID, 0.0, GameConfig.weapon_swap_cooldown)


## Takes the base sword back at once and makes the next change free, for the beginner run.
func reset_weapon_change() -> void:
	clear_weapon_swap_cooldown()
	if equipped_weapon != BASE_WEAPON:
		_set_equipped(BASE_WEAPON)


## The next weapon after the equipped one, in the order they were gained, broken ones skipped.
## &"" when no other weapon can be used.
func next_usable_weapon() -> StringName:
	var from := owned_weapons.find(equipped_weapon)
	for step in range(1, owned_weapons.size() + 1):
		var id := owned_weapons[(from + step) % owned_weapons.size()]
		if id != equipped_weapon and not is_weapon_broken(id):
			return id
	return &""


## Wears the equipped weapon by points: one for a kill by the commander, more for a last blow that costs the weapon.
## At 0 the commander takes the base sword back at once, without the change cooldown. Nothing wears in the Hazard
## Trial or training room.
func wear_equipped_weapon(points := 1) -> void:
	if _run_is_ended or is_training or _is_in_hazard():
		return
	var id := equipped_weapon
	var max_value := get_max_durability(id)
	if max_value <= 0 or get_durability(id) <= 0:
		return
	weapon_durability[id] = maxi(get_durability(id) - points, 0)
	EventBus.weapon_durability_changed.emit(id, weapon_durability[id], max_value)
	if is_weapon_broken(id) and equipped_weapon == id:
		_set_equipped(BASE_WEAPON)


## Why this weapon cannot be repaired now. BLOCK_NONE when it can.
func repair_block_reason(id: StringName) -> StringName:
	if _run_is_ended:
		return BLOCK_RUN_ENDED
	if not owned_weapons.has(id):
		return BLOCK_NOT_OWNED
	if get_max_durability(id) <= 0:
		return BLOCK_NO_DURABILITY
	if _is_in_hazard():
		return BLOCK_HAZARD
	if TimeManager.has_pause_reason(TimeManager.REASON_USER):
		return BLOCK_PAUSED
	if get_durability(id) >= get_max_durability(id):
		return BLOCK_FULL
	if mithril < 1:
		return BLOCK_NO_MITHRIL
	return BLOCK_NONE


## Pays 1 Mithril for weapon_repair_per_mithril durability. The wallet and the durability both
## change before any signal, so no listener sees one without the other.
func repair_weapon(id: StringName) -> bool:
	if repair_block_reason(id) != BLOCK_NONE:
		return false
	var max_value := get_max_durability(id)
	mithril -= 1
	weapon_durability[id] = mini(max_value, get_durability(id) + GameConfig.weapon_repair_per_mithril)
	EventBus.mithril_changed.emit(mithril, -1)
	EventBus.weapon_durability_changed.emit(id, get_durability(id), max_value)
	EventBus.weapon_repaired.emit(id, get_durability(id))
	return true


## Mithril that brings this weapon back to full durability.
func repair_full_cost(id: StringName) -> int:
	var missing := get_max_durability(id) - get_durability(id)
	return ceili(float(maxi(0, missing)) / float(GameConfig.weapon_repair_per_mithril))


## The whole repair at once; refused when the Mithril does not cover all of it.
func repair_weapon_full(id: StringName) -> bool:
	var cost := repair_full_cost(id)
	if repair_block_reason(id) != BLOCK_NONE or mithril < cost:
		return false
	mithril -= cost
	weapon_durability[id] = get_max_durability(id)
	EventBus.mithril_changed.emit(mithril, -cost)
	EventBus.weapon_durability_changed.emit(id, get_durability(id), get_max_durability(id))
	EventBus.weapon_repaired.emit(id, get_durability(id))
	return true


func _set_equipped(id: StringName) -> void:
	equipped_weapon = id
	EventBus.weapon_equipped.emit(id)


func _is_in_hazard() -> bool:
	return not hazard_session.is_empty() or get_current_state() == &"HAZARD_TRIAL"


## The sword this wave leaves in the ground, thrown by its boss or fallen from the sky. Runs after the frame of the
## kill, so a run lost in that same frame gets nothing. Without a battlefield to throw it on it goes straight into
## the commander's hand.
func _drop_sword(wave: int, from_sky: bool) -> void:
	if _run_is_ended or _pending_fortress_destroyed or _is_dead(&"fortress") or boss_weapon_by_wave.has(wave):
		return
	# A boss called up on a wave without one of its own leaves nothing.
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if not from_sky and waves != null and not waves.is_boss_wave(wave):
		return
	var id := WeaponDrop.pick(run_seed, wave, owned_weapons + dropped_weapons, GameConfig.boss_drop_weapons)
	if id == &"":
		return
	boss_weapon_by_wave[wave] = id
	dropped_weapons.append(id)
	if get_tree().get_first_node_in_group(&"sword_drops") == null:
		take_dropped_weapon(id)
		return
	EventBus.sword_dropped.emit(id, from_sky)


## The commander pulled a sword out of the ground: it is in the run now, and in hand at once, without the change
## cooldown.
func take_dropped_weapon(id: StringName) -> void:
	if not dropped_weapons.has(id):
		return
	dropped_weapons.erase(id)
	if grant_weapon(id):
		_set_equipped(id)


func _is_dead(group: StringName) -> bool:
	var node := get_tree().get_first_node_in_group(group)
	var health := node.get(&"health") as HealthComponent if node != null else null
	return health != null and health.hp <= 0


## The last wave state received. PREP until the first state_changed arrives.
func get_current_state() -> StringName:
	return _current_state if _current_state != &"" else &"PREP"


## Prestige of a kill or a boss, added the frame it dies. No wave buffer any more.
func add_prestige(amount: int) -> void:
	if amount <= 0:
		return
	prestige_pending += amount
	EventBus.prestige_pending_changed.emit(prestige_pending)


## One Mithril draw for a unit of `wave`: 1 with probability `chance`, else 0. Each wave
## has its own generator seeded from run_seed, drawn in kill order, so a run can be replayed.
func roll_mithril(wave: int, chance: float) -> int:
	if chance <= 0.0:
		return 0
	var rng: RandomNumberGenerator = _mithril_rngs.get(wave)
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.seed = hash([run_seed, "mithril", wave])
		_mithril_rngs[wave] = rng
	return 1 if rng.randf() < minf(chance, 1.0) else 0


## One chest more in the run, picked up by the commander.
func add_chest(chest_id: StringName, count: int = 1) -> void:
	if count <= 0:
		return
	run_chests[chest_id] = run_chests.get(chest_id, 0) + count
	EventBus.chest_collected.emit(chest_id, get_chest_total())


func get_chest_total() -> int:
	var total := 0
	for chest_id in run_chests:
		total += run_chests[chest_id]
	return total


## Multiplies the chests of the run, each type rounded down. The survival challenge pays its reward with it.
func multiply_chests(factor: float) -> void:
	for chest_id in run_chests:
		run_chests[chest_id] = floori(run_chests[chest_id] * maxf(factor, 0.0))
	EventBus.chest_collected.emit(&"", get_chest_total())


## Adds Mithril and tells the HUD and the Fortress panel. Zero or negative amounts are ignored.
func add_mithril(amount: int) -> void:
	if amount <= 0:
		return
	mithril += amount
	EventBus.mithril_changed.emit(mithril, amount)


## Takes Mithril in one step. Returns false and changes nothing when the amount is not positive or exceeds the stock.
func spend_mithril(amount: int) -> bool:
	if amount <= 0:
		return false
	if mithril < amount:
		return false
	mithril -= amount
	EventBus.mithril_changed.emit(mithril, -amount)
	return true


func end_run(end_type: StringName = &"DEFEAT") -> void:
	if _run_is_ended:
		return
	_run_is_ended = true
	# Chests still on the ground are picked up with the run.
	get_tree().call_group(&"chest_drops", &"collect_all")
	# A survival challenge still running (the run was abandoned) is settled as a fall.
	get_tree().call_group(&"survival_challenge", &"settle")
	var summary := build_summary(end_type, get_run_result())
	EventBus.run_ended.emit(end_type, summary)


## How the run went, apart from how it ended: SURVIVED once the victory wave was cleared,
## whatever the end type (abandoning included), DEFEAT before that.
func get_run_result() -> StringName:
	return &"SURVIVED" if victory_reached else &"DEFEAT"


func is_run_ended() -> bool:
	return _run_is_ended


## True when this run cleared more waves than the saved best of its mode and start wave. Read before the
## save adds this run, which happens when run_ended is sent.
func is_new_record() -> bool:
	return waves_cleared > SaveManager.best_wave(mode.id, start_wave)


func build_summary(end_type: StringName, run_result: StringName) -> Dictionary:
	return {
		"end_type": end_type,
		"run_result": run_result,
		"mode": mode.id,
		"wave_index": wave_index,
		"waves_cleared": waves_cleared,
		"run_elapsed": run_elapsed,
		"run_seed": run_seed,
		"victory_reached": victory_reached,
		"chests": _chests_for_summary(),
		"survival_multiplier": survival_multiplier,
		"survival_time": survival_time,
		"gold": gold,
		"mithril": mithril,
		"prestige_pending": prestige_pending,
		"wave_prestige_buffer": wave_prestige_buffer,
		"prestige_gain": PrestigeCalc.prestige_gain(prestige_pending, wave_prestige_buffer, start_mult),
		"start_wave": start_wave,
		"start_mult": start_mult,
		"run_kills": run_kills,
		"run_commander_kills": run_commander_kills,
		"run_gold_earned": run_gold_earned,
		"run_bosses_defeated": run_bosses_defeated,
		"commander_level": commander_level,
		"equipped_weapon": equipped_weapon,
		"new_record": is_new_record(),
		# A run settled after the game was closed mid-run is never built here, so this is always
		# false; the leaderboard leaves such runs out.
		"recovered": false,
		"tutorial": is_tutorial,
		"training": is_training,
		"beginner": is_beginner,
	}


## The run's chests as plain String keys, as the save and the run summary carry them.
func _chests_for_summary() -> Dictionary:
	var chests := {}
	for chest_id in run_chests:
		chests[String(chest_id)] = run_chests[chest_id]
	return chests


func _resolve_run_termination() -> void:
	if _run_is_ended or not _pending_fortress_destroyed:
		return
	end_run(&"FORTRESS_DESTROYED")


func _on_state_changed(new_state: StringName) -> void:
	var left_intro := _current_state == &"BOSS_INTRO" and new_state != &"BOSS_INTRO"
	_current_state = new_state
	# The cooldown stood still during the intro, so the slot is told again what is left.
	if left_intro and weapon_swap_cd > 0.0:
		EventBus.skill_cooldown_changed.emit(SWAP_COOLDOWN_ID, weapon_swap_cd, GameConfig.weapon_swap_cooldown)


func _on_enemy_died(_enemy_type: StringName, _wave_label: int, _gold: int, _xp: float, _mithril: int, _pos: Vector3, killer_source: StringName, hit_by_commander: bool, _in_hazard: bool) -> void:
	if killer_source == &"OTHER":
		return
	run_kills += 1
	if hit_by_commander:
		run_commander_kills += 1


func _on_boss_defeated() -> void:
	run_bosses_defeated += 1
	if not _is_in_hazard() and not is_tutorial and not is_training \
			and WeaponDrop.falls(run_seed, wave_index, mode.sword_chance(wave_index)):
		_drop_sword.call_deferred(wave_index, false)


func _on_prep_started(cleared_wave: int, _prestige_gain: int, _seconds_left: float) -> void:
	# A boss of that wave left its sword already, which _drop_sword sees.
	var wave := mode.single_sword_wave()
	if wave > 0 and cleared_wave >= wave and not is_tutorial and not is_training:
		_drop_sword.call_deferred(wave, true)


func _on_fortress_destroyed() -> void:
	_pending_fortress_destroyed = true
	_resolve_run_termination.call_deferred()


func _on_fortress_hp_changed(new_hp: int, max_hp: int, _delta: int) -> void:
	fortress_hp = new_hp
	fortress_max_hp = max_hp


func _on_commander_hp_changed(hp: int, max_hp: int) -> void:
	var commander := get_tree().get_first_node_in_group(&"commander")
	var health := commander.get(&"health") as HealthComponent if commander != null else null
	commander_hp = health.get_precise_hp() if health != null else float(hp)
	commander_max_hp = float(max_hp)


func _on_emergency_repair_state_changed(charges: int, cooldown: float, heal_pct: float) -> void:
	emg_repair_charges = charges
	emg_repair_cd = cooldown
	emg_repair_heal_pct = heal_pct


func _on_xp_changed(current_xp: float, level: int, _to_next: float, picks: int) -> void:
	xp = current_xp
	commander_level = level
	pending_picks = picks


## Mithril does not carry over between runs.
func _on_run_started() -> void:
	_run_started = true
	xp = 0.0
	commander_level = 0
	pending_picks = 0
	var previous := mithril
	mithril = 0
	if previous != 0:
		EventBus.mithril_changed.emit(0, -previous)
