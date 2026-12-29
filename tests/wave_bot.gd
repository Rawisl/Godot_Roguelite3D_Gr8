extends "res://tests/cheat_main.gd"
## Wave bot: plays main.tscn by itself and writes what happened, one JSON line per run. The line has the
## fields of a player's balance log (RunStatsRecorder.build_run) and, under "bot", its arguments and what
## only the bot measures; wave_bot_export.py writes the runs as a CSV with the columns of balance_logs.
## Nothing reaches the save, the cloud or the leaderboard (see cheat_main.gd).
##
## Arguments after "--" on the command line:
##   --seed=N          run seed (default 1)
##   --mode=afk        the commander stays where it is and does nothing
##   --mode=frontline  the commander fights like a player (see below), swings and uses its skills
##                     and Battle Cry as soon as they are ready (default)
##   --no-early        never call a wave early (default: every wave is called as soon as the next wave
##                     button is available, also during combat)
##   --waves=N         stop after N waves are cleared (default 20)
##   --speed=N         time scale during combat, 1..3 (default 3)
##   --cap-upgrades=N  repeatable cap purchases in the test profile (default 0)
##   --soak            gold for every build and upgrade, the Fortress and the commander kept alive
##   --keep-alive      the Fortress and the commander kept alive, nothing else changed: the
##                     economy and the towers stay those of a real run, so the damage split can
##                     be measured over many waves
##                     and a boss that reached Enrage put down, to check that every wave ends and
##                     how many units get stuck
##   --game-mode=ID    rules, waves and map of the run: endless (default), campaign, nightmare,
##                     cave (the underground map), dark_point (the map in the dark) or inferno
##                     (its stone throwers are left alone). A mode that
##                     ends at the victory wave stops there
##   --bosses=W:ID,... the boss waves of the run and their bosses instead of the ones its seed draws, such as
##                     3:gatebreaker,9:iron_wall,18:night_blade: to compare a boss wave with its neighbours
##   --out=PATH        append the JSON line to this file too (default: print only)
##
## The waves run on their own clock (no Start wave button) and PREP only comes
## before wave 1 and after a boss, so the bot also spends its gold each time a wave starts,
## The bot only builds in the opening PREP: Arrow and Cannon in turn on the wall slots until the free
## placements are used. In Frontline mode it also plays like a player:
## - it buys reward cards every CARD_CHECK game seconds while it has the gold: passive cards first, then
##   active skill cards until it holds _actives_before_towers skills, then tower upgrade cards;
## - it picks its target as _pick_target says: a boss on the walls, a unit at the Fortress, a unit that
##   got past it, a boss on it, the nearest unit; it walks to the target's hit shape, not its origin;
## - it dodges a telegraphed swing, stomp or blast it stands in, DODGE_LEAD before the hit;
## - it keeps up to the most healing potions it may carry: it buys them whenever it is inside the
##   fortress quarter (after a fall, or on a trip through the gate in a PREP), keeps their price aside
##   when it buys cards, and drinks one below POTION_AT of its health;
## - after a revive it walks to the gate and goes back out as soon as the gate lets it.
## - a skill has one level, so a held one never comes back: with every active or passive slot full it
##   swaps the lowest tier skill of that group for a higher tier card of the offer; when no card of the
##   offer is worth buying at any price and no swap waits, it rerolls once while it can still pay a
##   card afterwards;
## - it takes the skill a boss's wheel gives: into the open slot, else over its lowest tier skill when the won
##   card is of a higher tier;
## - under REPAIR_AT of the Fortress health it walks back and uses the emergency repair; inside the
##   quarter under FULL_REPAIR_AT it buys the full repair.
## With a window (no --headless) the run goes on when the window loses focus; Esc still pauses it.
## Test rules, not game rules: a fall costs the Fortress nothing, the commander comes back at once, and
## a commander stuck off the mesh on its way is put back on it.
## In the campaign a fall still costs the Fortress the share the mode sets.
## The bot does not aim the inferno's stone throwers. Only their stones hurt Viêm Long in the air, so there a stone
## counts as landed every STONE_EVERY seconds it can be hit, about what a player on a thrower manages.
## The Hazard Trial is skipped, and so is what follows the victory wave of the campaign and the dark point.
## On the dark point the bot goes for units in the dark as well, and gives no blood at the Living Altar.
## Damage is counted as it lands on enemies, after resist and armour: hero_damage is every hit from
## the commander (sword, skills, Battle Cry, its burn), tower_damage every other hit from the
## player's side (tower projectiles, Cannon blasts, tower burn), other_damage units hurting each
## other. TRUE damage (culls, the soak's boss assist) is not counted. hero_pct is the hero share
## of hero + tower damage, the SRS target being about 70%. Last hits are counted apart (hero_kills,
## tower_kills) for the gold economy.
## A wave counts as hung when its combat lasts past the hard cap plus its spawn duration plus
## HANG_MARGIN game seconds; the run then stops.

const CaveGame := preload("res://levels/cave/cave_game.gd")
const DarkPointGame := preload("res://levels/dark_point/dark_point_game.gd")
const InfernoGame := preload("res://levels/inferno/inferno_game.gd")

## The modes the bot can play as they are in the game. A mode with its own map belongs here only once
## _set_up_mode lays that map.
const GAME_MODES: Array[StringName] = [
	GameModeData.CAMPAIGN, GameModeData.ENDLESS, GameModeData.NIGHTMARE, GameModeData.CAVE,
	GameModeData.DARK_POINT, GameModeData.INFERNO,
]

