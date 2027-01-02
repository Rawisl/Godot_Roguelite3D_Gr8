extends Node
## Which waves of a run bring a boss (BossSchedule), the most units a wave sends, and what a boss wave pays, on
## every mode over many seeds.

const SEEDS := 1500
const MODES: Array[StringName] = [&"campaign", &"endless", &"nightmare", &"cave", &"inferno", &"dark_point"]


class QuietRunState:
	extends RunState

	func _ready() -> void:
		add_to_group(&"run_state")


var passes := 0
var fails := 0
var _rs: QuietRunState
var _wm: WaveManager


func _ready() -> void:
	for id in MODES:
		test_bosses_of_a_run(id)
	test_bosses_come_anywhere()
	test_pools_by_stretch()
	test_same_seed_same_bosses()
	test_sure_boss_waves()
	test_guided_run_starts_with_its_boss()
	test_endless_bosses()
	for id in MODES:
		await test_wave_sizes(id)
	await test_boss_wave_pays_like_a_normal_one()
	await test_an_escort_pays_like_the_same_unit()
	await test_boss_wave_past_the_victory_wave()
	await test_wave_gold_in_coop()
	await test_looks_follow_the_schedule()
	await test_flags_count_from_the_last_boss()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] ", label)
	else:
		fails += 1
		printerr("[FAIL] ", label)


func _waves_of(schedule: Dictionary[int, StringName]) -> Array:
	var waves := schedule.keys()
	waves.sort()
	return waves


func _setup(id: StringName, run_seed: int) -> void:
	_rs = QuietRunState.new()
	_rs.mode = GameModeData.load_mode(id)
	_rs.run_seed = run_seed
	add_child(_rs)
	_wm = WaveManager.new()
	match id:
		&"cave":
			preload("res://levels/cave/cave_game.gd").dress_waves(_wm)
		&"inferno":
			preload("res://levels/inferno/inferno_game.gd").dress_waves(_wm)
		&"dark_point":
			preload("res://levels/dark_point/dark_point_game.gd").dress_waves(_wm)
		_:
			_wm.wave_table = load("res://data/waves/wave_table.tres")
	add_child(_wm)
	_wm.set_physics_process(false)
	await get_tree().process_frame


func _teardown() -> void:
	_wm.free()
	_rs.free()
	await get_tree().process_frame


func test_bosses_of_a_run(id: StringName) -> void:
	var mode := GameModeData.load_mode(id)
	var last := GameConfig.victory_wave
	var counts := {}
	var bad := ""
	for run_seed in range(1, SEEDS + 1):
		var schedule := BossSchedule.build(run_seed, mode)
		var waves := _waves_of(schedule)
		var mid := waves.size() - 1
		counts[mid] = int(counts.get(mid, 0)) + 1
		var entries := {}
		for wave: int in waves:
			entries[schedule[wave]] = true
		if waves[-1] != last or mid < GameConfig.mid_boss_min or mid > GameConfig.mid_boss_max:
			bad = "%d bosses, last on %d" % [mid, waves[-1]]
		elif entries.size() != waves.size() or entries.has(&""):
			bad = "a boss comes twice"
		elif waves[0] < GameConfig.mid_boss_first_wave or waves[-2] > GameConfig.mid_boss_last_wave:
			bad = "a boss outside its waves"
		elif mode.final_boss != &"" and schedule[last] != mode.final_boss:
			bad = "another last boss"
		for i in range(1, waves.size()):
			if waves[i] - waves[i - 1] < GameConfig.boss_min_gap:
				bad = "bosses on %d and %d" % [waves[i - 1], waves[i]]
	assert_true(bad == "", "%s: 2 to 4 bosses, each once, apart, then the last boss (%s)" % [id, bad if bad != "" else "all seeds"])
	assert_true(counts.size() == 3, "%s: runs with 2, 3 and 4 bosses all come (%s)" % [id, counts])


func test_bosses_come_anywhere() -> void:
	var mode := GameModeData.load_mode(&"campaign")
	var on := {}
	var who := {}
	for run_seed in range(1, SEEDS + 1):
		var schedule := BossSchedule.build(run_seed, mode)
		for wave in schedule:
			if wave < GameConfig.victory_wave:
				on[wave] = int(on.get(wave, 0)) + 1
				who[schedule[wave]] = int(who.get(schedule[wave], 0)) + 1
	assert_true(on.size() == GameConfig.mid_boss_last_wave - GameConfig.mid_boss_first_wave + 1, "Every wave between can have a boss (%s)" % on)
	assert_true(who.size() == mode.boss_pool.size() and who.values().min() * 1.3 > who.values().max(), "Every boss is about as likely (%s)" % who)


