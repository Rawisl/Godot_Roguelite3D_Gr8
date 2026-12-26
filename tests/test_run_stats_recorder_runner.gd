extends Node
## RunStatsRecorder: per-wave counts from the run's signals, and no log line when the save is blocked.

var passes := 0
var fails := 0
var _rs: RunState
var _recorder: RunStatsRecorder


func _ready() -> void:
	_rs = RunState.new()
	add_child(_rs)
	_recorder = RunStatsRecorder.new()
	_recorder.write_log = false
	add_child(_recorder)
	await get_tree().process_frame
	test_counts_land_in_the_latest_wave()
	test_gold_and_rerolls_follow_the_run()
	test_cards_by_kind()
	test_boss_time_and_enrage()
	test_level_read_on_clear()
	test_new_run_starts_clean()
	test_commander_health_and_spending()
	test_kills_spawns_and_culls()
	test_casts_dodges_potions_repairs()
	test_damage_dealt_by_source()
	test_fortress_health_by_wave()
	test_cards_offered_taken_and_held()
	test_damage_by_card()
	test_damage_taken_by_source()
	test_long_run_fits_the_server()
	test_bot_and_player_runs_have_the_same_fields()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] ", label)
	else:
		fails += 1
		printerr("[FAIL] ", label)


func _row(wave: int) -> Dictionary:
	for row in _recorder.get_waves():
		if int(row["wave"]) == wave:
			return row
	return {}


func test_counts_land_in_the_latest_wave() -> void:
	EventBus.run_started.emit()
	EventBus.wave_started.emit(1, false)
	EventBus.xp_gained.emit(4.0, true)
	EventBus.xp_gained.emit(1.5, false)
	EventBus.wave_started.emit(2, false)
	EventBus.xp_gained.emit(2.0, true)
	EventBus.commander_died.emit()
	assert_true(is_equal_approx(float(_row(1).get("xp_gained", 0.0)), 5.5), "XP before wave 2 starts belongs to wave 1")
	assert_true(is_equal_approx(float(_row(2).get("xp_gained", 0.0)), 2.0), "XP after wave 2 starts belongs to wave 2")
	assert_true(int(_row(2).get("deaths", 0)) == 1 and int(_row(1).get("deaths", -1)) == 0, "A fall counts in the latest wave")


func test_gold_and_rerolls_follow_the_run() -> void:
	EventBus.run_started.emit()
	EventBus.wave_started.emit(1, false)
	_rs.run_gold_earned += 120
	_rs.skill_state.rerolls_used += 2
	EventBus.wave_cleared.emit(1)
	assert_true(int(_row(1).get("gold_earned", 0)) == 120, "Gold earned during the wave is counted when it clears")
	assert_true(int(_row(1).get("rerolls", 0)) == 2, "Rerolls of the wave are counted")


func test_cards_by_kind() -> void:
	EventBus.run_started.emit()
	EventBus.wave_started.emit(3, false)
	EventBus.reward_picked.emit(&"whirlwind", &"ACTIVE", 1)
	EventBus.reward_picked.emit(&"armored", &"PASSIVE", 1)
	EventBus.reward_picked.emit(&"vitality", &"STAT", 1)
	EventBus.reward_picked.emit(&"tower_upgrade_arrow", &"STAT", 1)
	var row := _row(3)
	assert_true(int(row.get("cards_bought", 0)) == 4, "Every pick counts as a card")
	assert_true(int(row.get("cards_active", 0)) == 1 and int(row.get("cards_passive", 0)) == 1
		and int(row.get("cards_stat", 0)) == 1 and int(row.get("cards_tower", 0)) == 1,
		"Cards are split into active, passive, stat and tower")


