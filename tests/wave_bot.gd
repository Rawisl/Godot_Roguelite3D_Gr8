extends "res://tests/cheat_main.gd"
## Wave bot: plays main.tscn by itself and writes what happened, one JSON line per run.
## Nothing reaches the save, the cloud or the leaderboard (see cheat_main.gd).
##
## Arguments after "--" on the command line:
##   --seed=N          run seed (default 1)
##   --mode=afk        the commander stays where it is and does nothing
##   --mode=frontline  the commander walks to the nearest unit, swings at it and uses its skills
##                     and Battle Cry as soon as they are ready; it keeps 6 m from a boss while
##                     other units are left, then fights the boss; (default)
##   --early           call every wave as soon as the next wave button is available, also during
##                     combat (default: the bot never calls, the wave clock starts each wave)
##   --waves=N         stop after N waves are cleared (default 20)
##   --speed=N         time scale during combat, 1..3 (default 3)
##   --cap-upgrades=N  repeatable cap purchases in the test profile (default 0)
##   --soak            gold for every build and upgrade, the Fortress and the commander kept alive
##   --keep-alive      the Fortress and the commander kept alive, nothing else changed: the
##                     economy and the towers stay those of a real run, so the damage split can
##                     be measured over many waves
##                     and a boss that reached Enrage put down, to check that every wave ends and
##                     how many units get stuck
##   --out=PATH        append the JSON line to this file too (default: print only)
##
## The waves run on their own clock (no Start wave button) and PREP only comes
## before wave 1 and after a boss, so the bot also spends its gold each time a wave starts,
## The bot only builds in the opening PREP: Arrow and Cannon in turn on the wall slots until the free
## placements are used. In Frontline mode it also plays like a player:
## - it buys reward cards every CARD_CHECK game seconds while it has the gold: active skill cards until
##   it holds ACTIVES_BEFORE_TOWERS skills, then tower upgrade cards first, the cheapest of the best kind;
## - it meets a boss that heads for the Fortress or a tower, and otherwise fights first a unit or a boss
##   within DEFEND_RADIUS of the Fortress;
## - it dodges a telegraphed swing, stomp or blast it stands in, DODGE_LEAD before the hit;
## - it keeps up to the most healing potions it may carry: it buys them whenever it is inside the
##   fortress quarter (after a fall, or on a trip through the gate in a PREP), keeps their price aside
##   when it buys cards, and drinks one below POTION_AT of its health;
## - after a revive it walks to the gate and goes back out as soon as the gate lets it.
## The Hazard Trial is skipped.
## Damage is counted as it lands on enemies, after resist and armour: hero_damage is every hit from
## the commander (sword, skills, Battle Cry, its burn), tower_damage every other hit from the
## player's side (tower projectiles, Cannon blasts, tower burn), other_damage units hurting each
## other. TRUE damage (culls, the soak's boss assist) is not counted. hero_pct is the hero share
## of hero + tower damage, the SRS target being about 70%. Last hits are counted apart (hero_kills,
## tower_kills) for the gold economy.
## A wave counts as hung when its combat lasts past the hard cap plus its spawn duration plus
## HANG_MARGIN game seconds; the run then stops.

const HANG_MARGIN := 60.0
const FRONTLINE_REACH := 1.8
const FRONTLINE_SPEED := 5.0
const SKILL_REACH := 4.0
const BOSS_KEEP_AWAY := 6.0
const SOAK_GOLD := 100000
## Game seconds between two looks at the reward cards.
const CARD_CHECK := 2.0
## Most cards bought in one look.
const CARDS_PER_CHECK := 5
## Game seconds before the hit when the bot dodges a telegraph; under the dodge i-frames (0.3 s).
const DODGE_LEAD := 0.2
## Extra distance around a telegraph area that still counts as inside it.
const DODGE_MARGIN := 0.5
## Share of max health under which the bot drinks a potion.
const POTION_AT := 0.4
## Units this close to the Fortress are fought first, the boss too.
const DEFEND_RADIUS := 12.0
## Active skills the bot gets before it puts tower upgrades first.
const ACTIVES_BEFORE_TOWERS := 2

var seed_value := 1
var mode := &"frontline"
var max_waves := 20
var speed := 3
var soak := false
var keep_alive := false
var cap_upgrades := 0
var out_path := ""
var early := false