## The inferno's bosses come on their own stretch of the map only, each of a stretch about as often, the dragon last.
func test_pools_by_stretch() -> void:
	var mode := GameModeData.load_mode(&"inferno")
	var spans := {&"vac_lua": [3, 7], &"hoa_son": [3, 7], &"thiet_quyen": [8, 13], &"xich_kiem": [8, 13], &"tan_ky": [14, 15],
			&"viem_long": [18, 18]}
	var who := {}
	var strays := 0
	for run_seed in range(1, SEEDS + 1):
		var schedule := BossSchedule.build(run_seed, mode)
		for wave in schedule:
			var id := schedule[wave]
			who[id] = int(who.get(id, 0)) + 1
			strays += 0 if wave >= spans[id][0] and wave <= spans[id][1] else 1
	assert_true(strays == 0 and who.size() == spans.size(), "The inferno's six each keep to their stretch (%s)" % who)
	for pair: Array in [[&"vac_lua", &"hoa_son"], [&"thiet_quyen", &"xich_kiem"]]:
		assert_true(absf(float(who[pair[0]]) / who[pair[1]] - 1.0) < 0.15, "%s and %s are about as likely" % pair)
	# Two of a stretch that has one: the second comes from what is left.
	var short := mode.duplicate() as GameModeData
	short.boss_pool_from = [3, 8, 8, 8, 8]
	var full := true
	for run_seed in range(1, 201):
		var schedule := BossSchedule.build(run_seed, short)
		full = full and not schedule.values().has(&"") and schedule.values().all(func(id: StringName) -> bool: return schedule.values().count(id) == 1)
	assert_true(full, "A stretch with nobody left takes one of the others")
	var game := preload("res://levels/inferno/inferno_game.gd")
	for id: StringName in spans:
		var boss := game.BOSSES[id].instantiate() as BossEnemy if game.BOSSES.has(id) else null
		assert_true(boss != null and boss.data.id == id, "%s has a scene of its own" % id)
		if boss != null:
			boss.free()


## The campaign has a boss on one of its sure waves in every run, the guided one too. The others keep their draw, and
## how many bosses a run has does not change.
func test_sure_boss_waves() -> void:
	var mode := GameModeData.load_mode(&"campaign")
	var plain := mode.duplicate() as GameModeData
	plain.sure_boss_to = 0
	assert_true(mode.sure_boss_from == 6 and mode.sure_boss_to == 10, "The campaign: waves 6 to 10")
	for first: int in [0, 5]:
		var missing := 0
		var counts_kept := true
		var moved := 0
		for run_seed in range(1, SEEDS + 1):
			var schedule := BossSchedule.build(run_seed, mode, first, &"gatebreaker" if first > 0 else &"")
			var before := BossSchedule.build(run_seed, plain, first, &"gatebreaker" if first > 0 else &"")
			var on_them := func(wave: int) -> bool: return wave >= 6 and wave <= 10
			missing += 0 if schedule.keys().any(on_them) else 1
			counts_kept = counts_kept and schedule.size() == before.size()
			if schedule != before:
				moved += 1
				counts_kept = counts_kept and not before.keys().any(on_them)
		var run := "The guided run" if first > 0 else "The campaign"
		assert_true(missing == 0, "%s: a boss on waves 6 to 10 in every run" % run)
		assert_true(counts_kept and moved > 0, "%s: as many bosses as drawn, and only runs without one there change (%d of %d)" % [run, moved, SEEDS])
	for id: StringName in [&"endless", &"nightmare", &"cave", &"dark_point"]:
		assert_true(GameModeData.load_mode(id).sure_boss_to == 0, "%s has no such waves" % id)


func test_same_seed_same_bosses() -> void:
	var mode := GameModeData.load_mode(&"cave")
	assert_true(BossSchedule.build(77, mode) == BossSchedule.build(77, mode), "A seed always gives the same bosses")
	assert_true(BossSchedule.build(77, mode) != BossSchedule.build(78, mode) or BossSchedule.build(77, mode) != BossSchedule.build(79, mode),
		"Another seed gives others")


func test_guided_run_starts_with_its_boss() -> void:
	var mode := GameModeData.load_mode(&"campaign")
	var bad := 0
	for run_seed in range(1, SEEDS + 1):
		var schedule := BossSchedule.build(run_seed, mode, 5, &"gatebreaker")
		var waves := _waves_of(schedule)
		if waves[0] != 5 or schedule[5] != &"gatebreaker" or schedule.values().count(&"gatebreaker") != 1 \
				or waves[1] < 5 + GameConfig.boss_min_gap or waves.size() < 3:
			bad += 1
	assert_true(bad == 0, "The beginner run always meets the Gatebreaker first, on wave 5")


