extends Node3D
## Integration runner for the heal channel with stations placed by BuildService.
## Run with F6, prints OK/FAIL per case then quits.

const TICK := 1.0 / 60.0
const SLOT_SCENE := preload("res://systems/build/slot.tscn")
const STATION_SCENE := preload("res://entities/tower/heal_station.tscn")
const STATION_DATA := preload("res://data/towers/heal_station.tres")
const REWARD_POOL := preload("res://data/config/reward_pool.tres")

var _pass := 0
var _fail := 0
var _commander: CharacterBody3D
var _channel: HealChannel
var _fixture: Node3D
var _build: BuildService
var _rewards: RewardService
var _stations: Array[HealStation] = []
var _events: Array[StringName] = []

func _ready() -> void:
	EventBus.heal_state_changed.connect(_on_heal_state)
	await _run()
	_release_all()
	TimeManager.reset_time_scale()
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)

func _on_heal_state(state: StringName, _source: StringName, _progress: float) -> void:
	_events.append(state)

# Fresh commander in COMBAT with one station 1 m away, missing 50 HP.
func _setup(station_hp := 300.0, station_distance := 1.0, second_distance := INF) -> void:
	_release_all()
	TimeManager.reset_time_scale()
	if _fixture != null:
		_fixture.free()
	_stations.clear()
	_events.clear()
	_fixture = Node3D.new()
	add_child(_fixture)
	var gold := GoldManager.new()
	_fixture.add_child(gold)
	gold.gold = 2 * STATION_DATA.get_total_cost(1)
	_build = BuildService.new()
	_build.towers = [STATION_DATA]
	_build.tower_scenes = {STATION_DATA.id: STATION_SCENE}
	_fixture.add_child(_build)
	_rewards = RewardService.new()
	_rewards.pool = REWARD_POOL
	_fixture.add_child(_rewards)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	var second: HealStation
	if is_finite(second_distance):
		second = _add_station(&"b", second_distance, 300.0)
	_stations.append(_add_station(&"a", station_distance, station_hp))
	if second != null:
		_stations.append(second)

	_commander = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	_fixture.add_child(_commander)
	_commander.set_physics_process(false)
	EventBus.commander_mode_changed.emit(&"FRONTLINE")
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	_commander.health.hp = 50
	_channel = _commander.get_node("HealChannel") as HealChannel
	_channel.set_physics_process(false)

func _add_station(slot_id: StringName, distance: float, hp: float) -> HealStation:
	var slot := SLOT_SCENE.instantiate() as Slot
	slot.slot_id = slot_id
	slot.position = Vector3(distance, 0, 0)
	_fixture.add_child(slot)
	var built := _build.build(slot_id, STATION_DATA.id)
	assert(built, "BuildService must place the real heal station")
	var station := slot.tower as HealStation
	station.drain(station.hp - hp)
	return station

func _tick(seconds: float) -> void:
	var ticks := roundi(seconds / TICK)
	for i in ticks:
		_channel._physics_process(TICK)

func _hit(amount := 5) -> void:
	_commander.take_damage(DamageInfo.new(amount, Enums.DamageType.TRUE))

func _healing() -> bool:
	return _channel.phase == HealChannel.HEALING

func _release_all() -> void:
	for action in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		Input.action_release(action)

func _station(index := 0) -> HealStation:
	return _stations[index]

func _run() -> void:
	test_auto_start()
	test_movement_and_actions_do_not_stop()
	test_interrupt_after_hit()
	test_interrupt_started_out_of_range()
	test_interrupt_time_from_stats()
	test_conditions()
	test_cancels()
	await test_formula()
	test_edge_cases()
	test_stations()

func test_auto_start() -> void:
	_setup()
	_tick(TICK)
	_check("healing starts on the first tick with no key", _healing())
	_check("only a HEALING event is sent", _events == [HealChannel.HEALING])
	_check("no HP moves on the starting tick", _commander.health.hp == 50 and _station().hp == 300.0)
	_tick(1.0)
	var rate := _channel.get_heal_rate()
	var k := rate / (_commander.get_stat(&"heal_drain_rate", 20.0) as float)
	var gained: float = _commander.health.get_precise_hp() - 50.0
	_check("HP rises at the heal rate", absf(gained - rate) < 0.01)
	_check("the store pays gain / k", absf(300.0 - _station().hp - gained / k) < 0.01)

