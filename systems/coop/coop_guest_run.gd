class_name CoopGuestRun
extends Node
## The real run as one player's machine has it: main.tscn with this player's own commander, HUD, gold, XP and
## cards. Its waves, Fortress and towers follow the server (CoopMode); this node hands them what arrives and
## judges the blows aimed at the commander.

const RUN_SCENE := "res://main.tscn"
const NOT_HERE: Array[NodePath] = [^"Gameplay/TutorialService", ^"Gameplay/BeginnerMarks", ^"Gameplay/BeginnerRun",
	^"Gameplay/BeginnerStage", ^"Gameplay/RunStatsRecorder"]
## A blow with a warning on the ground lands this close to the moment the warning is full.
const ZONE_SLACK := 0.25
## Metres past the drawn edge that still count as out of it.
const ZONE_EDGE := 0.1

signal over(end_type: StringName)
## The other player calls (CoopProtocol.Ask.CALL) or casts a skill.
signal ally_called(which: int)
signal ally_cast(skill_id: StringName, level: int, high: bool)
signal ally_cut(skill_id: StringName, is_release: bool)

var commander: CharacterBody3D
var run_seed := 0
var waves: WaveManager
var scenery := CoopScenery.new()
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
## Warnings on the ground: {kind, at, forward, reach, arc, width, inner, full_at}.
var _zones: Array[Dictionary] = []


