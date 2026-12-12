extends Node

## What the beginner run asks of the other systems, each alone: who gets the run and when it is
## done, the waves and their clock, the Hazard event that always comes, the chosen reward cards,
## the health limits, the siege units, the held gate and the held revive countdown.

const BEGINNER: BeginnerData = preload("res://data/config/beginner_run.tres")
const REAL_SCRIPT: WaveScript = preload("res://data/waves/wave_script.tres")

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

## An arrow tower stands, so its upgrade card can be taken.
class StandInBuilds extends BuildService:
	func get_tower_levels() -> Dictionary:
		return {&"arrow": [1]}

class StandInCommander extends CharacterBody3D:
	var health := HealthComponent.new()
	var is_dead := false

	func _init() -> void:
		health.max_hp = 200
		add_child(health)
		add_to_group(&"commander")

	func take_damage(info: DamageInfo) -> void:
		health.take_damage(info)

	func is_in_hazard_room() -> bool:
		return false

var passes: int = 0
var fails: int = 0
var _rs: RunState
var _gold: GoldManager
var _wm: WaveManager
var _started: Array[int] = []


func _ready() -> void:
	var real_repo := SaveManager.repository
	_fresh_save()
	EventBus.wave_started.connect(func(wave: int, _boss: bool) -> void: _started.append(wave))

	test_new_account_is_a_beginner()
	test_lesson_and_training_are_not_the_beginner_run()
	test_past_wave_five_is_done()
	test_marking_done_opens_the_lessons()
	test_beginner_run_counts_for_records()
	test_beginner_gold()
	var cycle_enabled := GameConfig.wave_cycle_enabled
	GameConfig.wave_cycle_enabled = true
	test_merged_script()
	await test_guided_waves_send_what_is_written()
	await test_held_clock()
	await test_guided_waves_wait_for_the_kills()
	await test_after_the_last_guided_wave()
	await test_boss_hp()
	await test_guided_hazard()
	GameConfig.wave_cycle_enabled = cycle_enabled
	await test_guided_offers()
	await test_guided_offers_stop()
	test_health_limits()
	await test_besieging_unit()
	await test_held_gate()
	await test_held_revive_countdown()
	test_weapon_durability()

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


func _fresh_save() -> void:
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()


#region Who gets the run
func test_new_account_is_a_beginner() -> void:
	print("\n[CASE] test_new_account_is_a_beginner")
	_fresh_save()
	assert_true(not RunLoader.beginner_done(), "A new account is a beginner")
	assert_true(RunLoader.build_player_config().beginner, "Play gives a new account the beginner run")
	assert_true(not RunLoader.build_config({}).beginner, "Tests and tools still build a real run")


func test_lesson_and_training_are_not_the_beginner_run() -> void:
	print("\n[CASE] test_lesson_and_training_are_not_the_beginner_run")
	_fresh_save()
	RunLoader.lesson = &"market"
	assert_true(not RunLoader.build_player_config().beginner, "A lesson is never the beginner run")
	RunLoader.lesson = &""
	RunLoader.start_training = true
	assert_true(not RunLoader.build_player_config().beginner, "Nor is the training room")


func test_past_wave_five_is_done() -> void:
	print("\n[CASE] test_past_wave_five_is_done")
	for row in [[{"1": 4}, false], [{"1": 5}, true], [{"10": 12}, false]]:
		_fresh_save()
		SaveManager.get_section(SaveManager.PROFILE)["best_by_start"] = row[0]
		assert_true(RunLoader.beginner_done() == row[1], "Best waves %s: done is %s" % row)


func test_marking_done_opens_the_lessons() -> void:
	print("\n[CASE] test_marking_done_opens_the_lessons")
	_fresh_save()
	SaveManager.mark_beginner_done()
	SaveManager.load_save()
	assert_true(RunLoader.beginner_done(), "The mark is in the save")
	assert_true(not RunLoader.build_player_config().beginner, "The next run is the real one")
	assert_true(RunLoader.tutorial_done(), "The lesson board is open")
	assert_true(SaveManager.is_lesson_done(TutorialService.LESSONS[0].id), "Lesson 1 counts as learned")
	assert_true(RunLoader.training_unlocked(), "The training room is open")


func test_beginner_run_counts_for_records() -> void:
	print("\n[CASE] test_beginner_run_counts_for_records")
	_fresh_save()
	var rs := RunState.new()
	add_child(rs)
	rs.init_from_config(RunLoader.build_player_config())
	var summary := rs.build_summary(&"DEFEAT", &"DEFEAT")
	assert_true(rs.is_beginner and summary.get("beginner", false), "The summary tells it is a beginner run")
	assert_true(not summary.tutorial and not summary.training, "It is recorded like any run")
	rs.free()