func test_movement_and_actions_do_not_stop() -> void:
	var actions := {
		"moving": func(): Input.action_press(&"move_right"),
		"attacking": func(): _commander.is_attacking = true,
		"dodging": func(): _commander.is_dodging = true,
		"using a skill": func(): _commander.is_using_skill = true,
		"stunned": func(): _commander.apply_stun(0.5),
		"knocked back": func(): _commander._knockback_velocity = Vector3(3, 0, 0),
	}
	for label in actions:
		_setup()
		_tick(0.2)
		actions[label].call()
		if label == "moving":
			_check("moving: the commander is trying to move", _commander.is_trying_to_move())
		else:
			_check("%s: the commander is not idle" % label, label == "knocked back" or not _commander.is_idle())
		var hp: float = _commander.health.get_precise_hp()
		_tick(0.5)
		_check("%s keeps healing" % label, _healing() and _commander.health.get_precise_hp() > hp
			and not _events.has(HealChannel.CANCELLED))
		_release_all()
	_setup()
	_commander.is_attacking = true
	_tick(0.2)
	_check("healing also starts while attacking", _healing())

func test_interrupt_after_hit() -> void:
	_setup()
	_tick(0.5)
	_hit()
	_check("a hit while healing sends CANCELLED", _events.back() == HealChannel.CANCELLED and not _healing())
	_check("the reason is UNDER_ATTACK", _channel.get_block_reason() == &"UNDER_ATTACK")
	var hp: float = _commander.health.get_precise_hp()
	var store := _station().hp
	_tick(2.9)
	_check("no healing at 2.9 s after the hit", not _healing()
		and is_equal_approx(_commander.health.get_precise_hp(), hp) and is_equal_approx(_station().hp, store))
	_tick(0.1 + TICK)
	_check("healing resumes on its own after 3.0 s", _healing())

	_setup()
	_tick(0.5)
	_hit()
	_tick(2.0)
	_hit()
	_tick(2.9)
	_check("a second hit restarts the full wait", not _healing())
	_tick(0.1 + TICK)
	_check("and healing resumes 3.0 s after the second hit", _healing())

func test_interrupt_started_out_of_range() -> void:
	_setup(300.0, 3.5)
	_tick(0.2)
	_hit()
	_tick(1.0)
	_commander.global_position = Vector3(1.0, 0, 0)
	_tick(1.9)
	_check("a hit taken out of range still blocks inside it",
		not _healing() and _channel.get_block_reason() == &"UNDER_ATTACK")
	_tick(0.1 + TICK)
	_check("healing starts once that wait ends", _healing())

func test_interrupt_time_from_stats() -> void:
	_setup()
	_commander.stat_block.set_add(&"heal_interrupt_time", &"test", 1.0 - _commander.get_stat(&"heal_interrupt_time", 3.0))
	_check("the wait is read from the commander stats",
		is_equal_approx(_commander.get_stat(&"heal_interrupt_time", 3.0), 1.0))
	_tick(0.2)
	_hit()
	_tick(0.9)
	_check("still waiting at 0.9 s of a 1.0 s wait", not _healing())
	_tick(0.1 + TICK)
	_check("healing resumes after 1.0 s", _healing())