func open(client: Node, slot: int, p_seed: int) -> void:
	_client = client
	run_seed = p_seed
	_slot = slot
	CoopMode.start(CoopMode.Role.CLIENT, client)
	CoopMode.seat = slot
	RunLoader.hand_over(RunLoader.build_coop_config(run_seed))
	_run = (load(RUN_SCENE) as PackedScene).instantiate()
	for path in NOT_HERE:
		CoopHostRun._drop(_run, path)
	EventBus.telegraph_started.connect(func(kind: StringName, at: Vector3, radius: float, seconds: float) -> void:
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
	EventBus.skill_cast.connect(func(skill_id: StringName, _slot_index: int, level: int, _origin: Vector3, _radius: float) -> void:
		var runner := commander.get(&"skill_runner") as SkillRunner
		CoopMode.ask(CoopProtocol.Ask.CAST, level, skill_id, &"1" if runner.is_high_tier(skill_id) else &"0"))
	EventBus.skill_cast_interrupted.connect(func(skill_id: StringName) -> void: CoopMode.ask(CoopProtocol.Ask.CUT, 0.0, skill_id))
	EventBus.skill_release_requested.connect(func(skill_id: StringName) -> void: CoopMode.ask(CoopProtocol.Ask.CUT, 1.0, skill_id))
	add_child(_run)
	scenery.holder = _run.get_node(^"Gameplay").get_node(^"Effects") as Node3D
	add_child(scenery)
	var spawner := _run.get_node(^"Gameplay").get_node(^"CommanderSpawner") as CommanderSpawner
	commander = spawner.commander as CharacterBody3D
	if slot > 0:
		commander.global_position += Vector3(0.0, 0.0, 1.5 * slot)
	post = commander.global_position
	waves = get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	_fortress = get_tree().get_first_node_in_group(&"fortress") as Fortress
	_builds = get_tree().get_first_node_in_group(&"build_service") as BuildService
	_run_state = get_tree().get_first_node_in_group(&"run_state") as RunState
	EventBus.run_ended.connect(func(end_type: StringName, _summary: Dictionary) -> void: over.emit(end_type))


func _exit_tree() -> void:
	CoopMode.stop()
	TimeManager.reset()


func _physics_process(delta: float) -> void:
	for i in range(_zones.size() - 1, -1, -1):
		_zones[i]["left"] -= delta
		if _zones[i]["left"] < -ZONE_SLACK:
			_zones.remove_at(i)


#region Following the server
func follow(state: Dictionary) -> void:
	world = state
	waves.follow(state["waves"])
	# Somebody who comes in late hears of the phase first; later changes come as signals.
	if GameState.wave_state != state["phase"] and (GameState.wave_state == &"" or GameState.wave_state == &"PREP" and state["started"]):
		EventBus.state_changed.emit(state["phase"], GameState.wave_state)
	for tower: Array in state["towers"]:
		_builds.follow(tower[0], tower[1], tower[2], tower[3])
	_builds.set_placements_left(state["left"].get(_slot, 0) if not state["started"] else 0)
	_fortress.follow(state["fort"][0], state["fort"][1])


## A signal of the server's run, already sent on here.
func on_signal(signal_name: StringName, args: Array) -> void:
	match signal_name:
		&"run_ended":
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
				ally_called.emit(what[2])
		"cast":
			if what[1] != _slot:
				ally_cast.emit(StringName(what[2]), what[3], what[4])
		"cut":
			if what[1] != _slot:
				ally_cut.emit(StringName(what[2]), what[3])
		"repair":
			var repair := get_tree().get_first_node_in_group(EmergencyRepair.GROUP) as EmergencyRepair
			if what[1] != _slot and repair != null:
				repair.share_use()
		_:
			scenery.show(what)


func greet(unit: Enemy) -> void:
	EventBus.enemy_spawned.emit(unit)
	if unit.is_boss():
		waves._boss_instance = unit
#endregion


#region Blows
func _lay_swing(kind: StringName, at: Vector3, forward: Vector3, reach: float, arc: float, width: float, seconds: float) -> void:
	if kind != Enemy.SWING_MARK:
		_lay(kind, at, forward, reach, arc, width, 0.0, seconds)


func _lay(kind: StringName, at: Vector3, forward: Vector3, reach: float, arc: float, width: float, inner: float, seconds: float) -> void:
	_zones.append({"kind": kind, "at": at, "forward": forward, "reach": reach, "arc": arc, "width": width, "inner": inner, "left": seconds})


static func _is_zone(zone: Dictionary, kind: StringName, at: Vector3) -> bool:
	return zone["kind"] == kind and (zone["at"] as Vector3).distance_to(at) < 0.1


static func covers(zone: Dictionary, point: Vector3) -> bool:
	var offset := point - (zone["at"] as Vector3)
	offset.y = 0.0
	var reach: float = zone["reach"] - ZONE_EDGE
	if zone["width"] > 0.0:
		return SkillEnemy.in_strip(offset, zone["forward"], reach, zone["width"] - 2.0 * ZONE_EDGE)
	if offset.length() < zone["inner"] + ZONE_EDGE and zone["inner"] > 0.0:
		return false
	return SkillEnemy.in_cone(offset, zone["forward"] if zone["arc"] < 360.0 else Vector3.FORWARD, reach, zone["arc"])


## The server saw this blow land, but from where the player stood a trip ago. What the player sees decides:
## a warned blow only hurts inside a warning that is full now.
func is_out_of_it() -> bool:
	var full := _zones.filter(func(zone: Dictionary) -> bool: return absf(zone["left"]) <= ZONE_SLACK)
	return not full.is_empty() and not full.any(func(zone: Dictionary) -> bool: return covers(zone, commander.global_position))


func take_hurt(event: Dictionary, unit: Enemy) -> void:
	stats["blows"] += 1
	if event["flags"] & CoopProtocol.HIT_TRUE == 0 and is_out_of_it():
		stats["blows_outside"] += 1
		return
	var way := Vector3(sin(event["yaw"]), 0.0, cos(event["yaw"]))
	var info := DamageInfo.new(event["damage"], event["damage_type"], unit, event["knockback"], way)
	info.is_area = event["flags"] & CoopProtocol.HIT_AREA != 0
	info.is_dot = event["flags"] & CoopProtocol.HIT_DOT != 0
	info.is_true = event["flags"] & CoopProtocol.HIT_TRUE != 0
	commander.call(&"take_damage", info)


func take_control(event: Dictionary) -> void:
	match event["what"]:
		CoopProtocol.Grip.STUN:
			if not is_out_of_it():
				commander.call(&"apply_stun", event["seconds"])
		CoopProtocol.Grip.SLOW:
			commander.call(&"apply_slow_status")
		CoopProtocol.Grip.PULL:
			commander.call(&"apply_pull", event["toward"], event["speed"], event["seconds"])
		CoopProtocol.Grip.STRONG_PULL:
			commander.call(&"apply_strong_pull", event["toward"], event["speed"], event["seconds"], event["stop"])
#endregion