var _wm: WaveManager
var _rs: RunState
var _build: BuildService
var _commander: Node3D
var _fortress: Node3D
## PREPs announced so far and the last one the bot played.
var _prep_count := 0
var _prep_done_for := -1
var _next_wave := 1
var _next_wave_available := false
## True only while the bot's own next wave request is being handled.
var _calling := false
## Combat seconds of the whole run, for the length of each wave.
var _combat_total := 0.0
## Rows of the waves that started, by wave index; waves can overlap.
var _rows := {}
var _combat_time := 0.0
var _finished := false
var _result := &"RUNNING"
var _waves: Array[Dictionary] = []
var _wave_row: Dictionary = {}
var _spawned_total := 0
var _stuck_culls := 0
var _hard_cap_culls := 0
var _cannon_turn := false
var _boss_assists := 0
var _started := false
var _retreats := 0
var _skill_casts := 0
var _levels_at := {}
var _tower_level_at := {}
var _hero_damage := 0
var _tower_damage := 0
var _other_damage := 0
var _hero_kills := 0
var _tower_kills := 0
var _offer: Array = []
var _card_timer := 0.0
var _cards_bought := 0
var _card_gold := 0
var _town_exits := 0
## Fortress damage by unit id, and the wave each unit came from, for the report.
var _fortress_damage := {}
var _fortress_hooked := false
## Planned dodges: game seconds left and where the hit comes from.
var _dodges: Array[Dictionary] = []
var _dodge_count := 0
var _deaths := 0
var _potions_bought := 0
var _potions_used := 0
## Damage the commander took, by unit id.
var _hero_taken := {}
var _hero_hooked: Node = null


func _enter_tree() -> void:
	_read_args()
	# The tutorial would hold the first build; this bot never plays it.
	var tutorial := get_node_or_null(^"Gameplay/TutorialService")
	if tutorial != null:
		tutorial.get_parent().remove_child(tutorial)
		tutorial.queue_free()
	RunLoader.hand_over(RunLoader.build_config({"CMD_LEVEL_CAP": cap_upgrades}, seed_value))
	super._enter_tree()


func _ready() -> void:
	super._ready()
	_wm = get_node(^"Gameplay/WaveManager") as WaveManager
	_rs = get_node(^"Gameplay/RunState") as RunState
	_build = get_node(^"Gameplay/BuildService") as BuildService
	_wm.enable_victory_screen = false
	EventBus.enemy_spawned.connect(_on_enemy_spawned)
	EventBus.prep_started.connect(func(_w: int, _gain: int, _left: float) -> void: _prep_count += 1)
	EventBus.next_wave_available_changed.connect(func(available: bool) -> void: _next_wave_available = available)
	EventBus.stuck_event_logged.connect(_on_stuck_logged)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.wave_started.connect(_on_wave_started.unbind(1))
	EventBus.commander_hp_changed.connect(_on_commander_hp_changed)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.reward_offered.connect(_on_reward_offered)
	EventBus.skill_cast.connect(func(_id: StringName, _slot: int, _lv: int, _o: Vector3, _r: float) -> void: _skill_casts += 1)
	EventBus.fortress_destroyed.connect(func() -> void: _finish(&"FORTRESS_DESTROYED"))
	EventBus.telegraph_started.connect(_on_telegraph)
	EventBus.commander_died.connect(func() -> void: _deaths += 1)
	EventBus.melee_telegraph_started.connect(_on_melee_telegraph)


func _start_run() -> void:
	super._start_run()
	_rs.run_seed = seed_value
	# The first PREP queue was built before the seed was set.
	_wm._build_spawn_queue_for_wave(_wm.current_wave)
	_started = true
	print("[bot] seed %d, mode %s, %d waves at x%d%s%s%s" % [seed_value, mode, max_waves, speed, ", soak" if soak else "", ", keep-alive" if keep_alive else "", ", early" if early else ""])


func _read_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		var key := parts[0]
		var value := parts[1] if parts.size() > 1 else ""
		match key:
			"seed": seed_value = int(value)
			"mode": mode = StringName(value)
			"waves": max_waves = int(value)
			"speed": speed = clampi(int(value), 1, 3)
			"soak": soak = true
			"keep-alive": keep_alive = true
			"early": early = true
			"cap-upgrades": cap_upgrades = maxi(0, int(value))
			"out": out_path = value


