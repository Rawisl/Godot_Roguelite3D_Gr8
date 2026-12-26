extends Node

## Playtest fixes on the experiment branch: the 5-minute wave cycle (flags, early advance,
## early clear bonus), the separate boss HP scale, the melee swing arc and reach, and the Brute
## spawn rush. Spawns and the clock are driven by hand.

const BossWaves := preload("res://tests/boss_waves.gd")

const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const BRUTE_SCENE: PackedScene = preload("res://entities/enemy/brute.tscn")
const COMMANDER_SCENE: PackedScene = preload("res://entities/commander/commander.tscn")

class MemorySaveRepository extends SaveRepository:
	var stored: Dictionary = {}
	func has_data() -> bool: return not stored.is_empty()
	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return stored.duplicate(true)
	func save_data(envelope: Dictionary) -> Error:
		stored = envelope.duplicate(true)
		last_error = OK
		return OK

class QuietRunState extends RunState:
	func end_run(_end_type: StringName = &"DEFEAT") -> void:
		pass

var passes: int = 0
var fails: int = 0
var _started: Array[int] = []
var _alerts: Array = []
var _spawned: Array[Enemy] = []
var _rs: RunState
var _gold: GoldManager
var _wm: WaveManager


func _ready() -> void:
	var real_repo := SaveManager.repository
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	EventBus.wave_started.connect(func(w: int, _boss: bool): _started.append(w))
	EventBus.alert_requested.connect(func(_t: int, key: StringName, params: Dictionary): _alerts.append([key, params]))
	EventBus.enemy_spawned.connect(func(e: Node):
		if e is Enemy:
			_spawned.append(e))

	await test_flags_follow_cycle_times()
	await test_one_group_left_calls_next_flag()
	await test_units_left_that_call_the_next_flag()
	await test_no_boss_while_a_runner_is_left()
	await test_held_units_count_as_left()
	test_last_group_is_a_group()
	await test_early_clear_pays_bonus_and_calls_boss()
	await test_early_clears_do_not_pile_up_the_clock()
	await test_early_flag_pays_prep_reward()
	await test_boss_comes_at_cycle_end_with_leftovers()
	await test_background_stream()
	test_boss_hp_scale()
	await test_swing_arc_and_reach()
	await test_brute_rush()

	SaveManager.set_repository(real_repo)
	SaveManager.load_save()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _setup(wave: int) -> void:
	_started.clear()
	_alerts.clear()
	_spawned.clear()
	_rs = QuietRunState.new()
	_rs.wave_index = wave
	_rs.waves_cleared = wave - 1
	add_child(_rs)
	_gold = GoldManager.new()
	add_child(_gold)
	_wm = WaveManager.new()
	BossWaves.fix(_wm)
	add_child(_wm)
	_wm.set_physics_process(false)
	await get_tree().process_frame


func _teardown() -> void:
	await get_tree().physics_frame
	for node in get_tree().get_nodes_in_group(&"enemy"):
		node.free()
	_wm.free()
	_gold.free()
	_rs.free()
	await get_tree().process_frame


func _spawn_all() -> void:
	while not _wm.spawn_queue.is_empty():
		_wm._spawn_enemy_at(Vector3(14.0 + _spawned.size() * 1.5, 0.0, 0.0))


func _kill_share(wave: int, share: float) -> void:
	var units: Array[Enemy] = []
	for e in _spawned:
		if is_instance_valid(e) and not e.is_dead and e.spawn_wave == wave:
			units.append(e)
	var n := ceili(units.size() * share)
	for i in range(n):
		units[i].health.take_damage(DamageInfo.true_damage(99999))
	_wm._prune_wave_units()


func test_flags_follow_cycle_times() -> void:
	print("\n[CASE] flags follow the cycle times")
	await _setup(1)
	_wm._start_next_wave()
	assert_true(_started == [1], "Flag 1 starts")
	var to_flag2: float = GameConfig.cycle_flag_seconds
	assert_true(is_equal_approx(_wm.wave_timer, to_flag2), "The clock counts to flag 2 (%.1f s)" % _wm.wave_timer)
	_wm._tick_clock(to_flag2)
	assert_true(_started == [1, 2], "Flag 2 starts at its time with flag 1 still alive")
	assert_true(is_equal_approx(_wm.cycle_elapsed, GameConfig.cycle_flag_seconds), "Cycle clock at flag 2 time")
	await _teardown()


