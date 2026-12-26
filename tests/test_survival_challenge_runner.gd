extends Node
## Acceptance runner for the survival challenge: the stage numbers, how the multiplier climbs, how the
## challenge ends (walking in, the Recall Scroll, a fall), the chest reward, the units that chase the
## commander only, and the open gate. Prints PASS/FAIL then quits.

var passes: int = 0
var fails: int = 0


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


func _ready() -> void:
	print("\n=======================================================")
	print("                SURVIVAL CHALLENGE TEST                ")
	print("=======================================================")
	var real_repo := SaveManager.repository
	var real_data := SaveManager.data.duplicate(true)
	var real_can_write := SaveManager.can_write
	var real_loaded_from := SaveManager.loaded_from
	var real_load_failure := SaveManager.load_failure
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	SaveManager.can_write = true
	test_config_numbers()
	test_multiplier_climbs()
	await test_finish_by_walking_in()
	await test_finish_by_fall()
	await test_recall_scroll_ends_it()
	await test_gate_and_chase_rules()
	await test_magic_circle()
	await test_chase_only_units()
	await test_old_stage_units_leave()
	await test_swing_commits()
	await test_intercept_points()
	await test_kills_raise_multiplier()
	SaveManager.can_write = true
	SaveManager.set_repository(real_repo)
	SaveManager.load_save()
	SaveManager.data = real_data
	SaveManager.can_write = real_can_write
	SaveManager.loaded_from = real_loaded_from
	SaveManager.load_failure = real_load_failure
	print("=======================================================")
	print("SURVIVAL CHALLENGE TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================")
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func test_config_numbers() -> void:
	print("\n[GROUP 1] Stage numbers")
	var c: SurvivalChallengeConfig = load("res://data/config/survival_challenge.tres")
	assert_true(c.points_needed(1) == 75 and c.points_needed(2) == 100 and c.points_needed(3) == 150 and c.points_needed(9) == 150, "stage 1 takes 75 points, stage 2 100, the rest 150")
	assert_true(c.points_for(&"grunt") == 1 and c.points_for(&"captain") == 2 and c.points_for(&"brute") == 3 and c.points_for(&"nothing") == 1, "tier C gives 1 point, B 2, A 3")
	assert_true(is_equal_approx(c.hp_mult(1), 1.0) and is_equal_approx(c.hp_mult(3), 1.96), "health x1.4 per stage")
	assert_true(is_equal_approx(c.damage_mult(3), 1.5625), "damage x1.25 per stage")
	assert_true(is_equal_approx(c.speed_mult(2), 1.15) and is_equal_approx(c.speed_mult(3), 1.3) and is_equal_approx(c.speed_mult(30), 1.8), "speed +15% per stage, capped at +80%")
	assert_true(c.spawn_interval_at(1) > c.spawn_interval_at(5) and is_equal_approx(c.spawn_interval_at(99), c.spawn_interval_min), "units come faster and faster, down to a limit")
	assert_true(is_equal_approx(c.recall_cast_time, 0.3), "the recall takes 0.3 s")


func _running_challenge() -> SurvivalChallenge:
	var challenge := SurvivalChallenge.new()
	add_child(challenge)
	challenge.phase = SurvivalChallenge.Phase.RUNNING
	# No units are sent in these tests.
	challenge._spawn_left = 1.0e9
	return challenge


