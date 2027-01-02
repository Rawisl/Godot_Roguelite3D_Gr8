class_name CoopHostRun
extends Node
## The real run on the co-op server: the run of its map without its HUD, its lessons and its commander. The waves,
## the towers and the Fortress are those of a normal run; the players' stand-ins (CoopHeroProxy) take the
## commander's place, and what the players ask for (CoopProtocol.Ask) lands here.
##
## Towers belong to everybody: the free placements are one pool, and so are the cards that raise towers. There are
## as many cards of a kind as it still has levels to give, and one that lies on a player's table is out of the pool
## until that player takes it or draws again.

## What a server has nobody to show to, or what belongs to a player's own machine.
const NOT_HERE: Array[NodePath] = [^"Hud", ^"Gameplay/TutorialService", ^"Gameplay/BeginnerMarks", ^"Gameplay/BeginnerRun",
	^"Gameplay/BeginnerStage", ^"Gameplay/CommanderSpawner", ^"Gameplay/RewardService", ^"Gameplay/RunStatsRecorder",
	^"Gameplay/BossWheelService"]
const WORLD_EVERY := 0.25
## An emergency repair comes no sooner after the last one than this share of its cooldown: the players'
## clocks are not quite the server's.
const COOLDOWN_SLACK := 0.9
## Seconds the vote for a wave waits for a player nothing is heard of: long enough to load the run.
const VOTE_PATIENCE := 15.0

signal relayed(index: int, args: Array)
## Something for the clients to see (CoopProtocol.show).
signal shown(what: Array)
signal over

var run_seed := 0
var map: StringName = GameModeData.CAMPAIGN
var level: Node
var waves: WaveManager
var fortress: Fortress
var builds: BuildService
var relay := CoopRelay.new()
var scenery := CoopScenery.new()
var ended := false
## False while the map is still being loaded.
var is_open := false
var _run_state: RunState
## The rules of the map, which grow with the players.
var _map_rules: GameModeData
var _scaling := CoopScaling.load_default()
var _players := 1
## Slot of a player -> the tower cards on that player's table, one bit each by their place in TowerCards.ALL.
var _tables: Dictionary[int, int] = {}
var _world_left := 0.0
var _started := false
## Wave whose full repair is used up, and the one whose towers were put up again. The shop sells both as one, but asks for
## the first only when the Fortress is hurt.
var _restored_wave := -1
var _rebuilt_wave := -1
var _repairs := 0
var _repaired_at := -INF
var _clock := 0.0


## first_wave and toughness (a factor on the HP of units) are for tests.
func open(p_seed: int, p_map: StringName, extras: Array[NodePath], first_wave := 1, toughness := 1.0) -> void:
	run_seed = p_seed
	map = p_map
	CoopMode.start(CoopMode.Role.SERVER, scenery)
	var config := RunLoader.build_coop_config(run_seed, map)
	config.start_wave = first_wave
	config.mode.enemy_hp_mult *= toughness
	config.mode.boss_hp_mult *= toughness
	_map_rules = config.mode.duplicate() as GameModeData
	_scaling.apply(config.mode, _map_rules, _players)
	RunLoader.hand_over(config)
	var run := CoopMaps.build_run(map)
	for path in NOT_HERE:
		_drop(run, path)
	level = run.get_node(^"LevelHolder").get_child(0)
	for path in extras:
		_drop(level, path)
	add_child(relay)
	scenery.relay = relay
	scenery.id_of = relay.id_of
	scenery.shown.connect(func(what: Array) -> void: shown.emit(what))
	add_child(scenery)
	scenery.watch()
	add_child(run)
	waves = run.get_node(^"Gameplay").get_node(^"WaveManager") as WaveManager
	# The first wave comes when the players say so.
	waves.wait_for_early_call = true
	# The film of a win is for the players' machines.
	waves.enable_winning_outro = false
	fortress = get_tree().get_first_node_in_group(&"fortress") as Fortress
	builds = get_tree().get_first_node_in_group(&"build_service") as BuildService
	_run_state = get_tree().get_first_node_in_group(&"run_state") as RunState
	relay.caught.connect(func(index: int, args: Array) -> void: relayed.emit(index, args))
	relay.listen()
	var blows := CoopBlows.new()
	blows.scenery = scenery
	add_child(blows)
	blows.listen()
	EventBus.run_ended.connect(_on_run_ended.unbind(2))
	EventBus.wave_started.connect(_on_wave_started.unbind(2))
	is_open = true


func _exit_tree() -> void:
	CoopMode.stop()


static func _drop(from: Node, path: NodePath) -> void:
	var node := from.get_node_or_null(path)
	if node != null:
		node.get_parent().remove_child(node)
		node.free()