func test_one_group_left_calls_next_flag() -> void:
	print("\n[CASE] one group left calls the next flag early")
	await _setup(7)
	_wm._start_next_wave()
	_spawn_all()
	var total := _wm._alive_of_wave(7)
	_kill_count(7, total / 2)
	_wm._tick_clock(0.1)
	assert_true(_wm.wave_timer > GameConfig.cycle_early_warning, "Half dead: no early call")
	assert_true(not _wm.is_flag_called_early(), "Half dead: the town gate stays shut")
	assert_true(not _wm.is_town_call_open(), "And the town gate with it")
	_kill_count(7, _wm._alive_of_wave(7) - GameConfig.cycle_call_left - 1)
	_wm._tick_clock(0.1)
	assert_true(not _wm.is_flag_called_early(), "One unit too many: no early call (%d of %d alive)" % [_wm._alive_of_wave(7), total])
	_kill_count(7, 1)
	_wm._tick_clock(0.1)
	assert_true(is_equal_approx(_wm.wave_timer, GameConfig.cycle_early_warning), "One group left: next flag after the warning (%d of %d alive)" % [_wm._alive_of_wave(7), total])
	assert_true(_wm._can_call_next_wave(), "The button can skip the warning")
	assert_true(_wm.is_flag_called_early() and _wm.is_town_call_open(), "One group left: the town gate opens")
	var alive_before := _wm._alive_of_wave(7)
	_wm._tick_clock(GameConfig.cycle_early_warning)
	assert_true(_started == [7, 8], "The next flag starts early")
	assert_true(not _wm.is_flag_called_early() and _wm.is_town_call_open(), "The next flag started: the town gate stays open a little")
	assert_true(alive_before > 0 and _wm._alive_of_wave(7) == alive_before, "The leftovers of the flag stay on the map")
	_wm._tick_clock(GameConfig.town_gate_linger - 0.5)
	assert_true(_wm.is_town_call_open(), "Still open just before its time")
	_wm._tick_clock(0.6)
	assert_true(not _wm.is_town_call_open(), "Then it shuts")
	await _teardown()


## A flag of a few units is not called before half of it fell, and a mode can set its own number.
func test_units_left_that_call_the_next_flag() -> void:
	print("\n[CASE] how many units left call the next flag")
	await _setup(1)
	assert_true(_wm._call_left(30) == GameConfig.cycle_call_left, "One group of a full flag")
	assert_true(_wm._call_left(4) == 2, "Half of a flag of four")
	_rs.mode = GameModeData.new()
	_rs.mode.cycle_call_left = 3
	assert_true(_wm._call_left(30) == 3, "The number of the mode when it has its own")
	await _teardown()


## With a boss next, the last units may be left over, but none that would walk past the commander to the Fortress.
func test_no_boss_while_a_runner_is_left() -> void:
	print("\n[CASE] no early boss while a unit that walks past the commander is alive")
	await _setup(4)
	_wm._start_next_wave()
	_spawn_all()
	var runners := _spawned.filter(func(e: Enemy) -> bool: return e.data.ignores_hero)
	assert_true(_wm.is_boss_wave(5) and not runners.is_empty(), "Wave 4 has %d of them and a boss after it" % runners.size())
	for e in _spawned:
		if not runners.has(e):
			e.health.take_damage(DamageInfo.true_damage(99999))
	for e in runners.slice(1):
		e.health.take_damage(DamageInfo.true_damage(99999))
	_wm._prune_wave_units()
	_wm._tick_clock(0.1)
	assert_true(not _wm.is_flag_called_early(), "One left: the boss waits")
	runners[0].health.take_damage(DamageInfo.true_damage(99999))
	_wm._prune_wave_units()
	_wm._tick_clock(0.1)
	assert_true(_wm.is_flag_called_early(), "None left: the boss is called")
	_wm._tick_clock(GameConfig.cycle_boss_warning)
	assert_true(_started == [4, 5] and _wm.is_town_call_open(), "The boss wave starts: the town gate stays open a little")
	_wm._tick_clock(GameConfig.town_gate_linger - 0.5)
	assert_true(_wm.is_town_call_open(), "As long as on any other wave")
	_wm._tick_clock(0.6)
	assert_true(not _wm.is_town_call_open(), "Then it shuts")
	await _teardown()