func _step(challenge: SurvivalChallenge, seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		challenge._physics_process(0.05)
		left -= 0.05


func test_multiplier_climbs() -> void:
	print("\n[GROUP 2] The multiplier climbs with the points")
	var challenge := _running_challenge()
	challenge.register_points(30)
	challenge.register_points(7)
	assert_true(absf(challenge.multiplier() - 1.493) < 0.01 and challenge.shown_multiplier() == 1.4, "37 of 75 points in stage 1 shows 1.4x")
	challenge.register_points(38)
	assert_true(challenge.stage == 2 and absf(challenge.multiplier() - 2.0) < 0.01, "75 points is 2.0x, stage 2")
	challenge.register_points(25)
	assert_true(absf(challenge.multiplier() - 2.25) < 0.01, "25 of 100 points into stage 2 is 2.25x")
	challenge.register_points(75)
	assert_true(challenge.stage == 3 and absf(challenge.multiplier() - 3.0) < 0.01 and challenge.stage_points == 0, "stage 2 took 100 and stage 3 begins")
	challenge.register_points(150)
	assert_true(challenge.stage == 4, "stage 3 took 150")
	var shown := challenge.shown_multiplier()
	assert_true(is_equal_approx(shown * 10.0, roundf(shown * 10.0)), "the bar shows one decimal, rounded down")
	var seen: Array[float] = []
	var on_progress := func(m: float, _s: int, _p: float) -> void: seen.append(m)
	EventBus.survival_progress.connect(on_progress)
	challenge.register_points(1)
	EventBus.survival_progress.disconnect(on_progress)
	assert_true(seen.size() == 1, "progress is announced at every kill")
	challenge.free()


func _run_state_with_chests(count: int) -> RunState:
	var run_state := RunState.new()
	add_child(run_state)
	run_state.add_chest(&"ash", count)
	return run_state


func test_finish_by_walking_in() -> void:
	print("\n[GROUP 3] Walking into the quarter keeps the multiplier and multiplies the chests")
	var run_state := _run_state_with_chests(6)
	var challenge := _running_challenge()
	challenge.stage = 3
	challenge.stage_points = 60
	var finished: Array[float] = []
	var on_finished := func(m: float) -> void: finished.append(m)
	EventBus.survival_finished.connect(on_finished)
	challenge._on_town_state_changed(true)
	EventBus.survival_finished.disconnect(on_finished)
	assert_true(challenge.phase == SurvivalChallenge.Phase.ENDED and challenge.end_reason == SurvivalChallenge.END_ENTERED, "it ends at once")
	assert_true(is_equal_approx(challenge.final_multiplier, 3.4), "the multiplier is kept: 3.4x")
	assert_true(run_state.run_chests == {&"ash": 20}, "6 chests x 3.4 rounded down = 20")
	assert_true(finished == [challenge.final_multiplier], "the end is announced once")
	assert_true(run_state.is_run_ended() and run_state.survival_multiplier == challenge.final_multiplier, "the run ends with the multiplier in its summary")
	var summary := run_state.build_summary(GameState.VICTORY, &"SURVIVED")
	assert_true(summary["chests"] == {"ash": 20} and summary["survival_multiplier"] == challenge.final_multiplier, "the summary carries both")
	challenge._on_town_state_changed(true)
	assert_true(run_state.run_chests == {&"ash": 20}, "a second end changes nothing")
	challenge.free()
	run_state.free()


func test_finish_by_fall() -> void:
	print("\n[GROUP 4] A fall drops the multiplier to the stage")
	var run_state := _run_state_with_chests(6)
	var challenge := _running_challenge()
	challenge.stage = 4
	challenge.stage_points = 75
	challenge._on_commander_died()
	assert_true(challenge.end_reason == SurvivalChallenge.END_FELL and is_equal_approx(challenge.final_multiplier, 4.0), "4.5x falls back to 4.0x")
	assert_true(run_state.run_chests == {&"ash": 24}, "6 chests x 4.0 = 24")
	challenge.free()
	run_state.free()
	var low_state := _run_state_with_chests(5)
	var low := _running_challenge()
	low._on_commander_died()
	assert_true(is_equal_approx(low.final_multiplier, 1.0) and low_state.run_chests == {&"ash": 5}, "the least is 1.0x: the chests are kept")
	low.free()
	low_state.free()
	var abandoned_state := _run_state_with_chests(2)
	var abandoned := _running_challenge()
	abandoned.stage = 2
	abandoned_state.end_run(&"ABANDONED")
	assert_true(abandoned.phase == SurvivalChallenge.Phase.ENDED and abandoned.end_reason == SurvivalChallenge.END_FELL, "abandoning during the challenge counts as a fall")
	assert_true(abandoned_state.run_chests == {&"ash": 4}, "2 chests x 2.0 = 4")
	abandoned.free()
	abandoned_state.free()


func _new_commander() -> CharacterBody3D:
	var commander: CharacterBody3D = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(commander)
	commander.global_position = Vector3(20, 0, 0)
	commander.set_physics_process(false)
	return commander


func test_recall_scroll_ends_it() -> void:
	print("\n[GROUP 5] The Recall Scroll, when it is in the game: free, 0.3 s, and it ends the challenge")
	var was_enabled: bool = GameConfig.recall_scroll_enabled
	GameConfig.recall_scroll_enabled = true
	var run_state := _run_state_with_chests(4)
	var area := TownArea.new()
	var revive := Marker3D.new()
	area.add_child(revive)
	area.revive_point = revive
	add_child(area)
	var commander := _new_commander()
	var challenge := _running_challenge()
	challenge._set_up_rules()
	EventBus.town_state_changed.connect(challenge._on_town_state_changed)
	var supplies: TownSupplies = commander.town_supplies
	supplies.scrolls = 0
	assert_true(supplies.start_cast(), "a scroll can be read with none in the bag")
	assert_true(is_equal_approx(supplies.cast_left, 0.3), "the cast takes 0.3 s")
	supplies.tick_cast(0.35)
	assert_true(commander.is_in_town(), "the commander is in the quarter")
	assert_true(challenge.phase == SurvivalChallenge.Phase.ENDED and challenge.end_reason == SurvivalChallenge.END_ENTERED, "the challenge ended by the recall")
	assert_true(supplies.scrolls == 0, "the scroll was free")
	assert_true(is_equal_approx(run_state.run_chests.get(&"ash", 0) / 4.0, challenge.final_multiplier) or run_state.run_chests[&"ash"] == floori(4.0 * challenge.final_multiplier), "the chests follow the multiplier")
	GameConfig.recall_scroll_enabled = false
	commander.town_state.leave()
	assert_true(not supplies.start_cast(), "with the scroll out of the game the free cast is refused too")
	GameConfig.recall_scroll_enabled = was_enabled
	challenge.free()
	commander.queue_free()
	area.queue_free()
	run_state.free()
	await get_tree().process_frame


func test_gate_and_chase_rules() -> void:
	print("\n[GROUP 6] The gate stays open and the units chase the commander only")
	var commander := _new_commander()
	var town: TownState = commander.town_state
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	assert_true(town.is_open_to_arena(), "in a wave the gate is open to the arena")
	town.reopen_left = 3.0
	assert_true(not town.is_open_to_arena(), "but not right after a way out")
	town.challenge_open = true
	assert_true(town.is_open_to_arena() and town.is_gate_open(), "in the challenge it is open even then")
	town.reset()
	assert_true(not town.challenge_open, "a new run closes it again")
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	var enemy: Enemy = (load("res://entities/enemy/grunt.tscn") as PackedScene).instantiate()
	add_child(enemy)
	enemy.global_position = Vector3(2, 0, 0)
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.set_physics_process(false)
	enemy.chase_commander_only = true
	enemy._find_best_target()
	assert_true(enemy.current_target == commander, "the unit's target is the commander, not the Fortress or a tower")
	enemy.queue_free()
	commander.queue_free()
	await get_tree().process_frame


func test_magic_circle() -> void:
	print("\n[GROUP 7] Stepping into the magic circle ends the challenge")
	var run_state := _run_state_with_chests(10)
	var area := TownArea.new()
	area.boundary = PackedVector2Array([Vector2(-40, -10), Vector2(-20, -10), Vector2(-20, 10), Vector2(-40, 10)])
	add_child(area)
	var commander := _new_commander()
	var challenge := _running_challenge()
	challenge._build_field()
	assert_true(challenge.circle_radius() > 24.0, "the circle reaches 11 m past the farthest corner of the walls (%.1f m)" % challenge.circle_radius())
	assert_true(is_equal_approx(challenge.circle_centre().x, -30.0), "centred on the quarter")
	commander.global_position = Vector3(challenge.circle_centre().x + challenge.circle_radius() + 4.0, 0, 0)
	challenge._physics_process(0.05)
	assert_true(challenge.phase == SurvivalChallenge.Phase.RUNNING, "outside the circle it goes on")
	commander.global_position = challenge.circle_centre() + Vector3(challenge.circle_radius() - 1.0, 0, 0)
	challenge._physics_process(0.05)
	assert_true(challenge.phase == SurvivalChallenge.Phase.ENDED and challenge.end_reason == SurvivalChallenge.END_ENTERED, "one step inside ends it, the multiplier kept")
	assert_true(is_instance_valid(challenge._dome) and is_instance_valid(challenge._circle), "the dome and the circle were built")
	challenge.free()
	commander.queue_free()
	area.queue_free()
	run_state.free()
	await get_tree().process_frame


func _new_unit(scene_path: String, stage_born: int) -> Enemy:
	var enemy: Enemy = (load(scene_path) as PackedScene).instantiate()
	enemy.chase_commander_only = true
	enemy.reward_scale = Vector4.ZERO
	enemy.add_to_group(&"challenge_unit")
	enemy.set_meta(&"survival_stage", stage_born)
	add_child(enemy)
	enemy.global_position = Vector3(30, 0, 0)
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.set_physics_process(false)
	return enemy


func test_chase_only_units() -> void:
	print("\n[GROUP 8] A challenge unit goes for the commander and never turns away")
	var commander := _new_commander()
	var brute := _new_unit("res://entities/enemy/brute.tscn", 1)
	assert_true(not brute.rush_active, "a Brute does not rush along the lane to the Fortress")
	# Many units on the commander: none has to wait for a place.
	var crowd: Array[Enemy] = []
	for i in 12:
		crowd.append(_new_unit("res://entities/enemy/grunt.tscn", 1))
	var all_hold := true
	for unit in crowd:
		if not unit._try_hold_hero_place(commander):
			all_hold = false
	assert_true(all_hold, "twelve melee units may all attack the commander at once")
	brute._check_blocked_path()
	assert_true(not brute.breaking_through, "a blocked way never sends it against a tower")
	brute._find_best_target()
	assert_true(brute.current_target == commander, "its target is the commander")
	for unit in crowd:
		unit.queue_free()
	brute.queue_free()
	commander.queue_free()
	await get_tree().process_frame


func test_old_stage_units_leave() -> void:
	print("\n[GROUP 9] After a new stage the units of the old one leave one by one")
	var run_state := _run_state_with_chests(1)
	var challenge := _running_challenge()
	var old_units: Array[Enemy] = []
	for i in 6:
		old_units.append(_new_unit("res://entities/enemy/grunt.tscn", 1))
	var fresh := _new_unit("res://entities/enemy/grunt.tscn", 2)
	challenge.stage = 1
	challenge.stage_points = 74
	challenge.register_points(1)
	assert_true(challenge.stage == 2, "the second stage began")
	var gone_after := func() -> int:
		var count := 0
		for unit in old_units:
			if unit.is_dead:
				count += 1
		return count
	assert_true(gone_after.call() <= 1, "they do not all go at once")
	_step(challenge, 1.0)
	var partway: int = gone_after.call()
	assert_true(partway >= 1 and partway < old_units.size(), "a few have gone after a second (%d of %d)" % [partway, old_units.size()])
	_step(challenge, 14.0)
	assert_true(gone_after.call() == old_units.size(), "all of them have gone after the retire time")
	assert_true(not fresh.is_dead, "the unit of the new stage stays")
	challenge.free()
	for unit in old_units:
		unit.queue_free()
	fresh.queue_free()
	run_state.free()
	await get_tree().process_frame


func test_swing_commits() -> void:
	print("\n[GROUP 10] A challenge unit swings at a moving commander and swings faster with speed")
	var commander := _new_commander()
	var grunt := _new_unit("res://entities/enemy/grunt.tscn", 1)
	grunt.current_target = commander
	var base_windup := grunt._get_attack_windup()
	assert_true(is_equal_approx(base_windup, 0.35), "at the first stage the wind-up is the usual 0.35 s")
	grunt.challenge_speed_factor = 2.0
	assert_true(is_equal_approx(grunt._get_attack_windup(), 0.175), "at twice the speed it is half of it")
	grunt.challenge_speed_factor = 100.0
	assert_true(is_equal_approx(grunt._get_attack_windup(), Enemy.CHALLENGE_MIN_WINDUP), "but never below the least")
	grunt.challenge_speed_factor = 1.0
	commander.velocity = Vector3.ZERO
	var still_reach := grunt._melee_reach()
	assert_true(is_equal_approx(grunt._commit_reach(), 0.0), "a commander standing still adds no reach")
	commander.velocity = Vector3(6.0, 0.0, 0.0)
	var moving := grunt._commit_reach()
	assert_true(is_equal_approx(moving, 6.0 * 0.35), "a commander at 6 m/s adds the ground it covers in the wind-up (%.2f m)" % moving)
	assert_true(grunt._melee_reach() > still_reach + 1.0 and is_equal_approx(grunt._attack_lunge(), GameConfig.enemy_attack_lunge), "the swing reaches that far ahead but the step forward stays short")
	commander.velocity = Vector3(40.0, 0.0, 0.0)
	assert_true(is_equal_approx(grunt._commit_reach(), Enemy.COMMIT_REACH_MAX), "the reach is capped")
	var brute := _new_unit("res://entities/enemy/brute.tscn", 1)
	brute.current_target = commander
	brute.challenge_speed_factor = 2.0
	var shown: Array = []
	var on_cone := func(_kind: StringName, _from: Vector3, _dir: Vector3, _reach: float, _arc: float, _w: float, windup: float) -> void: shown.append(windup)
	EventBus.melee_telegraph_started.connect(on_cone)
	brute._send_swing_telegraph(brute._get_attack_windup())
	EventBus.melee_telegraph_started.disconnect(on_cone)
	assert_true(shown.size() == 1, "a Brute still shows the cone of its swing although the challenge shortened the wind-up")
	brute.free()
	var ordinary: Enemy = (load("res://entities/enemy/grunt.tscn") as PackedScene).instantiate()
	add_child(ordinary)
	ordinary.set_physics_process(false)
	ordinary.current_target = commander
	assert_true(is_equal_approx(ordinary._commit_reach(), 0.0) and is_equal_approx(ordinary._get_attack_windup(), 0.35), "an ordinary unit is unchanged")
	ordinary.queue_free()
	grunt.queue_free()
	commander.queue_free()
	await get_tree().process_frame


func test_intercept_points() -> void:
	print("\n[GROUP 11] Some challenge units run for the point ahead of a moving commander")
	var commander := _new_commander()
	commander.global_position = Vector3(0, 0, 0)
	var unit := _new_unit("res://entities/enemy/grunt.tscn", 1)
	unit.current_target = commander
	var direct := unit._pursuit_point(commander)
	assert_true(direct.is_equal_approx(unit._get_attack_point(commander)), "a plain chaser goes for the commander itself")
	unit.intercept_bias = 1.0
	commander.velocity = Vector3.ZERO
	assert_true(unit._pursuit_point(commander).is_equal_approx(direct), "a commander standing still is gone for directly")
	commander.velocity = Vector3(0.0, 0.0, 6.0)
	var ahead := unit._pursuit_point(commander)
	assert_true(ahead.z > direct.z + 1.0 and is_equal_approx(ahead.x, direct.x), "a moving commander is cut off ahead along its way (%s)" % ahead)
	var lead := (ahead - direct).length() / 6.0
	assert_true(lead <= Enemy.INTERCEPT_MAX_LEAD + 0.001, "it never looks further ahead than the longest lead")
	unit.intercept_bias = 0.5
	assert_true((unit._pursuit_point(commander) - direct).length() < (ahead - direct).length(), "a smaller bias looks less far ahead")
	unit.intercept_bias = 1.0
	unit.global_position = Vector3(2.0, 0.0, 0.0)
	assert_true(unit._pursuit_point(commander).is_equal_approx(direct), "close by it goes straight for the commander")
	var cfg := load("res://data/config/survival_challenge.tres") as SurvivalChallengeConfig
	assert_true(cfg.intercept_chance > 0.0 and cfg.intercept_chance < 1.0, "only a share of the units cut the commander off")
	unit.free()
	commander.free()
	await get_tree().process_frame


func test_kills_raise_multiplier() -> void:
	print("\n[GROUP 12] Bringing units down gives points, time alone does not")
	var run_state := _run_state_with_chests(1)
	var challenge := _running_challenge()
	_step(challenge, 30.0)
	assert_true(is_equal_approx(challenge.multiplier(), 1.0), "standing about for 30 s leaves it at 1.0x")
	var report := func(type: StringName, killer: StringName) -> void:
		challenge._on_enemy_died(type, 1, 0, 0.0, 0, Vector3.ZERO, killer, false, false)
	report.call(&"grunt", &"HERO")
	report.call(&"captain", &"TOWER")
	report.call(&"brute", &"HERO")
	assert_true(challenge.stage_points == 6, "tier C 1 + tier B 2 + tier A 3 = 6 points")
	report.call(&"brute", &"OTHER")
	assert_true(challenge.stage_points == 6, "a unit sent away by the challenge does not count")
	challenge.finish(SurvivalChallenge.END_ENTERED)
	challenge.register_points(5)
	assert_true(challenge.stage_points == 6, "nothing counts once it has ended")
	challenge.free()
	run_state.free()
	await get_tree().process_frame
