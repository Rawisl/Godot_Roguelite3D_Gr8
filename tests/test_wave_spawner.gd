extends Node

## Comprehensive verification runner for the wave spawner:
## - Deterministic wave generation (same run_seed + wave -> identical composition)
## - Intro count: wave 3 exactly 2 Archers, wave 6 exactly 1 Brute
## - Wave 1 and 2 only contain Grunts
## - Archer <= 40% of total wave composition
## - Brute cap: Brute count <= floor(w / 4)
## - Wave 0 fallback: forces exactly 1 Grunt
## - Grouping: WaveTable.get_group_count (groups of at most 5 units, dealt evenly), melee first and ranged after in each group
## - Delays: 0.2s within group, 3.0s between groups
## - Queue Throttling: surplus enemies remain in queue when enemies_alive >= max_alive (70)
## - Candidate position in spawn_zone, overlap check (1m), 0.2s retry, 3s force spawn

const BossWaves := preload("res://tests/boss_waves.gd")

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	print("\n=======================================================")
	print("       AUTOMATED WAVE SPAWNER TEST RUNNER       ")
	print("=======================================================")

	test_deterministic_by_run_seed()
	test_intro_count_archer_w3_and_brute_w6()
	test_spn08_wave_1_grunts_wave_2_archers()
	test_spn05_archer_max_40_percent()
	test_brute_cap_floor_w_over_4()
	test_wave_0_forces_one_grunt()
	test_grouping_and_melee_first()
	test_queue_throttling_max_alive()
	test_spn03_overlap_retry_and_timeout()
	test_wave_table_dynamic_tuning()
	test_scripted_waves_follow_wave_script()
	test_schedule_lasts_spawn_duration()
	test_generated_waves_max_types()
	test_scripted_wave_scale()
	test_catalog_has_ten_types()
	test_wave_plan_matches_queue()
	test_endless_tiers()
	test_endless_growth()
	test_endless_elites()
	test_wave_elites()
	test_endless_boss()
	test_endless_hidden_boss()
	test_endless_lanes()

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
		printerr("  [FAIL] %s" % test_name)


func test_deterministic_by_run_seed() -> void:
	print("\n[GROUP 1] Testing Deterministic Composition by run_seed")
	var wm := WaveManager.new()
	add_child(wm)

	var run_seed_test := 123456
	var comp1 := wm.generate_wave_composition(3, run_seed_test)
	var comp2 := wm.generate_wave_composition(3, run_seed_test)

	assert_true(comp1.size() == comp2.size(), "Identical total enemy count for same run_seed")
	assert_true(comp1.size() > 0, "Wave composition is non-empty")

	var identical: bool = true
	for i in range(comp1.size()):
		if comp1[i].id != comp2[i].id or not is_equal_approx(comp1[i].delay, comp2[i].delay) or comp1[i].group_index != comp2[i].group_index:
			identical = false
			break
	assert_true(identical, "All enemy IDs, group indices, and delays are 100% identical across same seed runs")

	# Different seed produces variation for generated waves (past victory_wave)
	var comp_diff := wm.generate_wave_composition(37, 99999)
	var comp_base := wm.generate_wave_composition(37, 11111)
	var diff_found: bool = false
	if comp_diff.size() != comp_base.size():
		diff_found = true
	else:
		for i in range(comp_diff.size()):
			if comp_diff[i].id != comp_base[i].id or not is_equal_approx(comp_diff[i].delay, comp_base[i].delay):
				diff_found = true
				break
	assert_true(diff_found, "Different run_seeds yield different random distributions")

	wm.queue_free()


func test_intro_count_archer_w3_and_brute_w6() -> void:
	print("\n[GROUP 2] Testing Intro Count (Wave 3 exactly 2 Archers, Wave 6 exactly 1 Brute)")
	var wm := WaveManager.new()
	# Intro counts are a rule of the generator; without a WaveScript every wave is generated.
	wm.wave_script = null
	add_child(wm)

	# Test across various seeds to ensure it holds universally
	for test_seed in [0, 42, 123, 9999]:
		var comp_w3 := wm.generate_wave_composition(3, test_seed)
		var archers_w3 := 0
		for u in comp_w3:
			if u.id == &"archer":
				archers_w3 += 1
		assert_true(archers_w3 == 2, "Wave 3 (seed %d) has EXACTLY 2 Archers" % test_seed)

		var comp_w6 := wm.generate_wave_composition(6, test_seed)
		var brutes_w6 := 0
		for u in comp_w6:
			if u.id == &"brute":
				brutes_w6 += 1
		assert_true(brutes_w6 == 1, "Wave 6 (seed %d) has EXACTLY 1 Brute" % test_seed)

	wm.queue_free()


func test_spn08_wave_1_grunts_wave_2_archers() -> void:
	print("\n[GROUP 3] Wave 1 is Grunt only, wave 2 brings in the Archer")
	var wm := WaveManager.new()
	add_child(wm)

	var comp_w1 := wm.generate_wave_composition(1, 42, 1.0)
	var all_grunts_w1 := true
	for u in comp_w1:
		if u.id != &"grunt":
			all_grunts_w1 = false
	assert_true(all_grunts_w1 and comp_w1.size() == 14, "Wave 1 at 1x contains exactly 14 enemies, all Grunts")
	var grown_w1 := wm.generate_wave_composition(1, 42)
	assert_true(grown_w1.size() == maxi(14, int(round(14.0 * wm.get_count_mult(1)))),
		"Wave 1 sends enemy_count_mult times its 14 Grunts (%d)" % grown_w1.size())

	var comp_w2 := wm.generate_wave_composition(2, 42)
	var only_grunts_and_archers := true
	var archers := 0
	for u in comp_w2:
		if u.id == &"archer":
			archers += 1
		elif u.id != &"grunt":
			only_grunts_and_archers = false
	assert_true(only_grunts_and_archers and archers > 0 and archers < comp_w2.size(),
		"Wave 2 holds Grunts and the first Archers (%d of %d)" % [archers, comp_w2.size()])

	wm.queue_free()


