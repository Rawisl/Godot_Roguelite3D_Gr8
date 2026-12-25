class_name RunStatsRecorder
extends Node
## Numbers of a run, for balancing. Waves overlap, so a wave's counts are what happened from its
## start to the start of the next one; damage dealt, kills and spawns go to the wave the unit came in.
##
## Per wave: commander_level, xp_gained, gold_earned, gold_spent, card_gold, fortress_taken,
## towers_taken, hero_taken, commander_hp_min, commander_max_hp, hero_damage (basic_attack_damage, with the
## weapon effects, plus skill_damage, from active skills and passive cards), tower_damage,
## hero_kills, tower_kills, spawned, stuck_culls, hard_cap_culls, deaths, cards_bought and
## cards_active / cards_passive / cards_stat / cards_tower, swaps, rerolls, potions_bought,
## potions_used, repairs, full_repairs, skill_casts, dodges, top_tower_level, clear_s (game seconds
## from the wave's start to its clear), and on a boss wave boss_alive_s (seconds from the boss's spawn
## to its death) and boss_enraged. fortress_hp_min and fortress_hp_end are the lowest and the last HP of
## the Fortress in the wave, next to fortress_max_hp; held lists the cards in the slots at its end
## ("sky_blade:B", the letter being the rank); fortress_by and hero_by split the damage taken by who dealt it.
## Per run: run_seconds (real seconds, pauses left out), game_seconds (the same at x1 speed), fortress_taken_by and hero_taken_by (the same
## split over the run), cards_offered and cards_picked (times each card came up and was taken),
## damage_by (damage dealt by each card, "sword", "weapon_effect" and "weapon_burn") and casts_by.
##
## At the end of a run that may write the save, the run is queued and sent to the server in the
## background (BalanceLogUpload), for a signed-in player and for a guest alike. No copy is kept on
## the player's machine besides that queue. The wave bot (tests/wave_bot.gd) writes its runs with the same
## build_run, so a player's run and a bot's run have the same fields (tests/wave_bot_export.py).

## Seconds between two looks for new towers to count.
const TOWER_SCAN := 1.0

## Who played the run (its source field).
const SOURCE_PLAYER := "player"
const SOURCE_BOT := "wave_bot"

## The server takes a run of up to 64 KB, counted with a space after every comma and colon. A longer one goes
## out without DETAIL_KEYS in its rows.
const MAX_RUN_BYTES := 64000
const DETAIL_KEYS: Array[StringName] = [&"held", &"fortress_by", &"hero_by"]

## Counts every row carries from its start, so a wave where nothing happened says 0 and all rows have the same fields.
const COUNTS: Array[StringName] = [
	&"xp_gained", &"gold_earned", &"gold_spent", &"card_gold", &"fortress_taken", &"towers_taken", &"hero_taken",
	&"hero_damage", &"basic_attack_damage", &"skill_damage", &"tower_damage", &"hero_kills", &"tower_kills", &"spawned", &"stuck_culls", &"hard_cap_culls",
	&"deaths", &"cards_bought", &"cards_active", &"cards_passive", &"cards_stat", &"cards_tower", &"swaps", &"rerolls",
	&"potions_bought", &"potions_used", &"repairs", &"full_repairs", &"skill_casts", &"dodges",
]

## False keeps the rows in memory only and sends nothing (tests, the wave bot).
var write_log: bool = true
## Sends the runs to the server; tests swap in one with a fake API.
var upload: BalanceLogUpload = BalanceLogUpload.new()

