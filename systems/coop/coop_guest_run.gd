class_name CoopGuestRun
extends Node
## The real run as one player's machine has it: main.tscn with this player's own commander, HUD, gold, XP and
## cards. Its waves, Fortress and towers follow the server (CoopMode); this node hands them what arrives and
## judges the blows aimed at the commander.

const NOT_HERE: Array[NodePath] = [^"Gameplay/TutorialService", ^"Gameplay/BeginnerMarks", ^"Gameplay/BeginnerRun",
	^"Gameplay/BeginnerStage", ^"Gameplay/RunStatsRecorder"]
## Locks the skills and shows it; loaded with the Inferno only.
const SPORE_GOO := "res://levels/inferno/enemies/spore_goo.gd"
## A blow with a warning on the ground lands this close to the moment the warning is full.
const ZONE_SLACK := 0.25
## Metres past the drawn edge that still count as out of it.
const ZONE_EDGE := 0.1
## Seconds back the server may have seen this commander, a trip and the lag of the picture together, and metres next to
## a warning where it may still have been hit.
const SEEN_AGO := 0.6
## Seconds the server shows the commander free before it frees itself.
const FREE_AFTER := 1.0
const NEAR_WARNING := 1.0
## Looks at the state of the run for which a refused tower card is not drawn again.
const REFUSED_FOR := 3
## Seconds at least between two lists of this player's passive cards.
const CARDS_GAP := 0.05

signal over(end_type: StringName, summary: Dictionary)
## Another player, by slot, calls (CoopProtocol.Ask.CALL) or casts a skill.
signal ally_called(slot: int, which: int)
signal ally_cast(slot: int, skill_id: StringName, level: int, high: bool)
signal ally_cut(slot: int, skill_id: StringName, is_release: bool)
## The passive cards another player holds (rows of CoopCards), and one move of such a card.
signal ally_cards(slot: int, rows: Array)
signal ally_card(slot: int, card: StringName, move: StringName, args: Array)
## What another player's sword left on the field (CoopCards.SWORDS), so many seconds ago, by the server's number.
signal ally_sword(slot: int, sword: StringName, move: StringName, args: Array, age: float, number: int)

var commander: CharacterBody3D
var _hold: Hold
var _unheld := 0.0
var _pinner: Node3D
var run_seed := 0
var waves: WaveManager
var scenery := CoopScenery.new()
## Draws the blows the Fortress and the towers took on the server.
var _blows := CoopBlows.new()
var world := {}
## Where the commander came in.
var post := Vector3.ZERO
var stats: Dictionary
var _client: Node
var _run: Node
var _slot := 0
var _fortress: Fortress
var _builds: BuildService
var _run_state: RunState
var _map_rules: GameModeData
var _scaling := CoopScaling.load_default()
var _players := 1
## The next state of the run is the first this machine hears, at the start or after a lost line.
var _is_first_look := true
## Wave -> the lanes announced for it, those its portals stand on among them.
var _lanes_told: Dictionary[int, Array] = {}
## The levels of the tower cards in the last state of the run.
var _cards_followed: Array = []
## Tower cards the server has just refused -> the news of the run after which they may be drawn again: the one on its
## way may still be from before.
var _refused: Dictionary[StringName, int] = {}
## Warnings on the ground: {kind, at, forward, reach, arc, width, inner, full_at}.
var _zones: Array[Dictionary] = []
## Where the commander has been in the last SEEN_AGO seconds, oldest first: [time, position].
var _places: Array[Array] = []
## Null on a map without weather.
var _weather: WeatherController
## The last wave whose weather was asked for.
var _weather_wave := 0
## The moment of the server's last blow of a demon that drew no blood here.
var _spared_at := -INF
var _clock := 0.0
## The list of passive cards the server was last told, the seconds before another may go, and whether the server has
## shown that it holds a different one.
var _cards_sent: Array = []
var _cards_wait := 0.0
var _cards_unheard := false