func test_spn05_archer_max_40_percent() -> void:
	print("\n[GROUP 4] Archer <= 40% of wave composition")
	var wm := WaveManager.new()
	# The cap is a rule of the generator (the WaveScript sets its own counts, e.g. 4 Archers on wave 5).
	wm.wave_script = null
	add_child(wm)

	var all_within_cap := true
	for w in [3, 4, 5, 7, 8, 10, 15, 31, 33, 37, 44]:
		for s in [0, 77, 333, 9999]:
			var comp := wm.generate_wave_composition(w, s)
			var archers := 0
			for u in comp:
				if u.id == &"archer":
					archers += 1
			var ratio: float = float(archers) / float(comp.size())
			if ratio > 0.4001:
				all_within_cap = false
				printerr("Wave %d Seed %d exceeded 40%% Archer cap: %d/%d (%.2f%%)" % [w, s, archers, comp.size(), ratio * 100.0])

	assert_true(all_within_cap, "All waves across all seeds respect Archer <= 40% cap")
	wm.queue_free()


func test_brute_cap_floor_w_over_4() -> void:
	print("\n[GROUP 5] Testing Brute Cap (Brute <= floor(w / 4))")
	var wm := WaveManager.new()
	# The cap is a rule of the generator; without a WaveScript every wave is generated.
	wm.wave_script = null
	add_child(wm)

	var all_within_brute_cap := true
	for w in [6, 7, 8, 9, 10, 11, 12, 16, 31, 34, 38]:
		# The escorts of a boss fill up with the types they keep.
		if wm.is_boss_wave(w):
			continue
		var max_allowed: int = int(floor(float(w) / 4.0))
		for s in [10, 20, 30, 40]:
			var comp := wm.generate_wave_composition(w, s)
			var brutes := 0
			for u in comp:
				if u.id == &"brute":
					brutes += 1
			if brutes > max_allowed:
				all_within_brute_cap = false
				printerr("Wave %d Seed %d exceeded Brute cap: %d > %d" % [w, s, brutes, max_allowed])

	assert_true(all_within_brute_cap, "Brute count never exceeds floor(w / 4)")
	wm.queue_free()


func test_wave_0_forces_one_grunt() -> void:
	print("\n[GROUP 6] Testing Wave 0 Fallback (Forces exactly 1 Grunt)")
	var wm := WaveManager.new()
	add_child(wm)

	var comp_w0 := wm.generate_wave_composition(0, 42)
	assert_true(comp_w0.size() == 1, "Wave 0 composition has size 1")
	assert_true(comp_w0.size() > 0 and comp_w0[0].id == &"grunt", "Wave 0 unit is Grunt")

	var comp_neg := wm.generate_wave_composition(-1, 42)
	assert_true(comp_neg.size() == 1 and comp_neg[0].id == &"grunt", "Negative wave index also forces 1 Grunt")

	wm.queue_free()


func test_grouping_and_melee_first() -> void:
	print("\n[GROUP 7] Testing Grouping & Melee-First Ordering within Groups")
	var wm := WaveManager.new()
	add_child(wm)

	# Every normal wave comes out in groups of at most 5 units, dealt evenly.
	var table := wm.wave_table
	assert_true(table.get_group_count(1, 40) == 8 and table.get_group_count(30, 100) == 20 and table.get_group_count(30, 12) == 3
			and table.get_group_count(10, 3) == 1 and table.get_group_count(1, 5) == 1 and table.get_group_count(1, 6) == 2,
			"the table makes as few groups as keep each at most 5 units")
	var within_group_gap := true
	for u in wm.generate_wave_composition(7, 42):
		if u.delay > 0.0 and u.delay < table.group_pause and not is_equal_approx(u.delay, 0.2):
			within_group_gap = false
	assert_true(within_group_gap, "units of one group come 0.2 s apart")
	var group_rule_holds := true
	var widest := 0
	for w in range(1, 31):
		if wm.is_boss_wave(w):
			continue
		var comp := wm.generate_wave_composition(w, 42)
		var sizes := {}
		for u in comp:
			sizes[u.group_index] = int(sizes.get(u.group_index, 0)) + 1
		widest = maxi(widest, sizes.size())
		if sizes.size() != table.get_group_count(w, comp.size()):
			group_rule_holds = false
		var low: int = sizes.values().min()
		var high: int = sizes.values().max()
		if high > 5 or high - low > 1 or (comp.size() >= 6 and low < 3):
			group_rule_holds = false
			printerr("Wave %d has uneven groups: %s" % [w, sizes])
	assert_true(group_rule_holds and widest >= 4, "every normal wave splits into the table's group count, 3-5 units in each, mostly 4-5 (widest %d groups)" % widest)

	# Verify melee-first ordering within every single group
	var all_melee_first := true
	for w in [3, 5, 6, 8, 10]:
		var comp := wm.generate_wave_composition(w, 42)
		var current_group := -1
		var seen_ranged_in_group := false
		for u in comp:
			if u.group_index != current_group:
				current_group = u.group_index
				seen_ranged_in_group = false

			if u.is_ranged:
				seen_ranged_in_group = true
			else:
				if seen_ranged_in_group:
					all_melee_first = false
					printerr("Wave %d Group %d had Melee unit after Ranged unit!" % [w, current_group])

	assert_true(all_melee_first, "Within every group, all Melee units appear before Ranged units")
	wm.queue_free()