## The rules follow the number of players until the first wave, and go up when another one comes in later.
## They never go down in a run: it stays as hard when a player leaves or loses the line.
func set_players(count: int) -> void:
	count = clampi(count, _players if _started else 1, CoopServer.PLAYERS_MAX)
	if not is_open:
		_players = count
		return
	if count == _players:
		return
	var rules := _run_state.mode
	var hp_before := rules.enemy_hp_mult
	var boss_before := rules.boss_hp_mult
	_scaling.apply(rules, _map_rules, count)
	for unit: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if not unit.is_dead:
			_resize(unit, rules.boss_hp_mult / boss_before if unit.is_boss() else rules.enemy_hp_mult / hp_before)
	_players = count
	if not _started:
		waves.rebuild_first_wave()


## Keeps the share of HP the unit has left.
static func _resize(unit: Enemy, factor: float) -> void:
	var boss := unit as BossEnemy
	if boss != null:
		boss.scale_hp(factor)
		return
	unit.health.restore_state(unit.health.get_precise_hp() * factor, maxi(1, roundi(unit.health.max_hp * factor)), unit.health.dot_remainder)


## Players come in where the commander of a normal run starts.
func entry_point() -> Vector3:
	var marker := level.find_child("DeployPoint", true, false) as Node3D
	return marker.global_position if marker != null else Vector3.ZERO


## The state of the run for CoopProtocol.world, when it is due again.
func due_world(delta: float, heroes: Array[CoopHeroProxy]) -> Dictionary:
	_clock += delta
	_world_left -= delta
	if _world_left > 0.0:
		return {}
	_world_left = WORLD_EVERY
	count_votes(heroes)
	return get_world_state(heroes)


func get_world_state(heroes: Array[CoopHeroProxy]) -> Dictionary:
	var towers := []
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot.state == Enums.SlotState.OCCUPIED and slot.tower != null:
			# Level and HP, then what weighs on it and what is lent to it: the share its fire is slowed by, and the aura.
			towers.append([slot.slot_id, slot.tower.data.id, slot.tower.level, slot.tower.health.hp,
					roundi((1.0 - slot.tower.get_fire_rate_mult()) * 100.0), int(slot.tower.aura_active)])
		elif slot.state == Enums.SlotState.RUINED and slot.last_data != null:
			towers.append([slot.slot_id, slot.last_data.id, 0, 0, 0, 0])
	var ready := heroes.filter(func(hero: CoopHeroProxy) -> bool: return hero.is_ready).map(func(hero: CoopHeroProxy) -> int: return hero.slot)
	return {"waves": waves.get_followed(), "lanes": waves.get_lit_lanes(), "fort": [fortress.get_hp(), fortress.get_max_hp()], "towers": towers,
		"left": builds.get_placements_left(), "ready": ready, "here": _voters(heroes).size(), "players": _players, "started": _started,
		"restored": waves.current_wave in [_restored_wave, _rebuilt_wave], "field": CoopField.pack(get_tree()),
		"standing": TimeManager.standing_left(),
		"phase": GameState.wave_state, "cards": TowerCards.ALL.map(cards_left), "tables": _tables.duplicate(),
		"card_levels": TowerCards.ALL.map(func(card: StringName) -> int: return int(_run_state.stat_stacks.get(card, 0)))}


## The owner of the room gives the run up, for everybody.
func abandon() -> void:
	_run_state.end_run(&"ABANDONED")


func get_report() -> Dictionary:
	return {"wave": waves.current_wave, "cleared": waves.waves_cleared, "fort": fortress.get_hp(), "towers": builds.get_tower_levels(),
		"phase": GameState.wave_state}


#region What players ask for
func take_ask(hero: CoopHeroProxy, packet: Dictionary, heroes: Array[CoopHeroProxy]) -> void:
	if ended:
		return
	match packet["what"]:
		CoopProtocol.Ask.READY:
			pass
		CoopProtocol.Ask.NEXT_WAVE:
			hero.is_ready = waves.can_call_next_wave()
			count_votes(heroes)
		CoopProtocol.Ask.BUILD:
			builds.build(packet["text"], packet["other"])
		CoopProtocol.Ask.REPAIR:
			_repair(hero, packet["number"])
		CoopProtocol.Ask.CALL:
			shown.emit(["call", hero.slot, clampi(int(packet["number"]), 0, 2)])
		CoopProtocol.Ask.CAST:
			shown.emit(["cast", hero.slot, packet["text"], clampi(int(packet["number"]), 1, 20), packet["other"] == "1"])
		CoopProtocol.Ask.CUT:
			shown.emit(["cut", hero.slot, packet["text"], packet["number"] > 0.5])
		CoopProtocol.Ask.RESTORE_TOWERS:
			if _rebuilt_wave != waves.current_wave:
				_rebuilt_wave = waves.current_wave
				builds.restore_wall_towers()
		CoopProtocol.Ask.TOWER_CARD:
			_take_tower_card(hero.slot, packet["text"])
		CoopProtocol.Ask.THROWER, CoopProtocol.Ask.LAMP:
			CoopField.take_ask(get_tree(), hero, packet)
		CoopProtocol.Ask.SWING:
			if not hero.is_dead and not hero.is_away():
				scenery.take_swing(hero, Vector3(sin(packet["number"]), 0.0, cos(packet["number"])))
		CoopProtocol.Ask.STRUGGLE:
			hero.struggle()
		CoopProtocol.Ask.TABLE:
			_lay_table(hero.slot, int(packet["number"]))