func open(client: Node, slot: int, p_seed: int, map: StringName) -> void:
	_client = client
	run_seed = p_seed
	_slot = slot
	CoopMode.start(CoopMode.Role.CLIENT, client)
	CoopMode.seat = slot
	var config := RunLoader.build_coop_config(run_seed, map)
	_map_rules = config.mode.duplicate() as GameModeData
	RunLoader.hand_over(config)
	_run = CoopMaps.build_run(map)
	# The film of a lost run is looked for on the scene being shown, which in co-op is the client, not the run
	# inside it. The client is used again for another room after a lost one, so a film the map does not have is
	# taken off.
	if _run.has_meta(GameState.DEFEAT_FILM):
		client.set_meta(GameState.DEFEAT_FILM, _run.get_meta(GameState.DEFEAT_FILM))
	elif client.has_meta(GameState.DEFEAT_FILM):
		client.remove_meta(GameState.DEFEAT_FILM)
	for path in NOT_HERE:
		CoopHostRun._drop(_run, path)
	EventBus.telegraph_started.connect(func(kind: StringName, at: Vector3, radius: float, seconds: float) -> void:
		# A bolt of the weather is judged where it is drawn: leaving its ring saves nobody from a unit's blow.
		if kind != WeatherHazards.TELEGRAPH:
			_lay(kind, at, Vector3.ZERO, radius, 360.0, 0.0, 0.0, seconds))
	EventBus.band_telegraph_started.connect(func(kind: StringName, at: Vector3, inner: float, radius: float, seconds: float) -> void:
		_lay(kind, at, Vector3.ZERO, radius, 360.0, 0.0, inner, seconds))
	EventBus.melee_telegraph_started.connect(_lay_swing)
	EventBus.telegraph_cancelled.connect(func(kind: StringName, at: Vector3) -> void:
		_zones = _zones.filter(func(zone: Dictionary) -> bool: return not _is_zone(zone, kind, at)))
	EventBus.telegraph_turned.connect(func(kind: StringName, at: Vector3, forward: Vector3) -> void:
		for zone in _zones:
			if _is_zone(zone, kind, at):
				zone["forward"] = forward)
	EventBus.telegraph_updated.connect(func(kind: StringName, at: Vector3, new_at: Vector3, _elapsed: float) -> void:
		for zone in _zones:
			if _is_zone(zone, kind, at):
				zone["at"] = new_at)
	EventBus.wave_lane_chosen.connect(_hear_lane)
	EventBus.skill_cast.connect(func(skill_id: StringName, _slot_index: int, level: int, _origin: Vector3, _radius: float) -> void:
		var runner := commander.get(&"skill_runner") as SkillRunner
		CoopMode.ask(CoopProtocol.Ask.CAST, level, skill_id, &"1" if runner.is_high_tier(skill_id) else &"0"))
	EventBus.commander_swing_struck.connect(_on_swing_struck)
	EventBus.skill_cast_interrupted.connect(func(skill_id: StringName) -> void: CoopMode.ask(CoopProtocol.Ask.CUT, 0.0, skill_id))
	EventBus.skill_release_requested.connect(func(skill_id: StringName) -> void: CoopMode.ask(CoopProtocol.Ask.CUT, 1.0, skill_id))
	add_child(_run)
	CoopMaps.dress_hud(_run, map)
	scenery.holder = _run.get_node(^"Gameplay").get_node(^"Effects") as Node3D
	add_child(scenery)
	_blows.scenery = scenery
	add_child(_blows)
	var spawner := _run.get_node(^"Gameplay").get_node(^"CommanderSpawner") as CommanderSpawner
	commander = spawner.commander as CharacterBody3D
	commander.global_position += place_beside(slot)
	post = commander.global_position
	waves = get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	_weather = get_tree().get_first_node_in_group(&"weather") as WeatherController
	_fortress = get_tree().get_first_node_in_group(&"fortress") as Fortress
	_builds = get_tree().get_first_node_in_group(&"build_service") as BuildService
	_run_state = get_tree().get_first_node_in_group(&"run_state") as RunState
	EventBus.run_ended.connect(func(end_type: StringName, summary: Dictionary) -> void: over.emit(end_type, summary))


## Where the player of a slot comes in, next to the first: to both sides by turns.
static func place_beside(slot: int) -> Vector3:
	return Vector3(0.0, 0.0, 1.5 * ceili(slot * 0.5) * (1.0 if slot % 2 == 1 else -1.0))