func test_conditions() -> void:
	for state in [&"SUMMARY", &"BOSS_INTRO", &"HAZARD_TRIAL"]:
		_setup()
		EventBus.state_changed.emit(state, GameState.wave_state)
		_tick(0.5)
		_check_blocked("no healing in %s" % state, &"WAVE_STATE")

	for state in [&"PREP", &"BOSS_COMBAT"]:
		_setup()
		EventBus.state_changed.emit(state, GameState.wave_state)
		_tick(0.2)
		_check("healing works in %s" % state, _healing())

	_setup()
	_tick(0.2)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	_check("a wave ending keeps the channel", _healing())

	_setup()
	_commander.is_commander_mode = true
	EventBus.commander_mode_changed.emit(&"COMMANDER")
	_tick(0.5)
	_check_blocked("no healing in Commander mode", &"COMMANDER_MODE")

	_setup()
	_commander.health.hp = _commander.health.max_hp
	_tick(0.5)
	_check_blocked("no healing at full HP", &"FULL_HP")

	_setup(300.0, 3.5)
	_tick(0.5)
	_check_blocked("no healing beyond 3 m", &"NO_STATION_IN_RANGE")

	_setup(0.0)
	_tick(0.5)
	_check_blocked("no healing from an empty station", &"NO_STATION_IN_RANGE")

	_setup()
	TimeManager.request_pause(TimeManager.REASON_USER)
	_tick(0.5)
	_check_blocked("no healing while paused", &"PAUSED")
	TimeManager.release_pause(TimeManager.REASON_USER)

func _check_blocked(label: String, reason: StringName) -> void:
	_check(label, _channel.phase == HealChannel.IDLE and _channel.get_block_reason() == reason)

func test_cancels() -> void:
	var cancels := {
		"damage": func(): _hit(),
		"pause": func(): TimeManager.request_pause(TimeManager.REASON_USER),
		"focus loss": func(): _channel.notification(NOTIFICATION_APPLICATION_FOCUS_OUT),
		"mode switch": func(): EventBus.commander_mode_changed.emit(&"COMMANDER"),
		"hazard": func(): EventBus.state_changed.emit(&"HAZARD_TRIAL", GameState.wave_state),
		"death": func(): _commander.take_damage(DamageInfo.new(500, Enums.DamageType.TRUE)),
	}
	for label in cancels:
		_setup()
		_tick(0.5)
		_check("%s: was healing" % label, _healing())
		cancels[label].call()
		_check("%s cancels healing" % label,
			_channel.phase == HealChannel.IDLE and _events.back() == HealChannel.CANCELLED)
		TimeManager.release_pause(TimeManager.REASON_USER)

	_setup()
	_tick(0.5)
	_commander.global_position = Vector3(-5, 0, 0)
	var store := _station().hp
	_tick(TICK * 2)
	_check("leaving range ends the channel as IDLE", _channel.phase == HealChannel.IDLE
		and _events.back() == HealChannel.IDLE and _station().hp == store)
	_commander.global_position = Vector3.ZERO
	_tick(TICK * 2)
	_check("walking back in starts again", _healing())

func test_formula() -> void:
	# Use engine-driven physics here so TimeManager changes the delta the channel receives.
	for speed in [1, 2, 3]:
		for level in [0, 2]:
			_setup()
			if level == 2:
				_pick_heal_station_twice()
			var rate := 10.0 if level == 0 else 20.0
			var expected_hp := 100.0 + 10.0 * rate
			_commander.health.max_hp = int(expected_hp)
			_commander.health.hp = 100
			var real_tick := 1.0 / Engine.physics_ticks_per_second
			TimeManager.set_time_scale(speed)
			_channel.set_physics_process(true)
			await get_tree().physics_frame
			await get_tree().physics_frame
			var label := "heal station skill level %d at x%d" % [level, speed]
			_check("%s starts at once" % label, _healing())
			_check("%s reads %.0f HP/s" % [label, rate], is_equal_approx(_channel.get_heal_rate(), rate))
			for _frame in roundi(10.0 / (real_tick * speed)):
				await get_tree().physics_frame
			_channel.set_physics_process(false)
			_check("%s reaches %.0f HP in 10 game seconds" % [label, expected_hp],
				absf(_commander.health.get_precise_hp() - expected_hp) < 1.0)
			_check("%s uses 200 HP from the real station" % label, absf(_station().hp - 100.0) < 1.0)

	# Near full: missing 3 at k 0.5 costs exactly 6 from the station and ends the channel.
	_setup()
	_commander.health.hp = _commander.health.max_hp - 3
	_tick(1.0)
	_check("near full: commander stops at max", _commander.health.hp == _commander.health.max_hp)
	_check("near full: station loses only 6", absf(_station().hp - 294.0) < 0.01)
	_check("near full: channel ends on its own", _channel.phase == HealChannel.IDLE and _events.back() == HealChannel.IDLE)
	_check_blocked("near full: then reports full HP", &"FULL_HP")

