extends Node

## Runner for the curse cards: which waves draw one, that the draw follows the run seed, what the
## wave preview sends, and what a card does to the units that carry it.

const MemorySave := preload("res://tests/memory_save.gd")
const BossWaves := preload("res://tests/boss_waves.gd")

const SWIFT: WaveModifierData = preload("res://data/waves/curse_swift.tres")
const ARMORED: WaveModifierData = preload("res://data/waves/curse_armored.tres")
const GRUNT_SCENE: PackedScene = preload("res://entities/enemy/grunt.tscn")
const BOSS_SCENE: PackedScene = preload("res://entities/enemy/bulwark.tscn")
const SEED_COUNT := 500

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	MemorySave.use()
	test_no_early_card()
	test_no_card_on_boss_waves()
	test_draw_rate_and_split()
	test_chance_climbs_on_misses()
	test_same_seed_same_card()
	test_preview_sends_modifier_id()
	test_overlapping_waves_keep_their_cards()
	test_swift_speed()
	test_armored_damage_taken()
	test_cards_not_applied_elsewhere()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _new_manager() -> WaveManager:
	var wm := WaveManager.new()
	BossWaves.fix(wm)
	add_child(wm)
	wm.set_physics_process(false)
	return wm


func _new_enemy(scene: PackedScene) -> Enemy:
	var enemy := scene.instantiate() as Enemy
	add_child(enemy)
	enemy.set_physics_process(false)
	return enemy


func test_no_early_card() -> void:
	var wm := _new_manager()
	var drawn := 0
	for s in range(SEED_COUNT):
		wm.run_seed = s
		for w in range(1, GameConfig.curse_min_wave):
			if wm.get_wave_curse(w) != null:
				drawn += 1
	assert_true(drawn == 0, "no wave before curse_min_wave draws a card")
	wm.free()


func test_no_card_on_boss_waves() -> void:
	var wm := _new_manager()
	var drawn := 0
	for s in range(SEED_COUNT):
		wm.run_seed = s
		for w in [15, 18, 23, 28, 38]:
			if wm.get_wave_curse(w) != null:
				drawn += 1
	assert_true(drawn == 0, "boss waves never draw a card, endless included")
	wm.free()


func test_draw_rate_and_split() -> void:
	var wm := _new_manager()
	var samples := 0
	var counts := {&"swift": 0, &"armored": 0}
	for s in range(SEED_COUNT):
		wm.run_seed = s
		for w in range(21, 61):
			if wm.is_boss_wave(w):
				continue
			samples += 1
			var id := wm.get_wave_curse_id(w)
			if id != &"":
				counts[id] += 1
	var hits: int = counts[&"swift"] + counts[&"armored"]
	var rate := float(hits) / float(samples)
	assert_true(rate > GameConfig.curse_chance and rate < GameConfig.curse_chance_max,
		"draw rate sits between the base and the top chance (%.4f)" % rate)
	for id in counts:
		var share := float(counts[id]) / float(maxi(hits, 1))
		assert_true(share >= 0.4 and share <= 0.6, "%s takes a fair share of the draws (%.3f)" % [id, share])
	wm.free()


func test_chance_climbs_on_misses() -> void:
	var wm := _new_manager()
	var first_ok := true
	var reset_ok := true
	var climb_ok := true
	var cap_ok := true
	var reached_cap := false
	for s in range(SEED_COUNT):
		wm.run_seed = s
		if not is_equal_approx(wm.get_curse_chance(GameConfig.curse_min_wave), GameConfig.curse_chance):
			first_ok = false
		var previous := -1
		for w in range(GameConfig.curse_min_wave, 61):
			if wm.is_boss_wave(w):
				continue
			var chance := wm.get_curse_chance(w)
			if chance > GameConfig.curse_chance_max + 0.0001:
				cap_ok = false
			if is_equal_approx(chance, GameConfig.curse_chance_max):
				reached_cap = true
			if previous > 0:
				var before := wm.get_curse_chance(previous)
				if wm.get_wave_curse_id(previous) != &"":
					reset_ok = reset_ok and is_equal_approx(chance, GameConfig.curse_chance)
				else:
					var step := chance - before
					var capped := is_equal_approx(chance, GameConfig.curse_chance_max)
					if not capped and (step < GameConfig.curse_chance_step_min - 0.0001 or step > GameConfig.curse_chance_step_max + 0.0001):
						climb_ok = false
			previous = w
	assert_true(first_ok, "the first curse wave uses the base chance")
	assert_true(reset_ok, "a wave after a curse card goes back to the base chance")
	assert_true(climb_ok, "a wave after one without a card climbs by a step in the configured range")
	assert_true(cap_ok and reached_cap, "the chance stops at the top chance")
	wm.free()