var _rows: Dictionary = {}  # wave index -> row
var _row: Dictionary = {}  # row of the latest wave that started
var _started_at: Dictionary = {}  # wave index -> game time of its start
var _taken_by: Dictionary = {"fortress_taken_by": {}, "hero_taken_by": {}}
var _by_card: Dictionary = {}  # cards_offered, cards_picked, damage_by, casts_by -> {name: count}
var _ranks: Dictionary[StringName, int] = {}  # rank of each card of the offer on the table or taken
var _offer_seen: Array[int] = []  # picks and rerolls used when the last counted offer came
var _gold_seen: int = 0
var _rerolls_seen: int = 0
var _potions_seen: int = 0
var _full_repair_seen: bool = false
var _last_spend: int = 0
var _wallet: int = -1  # gold at the last change, -1 before the first
var _held: Array[StringName] = []  # slotted skills before the latest pick, to tell a swap
var _hooked: Dictionary = {}  # instance id -> true for the health components counted
var _tower_scan_left: float = 0.0
var _run_from: float = 0.0  # game time the run started at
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
	EventBus.reward_offered.connect(_on_reward_offered)
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.fortress_hp_changed.connect(_on_fortress_hp_changed)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.enemy_spawned.connect(_on_enemy_spawned)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.stuck_event_logged.connect(_on_stuck_logged)
	EventBus.boss_enraged.connect(func() -> void: _boss_enraged = true)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.potion_used.connect(func() -> void: add(&"potions_used", 1))
	EventBus.fortress_repaired.connect(func(_amount: int, _charges: int) -> void: add(&"repairs", 1))
	EventBus.skill_cast.connect(func(id: StringName, _slot: int, _lv: int, _o: Vector3, _r: float) -> void:
		add(&"skill_casts", 1)
		_count_card(&"casts_by", _card_name(id), 1))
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


## Game seconds since the run started, so the length of the run at x1 speed.
func get_game_seconds() -> float:
	return snappedf(TimeManager.game_time - _run_from, 0.1)


## Run totals by card: cards_offered, cards_picked, damage_by and casts_by, each {name: count}.
func get_card_totals() -> Dictionary:
	return _by_card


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
	_by_card = {"cards_offered": {}, "cards_picked": {}, "damage_by": {}, "casts_by": {}}
	_ranks.clear()
	_offer_seen.clear()
	_hooked.clear()
	_boss_spawned_at = -1.0
	_boss_enraged = false
	_last_spend = 0
	var gold_manager := get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
	_wallet = gold_manager.gold if gold_manager != null else -1
	_run_from = TimeManager.game_time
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
	_row = _rows[index] if _rows.has(index) else _new_row(index)
	_rows[index] = _row
	_started_at[index] = TimeManager.game_time
	var commander := get_tree().get_first_node_in_group(&"commander")
	var health: HealthComponent = commander.get(&"health") if commander != null else null
	if health != null:
		_row["commander_hp_min"] = health.hp
		_row["commander_max_hp"] = health.max_hp
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Fortress
	if fortress != null:
		_on_fortress_hp_changed(fortress.health.hp, fortress.health.max_hp, 0)
	_note_held()


func _new_row(index: int) -> Dictionary:
	var row := {"wave": index, "fortress_by": {}, "hero_by": {}}
	for key in COUNTS:
		row[String(key)] = 0
	return row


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


func _on_fortress_hp_changed(hp: int, max_hp: int, _delta: int) -> void:
	if _row.is_empty():
		return
	_row["fortress_hp_min"] = mini(int(_row.get("fortress_hp_min", hp)), hp)
	_row["fortress_hp_end"] = hp
	_row["fortress_max_hp"] = max_hp


## An offer is sent again whenever the HUD asks for it, so it only counts after a pick or a reroll.
func _on_reward_offered(cards: Array, _rerolls: int) -> void:
	var rs := _run_state()
	if rs == null:
		return
	var seen: Array[int] = [rs.skill_state.picks_used, rs.skill_state.rerolls_used]
	if cards.is_empty() or seen == _offer_seen:
		return
	_offer_seen = seen
	for card: Dictionary in cards:
		_ranks[card["id"]] = int(card.get("tier", 0))
		_count_card(&"cards_offered", _card_name(card["id"]), 1)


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
	_count_card(&"cards_picked", _card_name(card_id), 1)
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
	_note_held()


func _on_enemy_spawned(enemy: Node) -> void:
	var unit := enemy as Enemy
	if unit == null or unit.besieging:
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
	if amount <= 0 or info == null or info.is_true:
		return
	if info.is_from_commander():
		var row := _row_of(wave)
		_add_to(row, &"hero_damage", amount)
		_add_to(row, &"skill_damage" if _is_from_card(info) else &"basic_attack_damage", amount)
		_count_card(&"damage_by", _dealt_with(info), amount)
	elif not (is_instance_valid(info.source) and info.source is Enemy):
		_add_to(_row_of(wave), &"tower_damage", amount)