func test_boss_time_and_enrage() -> void:
	EventBus.run_started.emit()
	EventBus.wave_started.emit(5, true)
	var boss := preload("res://entities/enemy/bulwark.tscn").instantiate() as Enemy
	boss.spawn_wave = 5
	_recorder._on_enemy_spawned(boss)
	TimeManager.game_time += 42.0
	EventBus.boss_enraged.emit()
	EventBus.boss_defeated.emit()
	var row := _row(5)
	assert_true(is_equal_approx(float(row.get("boss_alive_s", 0.0)), 42.0), "The boss lived 42 s")
	assert_true(float(row.get("boss_enraged", 0.0)) == 1.0, "A boss put down after Enrage is marked")
	boss.free()


func test_level_read_on_clear() -> void:
	var tracker := XpTracker.new()
	add_child(tracker)
	EventBus.run_started.emit()
	EventBus.wave_started.emit(2, false)
	# Set after run_started: the tracker resets its level when a run starts.
	tracker.commander_level = 7
	EventBus.wave_cleared.emit(2)
	assert_true(int(_row(2).get("commander_level", -1)) == 7, "The level is read when the wave clears")
	EventBus.wave_started.emit(3, false)
	TimeManager.game_time += 25.0
	EventBus.wave_cleared.emit(3)
	assert_true(is_equal_approx(float(_row(3).get("clear_s", 0.0)), 25.0), "A wave cleared 25 s after its start has clear_s 25")
	tracker.free()


func test_new_run_starts_clean() -> void:
	EventBus.run_started.emit()
	assert_true(_recorder.get_waves().is_empty(), "A new run starts with no rows")


func test_commander_health_and_spending() -> void:
	EventBus.run_started.emit()
	EventBus.wave_started.emit(4, false)
	EventBus.commander_hp_changed.emit(80, 120)
	EventBus.commander_hp_changed.emit(35, 120)
	EventBus.commander_hp_changed.emit(90, 120)
	var row := _row(4)
	assert_true(int(row.get("commander_hp_min", -1)) == 35 and int(row.get("commander_max_hp", -1)) == 120,
		"The lowest commander health of the wave is kept")
	EventBus.gold_changed.emit(400)
	EventBus.gold_changed.emit(300)
	EventBus.reward_picked.emit(&"armored", &"PASSIVE", 1)
	EventBus.gold_changed.emit(240)
	row = _row(4)
	assert_true(int(row.get("gold_spent", 0)) == 160, "Every drop of the wallet counts as gold spent")
	assert_true(int(row.get("card_gold", 0)) == 100, "The drop right before a pick is what the card cost")


func test_kills_spawns_and_culls() -> void:
	EventBus.run_started.emit()
	EventBus.wave_started.emit(6, false)
	EventBus.enemy_died.emit(&"grunt", 6, 9, 1.0, 0, Vector3.ZERO, &"HERO", true, false)
	EventBus.enemy_died.emit(&"grunt", 6, 3, 0.4, 0, Vector3.ZERO, &"TOWER", false, false)
	EventBus.enemy_died.emit(&"grunt", 6, 0, 0.0, 0, Vector3.ZERO, &"HERO", true, true)
	EventBus.stuck_event_logged.emit(4, &"grunt", Vector3.ZERO, 6)
	EventBus.stuck_event_logged.emit(0, &"grunt", Vector3.ZERO, 6)
	var row := _row(6)
	assert_true(int(row.get("hero_kills", 0)) == 1 and int(row.get("tower_kills", 0)) == 1,
		"Last hits split between the commander and the towers, Hazard room kills left out")
	assert_true(int(row.get("stuck_culls", 0)) == 1 and int(row.get("hard_cap_culls", 0)) == 1,
		"Stuck and hard cap removals are counted apart")


func test_casts_dodges_potions_repairs() -> void:
	EventBus.run_started.emit()
	EventBus.wave_started.emit(7, false)
	EventBus.skill_cast.emit(&"whirlwind", 0, 1, Vector3.ZERO, 3.0)
	EventBus.skill_cooldown_changed.emit(&"dodge", 1.5, 1.5)
	EventBus.skill_cooldown_changed.emit(&"dodge", 0.7, 1.5)
	EventBus.supplies_changed.emit(2, 0)
	EventBus.potion_used.emit()
	EventBus.fortress_repaired.emit(200, 2)
	var row := _row(7)
	assert_true(int(row.get("skill_casts", 0)) == 1, "A skill cast is counted")
	assert_true(int(row.get("dodges", 0)) == 1, "A dodge counts once, at the start of its cooldown")
	assert_true(int(row.get("potions_bought", 0)) == 2 and int(row.get("potions_used", 0)) == 1, "Potions bought and drunk")
	assert_true(int(row.get("repairs", 0)) == 1, "An emergency repair is counted")