func _exit_tree() -> void:
	CoopMode.stop()
	TimeManager.reset()


func _physics_process(delta: float) -> void:
	_clock += delta
	_tell_cards(delta)
	if commander != null:
		_places.append([_clock, commander.global_position])
	while not _places.is_empty() and _places[0][0] < _clock - SEEN_AGO:
		_places.pop_front()
	for i in range(_zones.size() - 1, -1, -1):
		_zones[i]["left"] -= delta
		if _zones[i]["left"] < -ZONE_SLACK:
			_zones.remove_at(i)


## Tells the server which passive cards this player holds and what their sword has gathered, whenever that changes.
func _tell_cards(delta: float) -> void:
	_cards_wait -= delta
	var runner := commander.get(&"passive_runner") as PassiveRunner if commander != null else null
	if runner == null or _cards_wait > 0.0:
		return
	var rows: Array = runner.shown_rows() + (commander.call(&"shown_sword_rows") as Array)
	if rows == _cards_sent and not _cards_unheard:
		return
	_cards_sent = rows
	_cards_unheard = false
	_cards_wait = CARDS_GAP
	_client.call(&"send_cards", rows)


#region Following the server
func follow(state: Dictionary) -> void:
	world = state
	waves.follow(state["waves"])
	for row: Array in state["lanes"]:
		_hear_lane(row[0], row[1])
	get_tree().call_group(LaneWarning.GROUP, &"follow", state["lanes"])
	if _weather != null and int(state["waves"]["started"]) > _weather_wave:
		_weather_wave = state["waves"]["started"]
		_weather.follow_wave(_weather_wave)
	# Somebody who comes in late hears of the phase first; later changes come as signals.
	if GameState.wave_state != state["phase"] and (GameState.wave_state == &"" or GameState.wave_state == &"PREP" and state["started"]):
		EventBus.state_changed.emit(state["phase"], GameState.wave_state)
	for tower: Array in state["towers"]:
		_builds.follow(tower[0], tower[1], tower[2], tower[3])
		_builds.follow_effects(tower[0], tower[4], tower[5] == 1)
	_builds.set_placements_left(state["left"] if not state["started"] else 0)
	_fortress.follow(state["fort"][0], state["fort"][1])
	EventBus.wave_votes_changed.emit((state["ready"] as Array).size(), state["here"], (state["ready"] as Array).has(_slot))
	if state["players"] != _players:
		_players = state["players"]
		# This machine judges the blows at its own commander, so it needs the server's rules.
		_scaling.apply(_run_state.mode, _map_rules, _players)
	var supplies := commander.get(&"town_supplies") as TownSupplies
	if state.get("restored", false) and supplies != null:
		supplies.share_repair()
	CoopField.follow(get_tree(), state["field"], _slot, _is_first_look)
	for i in TowerCards.ALL.size():
		_run_state.stat_stacks[TowerCards.ALL[i]] = int(state["card_levels"][i])
	_follow_card_rings(state["card_levels"])
	_is_first_look = false
	for card: StringName in _refused.keys():
		_refused[card] -= 1
		if _refused[card] <= 0:
			_refused.erase(card)


## Whether a tower card is still in the pool for this player: not all of them lie on the others' tables.
func may_draw(card: StringName) -> bool:
	var index := TowerCards.ALL.find(card)
	if index < 0:
		return true
	if world.is_empty() or _refused.has(card):
		return false
	return int(world["cards"][index]) > CoopHostRun.count_on_tables(world["tables"], index, _slot)


## Somebody else was faster with these: this player draws again without them.
func _on_refused(cards: int) -> void:
	for i in TowerCards.ALL.size():
		if cards & (1 << i) != 0:
			_refused[TowerCards.ALL[i]] = REFUSED_FOR
	(_run.get_node(^"Gameplay").get_node(^"RewardService") as RewardService).refresh_offer()


## The line was broken: the server has given the cards of this table back to the pool.
func lay_table_again() -> void:
	_is_first_look = true
	(_run.get_node(^"Gameplay").get_node(^"RewardService") as RewardService).refresh_offer()