## What a cocoon of the cave still holds is left of its wave too.
func test_held_units_count_as_left() -> void:
	print("\n[CASE] units still inside a cocoon hold the next flag back")
	await _setup(7)
	_wm._start_next_wave()
	_spawn_all()
	var brood := (load("res://levels/cave/brood.tscn") as PackedScene).instantiate() as Enemy
	brood.data = load("res://levels/cave/brood_data.tres").duplicate()
	brood.set(&"share", [GRUNT_SCENE, GRUNT_SCENE] as Array[PackedScene])
	brood.spawn_wave = 7
	brood.set_physics_process(false)
	add_child(brood)
	_wm.register_wave_unit(brood)
	_kill_count(7, _wm._alive_of_wave(7) - GameConfig.cycle_call_left)
	_wm._tick_clock(0.1)
	assert_true(_wm._alive_of_wave(7) <= GameConfig.cycle_call_left and not _wm.is_flag_called_early(), "Two units inside: no early call")
	(brood.get(&"share") as Array).clear()
	_wm._tick_clock(0.1)
	assert_true(_wm.is_flag_called_early(), "All out: the next flag is called")
	await _teardown()


## No wave ends in a unit that walks in alone: its last group is about as big as the others and nothing trickles in.
func test_last_group_is_a_group() -> void:
	print("\n[CASE] the last group of a wave")
	var smallest := 99
	var streams := 0
	var broken: Array[String] = []
	for run_seed in [1, 7, 42]:
		var wm := WaveManager.new()
		wm.run_seed = run_seed
		for wave in range(1, 41):
			if wm.is_boss_wave(wave):
				continue
			streams += int(wm.has_cycle_stream(wave))
			var sizes := {}
			for unit in wm.generate_wave_composition(wave, run_seed):
				sizes[unit.group_index] = int(sizes.get(unit.group_index, 0)) + 1
			var last: int = sizes[sizes.keys().max()]
			smallest = mini(smallest, last)
			if last < maxi(3, int(sizes.values().max()) - 1):
				broken.append("seed %d wave %d: %d" % [run_seed, wave, last])
		wm.free()
	assert_true(broken.is_empty(), "At least three units in every last group (%d) %s" % [smallest, ", ".join(broken)])
	assert_true(streams == 0, "No flag sends units one by one (%d do)" % streams)


func _kill_count(wave: int, n: int) -> void:
	var killed := 0
	for e in _spawned:
		if killed >= n:
			break
		# A unit that comes back to life (Undead) would count as alive again, so it is left standing.
		if is_instance_valid(e) and not e.is_dead and e.spawn_wave == wave and e.data.revive_count == 0:
			e.health.take_damage(DamageInfo.true_damage(99999))
			killed += 1
	_wm._prune_wave_units()


func test_early_clear_pays_bonus_and_calls_boss() -> void:
	print("\n[CASE] early clear of the last flag pays gold and Mithril, then the boss")
	await _setup(4)
	_wm._start_next_wave()
	_spawn_all()
	var gold_before := _gold.gold
	var mithril_before := _rs.mithril
	var seconds_left := _wm.wave_timer
	_kill_share(4, 1.0)
	_wm._tick_clock(0.0)
	var gold_after := _gold.gold
	assert_true(gold_after > gold_before, "Gold bonus paid (%d -> %d)" % [gold_before, gold_after])
	assert_true(_rs.mithril > mithril_before or seconds_left < 60.0, "Mithril bonus paid for a minute or more left")
	var bonus_alert := _alerts.filter(func(a: Array) -> bool: return a[0] == &"alert.cycle_bonus")
	assert_true(bonus_alert.size() == 1, "One bonus alert")
	assert_true(is_equal_approx(_wm.wave_timer, GameConfig.cycle_boss_warning), "The boss comes after its warning")
	_wm._tick_clock(GameConfig.cycle_boss_warning)
	assert_true(_started == [4, 5], "Boss wave starts early")
	await _teardown()