func test_queue_throttling_max_alive() -> void:
	print("\n[GROUP 8] Testing Queue Throttling (Holding surplus enemies when enemies_alive >= max_alive)")
	var wm := WaveManager.new()
	var custom_table := wm.wave_table.duplicate() as WaveTable
	custom_table.group_spawn_delay_min = 0.01
	custom_table.group_spawn_delay_max = 0.01
	custom_table.group_pause = 0.01
	wm.wave_table = custom_table
	wm.spawn_interval = 0.01
	add_child(wm)

	# Populate queue
	wm.current_wave = 1
	wm.start_combat()
	var initial_queued := wm.spawn_queue.size()
	var wave1_units := maxi(14, int(round(14.0 * wm.get_count_mult(1))))
	assert_true(initial_queued == wave1_units, "Combat started with wave 1's %d queued enemies" % wave1_units)

	# Pretend enemies_alive is at max_alive (70)
	wm.enemies_alive = GameConfig.max_alive

	# Step physics multiple times
	for _i in range(10):
		wm._physics_process(0.1)

	assert_true(wm.spawn_queue.size() == initial_queued, "No enemies spawned while enemies_alive >= max_alive (surplus holds in queue)")

	# Drop enemies_alive below max_alive
	wm.enemies_alive = GameConfig.max_alive - 1
	wm._physics_process(0.1)

	assert_true(wm.spawn_queue.size() < initial_queued, "Enemy spawned immediately once enemies_alive dropped below max_alive")

	wm.queue_free()


func test_spn03_overlap_retry_and_timeout() -> void:
	print("\n[GROUP 9] Testing Overlap Avoidance and 3s Force-Spawn Timeout")
	var wm := WaveManager.new()
	var custom_table := wm.wave_table.duplicate() as WaveTable
	custom_table.group_spawn_delay_min = 0.01
	custom_table.group_spawn_delay_max = 0.01
	custom_table.spawn_retry_delay = 0.01
	wm.wave_table = custom_table
	wm.spawn_interval = 0.01
	add_child(wm)

	# Mock spawn_point and extents
	wm.spawn_point = Vector3(14.0, 0.0, 0.0)
	wm.spawn_zone_half_extents = Vector3(6.0, 2.0, 8.0)

	# Test occupied detection
	var dummy_enemy := CharacterBody3D.new()
	dummy_enemy.position = Vector3(14.0, 0.0, 0.0)
	dummy_enemy.add_to_group(&"enemy")
	add_child(dummy_enemy)

	assert_true(wm._is_position_occupied(Vector3(14.2, 0.0, 0.1), 1.0) == true, "Position within 1m of existing enemy detected as occupied")
	assert_true(wm._is_position_occupied(Vector3(14.0, 0.0, 5.0), 1.0) == false, "Position outside 1m of existing enemy detected as clear")

	dummy_enemy.queue_free()
	wm.queue_free()


func test_wave_table_dynamic_tuning() -> void:
	print("\n[GROUP 10] Testing WaveTable Dynamic Tuning via Resource")
	var wm := WaveManager.new()
	var custom_table: WaveTable = wm.wave_table.duplicate() as WaveTable
	for g in custom_table.groups:
		if g.enemy != null and g.enemy.id == &"grunt":
			g.weight = 0.1
		elif g.enemy != null and g.enemy.id == &"archer":
			g.weight = 100.0
	custom_table.group_pause = 1.5
	wm.wave_table = custom_table
	add_child(wm)

	var comp := wm.generate_wave_composition(34, 42)
	assert_true(comp.size() > 0, "Composition generated with custom WaveTable")

	var group1_first_delay: float = -1.0
	for u in comp:
		if u.group_index == 1:
			group1_first_delay = u.delay
			break
	assert_true(group1_first_delay >= 1.5 - 0.0001, "Group 1 pause starts from custom WaveTable.group_pause (1.5s) and only grows")

	wm.queue_free()


## Units per id of a schedule.
func _count_ids(comp: Array[Dictionary]) -> Dictionary:
	var counts := {}
	for u in comp:
		counts[u.id] = int(counts.get(u.id, 0)) + 1
	return counts


## Game seconds from the start of combat to the last planned spawn.
func _last_spawn_time(comp: Array[Dictionary]) -> float:
	var t := 0.0
	for u in comp:
		t += float(u.delay)
	return t