const HANG_MARGIN := 60.0
## A unit this close to the Fortress or the commander counts as near, for idle_s and peak_near.
const NEAR_RANGE := 25.0
## The tail of a wave, for lone_s: this many units or fewer on the whole map, none queued, no boss, and the next
## wave further away than this.
const LONE_UNITS := 3
const LONE_NEXT_WAVE := 2.0
const FRONTLINE_REACH := 1.8
const FRONTLINE_SPEED := 5.0
const SKILL_REACH := 4.0
const SOAK_GOLD := 100000
## Game seconds between two looks at the reward cards.
const CARD_CHECK := 2.0
## Most cards bought in one look.
const CARDS_PER_CHECK := 5
## Game seconds before the hit when the bot dodges a telegraph; under the dodge i-frames (0.3 s).
const DODGE_LEAD := 0.2
## Extra distance around a telegraph area that still counts as inside it.
const DODGE_MARGIN := 0.5
## A common swing faster than this is not dodged although it shows its cone, so results stay
## comparable with the runs made when only slow swings showed one.
const QUICK_SWING := 0.6
## Share of max health under which the bot drinks a potion.
const POTION_AT := 0.4
## Seconds between two stones on the inferno's dragon while it can be hit.
const STONE_EVERY := 5.0
## Units this close to the Fortress are fought first, the boss too.
const DEFEND_RADIUS := 12.0
## A unit that got past the commander is chased once it is this close to the Fortress.
const LEAK_RADIUS := 35.0
## Active skills the bot gets before it puts tower upgrades first: every active slot.
var _actives_before_towers: int = GameConfig.skill_slots_active
## Fortress health share under which the bot goes back to repair it.
const REPAIR_AT := 0.5
## Fortress health share under which the bot buys the full repair while inside the quarter.
const FULL_REPAIR_AT := 0.6
## Seconds of walking without UNSTICK_DISTANCE of progress before the commander is put back on the mesh.
const UNSTICK_AFTER := 1.5
const UNSTICK_DISTANCE := 0.5

var seed_value := 1
var mode := &"frontline"
var max_waves := 20
var speed := 3
var soak := false
var keep_alive := false
var cap_upgrades := 0
var out_path := ""
var game_mode: StringName = GameModeData.ENDLESS
var early := true
var bosses: Dictionary[int, StringName] = {}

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
var _stone_wait := STONE_EVERY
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
## Planned dodges: game seconds left and where the hit comes from.
var _dodges: Array[Dictionary] = []
var _dodge_count := 0
var _deaths := 0
var _potions_bought := 0
var _potions_used := 0
var _swaps := 0
## Cards the boss wheels gave, and how many of them went into a slot.
var _wheel_cards: Array[String] = []
var _wheel_taken := 0
var _repairs := 0
var _full_repairs := 0
## Walk progress, to notice a commander that cannot get anywhere.
var _walk_anchor := Vector3.INF
var _walk_stuck := 0.0
## The unit that got past the commander and is being chased (_leaked_unit).
var _chased: Enemy
var _unsticks := 0
## Towers whose damage is counted, by instance id, and run gold earned at the last look.
var _towers_hooked := {}
var _gold_seen := 0
var _rerolls := 0
## Combat seconds of the run when the current boss came in, -1 when none is up.
var _boss_spawned_at := -1.0
## True while the pause menu is open because someone asked for it.
var _paused_by_hand := false


func _enter_tree() -> void:
	_read_args()
	# The tutorial would hold the first build; this bot never plays it.
	var tutorial := get_node_or_null(^"Gameplay/TutorialService")
	if tutorial != null:
		tutorial.get_parent().remove_child(tutorial)
		tutorial.queue_free()
	if not _set_up_mode():
		return
	# Test rules of the bot, not of the game: a fall costs the Fortress nothing and the commander comes
	# back at once, so a run measures the waves and not the falls.
	GameConfig.revive_fortress_cost_pct = 0.0
	GameConfig.revive_countdown = 0.01
	# No Hazard Trial: the unstick step would carry the commander out of the room and hang the wave.
	GameConfig.hazard_event_chance = 0.0
	GameConfig.hazard_event_step_min = 0.0
	GameConfig.hazard_event_step_max = 0.0
	GameConfig.hazard_event_max_misses = 1000000
	super._enter_tree()


## Hands over the run config of the asked mode and puts its map in. False when the bot cannot play it:
## the bot quits instead of measuring another mode under that name.
func _set_up_mode() -> bool:
	if game_mode not in GAME_MODES:
		push_error("[bot] cannot play game mode '%s', use: %s" % [game_mode, ", ".join(GAME_MODES)])
		_finished = true
		get_tree().quit(2)
		return false
	var config := RunLoader.build_config({"CMD_LEVEL_CAP": cap_upgrades}, seed_value)
	config.mode = GameModeData.load_mode(game_mode)
	config.start_mult *= config.mode.prestige_mult
	RunLoader.mode_id = game_mode
	RunLoader.hand_over(config)
	if config.mode.ends_at_victory:
		max_waves = mini(max_waves, GameConfig.victory_wave)
	match game_mode:
		GameModeData.CAVE:
			CaveGame.dress_run(self)
		GameModeData.DARK_POINT:
			DarkPointGame.lay_level(self)
		GameModeData.INFERNO:
			InfernoGame.dress_run(self)
	return true


## The game opens its pause menu when the window loses focus. Nobody plays this run, so it goes on; a pause
## that was already there stays. GameState is an autoload, so it has opened the menu by now.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not _paused_by_hand:
		GameState.resume()


