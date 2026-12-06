extends Node
## Exercises the real wave manager and Hazard room with a stand-in Commander.

const ROOM_SCENE: PackedScene = preload("res://levels/corridor/hazard_room.tscn")

var passes: int = 0
var fails: int = 0
var _wm: WaveManager
var _rs: RunState
var _gold: GoldManager
var _room: HazardRoom
var _commander: StandInCommander
var _offers: Array = []
var _exits: Array = []
var _enemy_deaths := 0
var _boss_defeats := 0
var _alerts: Array = []


class StandInCommander extends CharacterBody3D:
	func take_damage(info: DamageInfo) -> void:
		health.take_damage(info)

	var health := HealthComponent.new()
	var is_commander_mode := false

	func _init() -> void:
		health.max_hp = 100
		add_child(health)
		add_to_group(&"commander")


func _ready() -> void:
	print("\n=======================================================")
	print("              HAZARD TRIAL RUNNER TEST                 ")
	print("=======================================================")
	EventBus.hazard_trial_offered.connect(func(w: int, m: int, size: int, types: Array) -> void: _offers.append([w, types, m, size]))
	EventBus.hazard_trial_exited.connect(func(r: StringName, k: int, g: int, x: float, m: int) -> void: _exits.append({"result": r, "kills": k, "gold": g, "xp": x, "mithril": m}))
	EventBus.enemy_died.connect(func(_a, _b, _c, _d, _e, _f, _g, _i, _j) -> void: _enemy_deaths += 1)
	EventBus.boss_defeated.connect(func() -> void: _boss_defeats += 1)
	EventBus.alert_requested.connect(func(_t: int, key: StringName, _p: Dictionary) -> void: _alerts.append(key))
	EventBus.hazard_fortress_attacked.connect(func() -> void: _alerts.append(&"alert.hazard.fortress"))
	await _setup()

	await test_group()
	await test_entry_rules()
	await test_clear()
	await test_leave()
	await test_died_beats_won()
	await test_undead_and_captain()
	await test_boss_room()
	await test_run_end_in_room()
	test_frame_rate_downscale()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		print("  [FAIL] %s" % test_name)


func _setup() -> void:
	_rs = RunState.new()
	add_child(_rs)
	_rs.run_seed = 1234
	_gold = GoldManager.new()
	add_child(_gold)
	_room = ROOM_SCENE.instantiate() as HazardRoom
	add_child(_room)
	_room.global_position = Vector3(0.0, 0.0, 200.0)
	_commander = StandInCommander.new()
	add_child(_commander)
	_commander.global_position = Vector3(-6.0, 0.0, 1.0)
	_wm = WaveManager.new()
	add_child(_wm)
	await get_tree().process_frame
	await get_tree().process_frame


func _units() -> Array[Enemy]:
	var result: Array[Enemy] = []
	for unit in _wm.hazard_trial._units:
		if is_instance_valid(unit) and not unit.is_dead:
			result.append(unit)
	return result


func _kill(unit: Enemy) -> void:
	var info := DamageInfo.new(999999, Enums.DamageType.TRUE, _commander)
	info.hit_by_commander = true
	unit.health.hit_by_commander = true
	unit.take_damage(info)


func _start(wave: int) -> void:
	_rs.wave_index = wave
	_wm.start_prep()
	_wm.start_combat()


func test_group() -> void:
	var trial := _wm.hazard_trial
	var wave := 6
	var group := trial.build_group(wave)
	var wave_types := {}
	for item in _wm.generate_wave_composition(wave, _wm.run_seed):
		wave_types[item["id"]] = true
	var group_types := {}
	for entry in group:
		group_types[entry["id"]] = true
	assert_true([trial.group_size(2), trial.group_size(3), trial.group_size(4), trial.group_size(5)] == [5, 7, 8, 10],
		"Group sizes for multipliers x2 to x5")
	assert_true(group.size() == trial.group_size(trial.reward_multiplier(wave)), "Group size follows the rolled multiplier")
	assert_true(group_types.keys().all(func(t: StringName) -> bool: return wave_types.has(t)), "Only the wave's own types")
	if wave_types.size() <= group.size():
		assert_true(wave_types.keys().all(func(t: StringName) -> bool: return group_types.has(t)), "Every type of the wave at least once")
	assert_true(trial._group_ids(group) == trial._group_ids(trial.build_group(wave)), "Same seed and wave give the same group")
	var boss_wave := GameConfig.boss_wave_interval
	var boss_group := trial.build_group(boss_wave)
	assert_true(boss_group.size() == trial.group_size(trial.reward_multiplier(boss_wave)) and boss_group[0]["boss"]
		and boss_group.slice(1).all(func(e: Dictionary) -> bool: return not e["boss"]), "A boss wave reserves one place for its boss")