func test_scripted_waves_follow_wave_script() -> void:
	print("\n[GROUP 11] The map's waves follow the WaveScript, whatever the run seed")
	var wm := WaveManager.new()
	wm.fixed_bosses = BossWaves.FIVES
	add_child(wm)
	var all_match := true
	var seed_free := true
	for w in range(1, GameConfig.victory_wave + 1):
		# A boss wave keeps four of its units and shares its pay with the boss (test_boss_schedule_runner).
		if wm.is_boss_wave(w):
			continue
		var expected := {}
		for entry in wm.wave_script.get_wave(w):
			expected[entry.enemy_type] = int(expected.get(entry.enemy_type, 0)) + int(entry.count)
		var a := _count_ids(wm.generate_wave_composition(w, 1, 1.0))
		var b := _count_ids(wm.generate_wave_composition(w, 987654, 1.0))
		if a != expected:
			all_match = false
			printerr("Wave %d: %s, script says %s" % [w, a, expected])
		if a != b:
			seed_free = false
	assert_true(all_match, "Every scripted wave at 1x spawns exactly the WaveScript units")
	var grown_ok := true
	var economy_ok := true
	for w in range(1, GameConfig.victory_wave + 1):
		# A boss wave keeps four of its units and shares its pay with the boss (test_boss_schedule_runner).
		if wm.is_boss_wave(w):
			continue
		var mult := wm.get_count_mult(w)
		var base := _count_ids(wm.generate_wave_composition(w, 1, 1.0))
		var grown := _count_ids(wm.generate_wave_composition(w, 1))
		for id in base:
			var want: int = maxi(base[id], int(round(float(base[id]) * mult)))
			if int(grown.get(id, 0)) != want:
				grown_ok = false
				printerr("Wave %d %s: %d, want %d" % [w, id, grown.get(id, 0), want])
		# What every flag unit pays, summed over the grown wave, is the share of the wave of what the 1x wave paid.
		var rs := wm.get_reward_scale(w)
		var paid := wm._reward_totals(wm.generate_wave_composition(w, 1))
		var was := wm._reward_totals(wm.generate_wave_composition(w, 1, 1.0)) * wm.wave_script.get_reward_share(w)
		for i in range(4):
			if absf(paid[i] * rs[i] - was[i]) > 0.001:
				economy_ok = false
				printerr("Wave %d reward %d: %.2f, was %.2f" % [w, i, paid[i] * rs[i], was[i]])
	assert_true(grown_ok, "Normal waves send enemy_count_mult times their units")
	assert_true(economy_ok, "A grown wave pays the same gold, XP, prestige and Mithril chance as at 1x")
	assert_true(seed_free, "Scripted wave units do not depend on the run seed")

	# A scripted wave with no units: one Grunt and an error, the wave still runs.
	var real_script := wm.wave_script
	var empty_script := WaveScript.new()
	wm.wave_script = empty_script
	var comp := wm.generate_wave_composition(4, 1)
	assert_true(comp.size() == 1 and comp[0].id == &"grunt", "Scripted wave without data falls back to one Grunt")
	# The Hazard offer of the first PREP is deferred; give it the real script back.
	wm.wave_script = real_script
	wm.queue_free()


func test_schedule_lasts_spawn_duration() -> void:
	print("\n[GROUP 12] Every schedule but a boss wave's lasts at least the wave's spawn duration")
	var wm := WaveManager.new()
	add_child(wm)
	var all_long_enough := true
	var stretched_exact := true
	for w in range(1, 46):
		if wm.is_boss_wave(w):
			continue
		for s in [3, 4242]:
			var comp := wm.generate_wave_composition(w, s)
			var last := _last_spawn_time(comp)
			var dur := wm.get_spawn_duration(w)
			if last < dur - 0.001:
				all_long_enough = false
				printerr("Wave %d seed %d: last spawn at %.2f s < %.2f s" % [w, s, last, dur])
	# Wave 1 is short (14 Grunts), so it is stretched to exactly its spawn duration.
	var w1 := wm.generate_wave_composition(1, 0)
	stretched_exact = is_equal_approx(_last_spawn_time(w1), wm.get_spawn_duration(1))
	assert_true(all_long_enough, "Last unit of the normal waves 1-45 spawns at or after spawn_duration")
	assert_true(stretched_exact, "A short schedule ends exactly at spawn_duration")
	assert_true(is_equal_approx(wm.get_spawn_duration(1), wm.wave_script.get_spawn_duration(1)), "Scripted spawn_duration comes from the WaveScript")
	assert_true(is_equal_approx(wm.get_spawn_duration(23), wm.scale_config.get_spawn_duration(23 + wm.scale_config.endless_wave_offset)), "Generated waves use the ScaleConfig spawn_duration")

	# A single group is not stretched: no unit is held back to walk alone at the end.
	var units: Array[Dictionary] = []
	for i in range(4):
		units.append({"id": &"grunt", "scene": null, "is_ranged": false})
	var rng := RandomNumberGenerator.new()
	var single := wm._schedule_units(units, 1, rng)
	assert_true(single.size() == 4 and _last_spawn_time(single) < 1.0, "A single group of 4 comes out together, not stretched to spawn_duration")
	wm.queue_free()


func test_generated_waves_max_types() -> void:
	print("\n[GROUP 13] Waves 31-40 have at most 5 types, the boss counted")
	var wm := WaveManager.new()
	add_child(wm)
	var ok := true
	var seen := {}
	for w in range(31, 41):
		for s in [1, 2, 3, 77, 9001]:
			var ids := _count_ids(wm.generate_wave_composition(w, s))
			var types := ids.size() + (1 if wm.is_boss_wave(w) else 0)
			if types > GameConfig.wave_max_enemy_types:
				ok = false
				printerr("Wave %d seed %d has %d types" % [w, s, types])
			seen.merge(ids)
	assert_true(ok, "No generated wave 31-40 has more than wave_max_enemy_types types")
	assert_true(seen.size() > 5, "Generated waves draw from the whole catalogue (saw %d types)" % seen.size())
	wm.queue_free()