func _physics_process(delta: float) -> void:
	if _finished or _wm == null or not _started or not is_inside_tree():
		return
	if _commander == null or not is_instance_valid(_commander):
		_commander = get_tree().get_first_node_in_group(&"commander") as Node3D
	if _fortress == null or not is_instance_valid(_fortress):
		_fortress = get_tree().get_first_node_in_group(&"fortress") as Node3D
	if _commander != null and _hero_hooked != _commander:
		var ch := _commander.get(&"health") as HealthComponent
		if ch != null:
			ch.damaged.connect(_on_hero_damaged)
			_hero_hooked = _commander
	if _fortress != null and not _fortress_hooked:
		var fh := _fortress.get(&"health") as HealthComponent
		if fh != null:
			fh.damaged.connect(_on_fortress_damaged)
			_fortress_hooked = true
	# Saves are blocked in this scene, so a save the run makes (after a fall) opens a notice; the bot
	# closes it as a player would, since an open dialog keeps the gate shut.
	if ScreenManager.has_dialog():
		ScreenManager.close_all_dialogs()
	if soak or keep_alive:
		_keep_alive()
	if soak:
		_assist_enraged_boss()
	match _wm.wave_state:
		Enums.WaveState.PREP:
			_play_prep()
			if mode == &"frontline":
				_shop_trip(delta)
		Enums.WaveState.COMBAT, Enums.WaveState.BOSS_COMBAT:
			if TimeManager.get_time_scale() != speed:
				TimeManager.set_time_scale(speed)
			_combat_time += delta
			_combat_total += delta
			if mode == &"frontline":
				if not _leave_town(delta):
					_drink_if_low()
					_run_dodges(delta)
					_frontline_step(delta)
			var limit := GameConfig.wave_hard_cap + _wm.get_spawn_duration(_wm.current_wave) + HANG_MARGIN
			if _combat_time > limit:
				_wave_row["hung"] = true
				_finish(&"WAVE_HUNG")
	if mode == &"frontline":
		_card_timer -= delta
		if _card_timer <= 0.0:
			_card_timer = CARD_CHECK
			_buy_cards()
	if early:
		_call_next_wave()


func _call_next_wave() -> void:
	if _finished or not _next_wave_available:
		return
	# The opening PREP is played first, so the starter gold is spent before wave 1.
	if _wm.wave_state == Enums.WaveState.PREP and _prep_done_for != _prep_count:
		return
	_calling = true
	EventBus.next_wave_requested.emit()
	_calling = false


func _play_prep() -> void:
	if _prep_done_for == _prep_count:
		return
	if _commander == null:
		return
	_prep_done_for = _prep_count
	if OS.has_environment("BOT_TRACE"):
		EventBus.build_denied.connect(func(r: StringName, sh: int) -> void: print("[bot] denied ", r, " ", sh), CONNECT_ONE_SHOT)
		print("[bot] prep before wave ", _next_wave, " gold ", (get_node(^"Gameplay/GoldManager") as GoldManager).gold)
	if soak:
		# Strong towers so units die the normal way; the soak checks movement, not the economy.
		(get_node(^"Gameplay/GoldManager") as GoldManager).gold = SOAK_GOLD
	_spend_gold()


func _spend_gold() -> void:
	if not is_inside_tree():
		return
	# Towers are free and only go up in the opening PREP: Arrow and Cannon in turn on the wall
	# slots until the free placements are used. Later PREPs have nothing to build.
	var slots: Array[Slot] = []
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot != null:
			slots.append(slot)
	for slot in slots:
		if slot.state == Enums.SlotState.EMPTY and _build.get_placements_left() > 0:
			var type := &"cannon" if _cannon_turn else &"arrow"
			if _build.build(slot.slot_id, type):
				_cannon_turn = not _cannon_turn


func _record_tower_levels(wave: int) -> void:
	if not is_inside_tree():
		return
	var top := 0
	for node in get_tree().get_nodes_in_group(&"tower"):
		var tower := node as Tower
		if tower != null:
			top = maxi(top, tower.level)
	_tower_level_at[wave] = top