func test_beginner_gold() -> void:
	print("\n[CASE] test_beginner_gold")
	_fresh_save()
	assert_true(RunLoader.build_player_config().starting_gold == BEGINNER.starting_gold, "It starts with its own gold")
#endregion


#region Waves
## A wave manager on its own, guided as the beginner run sets it up, at the PREP before `wave`.
func _setup_waves(wave: int = 1) -> void:
	_started.clear()
	_rs = QuietRunState.new()
	_rs.wave_index = wave
	_rs.waves_cleared = wave - 1
	add_child(_rs)
	_gold = GoldManager.new()
	add_child(_gold)
	_wm = WaveManager.new()
	_wm.wave_script = WaveScript.merged(BEGINNER.wave_script, REAL_SCRIPT, BEGINNER.own_waves)
	_wm.guided_last_wave = BEGINNER.own_waves
	_wm.guided_boss_wave = BEGINNER.last_wave
	_wm.guided_boss_hp_mult = BEGINNER.boss_hp_mult
	add_child(_wm)
	_wm.set_physics_process(false)
	await get_tree().process_frame


func _teardown_waves() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for node in get_tree().get_nodes_in_group(&"enemy"):
		node.free()
	_wm.free()
	_gold.free()
	_rs.free()
	await get_tree().process_frame


func _spawn_wave() -> void:
	var x := 0.0
	while not _wm.spawn_queue.is_empty():
		_wm._spawn_enemy_at(Vector3(14.0 + x, 0.0, 0.0))
		x += 1.5
	if _wm.wave_state == Enums.WaveState.BOSS_INTRO:
		TimeManager.cancel_boss_intro()
		_wm._end_boss_intro()


func _kill_all() -> void:
	for enemy: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if enemy.is_dead:
			continue
		enemy.spawn_grace = false
		if enemy.is_boss():
			enemy._on_died()
		else:
			enemy.health.take_damage(DamageInfo.true_damage(999999))


func test_merged_script() -> void:
	print("\n[CASE] test_merged_script")
	var merged := WaveScript.merged(BEGINNER.wave_script, REAL_SCRIPT, 1)
	assert_true(merged.get_wave(1) == BEGINNER.wave_script.get_wave(1), "Wave 1 is the beginner's")
	var same_units := true
	var same_mults := true
	for wave in range(2, REAL_SCRIPT.get_last_wave() + 1):
		same_units = same_units and merged.get_wave(wave) == REAL_SCRIPT.get_wave(wave)
		same_mults = same_mults and merged.get_hp_mult(wave) == REAL_SCRIPT.get_hp_mult(wave) \
				and merged.get_dmg_mult(wave) == REAL_SCRIPT.get_dmg_mult(wave) \
				and merged.get_speed_mult(wave) == REAL_SCRIPT.get_speed_mult(wave) \
				and merged.get_structure_dmg_mult(wave) == REAL_SCRIPT.get_structure_dmg_mult(wave) \
				and merged.get_spawn_duration(wave) == REAL_SCRIPT.get_spawn_duration(wave)
	assert_true(same_units, "Waves 2 to 30 have the real units")
	assert_true(same_mults, "Waves 2 to 30 have the real multipliers")
	assert_true(is_equal_approx(merged.get_dmg_mult(1), 0.7), "Wave 1 hits as the beginner's")
	assert_true(merged.get_last_wave() == REAL_SCRIPT.get_last_wave(), "The real script's last wave stays the last")


## Whatever the normal waves add on top of their script (more units, elites) stays out of these.
func test_guided_waves_send_what_is_written() -> void:
	print("\n[CASE] test_guided_waves_send_what_is_written")
	for wave in range(1, BEGINNER.own_waves + 1):
		await _setup_waves(wave)
		_wm.start_guided_wave()
		_spawn_wave()
		var written := 0
		for entry in BEGINNER.wave_script.get_wave(wave):
			written += int(entry.count)
		var units := get_tree().get_nodes_in_group(&"enemy")
		assert_true(written == 15, "Fifteen units are written")
		assert_true(units.size() == written, "Wave %d sends its %d units, not %d" % [wave, written, units.size()])
		assert_true(units.all(func(unit: Node3D) -> bool: return unit.scale.is_equal_approx(Vector3.ONE)), "Wave %d has no elite" % wave)
		await _teardown_waves()