func test_endless_bosses() -> void:
	var found: Array[int] = []
	for wave in range(1, 40):
		if BossSchedule.is_endless_boss_wave(wave):
			found.append(wave)
	assert_true(found == [23, 28, 33, 38], "Past the victory wave a boss comes every five waves (%s)" % [found])


func test_wave_sizes(id: StringName) -> void:
	var most := 0
	var smallest := 999
	var escorts_ok := true
	for run_seed in range(1, 26):
		await _setup(id, run_seed)
		for wave in range(1, 46):
			var units := _wm.generate_wave_composition(wave, run_seed)
			if _wm.is_boss_wave(wave):
				escorts_ok = escorts_ok and units.size() <= GameConfig.boss_escort_count
			else:
				most = maxi(most, units.size())
				smallest = mini(smallest, units.size())
		await _teardown()
	assert_true(most <= GameConfig.wave_max_units and smallest >= 5, "%s: waves 1 to 45 send %d to %d units" % [id, smallest, most])
	assert_true(escorts_ok, "%s: a boss brings no more than its escort" % id)


func test_boss_wave_pays_like_a_normal_one() -> void:
	var worst_xp := 0.0
	var worst_rest := 0.0
	var gold_off := ""
	for run_seed in range(1, 21):
		await _setup(&"endless", run_seed)
		for wave in range(3, GameConfig.victory_wave + 1):
			if not _wm.is_boss_wave(wave):
				continue
			var worth := _wm._wave_worth(wave)
			var sent := _wm._reward_totals(_wm.generate_wave_composition(wave, run_seed))
			var share := _wm.get_reward_scale(wave)
			var boss: BossData = load("res://data/bosses/%s_boss.tres" % _wm.get_boss_id(wave))
			var boss_xp := worth.y * GameConfig.boss_xp_share / float(boss.xp_value) * boss.xp_value
			worst_xp = maxf(worst_xp, absf(sent.y * share.y + boss_xp - worth.y) / worth.y)
			var want := [0.0, worth.y * (1.0 - GameConfig.boss_xp_share),
					worth.z * (1.0 - GameConfig.boss_reward_share), worth.w * (1.0 - GameConfig.boss_reward_share)]
			for i in range(1, 4):
				# A column held at the full reward of its units cannot reach what the boss left.
				if share[i] < 1.0 and want[i] > 0.0:
					worst_rest = maxf(worst_rest, absf(sent[i] * share[i] - want[i]) / want[i])
		await _teardown()
	assert_true(worst_xp < 0.02, "Boss waves pay the XP of a normal wave (off by %.3f at most)" % worst_xp)
	assert_true(worst_rest < 0.02, "Escorts share the XP, prestige and Mithril the boss leaves (off by %.3f at most)" % worst_rest)
	for id: StringName in [&"campaign", &"endless", &"cave", &"inferno", &"dark_point"]:
		await _setup(id, 1)
		var boss_id: StringName = _wm._mode().boss_pool[0]
		var other: int = GameConfig.victory_wave
		for wave in range(3, GameConfig.victory_wave):
			_wm._reward_scales.clear()
			_wm.fixed_bosses = {wave: boss_id} as Dictionary[int, StringName]
			var with_boss := _wm.get_reward_scale(wave)
			var paid := _wm._boss_gold_amount(wave)
			_wm._reward_scales.clear()
			_wm.fixed_bosses = {other: boss_id} as Dictionary[int, StringName]
			var plain := _wm.get_reward_scale(wave)
			if not is_equal_approx(with_boss.x, plain.x):
				gold_off = "%s wave %d: escorts x%.3f, plain x%.3f" % [id, wave, with_boss.x, plain.x]
			_wm.fixed_bosses = {wave: boss_id} as Dictionary[int, StringName]
			var want_boss: float = floorf(_wm._wave_worth(wave).x * GameConfig.wave_rewards.get_gold_mult(wave) * 0.95 * 0.8 * _wm._mode().gold_mult)
			if paid != int(want_boss):
				gold_off = "%s wave %d: the boss pays %d, not %d" % [id, wave, paid, int(want_boss)]
		await _teardown()
	assert_true(gold_off == "", "An escort pays the gold of a normal unit and the boss its share (%s)" % (gold_off if gold_off != "" else "all maps"))