func _ready() -> void:
	super._ready()
	# Sent while the tree is paused too.
	get_tree().process_frame.connect(func() -> void: _paused_by_hand = TimeManager.has_pause_reason(TimeManager.REASON_USER))
	if game_mode == GameModeData.DARK_POINT:
		DarkPointGame.dress_hud(self)
	_wm = get_node(^"Gameplay/WaveManager") as WaveManager
	_rs = get_node(^"Gameplay/RunState") as RunState
	_build = get_node(^"Gameplay/BuildService") as BuildService
	_wm.enable_victory_screen = false
	if not bosses.is_empty():
		_wm.fixed_bosses = bosses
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
	EventBus.town_state_changed.connect(func(inside: bool) -> void: _town_exits += int(not inside))
	EventBus.commander_died.connect(func() -> void:
		_deaths += 1
		_add_to_wave(&"deaths", 1))
	EventBus.xp_gained.connect(func(amount: float, _cmd: bool) -> void: _add_to_wave(&"xp_gained", amount))
	EventBus.melee_telegraph_started.connect(_on_melee_telegraph)
	EventBus.boss_wheel_opened.connect(_on_boss_wheel_opened, CONNECT_DEFERRED)


func _start_run() -> void:
	super._start_run()
	_rs.run_seed = seed_value
	# The first PREP queue was built before the seed was set.
	_wm._build_spawn_queue_for_wave(_wm.current_wave)
	_started = true
	print("[bot] seed %d, %s, mode %s, %d waves at x%d%s%s%s" % [seed_value, game_mode, mode, max_waves, speed, ", soak" if soak else "", ", keep-alive" if keep_alive else "", ", early" if early else ""])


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
			"no-early": early = false
			"march": GameConfig.lane_march_mult = float(value)
			"cap-upgrades": cap_upgrades = maxi(0, int(value))
			"out": out_path = value
			"game-mode": game_mode = StringName(value)
			"bosses":
				for pair in value.split(",", false):
					bosses[int(pair.get_slice(":", 0))] = StringName(pair.get_slice(":", 1))


func _physics_process(delta: float) -> void:
	if _finished or _wm == null or not _started or not is_inside_tree():
		return
	if _commander == null or not is_instance_valid(_commander):
		_commander = get_tree().get_first_node_in_group(&"commander") as Node3D
	if _fortress == null or not is_instance_valid(_fortress):
		_fortress = get_tree().get_first_node_in_group(&"fortress") as Node3D
	_hook_towers()
	_count_gold()
	# Saves are blocked in this scene, so a save the run makes (after a fall) opens a notice; the bot
	# closes it as a player would, since an open dialog keeps the gate shut.
	if ScreenManager.has_dialog():
		ScreenManager.close_all_dialogs()
	if soak or keep_alive:
		_keep_alive()
	if soak:
		_assist_enraged_boss()
	_throw_stones(delta)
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
			_track_pressure(delta)
			if mode == &"frontline":
				if not _leave_town(delta):
					_drink_if_low()
					_run_dodges(delta)
					if not _repair_fortress(delta):
						_frontline_step(delta)
			var limit := GameConfig.wave_hard_cap + _wm.get_spawn_duration(_wm.current_wave) + HANG_MARGIN
			if _combat_time > limit:
				_wave_row["hung"] = true
				_print_hang()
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


## The commander picks a target (see _pick_target), walks to the nearest point of its hit shape and
## swings at it.
func _frontline_step(delta: float) -> void:
	if not is_inside_tree():
		return
	if _commander == null or bool(_commander.get(&"is_dead")) or bool(_commander.get(&"is_dodging")):
		return
	var target := _pick_target()
	if target == null:
		return
	# A wide body (the centipede) is reached at its surface, not at its origin.
	var to := target.get_hit_point(_commander.global_position) - _commander.global_position
	to.y = 0.0
	if to.length() > FRONTLINE_REACH:
		_walk_to(target.global_position if to.length() > SKILL_REACH * 2.0 else _commander.global_position + to, delta)
	_commander.call(&"face_toward", to)
	# Skills when a unit is close: each slot goes as soon as it is ready, then Battle Cry.
	if to.length() <= SKILL_REACH:
		for slot in 3:
			_commander.call(&"_try_skill", slot)
		_commander.call(&"_try_battle_cry")
	if not bool(_commander.get(&"is_attacking")) and not bool(_commander.get(&"is_using_skill")):
		_commander.call(&"_try_attack")


## In order: a boss going for the Fortress or a tower; a unit within DEFEND_RADIUS of the Fortress; a
## unit that got past the commander toward the Fortress (within LEAK_RADIUS of it), nearest to the
## Fortress first; a boss on the commander; the nearest unit; the boss when nothing else is left.
func _pick_target() -> Enemy:
	var boss: Enemy = null
	var nearest: Enemy = null
	var nearest_d := INF
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Enemy
		if e == null or not e.can_be_targeted():
			continue
		if e.is_boss():
			boss = e
			continue
		var d := e.global_position.distance_squared_to(_commander.global_position)
		if d < nearest_d:
			nearest_d = d
			nearest = e
	var pick := _boss_on_structures(boss)
	if pick == null:
		pick = _fortress_threat()
	if pick == null:
		pick = _leaked_unit()
	if pick == null and boss != null and boss.current_target == _commander:
		pick = boss
	if pick == null:
		pick = nearest
	return pick if pick != null else boss