func test_damage_dealt_by_source() -> void:
	EventBus.run_started.emit()
	EventBus.wave_started.emit(8, false)
	_recorder._on_unit_damaged(30, DamageInfo.new(30, Enums.DamageType.PHYSICAL, null, 0.0, Vector3.ZERO, true), 8)
	_recorder._on_unit_damaged(20, DamageInfo.new(20, Enums.DamageType.PHYSICAL, null), 8)
	_recorder._on_unit_damaged(50, DamageInfo.true_damage(50, null), 8)
	var row := _row(8)
	assert_true(int(row.get("hero_damage", 0)) == 30 and int(row.get("tower_damage", 0)) == 20,
		"Damage dealt splits between the commander and the towers, TRUE damage left out")


func test_fortress_health_by_wave() -> void:
	EventBus.run_started.emit()
	EventBus.wave_started.emit(1, false)
	EventBus.fortress_hp_changed.emit(400, 1000, -600)
	EventBus.fortress_hp_changed.emit(700, 1000, 300)
	EventBus.wave_started.emit(2, false)
	EventBus.fortress_hp_changed.emit(650, 1000, -50)
	assert_true(int(_row(1)["fortress_hp_min"]) == 400 and int(_row(1)["fortress_hp_end"]) == 700 and int(_row(1)["fortress_max_hp"]) == 1000,
		"A wave keeps the lowest and the last Fortress health")
	assert_true(int(_row(2)["fortress_hp_min"]) == 650, "The next wave starts its own low point")


func test_cards_offered_taken_and_held() -> void:
	EventBus.run_started.emit()
	EventBus.wave_started.emit(1, false)
	var state := _rs.skill_state
	state.reset()
	var offer := [{"id": &"sky_blade", "tier": 1}, {"id": &"vitality", "tier": 0}]
	EventBus.reward_offered.emit(offer, 0)
	EventBus.reward_offered.emit(offer, 0)
	state.active[0] = &"sky_blade"
	state.tiers[&"sky_blade"] = 1
	EventBus.reward_picked.emit(&"sky_blade", &"ACTIVE", 1)
	state.picks_used += 1
	EventBus.reward_offered.emit([{"id": &"sky_blade", "tier": 0}, {"id": &"vitality", "tier": 0}], 0)
	var totals := _recorder.get_card_totals()
	assert_true(totals["cards_offered"] == {"sky_blade:B": 1, "vitality:C": 2, "sky_blade:C": 1},
		"An offer counts once, however often the HUD asks for it, with the rank of each card")
	assert_true(totals["cards_picked"] == {"sky_blade:B": 1}, "The card taken is counted with its rank")
	assert_true(_row(1)["held"] == ["sky_blade:B"], "The wave keeps the cards in the slots")
	state.reset()