func test_same_seed_same_card() -> void:
	var wm := _new_manager()
	var other := _new_manager()
	var stable := true
	var changed := false
	for w in range(21, 121):
		wm.run_seed = 777
		other.run_seed = 777
		var id := wm.get_wave_curse_id(w)
		if wm.get_wave_curse_id(w) != id or other.get_wave_curse_id(w) != id:
			stable = false
		other.run_seed = 778
		if other.get_wave_curse_id(w) != id:
			changed = true
	assert_true(stable, "same seed and wave give the same card, on a new manager too")
	assert_true(changed, "another seed changes at least one wave")
	wm.free()
	other.free()


func test_preview_sends_modifier_id() -> void:
	var wm := _new_manager()
	var sent: Array = []
	var listener := func(wave_num: int, _plan: Dictionary, _is_boss: bool, modifier_id: StringName) -> void:
		sent.append([wave_num, modifier_id])
	EventBus.wave_preview_ready.connect(listener)
	wm.run_seed = 4242
	var matched := true
	var with_card := 0
	var without_card := 0
	for w in range(21, 121):
		sent.clear()
		wm.current_wave = w
		wm._latest_started_wave = w - 1
		wm._send_wave_preview()
		if sent.size() != 1 or sent[0][0] != w or sent[0][1] != wm.get_wave_curse_id(w):
			matched = false
		elif sent[0][1] == &"":
			without_card += 1
		else:
			with_card += 1
	EventBus.wave_preview_ready.disconnect(listener)
	assert_true(matched, "modifier_id matches the card of the wave in the payload")
	assert_true(with_card > 0 and without_card > 0, "both a card id and an empty id were sent")
	wm.free()


func _find_swift_then_clean_seed(wm: WaveManager) -> bool:
	for s in range(20000):
		wm.run_seed = s
		if wm.get_wave_curse_id(21) == &"swift" and wm.get_wave_curse_id(22) == &"":
			return true
	return false


func _spawn_units(wm: WaveManager, count: int) -> Array[Enemy]:
	var spawned: Array[Enemy] = []
	for i in range(count):
		wm._spawn_enemy_at(Vector3(float(i) * 2.0, 0.0, 0.0))
		var enemy: Enemy = wm._wave_units.back()
		enemy.set_physics_process(false)
		spawned.append(enemy)
	return spawned


func test_overlapping_waves_keep_their_cards() -> void:
	var wm := _new_manager()
	assert_true(_find_swift_then_clean_seed(wm), "found a seed with swift on wave 21 and nothing on 22")
	wm.current_wave = 21
	wm.start_prep()
	wm.start_combat()
	var first := _spawn_units(wm, 3)
	var first_speeds: Array = first.map(func(e: Enemy) -> float: return e.speed_multiplier)

	wm.current_wave = 22
	wm.start_combat()
	var late_first := _spawn_units(wm, wm._spawn_waves.count(21))
	var second := _spawn_units(wm, 3)

	var first_ok := true
	for enemy in first + late_first:
		if enemy.spawn_wave != 21 or enemy.curse == null or enemy.curse.id != &"swift":
			first_ok = false
	assert_true(first_ok and not late_first.is_empty(), "wave 21 units carry swift, also those spawned after wave 22 started")
	var second_ok := true
	for enemy in second:
		if enemy.spawn_wave != 22 or enemy.curse != null:
			second_ok = false
		if not is_equal_approx(enemy.speed_multiplier, wm.get_wave_mults(22).z):
			second_ok = false
	assert_true(second_ok, "wave 22 units carry no card and keep the wave speed")
	var unchanged := true
	for i in range(first.size()):
		if not is_equal_approx(first[i].speed_multiplier, first_speeds[i]):
			unchanged = false
	assert_true(unchanged, "units already on the map keep their speed when the next wave comes in")
	wm.free()