## The unit nearest to the Fortress among those that are closer to it than the commander and within
## LEAK_RADIUS of it: it got past the commander and walks on to the walls. The one already chased stays in,
## also once the commander is the closer one: a caster that stands off would otherwise be dropped and picked
## again at every step, with lanes all round the Fortress.
func _leaked_unit() -> Enemy:
	if _fortress == null or not is_instance_valid(_fortress):
		return null
	var hero_d := _commander.global_position.distance_squared_to(_fortress.global_position)
	var best: Enemy = null
	var best_d := LEAK_RADIUS * LEAK_RADIUS
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Enemy
		if e == null or not e.can_be_targeted() or e.is_boss():
			continue
		var d := e.global_position.distance_squared_to(_fortress.global_position)
		if (d < hero_d or e == _chased) and d < best_d:
			best_d = d
			best = e
	_chased = best
	return best


## Soak only: a boss that reached Enrage is put down, so the soak keeps checking the waves after
## it instead of waiting on a fight the bot cannot win. Counted in boss_assists.
func _assist_enraged_boss() -> void:
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(&"boss"):
		var boss := node as Enemy
		if boss != null and not boss.is_dead and bool(boss.get(&"is_enraged")):
			_boss_assists += 1
			boss.health.take_damage(DamageInfo.true_damage(boss.health.max_hp * 10))


## A stone on the inferno's dragon now and then while it flies (see the rules at the top).
func _throw_stones(delta: float) -> void:
	for node in get_tree().get_nodes_in_group(&"boss"):
		if node.get(&"flying") == true and node.get(&"untouchable") == false and node.has_signal(&"stone_hit"):
			_stone_wait -= delta
			if _stone_wait <= 0.0:
				_stone_wait = STONE_EVERY
				node.emit_signal(&"stone_hit")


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
	# Check of the repair behaviour: BOT_FORTRESS_HP=N@W puts the Fortress at N health when wave W
	# starts (W is 1 when left out).
	if OS.has_environment("BOT_FORTRESS_HP") and _fortress != null:
		var parts := OS.get_environment("BOT_FORTRESS_HP").split("@")
		var at_wave := int(parts[1]) if parts.size() > 1 else 1
		var fh := _fortress.get(&"health") as HealthComponent
		if index == at_wave and fh != null:
			fh.hp = clampi(int(parts[0]), 1, fh.max_hp)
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
	if enemy != null and enemy.is_boss():
		_boss_spawned_at = _combat_total
		var entry := _wm.get_boss_entry(enemy.spawn_wave)
		row["boss"] = String(entry if entry != &"" else _wm.get_boss_id(enemy.spawn_wave))
	if enemy != null and enemy.health != null and not enemy.health.damaged.is_connected(_on_unit_damaged):
		enemy.health.damaged.connect(_on_unit_damaged.bind(enemy.spawn_wave))


## HP an enemy lost to one hit, sorted by source; see the header for the three groups.
func _on_unit_damaged(amount: int, info: DamageInfo, wave: int) -> void:
	if amount <= 0 or info == null or info.is_true:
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
	# Seconds the boss lived, from its spawn, against the Enrage time (enrage_warn_time plus
	# enrage_countdown_time); boss_enraged marks a boss that was put down after Enrage.
	if _boss_spawned_at >= 0.0:
		_wave_row["boss_alive_s"] = snappedf(_combat_total - _boss_spawned_at, 0.1)
	_boss_spawned_at = -1.0
	_wave_row["boss_enraged"] = 1.0 if bool(_wm.get(&"_boss_enraged_this_wave")) else 0.0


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
	# The boss reward is paid the same frame the wave clears: count it before the row is kept. The row
	# itself is kept, not a copy, so what comes until the next wave starts still lands in it.
	_count_gold()
	_waves.append(row)
	print("[bot] wave_cleared %d" % index)
	if index >= max_waves:
		_finish(&"DONE")


## The run as the balance log of a player keeps it, field for field: the run's RunStatsRecorder writes both.
func _build_run() -> Dictionary:
	var recorder := get_tree().get_first_node_in_group(&"run_stats_recorder") as RunStatsRecorder if is_inside_tree() else null
	if recorder == null:
		push_error("[bot] no RunStatsRecorder: the run has no balance log")
		return {}
	var end_type := _end_type()
	return recorder.build_run(RunStatsRecorder.SOURCE_BOT, end_type, _rs.build_summary(end_type, _rs.get_run_result()))


## The end type a player's run would have: a bot stopped before the end of the map left its run.
func _end_type() -> StringName:
	if _result == &"FORTRESS_DESTROYED":
		return _result
	return GameState.VICTORY if _rs.mode.ends_at_victory and _rs.waves_cleared >= GameConfig.victory_wave else &"ABANDONED"


## Rows of the waves that started with what only the bot measures; the rest is in the rows of the run.
func _bot_rows(run: Dictionary) -> Array[Dictionary]:
	var shared := {}
	for row: Dictionary in run.get("waves", []):
		shared[int(row["wave"])] = row
	var keys := _rows.keys()
	keys.sort()
	var result: Array[Dictionary] = []
	for wave in keys:
		var own: Dictionary = _rows[wave].duplicate()
		for key in shared.get(wave, {}):
			if key != "wave":
				own.erase(key)
		result.append(own)
	return result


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
	_enter_town(town, delta)