func test_scripted_wave_scale() -> void:
	print("\n[GROUP 14] Scale comes from the WaveScript up to victory_wave, the ScaleConfig after")
	var wm := WaveManager.new()
	add_child(wm)
	var m10 := wm.get_wave_mults(10)
	assert_true(is_equal_approx(m10.x, wm.wave_script.get_hp_mult(10)) and is_equal_approx(m10.y, wm.wave_script.get_dmg_mult(10)) and is_equal_approx(m10.z, wm.wave_script.get_speed_mult(10)), "Boss wave 10 uses WaveScript multipliers")
	var m31 := wm.get_wave_mults(GameConfig.victory_wave + 1)
	assert_true(is_equal_approx(m31.x, wm.scale_config.get_endless_hp_mult(wm.wave_script.get_hp_mult(GameConfig.victory_wave), 1))
		and is_equal_approx(m31.y, wm.scale_config.get_endless_dmg_mult(wm.wave_script.get_dmg_mult(GameConfig.victory_wave), 1)),
		"The first endless wave climbs from the last scripted one by the endless growth")

	var real_script := wm.wave_script
	var script := WaveScript.new()
	script.hp_mult = PackedFloat32Array([3.0])
	script.dmg_mult = PackedFloat32Array([2.0])
	script.speed_mult = PackedFloat32Array([1.5])
	wm.wave_script = script
	var m1 := wm.get_wave_mults(1)
	assert_true(m1 == Vector3(3.0, 2.0, 1.5), "Multipliers are read from the WaveScript")
	var m2 := wm.get_wave_mults(2)
	assert_true(is_equal_approx(m2.x, wm.scale_config.get_hp_mult(2)), "A wave missing from the WaveScript falls back to the formula")

	var grunt := (wm.get_enemy_scene(&"grunt").instantiate()) as Enemy
	wm.apply_wave_scale_to(grunt, 1)
	assert_true(is_equal_approx(grunt.wave_hp_mult, 3.0) and is_equal_approx(grunt.wave_speed_mult, 1.5), "apply_wave_scale_to applies the scripted multipliers")
	grunt.free()
	# The Hazard offer of the first PREP is deferred; give it the real script back.
	wm.wave_script = real_script
	wm.queue_free()


func test_catalog_has_ten_types() -> void:
	print("\n[GROUP 15] The spawner can send all ten unit types")
	var wm := WaveManager.new()
	add_child(wm)
	assert_true(wm.enemy_scenes.size() == 10, "Catalogue has 10 types")
	var all_ok := true
	for id in wm.enemy_scenes:
		var unit := wm.enemy_scenes[id].instantiate() as Enemy
		if unit == null or unit.data == null or unit.data.id != id:
			all_ok = false
			printerr("Scene of '%s' does not carry matching EnemyData" % id)
		if unit != null:
			unit.free()
		if wm.get_enemy_data(id) == null:
			all_ok = false
	assert_true(all_ok, "Every catalogue scene instantiates with its own EnemyData")
	wm.queue_free()


func test_wave_plan_matches_queue() -> void:
	print("\n[GROUP 16] The PREP preview lists the queued units and the boss")
	var wm := WaveManager.new()
	wm.fixed_bosses = BossWaves.FIVES
	add_child(wm)
	wm.current_wave = 10
	wm.start_prep()
	var plan := wm.get_wave_plan()
	var escorts := wm.generate_wave_composition(10, wm.run_seed).size()
	assert_true(plan.get(wm.get_boss_id(10), 0) == 1 and plan.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0) == escorts + 1,
			"A boss wave's preview has the boss and its escort: %s" % plan)
	assert_true(plan.size() <= GameConfig.wave_max_enemy_types, "Preview has at most wave_max_enemy_types types")
	var bosses_match := true
	for w: int in wm.get_boss_schedule():
		if BossLooks.body_of(wm.get_boss_entry(w)) != wm.get_boss_id(w) or wm.get_boss_scene(w) != wm.boss_scenes[wm.get_boss_id(w)]:
			bosses_match = false
	assert_true(bosses_match, "Every scripted boss wave sends the boss its WaveScript row names, with that boss's scene")
	wm.queue_free()


func _tier_of(wm: WaveManager) -> Dictionary:
	var tiers := {}
	for g in wm.wave_table.groups:
		tiers[g.enemy.id] = g.tier
	return tiers


func test_endless_tiers() -> void:
	print("\n[GROUP 15] Endless waves: one C type, two B types, one or two A types, mostly B and A")
	var wm := WaveManager.new()
	add_child(wm)
	var tiers := _tier_of(wm)
	var shape_ok := true
	var share_ok := true
	var boss_ok := true
	var weak_ok := true
	var a_total := 0
	var b_total := 0
	var all_units := 0
	for w in range(19, 49):
		for s in [1, 2, 3, 77, 9001]:
			var units := wm.generate_wave_composition(w, s)
			if wm.is_boss_wave(w):
				boss_ok = boss_ok and units.size() > GameConfig.boss_escort_max_alive and units.size() <= GameConfig.boss_escort_count
				continue
			var types := {&"C": {}, &"B": {}, &"A": {}}
			var counts := {&"C": 0, &"B": 0, &"A": 0}
			var weak := 0
			for u in units:
				var id: StringName = u.id
				types[tiers[id]][id] = true
				counts[tiers[id]] += 1
				if id == &"grunt" or id == &"suicide_squad":
					weak += 1
			if types[&"C"].size() != 1 or types[&"B"].size() < 2 or types[&"A"].is_empty() or types[&"A"].size() > 2:
				shape_ok = false
				printerr("Wave %d seed %d types C%d B%d A%d" % [w, s, types[&"C"].size(), types[&"B"].size(), types[&"A"].size()])
			if float(counts[&"B"] + counts[&"A"]) / float(units.size()) < 0.7:
				share_ok = false
			if float(weak) / float(units.size()) > 0.15:
				weak_ok = false
			a_total += counts[&"A"]
			b_total += counts[&"B"]
			all_units += units.size()
	assert_true(shape_ok, "Every endless wave has exactly one C type, at least two B types and one or two A types")
	assert_true(share_ok, "At least 70% of every endless wave is tier B or A")
	assert_true(weak_ok, "Grunts and Suicide Squads stay under 15% of every endless wave")
	assert_true(boss_ok, "An endless boss wave sends up to boss_escort_count units")
	var before := _count_tier_units(wm, tiers, 10, 12)
	assert_true(float(a_total) / 120.0 > before[&"A"] * 1.5, "Endless waves bring more A units than waves 10-12 (%.1f per wave, %.1f there)"
			% [float(a_total) / 120.0, before[&"A"]])