## The commander walks to the nearest unit it may hit and swings at it.
func _frontline_step(delta: float) -> void:
	if not is_inside_tree():
		return
	if _commander == null or bool(_commander.get(&"is_dead")) or bool(_commander.get(&"is_dodging")):
		return
	var target: Enemy = null
	var best := INF
	var boss: Enemy = null
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Enemy
		if e == null or not e.can_be_targeted():
			continue
		# The boss is fought only when no other unit is left, from outside its reach.
		if e.is_boss():
			boss = e
			continue
		var d := e.global_position.distance_squared_to(_commander.global_position)
		if d < best:
			best = d
			target = e
	# A boss going for the Fortress or a tower is met on its way; then a unit at the Fortress, the one
	# nearest to it; a boss at the Fortress is fought at once.
	var defend := _boss_on_structures(boss)
	if defend == null:
		defend = _fortress_threat()
	if defend != null:
		if defend.is_boss():
			boss = null
		target = defend
	var away := Vector3.ZERO
	if boss != null:
		away = _commander.global_position - boss.global_position
		away.y = 0.0
	if target == null and boss != null:
		target = boss
	elif boss != null and away.length() < BOSS_KEEP_AWAY:
		_commander.global_position += away.normalized() * FRONTLINE_SPEED * delta
		return
	if target == null:
		return
	var to := target.global_position - _commander.global_position
	to.y = 0.0
	if target != boss and boss != null and (target.global_position - boss.global_position).length() < BOSS_KEEP_AWAY:
		return
	if to.length() > FRONTLINE_REACH:
		var step := to.normalized() * FRONTLINE_SPEED * delta
		var next: Vector3 = _commander.global_position + step
		_commander.global_position = next
	_commander.call(&"face_toward", to)
	# Skills when a unit is close: each slot goes as soon as it is ready, then Battle Cry.
	if to.length() <= SKILL_REACH:
		for slot in 3:
			_commander.call(&"_try_skill", slot)
		_commander.call(&"_try_battle_cry")
	if not bool(_commander.get(&"is_attacking")) and not bool(_commander.get(&"is_using_skill")):
		_commander.call(&"_try_attack")


## Soak only: a boss that reached Enrage is put down, so the soak keeps checking the waves after
## it instead of waiting on a fight the bot cannot win. Counted in boss_assists.
func _assist_enraged_boss() -> void:
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(&"boss"):
		var boss := node as Enemy
		if boss != null and not boss.is_dead and bool(boss.get(&"is_enraged")):
			_boss_assists += 1
			boss.health.take_damage(DamageInfo.new(boss.health.max_hp * 10, Enums.DamageType.TRUE))


func _keep_alive() -> void:
	if _fortress != null:
		var h := _fortress.get(&"health") as HealthComponent
		if h != null and h.hp < h.max_hp:
			h.hp = h.max_hp
	if _commander != null:
		var h := _commander.get(&"health") as HealthComponent
		if h != null and h.hp > 0 and h.hp < h.max_hp:
			h.hp = h.max_hp


func _on_wave_started(index: int) -> void:
	print("[bot] wave_started %d (%s)" % [index, "called" if _calling else "clock"])
	_next_wave = index + 1
	_combat_time = 0.0
	_wave_row = {"wave": index, "spawned": 0, "stuck_culls": 0, "hard_cap_culls": 0, "combat_start": _combat_total}
	_rows[index] = _wave_row
	_record_tower_levels(index)
	# PREP is rare now: spend the gold earned by last hits as each wave starts.
	_spend_gold.call_deferred()
	if is_instance_valid(_commander):
		_wave_row["commander_hp_min"] = _commander.health.hp
		_wave_row["commander_max_hp"] = _commander.health.max_hp


## The row of that wave, or the latest one for units that carry no wave of their own.
func _row_of(wave: int) -> Dictionary:
	return _rows.get(wave, _wave_row)


func _on_enemy_spawned(unit: Node) -> void:
	_spawned_total += 1
	var enemy := unit as Enemy
	var row := _row_of(enemy.spawn_wave if enemy != null else 0)
	row["spawned"] = int(row.get("spawned", 0)) + 1
	if enemy != null and enemy.health != null and not enemy.health.damaged.is_connected(_on_unit_damaged):
		enemy.health.damaged.connect(_on_unit_damaged.bind(enemy.spawn_wave))


## HP an enemy lost to one hit, sorted by source; see the header for the three groups.
func _on_unit_damaged(amount: int, info: DamageInfo, wave: int) -> void:
	if amount <= 0 or info == null or info.damage_type == Enums.DamageType.TRUE:
		return
	var key := "tower_damage"
	if info.is_from_commander():
		key = "hero_damage"
		_hero_damage += amount
	elif is_instance_valid(info.source) and info.source is Enemy:
		key = "other_damage"
		_other_damage += amount
	else:
		_tower_damage += amount
	var row := _row_of(wave)
	row[key] = int(row.get(key, 0)) + amount