## Plans a dodge for a blast or stomp circle the commander stands in.
func _on_telegraph(_kind: StringName, position: Vector3, radius: float, duration: float) -> void:
	if mode != &"frontline" or _commander == null or not is_instance_valid(_commander):
		return
	var flat := _commander.global_position - position
	flat.y = 0.0
	if flat.length() <= radius + DODGE_MARGIN:
		_dodges.append({"left": maxf(0.0, duration - DODGE_LEAD), "from": position})


## Plans a dodge for a telegraphed swing that reaches the commander from the front of the unit.
func _on_melee_telegraph(kind: StringName, origin: Vector3, forward: Vector3, reach: float,
		_arc_deg: float, _width: float, duration: float) -> void:
	if kind == Enemy.SWING_MARK and duration < QUICK_SWING:
		return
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


## Adds to a per-wave count of the latest wave that started; waves overlap, so a wave's numbers are
## what happened from its start to the start of the next one.
func _add_to_wave(key: StringName, amount: float) -> void:
	if _wave_row.is_empty():
		return
	_wave_row[key] = float(_wave_row.get(key, 0.0)) + amount


func _hook_towers() -> void:
	for node in get_tree().get_nodes_in_group(&"tower"):
		var tower := node as Tower
		if tower == null or _towers_hooked.has(tower.get_instance_id()) or tower.health == null:
			continue
		_towers_hooked[tower.get_instance_id()] = true
		tower.health.damaged.connect(func(amount: int, _info: DamageInfo) -> void: _add_to_wave(&"towers_taken", amount))


## Gold earned (kills, wave and boss rewards, bonuses) since the last look, from the run's own count.
func _count_gold() -> void:
	if _rs == null:
		return
	var earned: int = _rs.run_gold_earned
	if earned > _gold_seen:
		_add_to_wave(&"gold_earned", earned - _gold_seen)
	_gold_seen = earned


func _on_reward_offered(cards: Array, _rerolls: int) -> void:
	_offer = cards


## Buys cards while the gold lasts, in the order of _card_rank, then makes one swap up if one waits. A
## pick that is refused ends the look.
func _buy_cards() -> void:
	if not is_inside_tree():
		return
	var gold_manager := get_node_or_null(^"Gameplay/GoldManager") as GoldManager
	if gold_manager == null:
		return
	EventBus.reward_offer_requested.emit()
	var bought := 0
	for i in CARDS_PER_CHECK:
		var card := _cheapest_card(gold_manager.gold - _potion_reserve())
		if card.is_empty():
			break
		var before := gold_manager.gold
		var offer_before := _offer
		EventBus.reward_pick_requested.emit(card.get("id", &""), card.get("kind", &""), int(card.get("level", 1)))
		if _offer == offer_before:
			break
		_count_card(card, before - gold_manager.gold)
		bought += 1
	var swaps_before := _swaps
	_swap_up(gold_manager)
	if bought == 0 and _swaps == swaps_before:
		_reroll_if_stuck(gold_manager)


func _count_card(card: Dictionary, paid: int) -> void:
	_cards_bought += 1
	_card_gold += paid
	_add_to_wave(&"cards_bought", 1)
	_add_to_wave(StringName("cards_" + _card_kind(card)), 1)


## Nothing on the offer is worth buying at any price and no swap up waits on it: one reroll, as a
## player would, when the gold minus the potion reserve still covers a card of the cheapest tier
## after it. A card that is only too dear for now is saved for, not rerolled away.
func _reroll_if_stuck(gold_manager: GoldManager) -> void:
	if not _swap_target().is_empty() or not _cheapest_card(1 << 30).is_empty():
		return
	var service := get_tree().get_first_node_in_group(&"reward_service")
	if service == null:
		return
	var price: int = service.call(&"get_reroll_price")
	var config := service.get(&"config") as RewardConfig
	var cheapest_card: int = config.card_price(RewardConfig.Tier.C, SkillData.Kind.STAT) if config != null else 0
	if price + cheapest_card > gold_manager.gold - _potion_reserve():
		return
	if OS.has_environment("BOT_TRACE"):
		var seen := []
		for card: Dictionary in _offer:
			seen.append("%s/%s/t%d/%d swap=%s rank=%d" % [card.get("id"), card.get("kind"), int(card.get("tier", 0)), int(card.get("price", 0)), _needs_swap(card), _card_rank(card)])
		var st := _skill_state()
		print("[bot] reroll %d gold %d active %s passive %s offer %s" % [price, gold_manager.gold, st.active, st.passive, seen])
	var offer_before := _offer
	EventBus.reward_reroll_requested.emit()
	EventBus.reward_offer_requested.emit()
	if _offer != offer_before:
		_rerolls += 1
		_add_to_wave(&"rerolls", 1)


## With gold left over, the card of _swap_target takes the slot of the lowest tier skill of its group.
func _swap_up(gold_manager: GoldManager) -> void:
	var state := _skill_state()
	if OS.has_environment("BOT_TRACE") and state != null:
		var seen := []
		for card: Dictionary in _offer:
			seen.append("%s/%s/t%d/%d" % [card.get("id"), card.get("kind"), int(card.get("tier", 0)), int(card.get("price", 0))])
		print("[bot] swap check: active %s passive %s tiers %s gold %d offer %s" % [state.active, state.passive, state.tiers, gold_manager.gold, seen])
	var target := _swap_target()
	if target.is_empty() or int(target.card.get("price", 0)) > gold_manager.gold - _potion_reserve():
		return
	var data := target.card.get("data") as SkillData
	var before := gold_manager.gold
	var offer_before := _offer
	EventBus.reward_swap_requested.emit(data.id, target.slot)
	if _offer != offer_before:
		_swaps += 1
		_count_card(target.card, before - gold_manager.gold)
	elif OS.has_environment("BOT_TRACE"):
		print("[bot] swap refused: %s into slot %d" % [data.id, target.slot])