func test_damage_by_card() -> void:
	EventBus.run_started.emit()
	EventBus.wave_started.emit(3, false)
	EventBus.reward_offered.emit([{"id": &"firebomb", "tier": 1}], 0)
	var hits := [
		DamageInfo.new(30, Enums.DamageType.MAGIC, null, 0.0, Vector3.ZERO, true).caused_by(&"firebomb"),
		DamageInfo.new(20, Enums.DamageType.PHYSICAL, null, 0.0, Vector3.ZERO, true),
		DamageInfo.new(90, Enums.DamageType.PHYSICAL, null),
	]
	for hit: DamageInfo in hits:
		_recorder._on_unit_damaged(hit.amount, hit, 3)
	EventBus.skill_cast.emit(&"firebomb", 0, 1, Vector3.ZERO, 1.0)
	var totals := _recorder.get_card_totals()
	assert_true(totals["damage_by"] == {"firebomb:B": 30, "sword": 20}, "The commander's damage splits by card and sword, the towers left out")
	assert_true(totals["casts_by"] == {"firebomb:B": 1}, "Casts are counted by card")
	var blade := DamageInfo.new(5, Enums.DamageType.PHYSICAL, null, 0.0, Vector3.ZERO, true)
	blade.is_weapon_effect = true
	_recorder._on_unit_damaged(5, blade, 3)
	var row := _row(3)
	assert_true(int(row["skill_damage"]) == 30 and int(row["basic_attack_damage"]) == 25 and int(row["hero_damage"]) == 55,
			"The wave splits the commander's damage between skills and the basic attack with its weapon effects")


func test_damage_taken_by_source() -> void:
	EventBus.run_started.emit()
	EventBus.wave_started.emit(4, false)
	_recorder._on_structure_damaged(40, DamageInfo.new(40).caused_by(&"living_furnace"), &"fortress_taken")
	_recorder._on_structure_damaged(250, DamageInfo.true_damage(250).caused_by(&"commander_fall"), &"fortress_taken")
	_recorder._on_structure_damaged(7, DamageInfo.new(7), &"hero_taken")
	assert_true(_row(4)["fortress_by"] == {"living_furnace": 40, "commander_fall": 250}, "Area hits and the price of a fall have a name in the wave")
	assert_true(_row(4)["hero_by"] == {"other": 7}, "Only a hit nobody owns is other")
	assert_true(_recorder.get_taken_by()["fortress_taken_by"] == {"living_furnace": 40, "commander_fall": 250}, "And over the run")


func test_long_run_fits_the_server() -> void:
	var rows: Array[Dictionary] = []
	for wave in 900:
		rows.append({"wave": wave, "gold_earned": 100.0, "held": ["sky_blade:B", "vitality:C", "firebomb:A"], "hero_by": {"grunt": 100, "archer": 50}})
	var short := {"waves": rows.slice(0, 30)}
	RunStatsRecorder._fit_for_server(short)
	assert_true(short["waves"][0].has("held"), "A usual run keeps every detail")
	var long := {"waves": rows}
	RunStatsRecorder._fit_for_server(long)
	assert_true(not long["waves"][0].has("held") and long["waves"][0].has("gold_earned"), "A very long one gives up the detail of its rows")
	assert_true(rows[0].has("held"), "The recorder's own rows stay whole")


func test_bot_and_player_runs_have_the_same_fields() -> void:
	EventBus.run_started.emit()
	EventBus.wave_started.emit(1, false)
	EventBus.wave_cleared.emit(1)
	_rs.run_seed = 77
	var summary := _rs.build_summary(&"ABANDONED", _rs.get_run_result())
	var player := _recorder.build_run(RunStatsRecorder.SOURCE_PLAYER, &"ABANDONED", summary)
	var bot := _recorder.build_run(RunStatsRecorder.SOURCE_BOT, &"ABANDONED", summary)
	assert_true(player.keys() == bot.keys() and player["source"] != bot["source"], "Only the source tells a bot run from a player run")
	assert_true(player["seed"] == 77 and player["mode"] == String(_rs.mode.id) and (player["waves"] as Array).size() == 1, "The run carries the seed, the mode and the waves")
	var quiet := _row(1)
	assert_true(RunStatsRecorder.COUNTS.all(func(key: StringName) -> bool: return quiet.has(String(key)) and int(quiet[String(key)]) == 0),
			"A wave where nothing happened carries every count as 0")
	for key in ["version", "recorded_at", "result", "beginner", "waves_cleared", "fortress_taken_by", "hero_taken_by",
			"run_seconds", "game_seconds", "cards_offered", "cards_picked", "damage_by", "casts_by"]:
		assert_true(player.has(key), "The run has the field %s" % key)