## A signal of the server's run, already sent on here.
func on_signal(signal_name: StringName, args: Array) -> void:
	match signal_name:
		&"run_ended":
			_run_state.victory_reached = args[0] == GameState.VICTORY
			# The Fortress falling here has ended it already.
			_run_state.end_run(args[0])
		&"boss_phase_changed":
			for boss in get_tree().get_nodes_in_group(&"boss"):
				if boss is BossEnemy:
					(boss as BossEnemy).follow_phase(args[0])


## How the run stands on this machine, for the report of a test.
func get_report() -> Dictionary:
	return {"wave": waves.current_wave, "cleared": waves.waves_cleared, "fort": _fortress.get_hp(), "towers": _builds.get_tower_levels(),
		"gold": _run_state.gold, "earned": _run_state.run_gold_earned, "level": _run_state.commander_level, "kills_all": _run_state.run_kills,
		"skills": _run_state.active_slots, "cards": _run_state.stat_stacks,
		"picks": [_run_state.reward_picks_used, _run_state.pending_picks], "bosses": _run_state.run_bosses_defeated, "weapons": _run_state.owned_weapons,
		"mithril": _run_state.mithril}


func show(what: Array) -> void:
	match what[0]:
		"call":
			if what[1] != _slot:
				ally_called.emit(what[1], what[2])
		"cast":
			if what[1] != _slot:
				ally_cast.emit(what[1], StringName(what[2]), what[3], what[4])
		"cut":
			if what[1] != _slot:
				ally_cut.emit(what[1], StringName(what[2]), what[3])
		"cards":
			if what[1] != _slot:
				ally_cards.emit(what[1], what[2])
			elif what[2] != _cards_sent:
				# As after a lost line: the server's new place for this player holds nothing.
				_cards_unheard = true
		"card":
			if what[1] != _slot:
				ally_card.emit(what[1], StringName(what[2]), StringName(what[3]), what[4])
		"sword":
			if what[1] != _slot:
				ally_sword.emit(what[1], StringName(what[2]), StringName(what[3]), what[4], what[5], what[6])
		"repair":
			var repair := get_tree().get_first_node_in_group(EmergencyRepair.GROUP) as EmergencyRepair
			if what[1] != _slot and repair != null:
				repair.share_use()
		"refused":
			if what[1] == _slot:
				_on_refused(what[2])
		"bonus":
			_take_bonus(what[1], what[2])
		WeatherHazards.BOLT:
			if _weather != null:
				_weather.hazards.show_bolt(what[1])
		WeatherHazards.TORNADO:
			if _weather != null:
				_weather.hazards.show_tornado(what[1], what[2], what[3])
		"blows":
			_blows.draw_here(what[1])
		_:
			scenery.show(what)


## Each player gets the whole bonus of a wave that was cleared early.
func _take_bonus(gold: int, mithril: int) -> void:
	var purse := get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
	if gold > 0 and purse != null:
		purse.add(gold, false)
		EventBus.gold_delta.emit(gold)
	_run_state.add_mithril(mithril)


## A unit that was on the field before this player heard of it: it is met as any other, without coming out of a circle.
func greet_standing(unit: Enemy) -> void:
	unit.set_meta(SummonFxManager.STANDING, true)
	greet(unit)


func greet(unit: Enemy) -> void:
	unit.lane_path = _lane_of(unit)
	EventBus.enemy_spawned.emit(unit)
	if unit.is_boss():
		waves._boss_instance = unit


## The rings under the towers for the cards of every player. The cards of this one are picked here and flash on the
## pick; the others' are only heard of through the levels.
func _follow_card_rings(levels: Array) -> void:
	if levels == _cards_followed:
		return
	var raised: Array[StringName] = []
	# Somebody who comes in sees the rings that stand, with no flash for cards picked long ago.
	if not _is_first_look:
		for i in TowerCards.ALL.size():
			if int(levels[i]) > (int(_cards_followed[i]) if i < _cards_followed.size() else 0):
				raised.append(TowerCards.ALL[i])
	_cards_followed = levels.duplicate()
	get_tree().call_group(TowerBuffFxManager.GROUP, &"follow_cards", raised)


