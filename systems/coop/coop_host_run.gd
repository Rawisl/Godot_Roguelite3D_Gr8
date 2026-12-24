class_name CoopHostRun
extends Node
## The real run on the co-op server: main.tscn without its HUD, its lessons and its commander. The waves, the
## towers and the Fortress are those of a normal run; the players' stand-ins (CoopHeroProxy) take the
## commander's place, and what the players ask for (CoopProtocol.Ask) lands here.

const RUN_SCENE := preload("res://main.tscn")
## What a server has nobody to show to, or what belongs to a player's own machine.
const NOT_HERE: Array[NodePath] = [^"Hud", ^"Gameplay/TutorialService", ^"Gameplay/BeginnerMarks", ^"Gameplay/BeginnerRun",
	^"Gameplay/BeginnerStage", ^"Gameplay/CommanderSpawner", ^"Gameplay/RewardService", ^"Gameplay/RunStatsRecorder"]
const WORLD_EVERY := 0.25
## An emergency repair comes no sooner after the last one than this share of its cooldown: the players'
## clocks are not quite the server's.
const COOLDOWN_SLACK := 0.9

signal relayed(index: int, args: Array)
## Something for the clients to see (CoopProtocol.show).
signal shown(what: Array)
signal over

var run_seed := 0
var level: Node
var waves: WaveManager
var fortress: Fortress
var builds: BuildService
var relay := CoopRelay.new()
var scenery := CoopScenery.new()
var ended := false
var _run_state: RunState
## The rules for two, kept while one plays alone by the campaign's.
var _two_player_mode: GameModeData
var _players := 2
var _toughness := 1.0
var _world_left := 0.0
var _started := false
## Wave whose full repair is used up, and the one whose towers were put up again.
var _restored_wave := -1
var _rebuilt_wave := -1
var _repairs := 0
var _repaired_at := -INF
var _clock := 0.0


## first_wave and toughness (a factor on the HP of units) are for tests.
func open(p_seed: int, extras: Array[NodePath], first_wave := 1, toughness := 1.0) -> void:
	run_seed = p_seed
	CoopMode.start(CoopMode.Role.SERVER, scenery)
	var config := RunLoader.build_coop_config(run_seed)
	config.start_wave = first_wave
	# Its own copy: the factors follow the number of players.
	config.mode = config.mode.duplicate()
	config.mode.enemy_hp_mult *= toughness
	config.mode.boss_hp_mult *= toughness
	_toughness = toughness
	_two_player_mode = config.mode.duplicate()
	RunLoader.hand_over(config)
	var run := RUN_SCENE.instantiate()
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
	EventBus.run_ended.connect(_on_run_ended.unbind(2))


func _exit_tree() -> void:
	CoopMode.stop()


static func _drop(from: Node, path: NodePath) -> void:
	var node := from.get_node_or_null(path)
	if node != null:
		node.get_parent().remove_child(node)
		node.free()


## The rules follow the number of players until the first wave, and go up when a second one comes in later.
## They never go down in a run: it stays one for two when a player leaves or loses the line.
func set_players(count: int) -> void:
	count = clampi(count, _players if _started else 1, 2)
	if count == _players:
		return
	var alone := GameModeData.load_mode(GameModeData.CAMPAIGN).duplicate() as GameModeData
	alone.enemy_hp_mult *= _toughness
	alone.boss_hp_mult *= _toughness
	var mode := _run_state.mode
	var goal := _two_player_mode if count == 2 else alone
	for unit: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if not unit.is_dead:
			_resize(unit, goal.boss_hp_mult / mode.boss_hp_mult if unit.is_boss() else goal.enemy_hp_mult / mode.enemy_hp_mult)
	mode.enemy_hp_mult = goal.enemy_hp_mult
	mode.boss_hp_mult = goal.boss_hp_mult
	mode.enemy_count_mult = goal.enemy_count_mult
	mode.commander_fall_cost_pct = goal.commander_fall_cost_pct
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
	return get_world_state(heroes)


func get_world_state(heroes: Array[CoopHeroProxy]) -> Dictionary:
	var towers := []
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot.state == Enums.SlotState.OCCUPIED and slot.tower != null:
			towers.append([slot.slot_id, slot.tower.data.id, slot.tower.level, slot.tower.health.hp])
		elif slot.state == Enums.SlotState.RUINED and slot.last_data != null:
			towers.append([slot.slot_id, slot.last_data.id, 0, 0])
	var left := {}
	var ready := []
	for hero in heroes:
		left[hero.slot] = _placements_of(hero, heroes)
		if hero.is_ready:
			ready.append(hero.slot)
	return {"waves": waves.get_followed(), "fort": [fortress.get_hp(), fortress.get_max_hp()], "towers": towers,
		"left": left, "ready": ready, "started": _started, "phase": GameState.wave_state}


## The free towers are shared out: one each, all of them for somebody alone.
func _placements_of(hero: CoopHeroProxy, heroes: Array[CoopHeroProxy]) -> int:
	var left := builds.get_placements_left()
	if heroes.size() < 2:
		return left
	var share := ceili(float(_run_state.tower_placements) / heroes.size())
	return clampi(share - hero.towers_placed, 0, left)


## The owner of the room gives the run up, for both.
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
			_call_wave(hero, heroes)
		CoopProtocol.Ask.BUILD:
			if _placements_of(hero, heroes) > 0 and builds.build(packet["text"], packet["other"]):
				hero.towers_placed += 1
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
			_take_tower_card(packet["text"], int(packet["number"]))


## The first wave waits until everybody in the room has pressed start; later ones come when anybody calls.
func _call_wave(hero: CoopHeroProxy, heroes: Array[CoopHeroProxy]) -> void:
	hero.is_ready = true
	if not _started:
		if not heroes.all(func(each: CoopHeroProxy) -> bool: return each.is_ready):
			return
		_started = true
	EventBus.next_wave_requested.emit()


## The one who asks has paid. The shop's full repair works once a wave for both players together.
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


## Both players' cards work on the same towers: an upgrade each time, of the others the better of the two.
func _take_tower_card(card: StringName, card_level: int) -> void:
	if not card in TowerCards.ALL:
		return
	if card == TowerCards.UPGRADE_ARROW or card == TowerCards.UPGRADE_CANNON:
		# Counted so the next upgrade draws another tower.
		_run_state.skill_state.picks_used += 1
		EventBus.reward_picked.emit(card, &"", card_level)
		return
	var levels := _run_state.stat_stacks
	# One card at a time: a level that was not bought does not count.
	levels[card] = clampi(card_level, levels.get(card, 0), int(levels.get(card, 0)) + 1)
#endregion


## One player's fall costs the Fortress half of what it does in a normal run (the mode's own share).
func on_fell() -> void:
	if _started and not ended:
		fortress.apply_death_penalty(_run_state.mode.get_fall_cost())


func _on_run_ended() -> void:
	ended = true
	over.emit()