## The cheapest card of the offer that needs a swap and is of a higher tier than the lowest tier skill
## of its full group (active or passive), and the slot of that skill: {"card", "slot"}; empty when
## there is none.
func _swap_target() -> Dictionary:
	var state := _skill_state()
	var best: Dictionary = {}
	for card: Dictionary in _offer:
		if not _needs_swap(card):
			continue
		if not best.is_empty() and int(card.get("price", 0)) >= int(best.card.get("price", 0)):
			continue
		var data := card.get("data") as SkillData
		var group := state.active if data.kind == SkillData.Kind.ACTIVE else state.passive
		var slot := _lowest_tier_slot(state, group)
		if int(card.get("tier", 0)) > state.get_tier(group[slot]):
			best = {"card": card, "slot": slot}
	return best


## The wheel waits for the player: the bot leaves it at once and tells it where the won skill goes.
func _on_boss_wheel_opened(_cards: Array[StringName], result: Dictionary) -> void:
	var slot: int = result.get("slot", -1)
	var state := _skill_state()
	if slot == -1 and state != null and not result.get("held", []).is_empty():
		var lowest := _lowest_tier_slot(state, state.active)
		if state.get_tier(state.active[lowest]) < int(result["tier"]):
			slot = lowest
	_wheel_cards.append(String(result["card"]))
	_wheel_taken += int(slot != -1)
	for screen: BossWheelScreen in find_children("*", "BossWheelScreen", true, false):
		screen.close_with(slot)


func _lowest_tier_slot(state: RunSkillState, group: Array[StringName]) -> int:
	var low := 0
	for i in group.size():
		if state.get_tier(group[i]) < state.get_tier(group[low]):
			low = i
	return low


## The card to buy with this gold, the cheapest of the best kind (see _card_rank). A card that would
## need a swap is left to _swap_up, and a tower card whose tower fell since the offer was drawn cannot be taken.
func _cheapest_card(gold: int) -> Dictionary:
	var best: Dictionary = {}
	var best_rank := 99
	# While a swap up waits on the offer, only passive cards are bought: the rest of the gold is kept for it.
	var saving := not _swap_target().is_empty()
	var service := get_tree().get_first_node_in_group(&"reward_service") as RewardService
	for card: Dictionary in _offer:
		var price := int(card.get("price", 0))
		if price > gold or _needs_swap(card):
			continue
		if service != null and not service.can_offer_id(card.get("id", &"")):
			continue
		if saving and _card_rank(card) != 0:
			continue
		var rank := _card_rank(card)
		if best.is_empty() or rank < best_rank or (rank == best_rank and price < int(best.get("price", 0))):
			best = card
			best_rank = rank
	return best


## Passive cards always come first. Then active skills until the bot holds _actives_before_towers of
## them, then tower upgrades ahead of more actives; stat cards last.
## active, passive, stat or tower, for the per-wave card counts.
func _card_kind(card: Dictionary) -> String:
	var data := card.get("data") as SkillData
	if data != null and data.tower_upgrade:
		return "tower"
	return String(card.get("kind", &"")).to_lower()


func _card_rank(card: Dictionary) -> int:
	var data := card.get("data") as SkillData
	if data != null and data.kind == SkillData.Kind.PASSIVE:
		return 0
	var tower := data != null and data.tower_upgrade
	var active: bool = card.get("kind", &"") == &"ACTIVE"
	var towers_first := _active_skills_held() >= _actives_before_towers
	if tower:
		return 1 if towers_first else 2
	if active:
		return 2 if towers_first else 1
	return 3


## True when taking the card needs a full slot group to give up a skill.
func _needs_swap(card: Dictionary) -> bool:
	var data := card.get("data") as SkillData
	var state := _skill_state()
	if data == null or state == null or not data.is_slotted():
		return false
	if state.active.has(data.id) or state.passive.has(data.id):
		return false
	return state.free_slot_index(data.kind) == -1


func _skill_state() -> RunSkillState:
	var rs := get_node_or_null(^"Gameplay/RunState") as RunState
	return rs.get(&"skill_state") as RunSkillState if rs != null else null


func _active_skills_held() -> int:
	var state := _skill_state()
	if state == null:
		return 0
	return state.active.filter(func(id: StringName) -> bool: return id != &"").size()


## Under REPAIR_AT of its health the Fortress is repaired: the bot walks back next to it and uses the
## emergency repair while a charge and the Mithril allow. True while it is on the way.
func _repair_fortress(delta: float) -> bool:
	if _fortress == null or not is_instance_valid(_fortress):
		return false
	var health := _fortress.get(&"health") as HealthComponent
	var repair := get_tree().get_first_node_in_group(EmergencyRepair.GROUP) as EmergencyRepair
	if health == null or repair == null or float(health.hp) >= float(health.max_hp) * REPAIR_AT:
		return false
	var reasons := repair.get_denial_reasons()
	if OS.has_environment("BOT_TRACE") and Engine.get_physics_frames() % 60 == 0:
		print("[bot] fortress %d/%d, repair refused: %s, charges %d" % [health.hp, health.max_hp, reasons, repair.charges])
	if reasons.is_empty():
		if _build.repair_fortress():
			_repairs += 1
		return false
	if reasons.size() != 1 or reasons[0] != EmergencyRepair.REASON_NOT_NEAR:
		return _go_buy_full_repair(delta)
	# "Near the Fortress" is the ReturnZone in front of its wall, not the Fortress itself.
	var zone := get_tree().current_scene.find_child("ReturnZone", true, false) as Node3D
	var goal := zone.global_position if zone != null else _fortress.global_position
	if OS.has_environment("BOT_TRACE") and Engine.get_physics_frames() % 60 == 0:
		print("[bot] repair walk: at %s goal %s" % [_commander.global_position, goal])
	_walk_to(goal, delta)
	return true