func _on_commander_hp_changed(current_hp: int, max_hp: int) -> void:
	if not _wave_row.has("commander_hp_min"):
		return
	if _wm.wave_state != Enums.WaveState.COMBAT and _wm.wave_state != Enums.WaveState.BOSS_COMBAT:
		return
	_wave_row["commander_hp_min"] = mini(current_hp, int(_wave_row["commander_hp_min"]))
	_wave_row["commander_max_hp"] = max_hp


func _on_boss_defeated() -> void:
	_wave_row["boss_clear_s"] = snappedf(_combat_time, 0.1)


func _on_stuck_logged(tier: int, _type: StringName, _pos: Vector3, wave: int) -> void:
	if tier == 4:
		_stuck_culls += 1
		var row := _row_of(wave)
		row["stuck_culls"] = int(row.get("stuck_culls", 0)) + 1


func _on_enemy_died(_id: StringName, wave: int, _g: int, _x: float, _m: int, _p: Vector3, killer: StringName, _c: bool, in_hazard: bool) -> void:
	# Last hits feed the gold economy only; the 70/30 target is read from the damage above.
	if not in_hazard and (killer == &"HERO" or killer == &"TOWER"):
		var key := "hero_kills" if killer == &"HERO" else "tower_kills"
		if killer == &"HERO":
			_hero_kills += 1
		else:
			_tower_kills += 1
		var row := _row_of(wave)
		row[key] = int(row.get(key, 0)) + 1
	if killer == &"OTHER" and _wm.wave_state != Enums.WaveState.PREP and _combat_time >= GameConfig.wave_hard_cap:
		_hard_cap_culls += 1
		_wave_row["hard_cap_culls"] = int(_wave_row.get("hard_cap_culls", 0)) + 1


func _on_wave_cleared(index: int) -> void:
	var xp := _wm.get_xp_tracker()
	var level: int = int(xp.commander_level) if xp != null else 0
	_levels_at[index] = level
	var row := _row_of(index)
	row["combat_s"] = snappedf(_combat_total - float(row.get("combat_start", 0.0)), 0.1)
	row["commander_level"] = level
	row["min_duration"] = _wm.get_spawn_duration(index)
	_waves.append(row.duplicate())
	print("[bot] wave_cleared %d" % index)
	if index >= max_waves:
		_finish(&"DONE")


func _supplies() -> TownSupplies:
	return _commander.get(&"town_supplies") as TownSupplies if _commander != null else null


## Gold kept aside for the potions still missing from a full carry.
func _potion_reserve() -> int:
	var supplies := _supplies()
	if supplies == null:
		return 0
	return maxi(0, GameConfig.potion_max_carry - supplies.potions) * GameConfig.potion_price


func _buy_potions() -> void:
	var supplies := _supplies()
	if supplies == null:
		return
	while supplies.buy(TownSupplies.POTION):
		_potions_bought += 1


func _drink_if_low() -> void:
	var supplies := _supplies()
	var health := _commander.get(&"health") as HealthComponent
	if supplies == null or health == null or supplies.potions <= 0:
		return
	if float(health.hp) < float(health.max_hp) * POTION_AT and supplies.use_potion():
		_potions_used += 1


## In a PREP, a trip through the gate to fill the potion carry when the gold allows, then back out.
func _shop_trip(delta: float) -> void:
	var supplies := _supplies()
	var town := _commander.get(&"town_state") as TownState if _commander != null else null
	var gold_manager := get_node_or_null(^"Gameplay/GoldManager") as GoldManager
	if supplies == null or town == null or gold_manager == null:
		return
	var wants := supplies.potions < GameConfig.potion_max_carry and gold_manager.can_afford(GameConfig.potion_price)
	if town.in_town:
		_leave_town(delta)
		return
	if not wants:
		return
	var area := TownArea.find(get_tree())
	if area == null or area.outside_gate == null:
		return
	if town.is_near_gate():
		town.try_use_gate()
		return
	var to := area.outside_gate.global_position - _commander.global_position
	to.y = 0.0
	_commander.global_position += to.normalized() * minf(FRONTLINE_SPEED * delta, to.length())