func _hear_lane(wave: int, lane: StringName) -> void:
	var told: Array = _lanes_told.get_or_add(wave, [])
	if not told.has(lane):
		told.append(lane)


## The lane a unit of the server walks: of those its wave comes in by, the one it stands nearest to. The server does not
## say, and the roads of the dark point light up by it (LaneGuide).
func _lane_of(unit: Enemy) -> Path3D:
	var told: Array = _lanes_told.get(unit.spawn_wave, [])
	var zones := waves.get_wave_zones(unit.spawn_wave)
	for zone in get_tree().get_nodes_in_group(&"spawn_zone"):
		if zone is Area3D and told.has(zone.name) and not zones.has(zone):
			zones.append(zone)
	var nearest: Path3D = null
	var least := INF
	for zone in zones:
		var lane := waves.get_zone_lane_curve(zone)
		if lane == null or lane.curve == null:
			continue
		var place := lane.to_local(unit.global_position)
		var gap := lane.curve.get_closest_point(place).distance_to(place)
		if gap < least:
			least = gap
			nearest = lane
	return nearest
#endregion


## What units leave on the field is cut on the server, and seen here once it says so (CoopThings).
func _on_swing_struck(_combo_step: int, direction: Vector3) -> void:
	if CoopThings.to_cut(get_tree()).is_empty():
		return
	CoopMode.ask(CoopProtocol.Ask.SWING, atan2(direction.x, direction.z))


#region Held
## What holds the commander here, for the unit that does on the server.
class Hold extends Node:
	func struggle() -> void:
		CoopMode.ask(CoopProtocol.Ask.STRUGGLE)


## Each frame: where the server has this player's commander, and whether something holds it there.
func keep_held(place: Vector3, is_held: bool, delta: float) -> void:
	if not is_instance_valid(_hold) or not commander.call(&"is_grabbed"):
		return
	if is_held:
		commander.global_position = place
		_unheld = 0.0
		return
	# The word that it is free got lost with the line.
	_unheld += delta
	if _unheld > FREE_AFTER:
		_free_from_hold(Vector3.ZERO)


func _be_held() -> void:
	_free_from_hold(Vector3.ZERO)
	_unheld = 0.0
	_hold = Hold.new()
	add_child(_hold)
	if not commander.call(&"grab", _hold):
		_hold.queue_free()
		_hold = null


func _free_from_hold(fling: Vector3) -> void:
	if not is_instance_valid(_hold):
		return
	if commander.call(&"is_grabbed"):
		commander.call(&"release_grab", fling)
	_hold.queue_free()
	_hold = null


func _pin(seconds: float) -> void:
	if is_instance_valid(_pinner):
		_pinner.queue_free()
	_pinner = null
	if seconds <= 0.0:
		return
	_pinner = Node3D.new()
	add_child(_pinner)
	commander.call(&"snare", _pinner)
	_pinner.create_tween().tween_callback(_pinner.queue_free).set_delay(seconds)
#endregion


#region Blows
func _lay_swing(kind: StringName, at: Vector3, forward: Vector3, reach: float, arc: float, width: float, seconds: float) -> void:
	if kind != Enemy.SWING_MARK:
		_lay(kind, at, forward, reach, arc, width, 0.0, seconds)


func _lay(kind: StringName, at: Vector3, forward: Vector3, reach: float, arc: float, width: float, inner: float, seconds: float) -> void:
	_zones.append({"kind": kind, "at": at, "forward": forward, "reach": reach, "arc": arc, "width": width, "inner": inner, "left": seconds})


static func _is_zone(zone: Dictionary, kind: StringName, at: Vector3) -> bool:
	return zone["kind"] == kind and (zone["at"] as Vector3).distance_to(at) < 0.1