func test_entry_rules() -> void:
	var trial := _wm.hazard_trial
	assert_true(not trial.enter(), "The opening countdown cannot enter Hazard")
	_offers.clear()
	_start(3)
	var multiplier := trial.reward_multiplier(3)
	assert_true(_offers.back() == [3, trial._group_ids(trial.build_group(3)), multiplier, trial.group_size(multiplier)],
		"The wave start publishes its multiplier and group")
	assert_true(trial.entry_refusal() == &"", "Frontline can enter during combat without a portal")
	await get_tree().process_frame
	assert_true(not trial.is_processing() and not trial._entry_pending and not trial.is_active(), "An offer never triggers entry automatically")
	var wheel := Node.new()
	add_child(wheel)
	wheel.add_to_group(&"frees_cursor")
	assert_true(trial.entry_refusal() == HazardTrial.REASON_DIALOG, "An open slot wheel blocks Hazard entry")
	wheel.free()
	TimeManager.request_pause(TimeManager.REASON_USER)
	assert_true(trial.entry_refusal() == HazardTrial.REASON_PAUSED, "Not while paused")
	TimeManager.release_pause(TimeManager.REASON_USER)
	_commander.is_commander_mode = true
	assert_true(trial.entry_refusal() == HazardTrial.REASON_FRONTLINE, "Not in Commander mode")
	_commander.is_commander_mode = false
	_rs.hazard_used = true
	assert_true(trial.entry_refusal() == HazardTrial.REASON_USED, "Once per wave")
	_rs.hazard_used = false
	await get_tree().process_frame


func test_clear() -> void:
	var trial := _wm.hazard_trial
	while trial.reward_multiplier(3) != 5:
		_wm.run_seed += 1
	_start(3)
	var outside := _commander.global_position
	var wave_scale := _wm.get_wave_mults(3)
	var kills_before := _rs.run_kills
	var prestige_before := _rs.wave_prestige_buffer
	var gold_before := _gold.gold
	var tracker := _wm.get_xp_tracker() as XpTracker
	var xp_before := tracker.xp
	_enemy_deaths = 0
	trial.request_entry()
	assert_true(trial._entry_pending and not trial.is_active(), "The default event gives the camera one frame to capture")
	await get_tree().process_frame
	assert_true(trial.is_active() and _wm.wave_state == Enums.WaveState.COMBAT, "Entering keeps the arena in combat")
	assert_true(_commander.global_position.is_equal_approx(_room.get_commander_spawn().global_position), "The commander moves into the room")
	var units := _units()
	var scaled := units.all(func(u: Enemy) -> bool:
		return (u.in_hazard_room and is_equal_approx(u.wave_hp_mult, wave_scale.x * 3.0)
			and is_equal_approx(u.wave_dmg_mult, wave_scale.y * 1.6)))
	assert_true(units.size() == 10 and scaled,
		"x5 spawns ten room units with 3x HP and 1.6x damage")
	var positions := {}
	for unit in units:
		positions[unit.global_position] = true
	assert_true(positions.size() == units.size(), "Extra rows keep the ten units from spawning on top of each other")
	for unit in units:
		unit._find_best_target()
	assert_true(units.all(func(u: Enemy) -> bool: return u.current_target == _commander), "Room units target the commander")
	_kill(units[0])
	assert_true(_gold.gold > gold_before and (tracker.xp > xp_before or tracker.commander_level > 0), "First kill pays gold and XP before exit")
	for unit in units.slice(1):
		_kill(unit)
	assert_true(_enemy_deaths == 0 and _rs.run_kills == kills_before and _rs.wave_prestige_buffer == prestige_before,
		"Room kills reach neither the wave nor the run tallies")
	assert_true(trial.is_active(), "The result waits for the end of the frame")
	await get_tree().process_frame
	var result: Dictionary = _exits.back() if not _exits.is_empty() else {}
	assert_true(result.get("result") == HazardTrial.CLEARED and result.get("kills") == units.size(), "Clear settles once")
	assert_true(_gold.gold == gold_before + int(result.get("gold", 0)), "Exit reports the gold already paid")
	assert_true(_wm.wave_state == Enums.WaveState.COMBAT and _rs.hazard_used, "After clear, the arena remains in combat and the attempt is used")
	assert_true(_commander.global_position.is_equal_approx(outside), "The commander returns to the entry point")
	assert_true(not trial.enter(), "No second room in the same wave")