func test_held_clock() -> void:
	print("\n[CASE] test_held_clock")
	await _setup_waves()
	_wm.clock_held = true
	_wm._tick_clock(1000.0)
	EventBus.next_wave_requested.emit()
	assert_true(_started.is_empty(), "A held clock starts no wave and refuses the button")
	_wm.start_guided_wave()
	assert_true(_started == [1], "The guide starts the wave itself")
	await _teardown_waves()


func test_guided_waves_wait_for_the_kills() -> void:
	print("\n[CASE] test_guided_waves_wait_for_the_kills")
	await _setup_waves()
	_wm.start_guided_wave()
	_spawn_wave()
	var sent := get_tree().get_nodes_in_group(&"enemy").size()
	_wm._tick_clock(300.0)
	_wm._tick_cycle_stream(300.0)
	assert_true(_started == [1], "Time alone never ends wave 1")
	assert_true(get_tree().get_nodes_in_group(&"enemy").size() == sent, "No unit walks in between")
	_kill_all()
	await get_tree().process_frame
	_wm._tick_clock(300.0)
	assert_true(_wm.wave_state == Enums.WaveState.PREP and _started == [1], "The PREP after it waits for the guide")
	_wm.start_guided_wave()
	assert_true(_started == [1, 2] and _wm.uses_wave_cycle() and _wm.wave_timer > 0.0, "Wave 2 runs on the clock of a real run")
	_wm._tick_clock(_wm.wave_timer)
	assert_true(_started == [1, 2, 3], "And wave 3 comes when that clock ends")
	await _teardown_waves()


func test_after_the_last_guided_wave() -> void:
	print("\n[CASE] test_after_the_last_guided_wave")
	await _setup_waves(5)
	_wm.start_guided_wave()
	_spawn_wave()
	_kill_all()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(_wm.wave_state == Enums.WaveState.PREP and _wm.waves_cleared == 5, "Wave 5 is cleared")
	_wm.restart_prep_clock(45.0)
	assert_true(is_equal_approx(_wm.wave_timer, 45.0), "The free time is 45 seconds")
	_wm._tick_clock(45.0)
	assert_true(_started == [5, 6], "Wave 6 follows")
	assert_true(_wm.uses_wave_cycle() and _wm._cycle_active and is_zero_approx(_wm.cycle_elapsed), "It opens a fresh cycle")
	await _teardown_waves()


func test_boss_hp() -> void:
	print("\n[CASE] test_boss_hp")
	await _setup_waves(5)
	assert_true(is_equal_approx(_wm.boss_hp_scale(5), GameConfig.boss_hp_scale[0] * 0.5), "The beginner boss has half the HP")
	assert_true(is_equal_approx(_wm.boss_hp_scale(10), GameConfig.boss_hp_scale[1]), "The next boss is the real one")
	await _teardown_waves()


func test_guided_hazard() -> void:
	print("\n[CASE] test_guided_hazard")
	var room := (load("res://levels/corridor/hazard_room.tscn") as PackedScene).instantiate() as Node3D
	add_child(room)
	room.global_position = Vector3(0.0, 0.0, 200.0)
	var commander := StandInCommander.new()
	add_child(commander)
	await _setup_waves(5)
	var trial := _wm.hazard_trial
	# A seed whose own roll fails, so only the guide turns the event on.
	while trial.event_roll(5):
		_wm.run_seed += 1
	trial.guided_wave = 5
	_wm.start_guided_wave()
	_spawn_wave()
	assert_true(trial.event_wave == 5, "The guided boss wave always has the event")
	var boss := _wm._boss_instance as BossEnemy
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	commander.global_position = boss.global_position + Vector3(GameConfig.hazard_trigger_range + 0.1, 0.0, 0.0)
	trial._physics_process(0.016)
	assert_true(not trial._entry_pending and not trial.is_active(), "Out of range nothing happens")
	commander.global_position = boss.global_position + Vector3(GameConfig.hazard_trigger_range - 0.1, 0.0, 0.0)
	trial._physics_process(0.016)
	assert_true(trial.hits_on_boss == 0 and (trial._entry_pending or trial.is_active()), "In range the fall comes without a hit")
	trial._cancel_pending_entry()
	trial.set_physics_process(false)
	await _teardown_waves()
	room.free()
	commander.free()
	TimeManager.set_arena_scale(1.0)
#endregion


#region Reward cards
func _setup_rewards() -> RewardService:
	_rs = QuietRunState.new()
	add_child(_rs)
	_rs.init_from_config(RunConfig.create_default(11))
	_gold = GoldManager.new()
	add_child(_gold)
	var service := RewardService.new()
	service.pool = load("res://data/config/reward_pool.tres")
	add_child(service)
	await get_tree().process_frame
	_gold.gold = 0
	service.refresh_offer()
	return service