## Plans a dodge for a blast or stomp circle the commander stands in.
func _on_telegraph(_kind: StringName, position: Vector3, radius: float, duration: float) -> void:
	if mode != &"frontline" or _commander == null or not is_instance_valid(_commander):
		return
	var flat := _commander.global_position - position
	flat.y = 0.0
	if flat.length() <= radius + DODGE_MARGIN:
		_dodges.append({"left": maxf(0.0, duration - DODGE_LEAD), "from": position})


## Plans a dodge for a telegraphed swing that reaches the commander from the front of the unit.
func _on_melee_telegraph(_kind: StringName, origin: Vector3, forward: Vector3, reach: float,
		_arc_deg: float, _width: float, duration: float) -> void:
	if mode != &"frontline" or _commander == null or not is_instance_valid(_commander):
		return
	var to := _commander.global_position - origin
	to.y = 0.0
	if to.length() <= reach + DODGE_MARGIN and to.dot(forward) >= 0.0:
		_dodges.append({"left": maxf(0.0, duration - DODGE_LEAD), "from": origin})


func _run_dodges(delta: float) -> void:
	if _commander == null or bool(_commander.get(&"is_dead")):
		_dodges.clear()
		return
	for i in range(_dodges.size() - 1, -1, -1):
		_dodges[i]["left"] -= delta
		if _dodges[i]["left"] > 0.0:
			continue
		var from: Vector3 = _dodges[i]["from"]
		_dodges.remove_at(i)
		# With no move key held the dodge steps back from the aim, so aim at the threat.
		var toward := from - _commander.global_position
		toward.y = 0.0
		if toward.length() > 0.01:
			_commander.set(&"aim_dir", toward.normalized())
		var before := bool(_commander.get(&"is_dodging"))
		_commander.call(&"_try_dodge", get_viewport().get_camera_3d())
		if not before and bool(_commander.get(&"is_dodging")):
			_dodge_count += 1


func _on_hero_damaged(amount: int, info: DamageInfo) -> void:
	var unit := info.source as Enemy if info != null else null
	var key := String(unit.data.id) if unit != null and unit.data != null else "other"
	_hero_taken[key] = int(_hero_taken.get(key, 0)) + amount


func _on_fortress_damaged(amount: int, info: DamageInfo) -> void:
	var unit := info.source as Enemy if info != null else null
	var key := String(unit.data.id) if unit != null and unit.data != null else "other"
	_fortress_damage[key] = int(_fortress_damage.get(key, 0)) + amount


func _on_reward_offered(cards: Array, _rerolls: int) -> void:
	_offer = cards


## Buys cards while the gold lasts: the cheapest active skill card, else the cheapest card. A pick
## that is refused (a full slot group would need a swap) ends the look.
func _buy_cards() -> void:
	if not is_inside_tree():
		return
	var gold_manager := get_node_or_null(^"Gameplay/GoldManager") as GoldManager
	if gold_manager == null:
		return
	EventBus.reward_offer_requested.emit()
	for i in CARDS_PER_CHECK:
		var card := _cheapest_card(gold_manager.gold - _potion_reserve())
		if card.is_empty():
			return
		var before := gold_manager.gold
		var offer_before := _offer
		EventBus.reward_pick_requested.emit(card.get("id", &""), card.get("kind", &""), int(card.get("level", 1)))
		if _offer == offer_before:
			return
		_cards_bought += 1
		_card_gold += before - gold_manager.gold


## The card to buy with this gold: a tower upgrade first (the offer only holds one while a tower of
## its type can still go up), then an active skill, then any card; the cheapest of the best kind.
func _cheapest_card(gold: int) -> Dictionary:
	var best: Dictionary = {}
	var best_rank := 99
	for card: Dictionary in _offer:
		var price := int(card.get("price", 0))
		if price > gold:
			continue
		var rank := _card_rank(card)
		if best.is_empty() or rank < best_rank or (rank == best_rank and price < int(best.get("price", 0))):
			best = card
			best_rank = rank
	return best


## Active skills come first until the bot holds ACTIVES_BEFORE_TOWERS of them, then tower upgrades.
func _card_rank(card: Dictionary) -> int:
	var data := card.get("data") as SkillData
	var tower := data != null and data.tower_upgrade
	var active: bool = card.get("kind", &"") == &"ACTIVE"
	var towers_first := _active_skills_held() >= ACTIVES_BEFORE_TOWERS
	if tower:
		return 0 if towers_first else 1
	if active:
		return 1 if towers_first else 0
	return 2