func _pick_heal_station_twice() -> void:
	EventBus.state_changed.emit(&"REWARD_PICK", GameState.wave_state)
	for level in [1, 2]:
		for _attempt in 30:
			_rewards.offer_next()
			if _rewards.pick(&"heal_station", &"PASSIVE", level):
				break
			_rewards.skip()
		_check("heal station skill level %d picked from the real reward pool" % level, _rewards.state.get_level(&"heal_station") == level)
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)

func test_edge_cases() -> void:
	# A station freed mid-healing ends the channel.
	_setup()
	_tick(0.3)
	_check("healing before the station is freed", _healing())
	_station().free()
	_stations.clear()
	_tick(TICK * 3)
	_check("station freed during healing ends it as DESTROYED", _channel.phase == HealChannel.IDLE
		and _events.has(HealChannel.DESTROYED) and not _events.has(HealChannel.DEPLETED))
	_check("a freed source is not returned", _channel.get_source() == null)

	# Enemy damage that ruins the source mid-healing is not reported as a drained store.
	_setup()
	_tick(0.3)
	var destroyed_slot: Array[StringName] = []
	var record_end := func(state: StringName, slot: StringName, _value: float) -> void:
		if state == HealChannel.DESTROYED or state == HealChannel.DEPLETED:
			destroyed_slot.append(slot)
	EventBus.heal_state_changed.connect(record_end)
	_station().take_damage(DamageInfo.new(100000, Enums.DamageType.SLASH))
	_tick(TICK * 3)
	EventBus.heal_state_changed.disconnect(record_end)
	_check("a station destroyed while healing ends the channel with DESTROYED",
		_channel.phase == HealChannel.IDLE and _events.has(HealChannel.DESTROYED)
		and not _events.has(HealChannel.DEPLETED))
	_check("the DESTROYED event names the station", destroyed_slot.size() == 1 and destroyed_slot[0] == &"a")

	# State events carry the source slot, with full progress while healing.
	var seen: Array = []
	var record := func(state: StringName, slot: StringName, value: float) -> void:
		seen.append([state, slot, value])
	EventBus.heal_state_changed.connect(record)
	_setup()
	seen.clear()
	_tick(0.5)
	EventBus.heal_state_changed.disconnect(record)
	_check("one HEALING event names the station", seen == [[HealChannel.HEALING, &"a", 1.0]])

func test_stations() -> void:
	# Nearest station is the source, even when another is also in range.
	_setup(300.0, 2.0, 1.0)
	_tick(0.1)
	_check("nearest station is the source", _channel.get_source() == _station(1))

	# Slot b is built before a; discovery order must not decide a tie.
	_setup(300.0, 1.0, -1.0)
	_tick(0.1)
	_check("tie goes to the lower slot_id", _channel.get_source() == _station())

	# The source stays fixed once chosen, even if another becomes closer.
	_setup(300.0, 1.0, 2.5)
	var first := _station()
	var other := _station(1)
	_tick(0.1)
	_commander.global_position = Vector3(2.2, 0, 0)
	_tick(0.5)
	_check("source is locked while healing", _channel.get_source() == first and other.hp == 300.0)

	# An emptied station ends the channel and the next one is picked without any input.
	_setup(5.0, 1.0, 2.0)
	var second := _station(1)
	_tick(0.6)
	_check("empty station ends the channel with DEPLETED", _events.has(HealChannel.DEPLETED)
		and not _events.has(HealChannel.DESTROYED))
	_check("the empty station is not drained further", _stations[0].hp == 0.0)
	_check("healing moves to the next station on its own",
		_healing() and _channel.get_source() == second and second.hp < 300.0)

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("[test] %s %s" % [label, "OK" if ok else "FAIL"])