func test_leave() -> void:
	_start(6)
	var trial := _wm.hazard_trial
	_room.reveal_arena_during_entry = false
	trial.request_entry()
	assert_true(trial.is_active() and not trial._entry_pending, "The instant cut transfers the commander in the same frame")
	_room.reveal_arena_during_entry = true
	assert_true(trial.is_active(), "A new wave reopens the room")
	var entered_multiplier := trial._reward_mult
	var entered_wave := trial._wave
	var units := _units()
	var saved_basic := GameConfig.mithril_drop_pct_basic
	var saved_other := GameConfig.mithril_drop_pct_other
	GameConfig.mithril_drop_pct_basic = 1.0
	GameConfig.mithril_drop_pct_other = 1.0
	var mithril_before := _rs.mithril
	_kill(units[0])
	assert_true(_rs.mithril == mithril_before + 1, "Mithril rolls and pays immediately for a normal kill")
	EventBus.fortress_hp_changed.emit(900, 1000, -100)
	EventBus.fortress_hp_changed.emit(800, 1000, -100)
	var warnings := _alerts.count(&"alert.hazard.fortress")
	# Advance the real clock through a wave boundary while the room is still active.
	_wm.wave_timer = 0.1
	_wm._tick_clock(0.2)
	assert_true(_wm.current_wave == 7 and trial.is_active(), "The arena clock spawns wave 7 while the room stays open")
	assert_true(trial._wave == entered_wave and trial._reward_mult == entered_multiplier, "The visit keeps its original wave and multiplier")
	_kill(units[1])
	GameConfig.mithril_drop_pct_basic = saved_basic
	GameConfig.mithril_drop_pct_other = saved_other
	var gold_paid := _gold.gold
	var exits_before := _exits.size()
	EventBus.hazard_leave_requested.emit()
	EventBus.hazard_leave_requested.emit()
	await get_tree().process_frame
	var result: Dictionary = _exits.back()
	assert_true(_exits.size() == exits_before + 1 and result["result"] == HazardTrial.LEFT and result["kills"] == 2, "Leaving settles once with the two kills")
	assert_true(_gold.gold == gold_paid and _rs.mithril == mithril_before + 2 and result["mithril"] == 2, "Leaving keeps earlier rewards and pays no extra")
	assert_true(_units().is_empty() and _rs.hazard_used and not trial.enter(), "Remaining room units are removed and wave 7 is marked used")
	assert_true(warnings == 1, "Fortress warnings are throttled")


func test_died_beats_won() -> void:
	_start(8)
	var trial := _wm.hazard_trial
	assert_true(trial.enter(), "Enter wave 8")
	var units := _units()
	for unit in units:
		_kill(unit)
	_commander.health.take_damage(DamageInfo.new(999, Enums.DamageType.TRUE, null))
	EventBus.hazard_leave_requested.emit()
	await get_tree().process_frame
	var result: Dictionary = _exits.back()
	assert_true(result["result"] == HazardTrial.DIED and result["kills"] == units.size(), "DIED takes priority over CLEARED and LEFT and retains kills")
	assert_true(_wm.wave_state == Enums.WaveState.COMBAT and not _wm._is_run_lost, "Room death does not end the arena fight")
	_commander.health.restore_state(100.0, 100, 0.0)