func test_swift_speed() -> void:
	var wm := _new_manager()
	var enemy := _new_enemy(GRUNT_SCENE)
	wm.apply_wave_scale_to(enemy, 21)
	enemy.apply_curse(SWIFT)
	var base: float = wm.get_wave_mults(21).z * 1.25
	assert_true(is_equal_approx(enemy.speed_multiplier, base), "swift unit moves 25 percent faster")
	enemy.apply_curse(SWIFT)
	assert_true(is_equal_approx(enemy.speed_multiplier, base), "a second card does not stack")
	enemy.enter_frenzy()
	assert_true(is_equal_approx(enemy.speed_multiplier, base * GameConfig.frenzy_speed_mult), "frenzy keeps the card speed")
	enemy.free()
	wm.free()


func _resolve(target: Enemy, info: DamageInfo) -> int:
	target.health.dot_remainder = 0.0
	return DamageCalc.resolve(info, target)


func _hit(source: Node, dealt_mult: float = 1.0, is_dot: bool = false) -> DamageInfo:
	return DamageInfo.outgoing(100.0, dealt_mult, Enums.DamageType.PHYSICAL, source, 0.0, Vector3.ZERO, is_dot)


func test_armored_damage_taken() -> void:
	var tower := Node.new()
	add_child(tower)
	var commander := Node.new()
	commander.add_to_group(&"commander")
	add_child(commander)
	var plain := _new_enemy(GRUNT_SCENE)
	var armored := _new_enemy(GRUNT_SCENE)
	armored.apply_curse(ARMORED)

	assert_true(_resolve(plain, _hit(tower)) == 100, "a unit without a card takes full damage")
	assert_true(_resolve(armored, _hit(tower)) == 80, "armored takes 80 from a tower")
	var flagged := _hit(tower)
	flagged.hit_by_commander = true
	assert_true(_resolve(armored, flagged) == 90, "armored takes 90 from a hit flagged as the commander's")
	assert_true(_resolve(armored, _hit(commander, 1.0, true)) == 90, "damage over time of the commander uses the commander factor")
	assert_true(_resolve(armored, _hit(tower, 1.25)) == 100, "the factor multiplies the dealt bonus")

	for node in [tower, commander, plain, armored]:
		node.free()


func test_cards_not_applied_elsewhere() -> void:
	var wm := _new_manager()
	var boss := _new_enemy(BOSS_SCENE)
	var boss_speed := boss.speed_multiplier
	boss.apply_curse(SWIFT)
	assert_true(boss.curse == null and is_equal_approx(boss.speed_multiplier, boss_speed), "a boss never takes a card")

	assert_true(_find_swift_then_clean_seed(wm), "found a seed with a card on wave 21")
	var hazard_unit := _new_enemy(GRUNT_SCENE)
	wm.apply_wave_scale_to(hazard_unit, 21)
	assert_true(hazard_unit.curse == null, "wave scaling alone, as the Hazard Trial uses it, adds no card")

	var recycled := _new_enemy(GRUNT_SCENE)
	recycled.apply_curse(SWIFT)
	assert_true(recycled.recycle() and recycled.curse == SWIFT, "a unit sent back to the spawn zone keeps its card")

	for node in [boss, hazard_unit, recycled, wm]:
		node.free()