func _active_skills_held() -> int:
	var rs := get_node_or_null(^"Gameplay/RunState") as RunState
	var state := rs.get(&"skill_state") as RunSkillState if rs != null else null
	if state == null:
		return 0
	return state.active.filter(func(id: StringName) -> bool: return id != &"").size()


## The boss when it heads for the Fortress or a tower, null otherwise.
func _boss_on_structures(boss: Enemy) -> Enemy:
	if boss == null or not is_instance_valid(boss) or boss.current_target == null:
		return null
	var target := boss.current_target
	if target.is_in_group(&"fortress") or target.is_in_group(&"tower"):
		return boss
	return null


## The unit nearest to the Fortress among those within DEFEND_RADIUS of it, the boss included; null
## when none is.
func _fortress_threat() -> Enemy:
	if _fortress == null or not is_instance_valid(_fortress):
		return null
	var best: Enemy = null
	var best_d := DEFEND_RADIUS * DEFEND_RADIUS
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Enemy
		if e == null or not e.can_be_targeted():
			continue
		var d := e.global_position.distance_squared_to(_fortress.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


## After a revive the commander is inside the fortress quarter: it walks to the gate and goes out as
## soon as the gate lets it. True while it is still inside.
func _leave_town(delta: float) -> bool:
	var town := _commander.get(&"town_state") as TownState
	if town == null or not town.in_town:
		return false
	var area := TownArea.find(get_tree())
	if area == null or area.inside_gate == null:
		return true
	if OS.has_environment("BOT_TRACE") and Engine.get_physics_frames() % 60 == 0:
		print("[bot] in town near %s refusal %s paused %s/%s dialog %s landing %s dead %s" % [town.is_near_gate(), town.gate_refusal(), TimeManager.is_paused, get_tree().paused, ScreenManager.has_dialog(), town.is_landing(), _commander.get(&"is_dead")])
	_buy_potions()
	if town.is_near_gate():
		if town.try_use_gate():
			_town_exits += 1
		return true
	var to := area.inside_gate.global_position - _commander.global_position
	to.y = 0.0
	_commander.global_position += to.normalized() * minf(FRONTLINE_SPEED * delta, to.length())
	town.clamp_position()
	return true


func _finish(result: StringName) -> void:
	if _finished:
		return
	_finished = true
	_result = result
	TimeManager.reset_time_scale()
	var row := {
		"seed": seed_value, "mode": String(mode), "speed": speed, "soak": soak, "keep_alive": keep_alive, "early": early, "cap_upgrades": cap_upgrades,
		"hero_damage": _hero_damage, "tower_damage": _tower_damage, "other_damage": _other_damage,
		"hero_pct": 100.0 * float(_hero_damage) / float(maxi(1, _hero_damage + _tower_damage)),
		"hero_kills": _hero_kills, "tower_kills": _tower_kills,
		"result": String(result), "waves_cleared": _waves.size(),
		"spawned": _spawned_total, "stuck_culls": _stuck_culls, "hard_cap_culls": _hard_cap_culls,
		"cull_pct": 100.0 * float(_stuck_culls + _hard_cap_culls) / float(maxi(1, _spawned_total)),
		"commander_level": _levels_at, "top_tower_level": _tower_level_at,
		"skill_casts": _skill_casts, "boss_assists": _boss_assists, "retreats": _retreats,
		"cards_bought": _cards_bought, "card_gold": _card_gold, "town_exits": _town_exits,
		"fortress_damage": _fortress_damage, "dodges": _dodge_count, "deaths": _deaths, "potions_bought": _potions_bought, "potions_used": _potions_used, "hero_taken": _hero_taken,
		"hung": _waves.any(func(w: Dictionary) -> bool: return w.get("hung", false)) or result == &"WAVE_HUNG",
		"short_waves": _waves.filter(func(w: Dictionary) -> bool: return float(w.get("combat_s", 0.0)) + 0.05 < float(w.get("min_duration", 0.0))).map(func(w: Dictionary) -> int: return int(w.wave)),
		"waves": _waves,
		"last_wave": _wave_row,
	}
	var line := JSON.stringify(row)
	print("[bot] RESULT ", line)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.READ_WRITE if FileAccess.file_exists(out_path) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(line)
			f.close()
	get_tree().quit(0 if result == &"DONE" else 1)