func test_undead_and_captain() -> void:
	_start(11)
	var trial := _wm.hazard_trial
	trial._offered_group = [
		{"id": &"undead", "scene": preload("res://entities/enemy/undead.tscn"), "boss": false},
		{"id": &"captain", "scene": preload("res://entities/enemy/captain.tscn"), "boss": false},
	]
	assert_true(trial.enter(), "Enter a group with a Captain and an Undead")
	var units := _units()
	var undead := units[0]
	var captain := units[1]
	var gold_before := _gold.gold
	_kill(undead)
	assert_true(undead.is_reviving and _gold.gold == gold_before, "Undead awaiting revival neither counts as done nor pays")
	undead._tick_revive(undead.data.revive_delay)
	_kill(undead)
	gold_before = _gold.gold
	_kill(captain)
	await get_tree().process_frame
	assert_true(trial.is_active() and captain.blast_pending and _gold.gold > gold_before,
		"The last Captain pays on death, but the room waits for its explosion")
	_commander.health.hp = 1
	_commander.global_position = captain.global_position
	captain._on_death_blast_timeout()
	await get_tree().process_frame
	assert_true(_exits.back()["result"] == HazardTrial.DIED and _exits.back()["kills"] == 2,
		"A fatal final explosion counts as DIED and keeps both kills")
	_commander.health.restore_state(100.0, 100, 0.0)


func test_boss_room() -> void:
	_start(GameConfig.boss_wave_interval)
	var trial := _wm.hazard_trial
	_boss_defeats = 0
	assert_true(trial.enter(), "Enter during a boss wave")
	var units := _units()
	var boss: Enemy
	for unit in units:
		if unit.is_boss():
			boss = unit
	assert_true(boss != null and bool(boss.get(&"in_hazard_trial")), "The room has its own boss")
	if boss == null:
		return
	for unit in units:
		if not unit.is_boss():
			_kill(unit)
	var mithril_before := _rs.mithril
	var exits_before := _exits.size()
	for i in 900:
		if not is_instance_valid(boss) or boss.is_dead:
			break
		_commander.health.hp = 100
		_kill(boss)
		await get_tree().physics_frame
	await get_tree().process_frame
	assert_true(_exits.size() == exits_before + 1 and _exits.back()["result"] == HazardTrial.CLEARED, "The room settles once its boss is down")
	assert_true(_rs.mithril == mithril_before, "The room boss does not drop Mithril")
	assert_true(_boss_defeats == 0 and _rs.run_bosses_defeated == 0, "The room boss is not the wave's boss")


func test_run_end_in_room() -> void:
	_start(9)
	var trial := _wm.hazard_trial
	assert_true(trial.enter(), "Enter before run end")
	var exits_before := _exits.size()
	_kill(_units()[0])
	var paid := _gold.gold
	EventBus.run_ended.emit(&"ABANDONED", {})
	await get_tree().process_frame
	assert_true(not trial.is_active() and _exits.size() == exits_before and _gold.gold == paid,
		"Run end empties the room without settling a second time or undoing paid gold")


func test_frame_rate_downscale() -> void:
	print("\n[GROUP 9] Low frame rate at x3")
	TimeManager.set_time_scale(3)
	_alerts.clear()
	TimeManager.check_frame_rate(1.0, 20.0)
	TimeManager.check_frame_rate(1.0, 20.0)
	assert_true(TimeManager.get_time_scale() == 3, "2 s under the floor keeps x3")
	TimeManager.check_frame_rate(1.0, 60.0)
	TimeManager.check_frame_rate(1.0, 20.0)
	TimeManager.check_frame_rate(1.0, 20.0)
	assert_true(TimeManager.get_time_scale() == 3, "A good frame starts the count again")
	TimeManager.check_frame_rate(1.0, 20.0)
	assert_true(TimeManager.get_time_scale() == 2 and not _alerts.has(&"alert.fps_downscale"), "3 s under the floor drops to x2 without a message")
	for i in 5:
		TimeManager.check_frame_rate(1.0, 10.0)
	assert_true(TimeManager.get_time_scale() == 2, "x2 is never lowered further")
	TimeManager.set_time_scale(1)