## A wave is called once everybody who is here has voted for it. Asked again as time goes on: a player who has gone or
## fallen silent may have been the last one missing.
func count_votes(heroes: Array[CoopHeroProxy]) -> void:
	var voters := _voters(heroes)
	if ended or voters.is_empty() or not voters.all(func(hero: CoopHeroProxy) -> bool: return hero.is_ready):
		return
	_started = true
	_clear_votes()
	EventBus.next_wave_requested.emit()


static func _voters(heroes: Array[CoopHeroProxy]) -> Array[CoopHeroProxy]:
	return heroes.filter(func(hero: CoopHeroProxy) -> bool: return hero.is_ready or hero.silent < VOTE_PATIENCE)


## A wave that came by its clock takes the votes for it along.
func _on_wave_started() -> void:
	_started = true
	_clear_votes()


func _clear_votes() -> void:
	for hero in get_tree().get_nodes_in_group(Heroes.GROUP):
		if hero is CoopHeroProxy:
			(hero as CoopHeroProxy).is_ready = false


## The one who asks has paid. The shop's full repair works once a wave for all players together.
func _repair(hero: CoopHeroProxy, pct: float) -> void:
	if hero.is_dead or pct <= 0.0:
		return
	if pct >= 1.0:
		if _restored_wave == waves.current_wave:
			return
		_restored_wave = waves.current_wave
	else:
		if _repairs >= GameConfig.emg_repair_charges_start + GameConfig.emg_repair_boss_refund * _run_state.run_bosses_defeated \
				or _clock - _repaired_at < GameConfig.emergency_repair_cooldown * COOLDOWN_SLACK:
			return
		_repairs += 1
		_repaired_at = _clock
		pct = minf(pct, GameConfig.emg_repair_base_heal_pct)
		shown.emit(["repair", hero.slot])
	fortress.repair(minf(pct, 1.0))


#endregion


#region The pool of tower cards
static func _card_data(card: StringName) -> SkillData:
	return load("res://data/skills/%s.tres" % card) as SkillData


## Cards of a kind there are in the whole run now, those on the players' tables among them: one for each level the
## standing towers of its type can still rise, or that the card itself still has.
func cards_left(card: StringName) -> int:
	var data := _card_data(card)
	var levels: Array = builds.get_tower_levels().get(data.tower_type, [])
	if data.tower_upgrade:
		return levels.reduce(func(sum: int, tower_level: int) -> int: return sum + maxi(0, GameConfig.tower_max_level - tower_level), 0)
	return maxi(0, data.get_max_level() - int(_run_state.stat_stacks.get(card, 0))) if not levels.is_empty() else 0


## A player has drawn: what lay on the table before goes back, and the new tower cards are taken out of the pool, first
## come first served. Those that were gone already are refused, and that player draws in their place.
func _lay_table(slot: int, wanted: int) -> void:
	_tables.erase(slot)
	var kept := 0
	var refused := 0
	for i in TowerCards.ALL.size():
		if wanted & (1 << i) == 0:
			continue
		if cards_left(TowerCards.ALL[i]) > count_on_tables(_tables, i):
			kept |= 1 << i
		else:
			refused |= 1 << i
	if kept != 0:
		_tables[slot] = kept
	if refused != 0:
		shown.emit(["refused", slot, refused])


static func count_on_tables(tables: Dictionary, index: int, but_slot := -1) -> int:
	return tables.keys().filter(func(slot: int) -> bool: return slot != but_slot and int(tables[slot]) & (1 << index) != 0).size()


## The player is gone: the cards on that table are for the others.
func clear_table(slot: int) -> void:
	_tables.erase(slot)


## The one who takes it has paid, and nothing is paid back: a card that has nothing left to raise does nothing.
func _take_tower_card(slot: int, card: StringName) -> void:
	var index := TowerCards.ALL.find(card)
	if index < 0 or int(_tables.get(slot, 0)) & (1 << index) == 0:
		return
	_tables[slot] = int(_tables[slot]) & ~(1 << index)
	if cards_left(card) <= 0:
		return
	if _card_data(card).tower_upgrade:
		# Counted so the next upgrade draws another tower.
		_run_state.skill_state.picks_used += 1
		EventBus.reward_picked.emit(card, &"", 0)
	else:
		_run_state.stat_stacks[card] = int(_run_state.stat_stacks.get(card, 0)) + 1
#endregion


## One player's fall costs the Fortress its share of what it does in a normal run (CoopScaling).
func on_fell() -> void:
	if _started and not ended:
		fortress.apply_death_penalty(_run_state.mode.get_fall_cost())


func _on_run_ended() -> void:
	ended = true
	over.emit()