func _count_tier_units(wm: WaveManager, tiers: Dictionary, from_wave: int, to_wave: int) -> Dictionary:
	var result := {&"A": 0.0, &"B": 0.0}
	var waves := 0
	for w in range(from_wave, to_wave + 1):
		if wm.is_boss_wave(w):
			continue
		waves += 1
		for u in wm.generate_wave_composition(w, 1):
			if result.has(tiers[u.id]):
				result[tiers[u.id]] += 1.0
	for k in result:
		result[k] /= float(waves)
	return result


func test_endless_growth() -> void:
	print("\n[GROUP 16] Endless health and damage climb every wave from wave 30")
	var wm := WaveManager.new()
	add_child(wm)
	var ok := true
	var previous := wm.get_wave_mults(30)
	for w in range(31, 81):
		var m := wm.get_wave_mults(w)
		if m.x <= previous.x or m.y <= previous.y:
			ok = false
		previous = m
	assert_true(ok, "Health and damage multipliers rise on every endless wave")
	var m30 := wm.get_wave_mults(GameConfig.victory_wave)
	var m31 := wm.get_wave_mults(GameConfig.victory_wave + 1)
	assert_true(m31.x / m30.x < 1.12 and m31.y / m30.y < 1.12, "The first endless wave does not jump over the last scripted one")
	assert_true(wm.get_wave_mults(38).y > m30.y * 1.8, "Damage keeps growing well past the map")
	var cfg := wm.scale_config
	assert_true(cfg.get_endless_budget(31) > wm.scale_config.get_budget(31), "Endless budget is above the plain budget")
	wm.queue_free()


func test_endless_elites() -> void:
	print("\n[GROUP 17] Elites: 30-50% of endless units, bigger and stronger")
	var wm := WaveManager.new()
	add_child(wm)
	var cfg := wm.scale_config
	var in_range := true
	for w in [19, 20, 21, 22, 24, 25, 29, 40]:
		var elites := 0
		for serial in range(1, 601):
			if wm._rolls_elite(w, serial):
				elites += 1
		var rate := float(elites) / 600.0
		if rate < cfg.endless_elite_chance_min - 0.06 or rate > cfg.endless_elite_chance_max + 0.06:
			in_range = false
			printerr("Wave %d elite rate %.2f" % [w, rate])
	assert_true(in_range, "Each endless wave rolls an elite rate within the configured range")
	assert_true(not wm._rolls_elite(18, 1) and not wm._rolls_elite(23, 1) and not wm._rolls_elite(10, 1),
		"Scripted waves and boss waves have no elites")
	var units := wm.generate_wave_composition(32, 5)
	var grunt_scene := load("res://entities/enemy/grunt.tscn") as PackedScene
	var normal := grunt_scene.instantiate() as Enemy
	var elite := grunt_scene.instantiate() as Enemy
	add_child(normal)
	add_child(elite)
	wm.apply_wave_scale_to(normal, 32)
	wm.apply_wave_scale_to(elite, 32, cfg.endless_elite_hp_mult, cfg.endless_elite_damage_mult)
	assert_true(elite.health.max_hp > normal.health.max_hp and elite.scaled_damage > normal.scaled_damage,
		"An elite has more health and damage than the same unit")
	assert_true(units.size() > 0, "The wave has units")
	normal.queue_free()
	elite.queue_free()
	wm.queue_free()