## True for a hit of an active skill or a passive card. The rest is the basic attack, with what the weapon adds to it.
func _is_from_card(info: DamageInfo) -> bool:
	return info.is_skill or info.is_passive or info.cause != &""


## What the commander dealt the hit with.
func _dealt_with(info: DamageInfo) -> String:
	if info.cause != &"":
		return _card_name(info.cause)
	if info.is_skill:
		return "skill"
	if info.is_dot:
		return "weapon_burn"
	return "weapon_effect" if info.is_weapon_effect else "sword"


## The card id with its rank, as the skill collection writes it; the plain id of a card never offered.
func _card_name(id: StringName) -> String:
	return String(SkillCard.make_id(id, _ranks[id])) if _ranks.has(id) else String(id)


func _count_card(table: StringName, card: String, amount: int) -> void:
	var counts: Dictionary = _by_card.get_or_add(String(table), {})
	counts[card] = int(counts.get(card, 0)) + amount


func _note_held() -> void:
	if _row.is_empty():
		return
	var rs := _run_state()
	var held: Array[String] = []
	for id in _slotted(rs):
		held.append(String(SkillCard.make_id(id, rs.skill_state.get_tier(id))))
	_row["held"] = held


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
	# The tutorial run and the training room are not real runs, so they leave no log.
	if not write_log or not SaveManager.can_write or summary.get("tutorial", false) or summary.get("training", false):
		return
	var run := build_run(SOURCE_PLAYER, end_type, summary)
	_fit_for_server(run)
	if upload.queue(run):
		upload.flush()


## The run as the balance log keeps it, from the summary of RunState.build_summary. The only place that
## names its fields: the wave bot calls it too.
func build_run(source: String, end_type: StringName, summary: Dictionary) -> Dictionary:
	_count_gold_and_rerolls()
	var run := {
		"source": source,
		"version": GameConfig.game_version,
		"recorded_at": Time.get_datetime_string_from_system(true),
		"seed": int(summary.get("run_seed", 0)),
		"result": String(end_type),
		"mode": String(summary.get("mode", GameModeData.ENDLESS)),
		"beginner": bool(summary.get("beginner", false)),
		"waves_cleared": int(summary.get("waves_cleared", 0)),
		"fortress_taken_by": _taken_by["fortress_taken_by"],
		"hero_taken_by": _taken_by["hero_taken_by"],
		"run_seconds": snappedf(float(summary.get("run_elapsed", 0.0)), 0.1),
		"game_seconds": get_game_seconds(),
		"waves": get_waves(),
	}
	run.merge(_by_card)
	return run


## The server drops a run over its size limit, so a very long one gives up the detail of its rows.
static func _fit_for_server(run: Dictionary) -> void:
	var text := JSON.stringify(run)
	if text.length() + text.count(",") + text.count(":") <= MAX_RUN_BYTES:
		return
	run["waves"] = (run["waves"] as Array).map(func(row: Dictionary) -> Dictionary:
		var short := row.duplicate()
		for key in DETAIL_KEYS:
			short.erase(String(key))
		return short)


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
	if amount <= 0:
		return
	var by_key := "fortress_taken_by" if key == &"fortress_taken" else ("hero_taken_by" if key == &"hero_taken" else "")
	if by_key == "":
		return
	var id := _dealer_of(info)
	var by: Dictionary = _taken_by[by_key]
	by[id] = int(by.get(id, 0)) + amount
	if _row.is_empty():
		return
	var in_wave: Dictionary = _row.get_or_add("fortress_by" if key == &"fortress_taken" else "hero_by", {})
	in_wave[id] = int(in_wave.get(id, 0)) + amount


func _dealer_of(info: DamageInfo) -> String:
	if info == null:
		return "other"
	if info.cause != &"":
		return String(info.cause)
	var unit := info.source as Enemy if is_instance_valid(info.source) else null
	return String(unit.data.id) if unit != null and unit.data != null else "other"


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