## Where a stuck commander is put: the nearest mesh point when the mesh leads from there to goal,
## else the deploy point in front of the Fortress (a piece of mesh cut off from the goal).
func _unstuck_position(map: RID, from: Vector3, goal: Vector3) -> Vector3:
	var on_mesh := NavigationServer3D.map_get_closest_point(map, from)
	var path := NavigationServer3D.map_get_path(map, on_mesh, goal, true)
	var reaches := not path.is_empty() and Vector2(path[-1].x - goal.x, path[-1].z - goal.z).length() < 1.0
	if reaches and on_mesh.distance_to(from) > 0.1:
		return on_mesh
	var locator := _commander.get_node_or_null(^"DeployLocator") as DeployLocator
	return locator.find_deploy_position() if locator != null else on_mesh


## One step toward goal along the navigation mesh of the arena, so walls and lanes do not stop the
## bot; a straight step when the map has no path. Test rule: a commander that gets nowhere for
## UNSTICK_AFTER seconds (knocked off the mesh, or on a piece of it cut off from the goal) is moved,
## see _unstuck_position.
func _walk_to(goal: Vector3, delta: float) -> void:
	var from := _commander.global_position
	var next := goal
	var map := get_viewport().world_3d.navigation_map
	var has_map := map.is_valid() and not NavigationServer3D.map_get_regions(map).is_empty()
	if _walk_anchor == Vector3.INF or from.distance_to(_walk_anchor) > UNSTICK_DISTANCE:
		_walk_anchor = from
		_walk_stuck = 0.0
	else:
		_walk_stuck += delta
	if has_map and _walk_stuck >= UNSTICK_AFTER:
		_commander.global_position = _unstuck_position(map, from, goal)
		_walk_anchor = Vector3.INF
		_unsticks += 1
		return
	if has_map:
		var path := NavigationServer3D.map_get_path(map, from, goal, true)
		for point in path:
			var flat := point - from
			flat.y = 0.0
			if flat.length() > 0.3:
				next = point
				break
	var to := next - from
	to.y = 0.0
	if to.length() < 0.01:
		return
	_commander.global_position += to.normalized() * minf(FRONTLINE_SPEED * delta, to.length())


## With no emergency repair left, a trip into the quarter for the shop's full repair while the gate is
## open and the gold allows. True while it is on the way.
func _go_buy_full_repair(delta: float) -> bool:
	var supplies := _supplies()
	var town := _commander.get(&"town_state") as TownState
	if supplies == null or town == null:
		return false
	if supplies.repair_used or not (get_node(^"Gameplay/GoldManager") as GoldManager).can_afford(GameConfig.full_repair_price):
		return false
	if town.gate_refusal() != TownState.REASON_NONE:
		return false
	return _enter_town(town, delta)


## One step toward the fortress quarter and through its gate. A gate with no spot in front of it is a ring
## round the home zone (the dark point): it is walked across anywhere, and TownState takes the commander in.
## The mesh stops short of that line, so the last steps go straight.
## False when the map has no way in.
func _enter_town(town: TownState, delta: float) -> bool:
	var area := TownArea.find(get_tree())
	if area == null:
		return false
	if area.outside_gate == null:
		if area.gate == null:
			return false
		if absf(area.gate.offset_of(_commander.global_position).x) <= TownGate.REACH:
			_step_straight(area.gate.global_position, delta)
		else:
			_walk_to(area.gate.global_position, delta)
	elif town.is_near_gate():
		town.try_use_gate()
	else:
		_walk_to(area.outside_gate.global_position, delta)
	return true


## Inside the quarter, under FULL_REPAIR_AT of its health, the Fortress gets the shop's full repair.
func _buy_full_repair() -> void:
	var supplies := _supplies()
	if supplies == null or _fortress == null or not is_instance_valid(_fortress):
		return
	var health := _fortress.get(&"health") as HealthComponent
	if health == null or float(health.hp) >= float(health.max_hp) * FULL_REPAIR_AT:
		return
	if supplies.buy(TownSupplies.FULL_REPAIR):
		_full_repairs += 1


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
	if area == null:
		return true
	if OS.has_environment("BOT_TRACE") and Engine.get_physics_frames() % 60 == 0:
		print("[bot] in town near %s refusal %s paused %s/%s dialog %s landing %s dead %s" % [town.is_near_gate(), town.gate_refusal(), TimeManager.is_paused, get_tree().paused, ScreenManager.has_dialog(), town.is_landing(), _commander.get(&"is_dead")])
	_buy_potions()
	_buy_full_repair()
	if area.inside_gate == null:
		_walk_out_of_ring(town, delta)
		return true
	if town.is_near_gate():
		town.try_use_gate()
		return true
	_step_straight(area.inside_gate.global_position, delta)
	town.clamp_position()
	return true