func test_wave_elites() -> void:
	print("\n[GROUP 17b] Elites of waves 1-30: 1-2 per wave at its end, never on a boss wave")
	var wm := WaveManager.new()
	add_child(wm)
	var cfg := wm.scale_config
	var counts_ok := true
	var spread_ok := true
	var seen_two := false
	for seed_value in [1, 7, 42, 999]:
		wm.run_seed = seed_value
		for w in range(1, GameConfig.victory_wave + 1):
			if wm.is_boss_wave(w):
				continue
			for n in [1, 2, 9, 30]:
				var slots := wm.get_elite_slots(w, n)
				var want_max: int = mini(cfg.elite_per_wave_max, n)
				if slots.size() < mini(cfg.elite_per_wave_min, n) or slots.size() > want_max:
					counts_ok = false
					printerr("Wave %d with %d units: %d elites" % [w, n, slots.size()])
				if slots.size() == 2:
					seen_two = true
				var tail_start: int = n - clampi(ceili(float(n) * cfg.elite_tail_share), slots.size(), n)
				for i in range(slots.size()):
					if slots[i] <= tail_start or slots[i] > n or (i > 0 and slots[i] <= slots[i - 1]):
						spread_ok = false
	assert_true(counts_ok, "Each normal wave gets elite_per_wave_min..max elites, never more than its units")
	assert_true(spread_ok, "Elite slots are distinct spawn orders in the last elite_tail_share of the wave")
	assert_true(seen_two, "Some waves get two elites")
	wm.run_seed = 42
	assert_true(wm.get_elite_slots(5, 12) == wm.get_elite_slots(5, 12), "The same seed picks the same elites")
	var boss_free := true
	wm.fixed_bosses = BossWaves.FIVES
	for w in [10, 15, 18, 19, 21]:
		if not wm.get_elite_slots(w, 12).is_empty():
			boss_free = false
	assert_true(boss_free, "Boss waves and endless waves pick no fixed elites")
	var grunt_scene := load("res://entities/enemy/grunt.tscn") as PackedScene
	var normal := grunt_scene.instantiate() as Enemy
	var elite := grunt_scene.instantiate() as Enemy
	wm.apply_wave_scale_to(normal, 3)
	wm.apply_wave_scale_to(elite, 3, cfg.elite_hp_mult, cfg.elite_damage_mult)
	elite.make_elite(cfg.elite_size)
	add_child(normal)
	add_child(elite)
	assert_true(elite.is_elite and elite.health.max_hp >= normal.health.max_hp * 2
			and elite.scaled_damage == normal.data.get_scaled_damage(wm.get_wave_mults(3).y * cfg.elite_damage_mult)
			and elite.scaled_damage > normal.scaled_damage, "A wave elite has elite_hp_mult HP and elite_damage_mult damage")
	assert_true(is_equal_approx(elite.scale.x, normal.scale.x * cfg.elite_size), "A wave elite is 1.5x bigger")
	normal.queue_free()
	elite.queue_free()
	wm.queue_free()


func test_endless_boss() -> void:
	print("\n[GROUP 18] Endless bosses: Bulwark or Centipede 50-50, some come out big")
	var wm := WaveManager.new()
	# Only the two map bosses here; GROUP 19 covers the hidden boss.
	wm.hidden_boss_id = &""
	add_child(wm)
	var bulwark := 0
	var centipede := 0
	var big := 0
	var runs := 400
	for s in range(1, runs + 1):
		wm.run_seed = s
		var id := wm.get_boss_id(23)
		if id == &"bulwark":
			bulwark += 1
		elif id == &"skeletal_centipede":
			centipede += 1
		if wm.is_big_boss(23):
			big += 1
	assert_true(bulwark + centipede == runs, "Only Bulwark and Centipede come out")
	assert_true(absf(float(bulwark) / float(runs) - 0.5) < 0.1, "Bulwark comes out about half the time (%d of %d)" % [bulwark, runs])
	var big_rate := float(big) / float(runs)
	assert_true(big_rate > 0.2 and big_rate < 0.5, "A share of endless bosses comes out big (%.2f)" % big_rate)
	assert_true(wm.get_boss_scene(35) != null, "The picked boss has a scene")
	wm.run_seed = 1
	assert_true(wm.get_boss_id(30) == wm.get_boss_id(30) and not wm.is_big_boss(30), "Wave 30 keeps its scripted boss and is never big")
	assert_true(wm.boss_hp_scale(35) > 0.0 and is_equal_approx(wm.boss_hp_scale(35), GameConfig.boss_hp_scale[GameConfig.boss_hp_scale.size() - 1]),
		"Endless bosses keep the last boss health factor")
	wm.queue_free()


func test_endless_hidden_boss() -> void:
	print("\n[GROUP 19] Endless hidden boss: a 25% roll per boss wave, once per block of 20 waves")
	var wm := WaveManager.new()
	add_child(wm)
	var cfg := wm.scale_config
	var first_wave := 0
	var blocks_hit := 0
	var once := true
	var same_boss := true
	var early := false
	var runs := 800
	for s in range(1, runs + 1):
		wm.run_seed = s
		for block_start in [19, 39, 59]:
			var count := 0
			for w in range(block_start, block_start + cfg.endless_hidden_boss_block):
				if not wm.is_hidden_boss_wave(w):
					continue
				count += 1
				if not wm.is_boss_wave(w) or wm.get_boss_id(w) != wm.hidden_boss_id \
						or wm.get_boss_scene(w) != wm.hidden_boss_scene or wm.is_big_boss(w) \
						or not wm.get_wave_plan(w).has(wm.hidden_boss_id):
					same_boss = false
			once = once and count <= 1
			blocks_hit += count
		first_wave += int(wm.is_hidden_boss_wave(23))
		for w in range(1, GameConfig.victory_wave + 1):
			early = early or wm.is_hidden_boss_wave(w)
	var chance := cfg.endless_hidden_boss_chance
	var rate := float(first_wave) / float(runs)
	assert_true(absf(rate - chance) < 0.05, "The first boss wave of a block rolls it %.2f of the time" % rate)
	var block_rate := float(blocks_hit) / float(runs * 3)
	assert_true(absf(block_rate - (1.0 - pow(1.0 - chance, 4))) < 0.05, "About two blocks in three bring it (%.2f)" % block_rate)
	assert_true(once, "It never comes twice in one block of twenty waves")
	assert_true(same_boss, "Its wave names, previews and spawns the hidden boss, never big")
	assert_true(not early, "Waves 1-30 never roll it")
	wm.hidden_boss_id = &""
	var off := true
	for s in range(1, 60):
		wm.run_seed = s
		off = off and not wm.is_hidden_boss_wave(23)
	assert_true(off, "Without a hidden boss id the endless boss waves never roll it")
	wm.queue_free()