func test_an_escort_pays_like_the_same_unit() -> void:
	await _setup(&"campaign", 1)
	var scene: PackedScene = _wm.get_enemy_scene(&"grunt")
	var boss_id: StringName = _wm._mode().boss_pool[0]
	var gold := {}
	for has_boss in [true, false]:
		_wm._reward_scales.clear()
		_wm.fixed_bosses = {5 if has_boss else GameConfig.victory_wave: boss_id} as Dictionary[int, StringName]
		var unit := _wm.spawn_wave_unit(scene, 5, Vector3.ZERO)
		unit.killer_source = &"HERO"
		gold[has_boss] = unit._get_kill_gold()
		var extra := _wm.spawn_wave_unit(scene, 5, Vector3.ZERO, true)
		extra.killer_source = &"HERO"
		gold["extra %s" % has_boss] = extra._get_kill_gold()
	assert_true(is_equal_approx(gold[true], gold[false]) and gold[true] > 0.0,
			"A Grunt pays the same gold with a boss on the wave (%.2f) and without (%.2f)" % [gold[true], gold[false]])
	assert_true(is_zero_approx(gold["extra true"]) and is_zero_approx(gold["extra false"]), "An extra unit pays nothing")
	await _teardown()


func test_boss_wave_past_the_victory_wave() -> void:
	await _setup(&"endless", 1)
	var wave := 23
	var scale := _wm.get_reward_scale(wave)
	var left := 1.0 - GameConfig.boss_reward_share
	assert_true(_wm.is_boss_wave(wave) and scale.is_equal_approx(Vector4(1.0, left, left, left)),
			"Past the victory wave the units of a boss wave pay full gold and little else (%s)" % scale)
	await _teardown()


## The units more players bring pay in full, with a boss on the wave or not.
func test_wave_gold_in_coop() -> void:
	var off := ""
	for id: StringName in GameModeData.CAMPAIGN_MAPS:
		for players in [3, 5]:
			await _setup(id, 1)
			var rules := _rs.mode.duplicate() as GameModeData
			CoopScaling.load_default().apply(rules, _rs.mode, players)
			_rs.mode = rules
			var boss_id: StringName = rules.boss_pool[0]
			for wave in range(3, GameConfig.victory_wave):
				_wm._reward_scales.clear()
				_wm.fixed_bosses = {wave: boss_id} as Dictionary[int, StringName]
				var with_boss := _wm.get_reward_scale(wave)
				_wm._reward_scales.clear()
				_wm.fixed_bosses = {GameConfig.victory_wave: boss_id} as Dictionary[int, StringName]
				var plain := _wm.get_reward_scale(wave)
				var own := _wm.generate_wave_composition(wave, 1, rules.enemy_count_mult)
				var share: float = _wm.wave_script.get_reward_share(wave).x
				var want := _wm._reward_totals(own).x * share
				# Units at their full reward may fall a little short: a wave at its cap drops its cheapest ones.
				var paid := _wm._reward_totals(_wm.generate_wave_composition(wave, 1)).x * plain.x
				if not is_equal_approx(with_boss.x, plain.x) or paid > want * 1.02 \
						or (paid < want * 0.98 and plain.x < share * 0.999):
					off = "%s, %d players, wave %d: escorts x%.3f, plain x%.3f, the wave pays %.0f of %.0f" % [id, players, wave, with_boss.x, plain.x, paid, want]
			await _teardown()
	assert_true(off == "", "In co-op a wave pays for the units its players bring, and an escort like any unit (%s)" % (off if off != "" else "all maps"))


func test_looks_follow_the_schedule() -> void:
	var bad := ""
	for run_seed in range(1, 41):
		await _setup(&"campaign", run_seed)
		var schedule := _wm.get_boss_schedule()
		for wave in schedule:
			var id := _wm.get_boss_id(wave)
			if BossLooks.of(id, wave) != schedule[wave] or not _wm.boss_scenes.has(id):
				bad = "wave %d brings %s as %s, not %s" % [wave, id, BossLooks.of(id, wave), schedule[wave]]
		await _teardown()
	assert_true(bad == "", "Each boss wears the look the schedule names (%s)" % (bad if bad != "" else "all seeds"))
	assert_true(BossLooks.stage_of(1) == 1 and BossLooks.stage_of(9) == 2 and BossLooks.stage_of(18) == 3, "Bosses learn moves as the run goes on")


func test_flags_count_from_the_last_boss() -> void:
	await _setup(&"campaign", 5)
	var waves := _waves_of(_wm.get_boss_schedule())
	var first: int = waves[0]
	assert_true(_wm.cycle_flag(1) == 0 and _wm.cycle_flag(first) == first - 1, "Flags count up to the first boss")
	assert_true(_wm.cycle_flag(first + 1) == 0, "And start again after it")
	await _teardown()