func _teardown_rewards(service: RewardService) -> void:
	service.free()
	_gold.free()
	_rs.free()
	await get_tree().process_frame


func _ids(service: RewardService) -> Array:
	return service.get_current_offer().map(func(card: Dictionary) -> StringName: return card.id)


func _is_active(service: RewardService, id: StringName) -> bool:
	return service.find_card_data(id).kind == SkillData.Kind.ACTIVE


func test_guided_offers() -> void:
	print("\n[CASE] test_guided_offers")
	var service := await _setup_rewards()
	_gold.gold = 1000
	var builds := StandInBuilds.new()
	add_child(builds)
	service.start_guided_offers(BEGINNER.card_offers)
	var first := _ids(service)
	assert_true(first.size() == 3 and first.all(func(id: StringName) -> bool: return _is_active(service, id)), "Set 1 is three active skills")
	assert_true(first[0] != first[1] and first[1] != first[2] and first[0] != first[2], "All different")
	service.refresh_offer()
	assert_true(_ids(service) == first, "Drawing again shows the same cards")
	assert_true(service.can_reroll() and service.reroll(), "It can be rerolled")
	var second := _ids(service)
	assert_true(second.size() == 3 and second.all(func(id: StringName) -> bool: return _is_active(service, id)), "Again three active skills")
	assert_true(second.any(func(id: StringName) -> bool: return not first.has(id)), "Not the same three")
	var before := _gold.gold
	assert_true(not service.can_reroll() and not service.reroll() and _gold.gold == before, "A second reroll is refused and costs nothing")
	assert_true(service.pick(second[1]) and service.state.active.has(second[1]), "Any of them can be taken")
	var third := _ids(service)
	assert_true(third.size() == 3 and third[2] == &"tower_upgrade_arrow" and not service.can_reroll(), "Then three cards with one tower upgrade")
	assert_true(not service.pick(third[0]), "Only the upgrade can be taken")
	assert_true(service.guided_left() == 2 and service.pick(&"tower_upgrade_arrow"), "It is taken")
	assert_true(_ids(service).size() == 3 and _ids(service)[2] == &"armored" and service.find_card_data(&"armored").kind == SkillData.Kind.PASSIVE, "Then one passive skill")
	assert_true(service.pick(&"armored") and service.state.passive.has(&"armored"), "It is held")
	assert_true(service.guided_left() == 0 and service.can_reroll(), "The guide is over")
	var rng := RewardOfferGenerator.make_rng(11, service.state.picks_used, service.state.rerolls_used)
	var usual := RewardOfferGenerator.generate(service.state, service.get_catalog(), rng, 1, service.config, builds.get_tower_levels())
	assert_true(_ids(service) == usual.map(func(card: Dictionary) -> StringName: return card.id), "The next set is drawn as usual")
	builds.free()
	await _teardown_rewards(service)


func test_guided_offers_stop() -> void:
	print("\n[CASE] test_guided_offers_stop")
	var service := await _setup_rewards()
	var usual := _ids(service)
	service.start_guided_offers(BEGINNER.card_offers)
	service.stop_guided_offers()
	assert_true(service.guided_left() == 0 and _ids(service) == usual, "Stopping puts the usual set back")
	await _teardown_rewards(service)
#endregion


#region Units, health and the gate
func test_health_limits() -> void:
	print("\n[CASE] test_health_limits")
	var health := HealthComponent.new()
	health.max_hp = 100
	add_child(health)
	health.hp = 30
	health.max_hit = 1
	health.min_hp = 20
	assert_true(health.take_damage(40) == 1 and health.hp == 29, "A hit takes one HP")
	for i in 50:
		health.take_damage(40)
	assert_true(health.hp == 20, "Fifty hits stop at the floor")
	var hits: Array[int] = []
	health.damaged.connect(func(amount: int, _info: DamageInfo) -> void: hits.append(amount))
	assert_true(health.take_damage(40) == 0, "A hit at the floor takes nothing")
	assert_true(hits == [0], "But it still lands, with nothing taken")
	health.hp = 10
	health.take_damage(5)
	assert_true(health.hp == 10, "The floor never heals")
	health.max_hit = 0
	health.min_hp = 0
	health.take_damage(40)
	assert_true(health.hp == 0, "Without the limits the hit kills")
	health.free()