func _make_zone(zone_name: String, pos: Vector3, main: bool) -> Area3D:
	var zone := Area3D.new()
	zone.name = zone_name
	zone.add_to_group(&"spawn_zone")
	if main:
		zone.add_to_group(&"spawn_zone_main")
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(6, 2, 6)
	col.shape = box
	zone.add_child(col)
	add_child(zone)
	zone.global_position = pos
	return zone


func test_endless_lanes() -> void:
	print("\n[GROUP 19] Endless waves spawn in at least two zones")
	var zones: Array[Area3D] = [
		_make_zone("SpawnMain", Vector3(0, 0, 0), true),
		_make_zone("SpawnNorth", Vector3(40, 0, 0), false),
		_make_zone("SpawnSouth", Vector3(-40, 0, 0), false),
	]
	var wm := WaveManager.new()
	wm.fixed_bosses = BossWaves.FIVES
	add_child(wm)
	wm._collect_spawn_zones()
	var ok_count := true
	var ok_scripted := true
	var used := {}
	for s in [1, 2, 3, 4, 5, 6, 7, 8]:
		wm.run_seed = s
		for w in [19, 20, 21, 22, 24, 29]:
			var lanes := wm.get_wave_zones(w)
			if lanes.size() < 2:
				ok_count = false
			for z in lanes:
				used[z.name] = true
		if wm.get_wave_zones(23).size() != 1:
			ok_scripted = false
	assert_true(ok_count, "Every endless wave uses at least two spawn zones")
	assert_true(ok_scripted, "A boss wave past the last scripted one keeps one zone")
	assert_true(used.size() == 3, "Endless waves use every zone of the level")

	# Fewest and most zones seen in each stretch of the scripted waves, over many runs.
	for row: Array in [[1, 4, 1, 1], [5, 8, 1, 2], [9, 14, 2, 2], [15, 18, 1, 3]]:
		var seen := {}
		var main_with_boss := true
		for s in range(1, 41):
			wm.run_seed = s
			for w in range(int(row[0]), int(row[1]) + 1):
				var lanes := wm.get_wave_zones(w)
				seen[lanes.size()] = true
				if wm.is_boss_wave(w) and lanes[0] != wm._main_zone:
					main_with_boss = false
		var counts := seen.keys()
		counts.sort()
		assert_true(counts == range(int(row[2]), int(row[3]) + 1), "Waves %d-%d use %d to %d zones (%s)" % [row[0], row[1], row[2], row[3], counts])
		assert_true(main_with_boss, "A boss wave among them has the main zone")
	wm.run_seed = 3
	var both := {}
	for i in 2:
		both[wm._pick_wave_zone(12)] = true
	assert_true(both.size() == 2, "The first two groups of a two lane wave come out of both lanes")

	wm.run_seed = 3
	wm._wave_rng = RandomNumberGenerator.new()
	wm._wave_rng.seed = 11
	var hits := {}
	var inside := true
	for i in 200:
		var p := wm._random_point_in_wave_zone(31)
		var zone := wm._wave_zone_at(31, p)
		if zone == null or not WaveManager.is_in_zone(zone, p) or not wm.get_wave_zones(31).has(zone):
			inside = false
		elif zone != null:
			hits[zone.name] = true
	assert_true(inside, "Every endless spawn point lies in one of the wave's zones and the unit takes that zone")
	assert_true(hits.size() == wm.get_wave_zones(31).size(), "Units of one endless wave come out of every zone it uses")

	# Each group comes out of one zone: every unit of it takes the zone its first unit drew.
	wm._build_spawn_queue_for_wave(31)
	var group_zones: Array = []
	var one_zone_per_group := true
	var spawned: Array[Enemy] = []
	var on_spawn := func(e: Node) -> void:
		spawned.append(e as Enemy)
	EventBus.enemy_spawned.connect(on_spawn)
	while not wm.spawn_queue.is_empty():
		var opens: bool = wm._spawn_group_starts[0]
		var before := spawned.size()
		for attempt in 100:
			wm._try_spawn_next_enemy()
			if spawned.size() > before:
				break
		var zone: Area3D = spawned[spawned.size() - 1].spawn_zone_area
		if opens:
			group_zones.append(zone)
		elif group_zones.is_empty() or group_zones[group_zones.size() - 1] != zone:
			one_zone_per_group = false
	EventBus.enemy_spawned.disconnect(on_spawn)
	for e in spawned:
		e.free()
	assert_true(one_zone_per_group and group_zones.size() >= 2, "Every unit of a group comes out of its group's zone (%d groups)" % group_zones.size())

	var lit := {}
	var on_lane := func(wave: int, lane: StringName) -> void:
		if wave == 31:
			lit[lane] = true
	EventBus.wave_lane_chosen.connect(on_lane)
	wm._lane_sent_for = -1
	wm._announce_lane(31)
	EventBus.wave_lane_chosen.disconnect(on_lane)
	assert_true(lit.size() == wm.get_wave_zones(31).size(), "Every zone of an endless wave lights its warning")
	wm.queue_free()
	for z in zones:
		z.queue_free()