func test_early_clears_do_not_pile_up_the_clock() -> void:
	print("
[CASE] early clears do not pile time onto the next flag")
	await _setup(1)
	_wm._start_next_wave()
	var longest := 0.0
	for w in range(1, 4):
		_spawn_all()
		_kill_share(w, 1.0)
		_wm._tick_clock(0.1)
		_wm._tick_clock(_wm.wave_timer)
		assert_true(_started.has(w + 1), "Flag %d starts early" % (w + 1))
		longest = maxf(longest, _wm.wave_timer)
	assert_true(longest <= GameConfig.cycle_max_flag_wait + 0.001,
			"The clock never waits more than %.0f s for a flag or the boss (%.1f s)" % [GameConfig.cycle_max_flag_wait, longest])
	await _teardown()


func test_early_flag_pays_prep_reward() -> void:
	print("
[CASE] a flag called early pays the PREP reward once")
	await _setup(2)
	var rewards: Array = []
	var on_reward := func(w: int, gain: int): rewards.append([w, gain])
	EventBus.cycle_flag_reward.connect(on_reward)
	_wm._start_next_wave()
	_spawn_all()
	_kill_share(2, 1.0)
	var prestige_before := _rs.prestige_pending  # after the kill prestige
	_wm._tick_clock(0.1)
	_wm._tick_clock(0.1)
	var gain := PrestigeCalc.wave_clear_prestige(2)
	assert_true(rewards == [[2, gain]], "One PREP reward for flag 2 (%s)" % [rewards])
	assert_true(_rs.prestige_pending == prestige_before + gain, "Its prestige is added")
	_wm._finish_wave_clear()
	assert_true(_rs.prestige_pending == prestige_before + gain, "A clean map after it does not pay the prestige again")
	EventBus.cycle_flag_reward.disconnect(on_reward)
	await _teardown()


func test_boss_comes_at_cycle_end_with_leftovers() -> void:
	print("\n[CASE] the boss comes at the cycle end whatever is left")
	await _setup(4)
	_wm._start_next_wave()
	_spawn_all()
	_kill_share(4, 0.5)
	var left := _wm.wave_timer
	_wm._tick_clock(left)
	assert_true(_started == [4, 5], "Boss wave starts at its time with half of flag 4 alive")
	assert_true(_wm._alive_of_wave(4) > 0, "Leftovers fight on with the boss wave")
	assert_true(_alerts.filter(func(a: Array) -> bool: return a[0] == &"alert.cycle_bonus").is_empty(), "No bonus without the early clear")
	await _teardown()


func test_background_stream() -> void:
	print("
[CASE] background stream between the flags")
	var chance := GameConfig.cycle_trickle_chance
	GameConfig.cycle_trickle_chance = 1.0
	await _setup(2)
	_wm._start_next_wave()
	_spawn_all()
	var flag_alive := _wm._alive_of_wave(2)
	var flag_spawned: int = _wm._flag_spawned.get(2, 0)
	var before := _spawned.size()
	for i in range(20):
		_wm._tick_cycle_stream(GameConfig.cycle_trickle_interval)
		if _spawned.size() > before:
			break
	assert_true(_spawned.size() == before + 1, "One stream unit after the interval")
	var unit: Enemy = _spawned[_spawned.size() - 1]
	assert_true(unit.spawn_wave == 2 and unit.has_meta(&"cycle_stream"), "The stream unit belongs to the running flag")
	assert_true(_wm._alive_of_wave(2) == flag_alive and _wm._flag_spawned.get(2, 0) == flag_spawned, "The stream does not count toward the units left")
	var own := _wm.generate_wave_composition(2, _wm.run_seed).size()
	assert_true(_wm._flag_unit_counts == {2: own} and _wm._flag_units_sent(2) == own + 1, "The flag is counted once and kept, its stream unit on top")
	_wm._tick_cycle_stream(GameConfig.cycle_trickle_interval * 0.5)
	assert_true(_spawned.size() == before + 1, "Nothing before the next interval")
	var cap := GameConfig.cycle_trickle_max_alive
	GameConfig.cycle_trickle_max_alive = _wm._wave_units.size()
	_wm._tick_cycle_stream(GameConfig.cycle_trickle_interval)
	assert_true(_spawned.size() == before + 1, "No stream unit while the map is full")
	GameConfig.cycle_trickle_max_alive = cap
	_wm.fixed_bosses = {3: &"gatebreaker"}
	_wm.cycle_elapsed = _wm._cycle_time_after(2) - GameConfig.cycle_spawn_stop
	_wm._tick_cycle_stream(GameConfig.cycle_trickle_interval)
	assert_true(_spawned.size() == before + 1, "The stream stops %.0f s before a boss" % GameConfig.cycle_spawn_stop)
	await _teardown()

	print("
[CASE] the stream stops once the flag is cleared")
	await _setup(2)
	_wm._start_next_wave()
	_spawn_all()
	_kill_count(2, _wm._alive_of_wave(2) - GameConfig.cycle_call_left)
	var after_clear := _spawned.size()
	for i in range(5):
		_wm._tick_cycle_stream(GameConfig.cycle_trickle_interval)
	assert_true(_spawned.size() == after_clear, "No stream unit after the flag is cleared")
	await _teardown()

	print("
[CASE] a flag without the stream roll sends no lone units")
	GameConfig.cycle_trickle_chance = 0.0
	await _setup(2)
	_wm._start_next_wave()
	_spawn_all()
	var grouped_only := _spawned.size()
	for i in range(5):
		_wm._tick_cycle_stream(GameConfig.cycle_trickle_interval)
	assert_true(_spawned.size() == grouped_only, "No stream unit on a flag that missed the roll")
	assert_true(_wm._flag_unit_counts.is_empty(), "Its wave is not built again to count its units")
	await _teardown()
	GameConfig.cycle_trickle_chance = 0.2
	var rolled := 0
	var probe := WaveManager.new()
	BossWaves.fix(probe)
	for w in range(1, 201):
		probe.run_seed = 7
		if probe.has_cycle_stream(w):
			rolled += 1
	probe.free()
	assert_true(rolled > 15 and rolled < 70, "About 20%% of the flags send the stream (%d of 200)" % rolled)
	GameConfig.cycle_trickle_chance = chance


func test_boss_hp_scale() -> void:
	print("\n[CASE] boss HP scale")
	var wm := WaveManager.new()
	BossWaves.fix(wm)
	assert_true(is_equal_approx(wm.boss_hp_scale(5), GameConfig.boss_hp_scale[4]), "A boss uses the factor of its wave")
	assert_true(is_equal_approx(wm.boss_hp_scale(10), GameConfig.boss_hp_scale[9]), "And a later one that of its own")
	wm.fixed_bosses = {9: &"iron_wall"}
	assert_true(is_equal_approx(wm.boss_hp_scale(9), GameConfig.boss_hp_scale[8] * GameConfig.boss_hp_by_look[&"iron_wall"]),
			"Times that of the boss itself when it has one")
	BossWaves.fix(wm)
	wm.hidden_wave = WaveManager.HiddenWave.FIGHT
	assert_true(is_equal_approx(wm.boss_hp_scale(GameConfig.victory_wave), GameConfig.boss_hp_scale[-1]), "The hidden boss counts as one past the last wave")
	wm.hidden_wave = WaveManager.HiddenWave.NONE
	var past := GameConfig.boss_wave_interval * (GameConfig.boss_hp_scale.size() + 1)
	assert_true(is_equal_approx(wm.boss_hp_scale(past), GameConfig.boss_hp_scale[-1]), "Bosses past the list keep the last health factor")
	assert_true(is_equal_approx(wm.boss_dmg_scale(5), GameConfig.boss_dmg_scale[4]), "A boss uses the damage factor of its wave")
	assert_true(is_equal_approx(wm.boss_dmg_scale(15), GameConfig.boss_dmg_scale[14]), "And a later one that of its own")
	var past_dmg := GameConfig.boss_wave_interval * (GameConfig.boss_dmg_scale.size() + 1)
	assert_true(is_equal_approx(wm.boss_dmg_scale(past_dmg), GameConfig.boss_dmg_scale[-1]), "Bosses past the list keep the last damage factor")
	wm.free()


func test_swing_arc_and_reach() -> void:
	print("\n[CASE] melee swing arc and reach")
	var hero: CharacterBody3D = COMMANDER_SCENE.instantiate()
	add_child(hero)
	hero.set_physics_process(false)
	hero.global_position = Vector3.ZERO
	var grunt := GRUNT_SCENE.instantiate() as Enemy
	add_child(grunt)
	grunt.set_physics_process(false)
	grunt.spawn_grace = false
	grunt.global_position = Vector3(1.6, 0.0, 0.0)
	grunt.set_target(hero)
	var hp: int = hero.get(&"health").hp
	# Facing the hero (the hero is on -X).
	grunt.rotation.y = atan2(-1.0, 0.0)
	grunt._execute_melee_strike()
	assert_true(hero.get(&"health").hp < hp, "A swing in reach and facing the hero hits")
	hp = hero.get(&"health").hp
	grunt.rotation.y = atan2(1.0, 0.0)
	grunt._execute_melee_strike()
	assert_true(hero.get(&"health").hp == hp, "A swing facing away misses")
	grunt.rotation.y = atan2(-1.0, 0.0)
	var lunge: float = GameConfig.enemy_attack_lunge
	grunt.global_position = Vector3(grunt.data.attack_range + Enemy.HERO_HIT_RADIUS + lunge + 0.1, 0.0, 0.0)
	grunt._execute_melee_strike()
	assert_true(hero.get(&"health").hp == hp, "Beyond attack_range + body radius + the step misses")
	assert_true(is_equal_approx(grunt._melee_reach(), grunt.data.attack_range + Enemy.HERO_HIT_RADIUS + lunge),
			"The swing decision uses the same reach as the hit, the step included")
	grunt._execute_melee_strike()
	assert_true(hero.get(&"health").hp == hp, "In reach only after the step: no hit without the step")
	grunt.global_position = Vector3(grunt.data.attack_range + Enemy.HERO_HIT_RADIUS + lunge - 0.1, 0.0, 0.0)
	var before_x := grunt.global_position.x
	# Run the wind-up: the step slides in over its last enemy_attack_lunge_time, then the swing lands.
	grunt.change_state(Enums.EnemyState.ATTACK)
	grunt.attack_windup_timer = 0.0
	grunt.is_attacking_active = false
	var dt := 1.0 / 60.0
	var top_weight := 0.0
	var moved_before_step := false
	var step_from := grunt._get_attack_windup() - GameConfig.enemy_attack_lunge_time
	for i in 120:
		if grunt.is_attacking_active:
			break
		var early := grunt.attack_windup_timer + dt < step_from - 0.001
		var x := grunt.global_position.x
		grunt._update_state(dt)
		grunt.move_and_slide()
		if early and absf(grunt.global_position.x - x) > 0.001:
			moved_before_step = true
		top_weight = maxf(top_weight, grunt.lunge_step_weight())
	assert_true(grunt.is_attacking_active, "The swing lands at the end of the wind-up")
	assert_true(not moved_before_step, "No step before the last %.2f s of the wind-up" % GameConfig.enemy_attack_lunge_time)
	assert_true(top_weight > 0.9, "The leg step plays during the slide (top weight %.2f)" % top_weight)
	assert_true(grunt.lunge_step_weight() == 0.0, "The leg step is over once the swing lands")
	assert_true(hero.get(&"health").hp < hp, "In reach only after the step: the swing steps in and hits")
	assert_true(absf(before_x - grunt.global_position.x - lunge) < 0.06,
			"The swing steps %.1f m toward the hero (%.2f)" % [lunge, before_x - grunt.global_position.x])
	grunt.free()
	hero.free()
	await get_tree().process_frame


func test_brute_rush() -> void:
	print("\n[CASE] Brute spawn rush")
	var brute := BRUTE_SCENE.instantiate() as Enemy
	add_child(brute)
	brute.set_physics_process(false)
	assert_true(brute.rush_active, "A Brute spawns rushing")
	var rush_speed := brute._move_speed()
	brute.end_rush(false)
	assert_true(not brute.rush_active and not brute._is_charger(), "The rush ends at the first contact")
	assert_true(is_equal_approx(rush_speed, brute._move_speed() * brute.data.spawn_rush_speed_mult), "Rush speed is spawn_rush_speed_mult times the walk")
	brute.free()
	await get_tree().process_frame