## margin: metres past the drawn edge that still count as in it; below 0 the edge itself counts as out.
static func covers(zone: Dictionary, point: Vector3, margin := -ZONE_EDGE) -> bool:
	var offset := point - (zone["at"] as Vector3)
	offset.y = 0.0
	var reach: float = zone["reach"] + margin
	if zone["inner"] > 0.0 and offset.length() < zone["inner"] - margin:
		return false
	if margin > 0.0 and (zone["width"] > 0.0 or zone["arc"] < 360.0):
		# Wider to the sides and behind as well.
		offset += (zone["forward"] as Vector3) * margin
		reach += margin
	if zone["width"] > 0.0:
		return SkillEnemy.in_strip(offset, zone["forward"], reach, zone["width"] + 2.0 * margin)
	return SkillEnemy.in_cone(offset, zone["forward"] if zone["arc"] < 360.0 else Vector3.FORWARD, reach, zone["arc"])


## The server saw this blow land, but from where the player stood a trip ago. What the player sees decides:
## a warned blow only hurts inside a warning that is full now. A blow does not say which warning is its own, so only one
## this commander has just come out of can be; the others on the map say nothing about it.
func is_out_of_it() -> bool:
	var full := _zones.filter(func(zone: Dictionary) -> bool: return absf(zone["left"]) <= ZONE_SLACK)
	if full.any(func(zone: Dictionary) -> bool: return covers(zone, commander.global_position)):
		return false
	return full.any(func(zone: Dictionary) -> bool: return _places.any(func(place: Array) -> bool: return covers(zone, place[1], NEAR_WARNING)))


func take_hurt(event: Dictionary, unit: Enemy) -> void:
	stats["blows"] += 1
	var at: float = event.get("at", 0.0)
	var is_demon := unit is DemonEnemy or unit is DemonBoss
	_spared_at = at if is_demon else -INF
	# What burns or poisons by the second has no warning of its own.
	if event["flags"] & (CoopProtocol.HIT_TRUE | CoopProtocol.HIT_DOT) == 0 and is_out_of_it():
		stats["blows_outside"] += 1
		return
	var way := Vector3(sin(event["yaw"]), 0.0, cos(event["yaw"]))
	var info := DamageInfo.new(event["damage"], event["damage_type"], unit, event["knockback"], way)
	CoopProtocol.set_flags(info, event["flags"])
	info.is_true = event["flags"] & CoopProtocol.HIT_TRUE != 0
	info.hp_share = event["hp_share"]
	var before := Heroes.hp_of(commander)
	commander.call(&"take_damage", info)
	if Heroes.hp_of(commander) < before:
		_spared_at = -INF


func take_control(event: Dictionary) -> void:
	# What a demon's blow does besides hurting comes right after it, and only to those it has hurt.
	if event.get("at", 0.0) == _spared_at:
		return
	var runner := commander.get(&"skill_runner") as SkillRunner
	match event["what"]:
		CoopProtocol.Grip.GRAB:
			_be_held()
		CoopProtocol.Grip.RELEASE:
			_free_from_hold(event["toward"])
		CoopProtocol.Grip.PIN:
			_pin(event["seconds"])
		CoopProtocol.Grip.LOCK:
			if runner != null:
				runner.lock_skills(event["seconds"])
				EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.skills_locked", {"seconds": ceili(event["seconds"])})
		CoopProtocol.Grip.BLIND:
			EventBus.commander_blinded.emit(event["seconds"])
		CoopProtocol.Grip.DELAY:
			if runner != null and not commander.call(&"resists_debuff"):
				runner.delay_cooldowns(event["seconds"])
		CoopProtocol.Grip.HEAL:
			(commander.get(&"health") as HealthComponent).heal(roundi(event["seconds"]))
		CoopProtocol.Grip.STUN:
			if not is_out_of_it():
				commander.call(&"apply_stun", event["seconds"])
		CoopProtocol.Grip.SLOW:
			commander.call(&"apply_slow_status")
		CoopProtocol.Grip.WEIGH:
			commander.call(&"weigh_down", event["speed"], event["stop"], event["seconds"])
		CoopProtocol.Grip.SILENCE:
			(load(SPORE_GOO) as GDScript).call(&"cling", commander, event["seconds"])
		CoopProtocol.Grip.PULL:
			commander.call(&"apply_pull", event["toward"], event["speed"], event["seconds"])
		CoopProtocol.Grip.STRONG_PULL:
			commander.call(&"apply_strong_pull", event["toward"], event["speed"], event["seconds"], event["stop"])
#endregion