## Out of a home zone whose whole edge is the gate: straight toward the unit the bot goes for next, else
## toward the deploy point. TownState lets the commander out as it crosses the line.
func _walk_out_of_ring(town: TownState, delta: float) -> void:
	var target := _pick_target()
	var locator := _commander.get_node_or_null(^"DeployLocator") as DeployLocator
	if target == null and locator == null:
		return
	_step_straight(target.global_position if target != null else locator.find_deploy_position(), delta)
	town.clamp_position()


func _step_straight(goal: Vector3, delta: float) -> void:
	var to := goal - _commander.global_position
	to.y = 0.0
	_commander.global_position += to.normalized() * minf(FRONTLINE_SPEED * delta, to.length())


## Pace and pressure of a wave, to compare spawn changes: seconds in combat with no unit within
## NEAR_RANGE of the Fortress or the commander (idle_s), the most units there at once (peak_near), and seconds with
## only the last LONE_UNITS of a wave left and nothing about to come (lone_s).
func _track_pressure(delta: float) -> void:
	var near := 0
	var alive := 0
	var boss_up := false
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy == null or bool(enemy.get(&"is_dead")):
			continue
		alive += 1
		boss_up = boss_up or node.is_in_group(&"boss")
		if _flat_dist(enemy, _fortress) <= NEAR_RANGE or _flat_dist(enemy, _commander) <= NEAR_RANGE:
			near += 1
	if near == 0:
		_wave_row["idle_s"] = float(_wave_row.get("idle_s", 0.0)) + delta
	_wave_row["peak_near"] = maxi(int(_wave_row.get("peak_near", 0)), near)
	if alive in range(1, LONE_UNITS + 1) and not boss_up and _wm.spawn_queue.is_empty() and _wm.wave_timer > LONE_NEXT_WAVE:
		_wave_row["lone_s"] = float(_wave_row.get("lone_s", 0.0)) + delta


func _flat_dist(a: Node3D, b: Node3D) -> float:
	if b == null or not is_instance_valid(b):
		return INF
	var d := a.global_position - b.global_position
	d.y = 0.0
	return d.length()


func _finish(result: StringName) -> void:
	if _finished:
		return
	_finished = true
	_result = result
	TimeManager.reset_time_scale()
	var run := _build_run()
	var own := {
		"seed": seed_value, "game_mode": String(game_mode), "mode": String(mode), "speed": speed, "soak": soak, "keep_alive": keep_alive, "early": early, "cap_upgrades": cap_upgrades,
		"hero_damage": _hero_damage, "tower_damage": _tower_damage, "other_damage": _other_damage,
		"hero_pct": 100.0 * float(_hero_damage) / float(maxi(1, _hero_damage + _tower_damage)),
		"hero_kills": _hero_kills, "tower_kills": _tower_kills,
		"result": String(result), "waves_cleared": _waves.size(),
		"spawned": _spawned_total, "stuck_culls": _stuck_culls, "hard_cap_culls": _hard_cap_culls,
		"idle_s": snappedf(_waves.reduce(func(sum: float, w: Dictionary) -> float: return sum + float(w.get("idle_s", 0.0)), 0.0), 0.1),
		"lone_s": snappedf(_waves.reduce(func(sum: float, w: Dictionary) -> float: return sum + float(w.get("lone_s", 0.0)), 0.0), 0.1),
		"peak_near": _waves.reduce(func(m: int, w: Dictionary) -> int: return maxi(m, int(w.get("peak_near", 0))), 0),
		"cull_pct": 100.0 * float(_stuck_culls + _hard_cap_culls) / float(maxi(1, _spawned_total)),
		"commander_level": _levels_at, "top_tower_level": _tower_level_at,
		"skill_casts": _skill_casts, "boss_assists": _boss_assists, "retreats": _retreats,
		"cards_bought": _cards_bought, "card_gold": _card_gold, "town_exits": _town_exits,
		"dodges": _dodge_count, "deaths": _deaths, "potions_bought": _potions_bought, "potions_used": _potions_used,
		"swaps": _swaps, "wheel_cards": _wheel_cards, "wheel_taken": _wheel_taken, "rerolls": _rerolls, "repairs": _repairs, "full_repairs": _full_repairs, "unsticks": _unsticks,
		"hung": _waves.any(func(w: Dictionary) -> bool: return w.get("hung", false)) or result == &"WAVE_HUNG",
		"short_waves": _waves.filter(func(w: Dictionary) -> bool: return float(w.get("combat_s", 0.0)) + 0.05 < float(w.get("min_duration", 0.0))).map(func(w: Dictionary) -> int: return int(w.wave)),
		"waves": _bot_rows(run),
	}
	run["bot"] = own
	var line := JSON.stringify(run)
	print("[bot] RESULT ", line)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.READ_WRITE if FileAccess.file_exists(out_path) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(line)
			f.close()
	get_tree().quit(0 if result == &"DONE" else 1)


## What is still on the map when a wave hangs, to see which unit the bot never got to.
func _print_hang() -> void:
	print("[bot] HANG wave %d, alive %d, queue %d, commander at %s, target %s" % [
			_wm.current_wave, _wm.enemies_alive, _wm.spawn_queue.size(), _commander.global_position, _pick_target()])
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Enemy
		if e == null or e.health == null:
			continue
		print("[bot] HANG unit %s (wave %d) at %s, hp %d/%d, targetable %s" % [
				e.data.id if e.data != null else &"?", e.spawn_wave, e.global_position, e.health.hp, e.health.max_hp, e.can_be_targeted()])