func test_besieging_unit() -> void:
	print("\n[CASE] test_besieging_unit")
	var rs := QuietRunState.new()
	add_child(rs)
	var gold := GoldManager.new()
	add_child(gold)
	var fortress := (load("res://entities/fortress/fortress.tscn") as PackedScene).instantiate() as Fortress
	add_child(fortress)
	fortress.global_position = Vector3(-20.0, 0.0, 0.0)
	var commander := (load("res://entities/commander/commander.tscn") as PackedScene).instantiate() as Node3D
	add_child(commander)
	commander.set_physics_process(false)
	var grunt := (load("res://entities/enemy/grunt.tscn") as PackedScene).instantiate() as Enemy
	add_child(grunt)
	grunt.set_physics_process(false)
	grunt.global_position = Vector3(3.0, 0.0, 0.0)
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false
	grunt.besieging = true
	grunt.health.min_hp = 1
	await get_tree().process_frame
	gold.gold = 0
	grunt._find_best_target()
	assert_true(grunt.current_target == fortress, "It goes for the Fortress with the commander next to it")
	for i in 20:
		grunt.take_damage(DamageInfo.new(5, Enums.DamageType.PHYSICAL, commander))
		grunt._update_hero_rules(0.1)
	grunt._find_best_target()
	assert_true(grunt.current_target == fortress, "Hits do not turn it")
	assert_true(grunt.is_hidden_from_towers() and grunt.can_be_targeted(), "Towers leave it alone, the commander can hit it")
	grunt.apply_commander_taunt(commander, 10.0)
	assert_true(grunt.current_target == commander, "A taunt turns it on the commander")
	grunt._update_timers(10.1)
	assert_true(grunt.current_target == fortress, "It goes back once the taunt is over")
	var deaths := [0]
	var count := func(_a: StringName, _b: int, _c: int, _d: float, _e: int, _f: Vector3, _g: StringName, _h: bool, _i: bool) -> void: deaths[0] += 1
	EventBus.enemy_died.connect(count)
	grunt.health.min_hp = 0
	grunt.take_damage(DamageInfo.new(99999, Enums.DamageType.PHYSICAL, commander))
	EventBus.enemy_died.disconnect(count)
	assert_true(grunt.is_dead and deaths[0] == 1, "It can be killed and its death is told")
	assert_true(gold.gold == 0 and rs.prestige_pending == 0 and rs.mithril == 0 and rs.run_kills == 0, "It pays nothing and is no kill")
	await get_tree().physics_frame
	for node: Node in [grunt, commander, fortress, gold, rs]:
		node.free()


func test_held_gate() -> void:
	print("\n[CASE] test_held_gate")
	var commander := (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(commander)
	commander.set_physics_process(false)
	await get_tree().process_frame
	var town: TownState = commander.town_state
	EventBus.state_changed.emit(&"PREP", &"COMBAT")
	assert_true(town.gate_refusal() == TownState.REASON_NONE, "The gate is open in PREP")
	town.gate_held = true
	assert_true(town.gate_refusal() == TownState.REASON_UNAVAILABLE, "The guide can hold it from outside")
	town.in_town = true
	assert_true(town.gate_refusal() == TownState.REASON_UNAVAILABLE, "And from inside")
	commander.free()


func test_held_revive_countdown() -> void:
	print("\n[CASE] test_held_revive_countdown")
	var fortress := (load("res://entities/fortress/fortress.tscn") as PackedScene).instantiate() as Fortress
	add_child(fortress)
	var commander := (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(commander)
	commander.set_physics_process(false)
	await get_tree().process_frame
	var revive: CommanderRevive = commander.revive_state
	revive.set_process(false)
	commander.die()
	revive.tick_countdown(2.0)
	revive.hold_countdown = true
	revive.tick_countdown(60.0)
	assert_true(revive.counting and is_equal_approx(revive.countdown_left, GameConfig.revive_countdown - 2.0), "The held countdown stands still")
	revive.pick(CommanderRevive.BUFF_ARMOR)
	revive.hold_countdown = false
	revive.tick_countdown(GameConfig.revive_countdown)
	assert_true(not revive.counting and revive.buff == CommanderRevive.BUFF_ARMOR, "Released, it ends with the picked buff")
	commander.free()
	fortress.free()


func test_weapon_durability() -> void:
	print("\n[CASE] test_weapon_durability")
	var rs := QuietRunState.new()
	add_child(rs)
	rs.grant_weapon(&"burn")
	var told: Array = []
	var listen := func(id: StringName, value: int, max_value: int) -> void: told.append([id, value, max_value])
	EventBus.weapon_durability_changed.connect(listen)
	rs.set_weapon_durability(&"burn", 20)
	EventBus.weapon_durability_changed.disconnect(listen)
	assert_true(rs.get_durability(&"burn") == 20 and told == [[&"burn", 20, 40]], "The weapon is worn to 20/40 and the HUD is told")
	rs.free()
#endregion
