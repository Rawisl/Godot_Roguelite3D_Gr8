extends Node
## Acceptance runner for the skill card collection: card ids, the meta level numbers, the save keys,
## the chest opening. Prints PASS/FAIL then quits.

const MAP_CHESTS: Array[StringName] = [&"ash", &"cave", &"inferno", &"dark_point"]

var passes: int = 0
var fails: int = 0


class MemorySaveRepository extends SaveRepository:
	var stored: Dictionary = {}
	var writes: int = 0
	func has_data() -> bool: return not stored.is_empty()
	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return stored.duplicate(true)
	func save_data(envelope: Dictionary) -> Error:
		stored = envelope.duplicate(true)
		writes += 1
		last_error = OK
		return OK


func _ready() -> void:
	print("\n=======================================================")
	print("          SKILL COLLECTION + CHESTS VERIFICATION         ")
	print("=======================================================")
	test_cards_and_config()
	test_boost()
	test_chests()
	test_retired_chests()
	test_map_chests()
	test_map_chest_draws_its_own()
	test_collection_defaults()
	test_unlock_and_pool()
	test_level_up()
	test_chest_counts_and_clamp()
	test_run_end_adds_chests()
	test_open_refuses_short()
	test_tier_odds()
	test_unowned_weight_and_maxed()
	test_summary()
	test_pool_edit()
	test_pool_tier_min()
	test_auto_pool()
	print("=======================================================")
	print("SKILL COLLECTION TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================")
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func test_cards_and_config() -> void:
	var cfg: SkillMetaConfig = load("res://data/config/skill_meta_config.tres")
	var cards := SkillCard.all_cards(SkillRunner.SKILLS, SkillRunner.REWARD_CONFIG)
	assert_true(cards.size() == 42, "42 active skill cards")
	assert_true(cards.has(&"whirlwind:C") and cards.has(&"whirlwind:B"), "two-tier skill has two cards")
	assert_true(cards.has(&"phantom_echo:S") and not cards.has(&"phantom_echo:A"), "single-tier skill has one card")
	assert_true(cfg.starter_cards.size() == 22, "22 starter cards")
	for c in cfg.starter_cards:
		assert_true(cards.has(c), "starter %s is a real card" % c)
	assert_true(SkillCard.tier_of(&"blade_rain:S") == RewardConfig.Tier.S, "tier from id")
	assert_true(SkillCard.skill_of(&"blade_rain:S") == &"blade_rain", "skill from id")
	assert_true(cfg.shards_to_next(0) == 2 and cfg.shards_to_next(4) == 32 and cfg.shards_to_next(5) == 0, "shard costs")
	assert_true(is_equal_approx(cfg.damage_mult(RewardConfig.Tier.C, 5), 1.15), "C damage at 5")
	assert_true(is_equal_approx(cfg.damage_mult(RewardConfig.Tier.S, 5), 1.40), "S damage at 5")
	assert_true(is_equal_approx(cfg.area_mult(5), 1.40) and is_equal_approx(cfg.duration_mult(5), 1.40), "area and duration at 5")


func test_boost() -> void:
	var cfg: SkillMetaConfig = load("res://data/config/skill_meta_config.tres")
	var ww: SkillData = load("res://data/skills/whirlwind.tres")
	var base_radius := ww.get_value(&"radius", 1)
	var boosted := cfg.boost(ww, 5)
	assert_true(is_equal_approx(boosted.get_value(&"radius", 1), base_radius * 1.4), "radius x1.4")
	assert_true(is_equal_approx(boosted.get_value(&"radius_high", 1), ww.get_value(&"radius_high", 1) * 1.4), "radius_high x1.4")
	assert_true(is_equal_approx(boosted.get_value(&"damage", 1), ww.get_value(&"damage", 1)), "damage key untouched")
	assert_true(cfg.boost(ww, 0) == ww, "level 0 returns the same resource")
	var fb: SkillData = load("res://data/skills/firebomb.tres")
	assert_true(is_equal_approx(cfg.boost(fb, 5).get_value(&"duration", 1), fb.get_value(&"duration", 1) * 1.4), "duration x1.4")
	assert_true(is_equal_approx(ww.get_value(&"radius", 1), base_radius), "source data unchanged")


func test_chests() -> void:
	var ash := ChestData.load_chest(&"ash")
	assert_true(ash.tier_weights == PackedFloat32Array([55, 30, 12, 3]) and ash.shards_per_duplicate == 4, "ash numbers")


func test_retired_chests() -> void:
	var data := {"meta": {"cards": {}, "chests": {"ash": 2, "dusk": 5}}}
	SaveManager._clamp_values(data)
	assert_true(data["meta"]["chests"] == {"ash": 7}, "the special chests of an old save become chests of the first map")
	SaveManager._clamp_values(data)
	assert_true(data["meta"]["chests"] == {"ash": 7}, "once only")


func test_map_chests() -> void:
	var all := _all_cards()
	assert_true(ChestData.new().cards_from(all) == all, "a chest with no list holds every card")
	var homes: Dictionary[StringName, Array] = {}
	for chest_id in MAP_CHESTS:
		var chest := ChestData.load_chest(chest_id)
		assert_true(chest.id == chest_id and chest.tier_weights == PackedFloat32Array([55, 30, 12, 3]) and chest.shards_per_duplicate == 4, "%s has the odds of a map chest" % chest_id)
		var own := chest.cards_from(all)
		var counts := SkillCollection.tier_counts(own)
		assert_true(counts[0] > 0 and counts[1] > 0 and counts[2] > 0 and counts[3] > 0, "%s has a card of each tier %s" % [chest_id, counts])
		assert_true(own.size() == chest.cards.size(), "every card of %s is a real one, none twice" % chest_id)
		for card in own:
			homes[card] = homes.get(card, []) + [chest_id]
	var low_ok := true
	var high_ok := true
	for card in all:
		var where: Array = homes.get(card, [])
		if SkillCard.tier_of(card) <= RewardConfig.Tier.B:
			low_ok = low_ok and (where == [&"ash", &"inferno"] or where == [&"cave", &"dark_point"])
		else:
			high_ok = high_ok and where.size() == 1
	assert_true(low_ok, "a C or B card is in the chests of maps 1 and 3, or of maps 2 and 4")
	assert_true(high_ok, "an A or S card is in one map chest only")


func test_map_chest_draws_its_own() -> void:
	for chest_id in MAP_CHESTS:
		var chest := ChestData.load_chest(chest_id)
		var meta := _meta()
		meta["chests"] = {String(chest_id): 600}
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var got: Dictionary[StringName, bool] = {}
		for result in ChestOpener.open(meta, {"prestige_balance": 0}, chest, 600, rng, _all_cards()):
			got[result["card"]] = true
		var own := chest.cards_from(_all_cards())
		assert_true(got.size() == own.size() and own.all(func(card: StringName) -> bool: return got.has(card)), "%s gives all of its cards and no other" % chest_id)


func _meta() -> Dictionary:
	return {"cards": {}, "skill_pool": [], "chests": {}}


func test_collection_defaults() -> void:
	var meta := _meta()
	assert_true(SkillCollection.is_owned(meta, &"whirlwind:C"), "starter owned on an empty save")
	assert_true(not SkillCollection.is_owned(meta, &"phantom_echo:S"), "new card not owned")
	assert_true(SkillCollection.get_pool(meta).size() == 22, "empty pool means the starter cards")
	assert_true(SkillCollection.owned_cards(meta).size() == 22, "22 owned")
	var old_meta: Dictionary = SaveManager._merge_defaults({"levels": {"FORT_HP": 2}}, SaveManager.DEFAULT_DATA["meta"])
	assert_true(old_meta.has("cards") and old_meta.has("skill_pool") and SkillCollection.chest_count(old_meta, &"ash") == 0, "old save gets the new keys")
	assert_true(SkillCollection.get_pool(old_meta).size() == 22 and SkillCollection.owned_cards(old_meta).size() == 22, "old save owns the 22 starter cards")
	old_meta["skill_pool"] = ["whirlwind:C"]
	assert_true(SkillCollection.get_pool(old_meta).size() == 1, "the merged pool array can be replaced")


func test_unlock_and_pool() -> void:
	var meta := _meta()
	SkillCollection.unlock(meta, &"phantom_echo:S")
	assert_true(SkillCollection.is_owned(meta, &"phantom_echo:S") and SkillCollection.get_pool(meta).size() == 23, "new card joins a pool under 24")
	SkillCollection.unlock(meta, &"torrent:B")
	SkillCollection.unlock(meta, &"arcane_lance:A")
	assert_true(SkillCollection.get_pool(meta).size() == 24 and not SkillCollection.get_pool(meta).has(&"arcane_lance:A"), "full pool takes no more")
	assert_true(SkillCollection.is_owned(meta, &"arcane_lance:A"), "the card is owned all the same")
	var fresh := _meta()
	SkillCollection.unlock(fresh, &"whirlwind:C")
	assert_true(SkillCollection.get_pool(fresh).size() == 22 and fresh["skill_pool"].is_empty(), "unlocking a starter card changes no pool")


func test_level_up() -> void:
	var meta := _meta()
	assert_true(not SkillCollection.level_up(meta, &"whirlwind:C"), "no shards, no level")
	SkillCollection.add_shards(meta, &"whirlwind:C", 2)
	assert_true(SkillCollection.level_up(meta, &"whirlwind:C") and SkillCollection.get_level(meta, &"whirlwind:C") == 1 and SkillCollection.get_shards(meta, &"whirlwind:C") == 0, "level 1 costs 2")
	meta["cards"]["whirlwind:C"] = {"level": 4, "shards": 40}
	assert_true(SkillCollection.level_up(meta, &"whirlwind:C") and SkillCollection.get_shards(meta, &"whirlwind:C") == 8, "level 5 costs 32, rest kept")
	assert_true(not SkillCollection.can_level_up(meta, &"whirlwind:C"), "no level past 5")
	assert_true(SkillCollection.meta_levels(meta) == {&"whirlwind:C": 5}, "levels snapshot")
	var locked := _meta()
	SkillCollection.add_shards(locked, &"phantom_echo:S", 99)
	assert_true(not SkillCollection.can_level_up(locked, &"phantom_echo:S"), "a card not unlocked cannot level up")


func test_chest_counts_and_clamp() -> void:
	var meta := _meta()
	SkillCollection.add_chests(meta, &"ash", 9)
	assert_true(not SkillCollection.take_chests(meta, &"ash", 10) and SkillCollection.chest_count(meta, &"ash") == 9, "cannot take more than held")
	assert_true(SkillCollection.take_chests(meta, &"ash", 9) and SkillCollection.chest_count(meta, &"ash") == 0, "take all")
	var d := SaveManager.DEFAULT_DATA.duplicate(true)
	d["meta"]["cards"] = {"whirlwind:C": {"level": 9, "shards": -3}}
	d["meta"]["chests"] = {"ash": -1}
	SaveManager._clamp_values(d)
	assert_true(d["meta"]["cards"]["whirlwind:C"]["level"] == 5 and d["meta"]["cards"]["whirlwind:C"]["shards"] == 0 and d["meta"]["chests"]["ash"] == 0, "clamped")
	assert_true(SaveManager._clamp_values(SaveManager.DEFAULT_DATA.duplicate(true)).is_empty(), "defaults need no clamp")


func test_run_end_adds_chests() -> void:
	var real_repo := SaveManager.repository
	var real_data := SaveManager.data.duplicate(true)
	var real_can_write := SaveManager.can_write
	var real_loaded_from := SaveManager.loaded_from
	var real_load_failure := SaveManager.load_failure
	var repo := MemorySaveRepository.new()
	SaveManager.set_repository(repo)
	SaveManager.load_save()
	SaveManager.can_write = true
	GameState.app_state_changed.emit(GameState.AppState.RUN, GameState.AppState.RUN_LOADING)
	var summary := {"start_wave": 1, "waves_cleared": 5, "prestige_gain": 0, "mode": "endless", "chests": {"ash": 3}}
	SaveManager.record_run_end(summary)
	var meta := SaveManager.get_section(SaveManager.META)
	assert_true(SkillCollection.chest_count(meta, &"ash") == 3, "the run end adds its chests")
	var on_disk: Dictionary = repo.stored["data"]["meta"]
	assert_true(int(on_disk["chests"]["ash"]) == 3, "the chests are on disk with the run end")
	SaveManager.can_write = true
	SaveManager.set_repository(real_repo)
	SaveManager.load_save()
	SaveManager.data = real_data
	SaveManager.can_write = real_can_write
	SaveManager.loaded_from = real_loaded_from
	SaveManager.load_failure = real_load_failure


func _all_cards() -> Array[StringName]:
	return SkillCard.all_cards(SkillRunner.SKILLS, SkillRunner.REWARD_CONFIG)


func test_open_refuses_short() -> void:
	var meta := _meta()
	meta["chests"] = {"ash": 9}
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	assert_true(ChestOpener.open(meta, {"prestige_balance": 0}, ChestData.load_chest(&"ash"), 10, rng, _all_cards()).is_empty(), "x10 with 9 refused")
	assert_true(SkillCollection.chest_count(meta, &"ash") == 9, "nothing taken")
	var res := ChestOpener.open(meta, {"prestige_balance": 0}, ChestData.load_chest(&"ash"), 9, rng, _all_cards())
	assert_true(res.size() == 9 and SkillCollection.chest_count(meta, &"ash") == 0, "x9 with 9 opens them all")


func test_tier_odds() -> void:
	var meta := _meta()
	meta["chests"] = {"ash": 4000}
	for c in _all_cards():
		meta["cards"][String(c)] = {"level": 0, "shards": 0}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var res := ChestOpener.open(meta, {"prestige_balance": 0}, ChestData.load_chest(&"ash"), 4000, rng, _all_cards())
	var counts := [0, 0, 0, 0]
	for r in res:
		counts[r["tier"]] += 1
	assert_true(absf(counts[0] / 4000.0 - 0.55) < 0.03 and absf(counts[3] / 4000.0 - 0.03) < 0.015, "ash odds C and S")
	assert_true(absf(counts[1] / 4000.0 - 0.30) < 0.03 and absf(counts[2] / 4000.0 - 0.12) < 0.025, "ash odds B and A")


func test_unowned_weight_and_maxed() -> void:
	# Tier S has eight cards: Blade Rain S and Gravity Well S are owned (weight 1), the six others are
	# not (weight 2 each), so Blade Rain S comes up 1 time in 14.
	var meta := {"cards": {"blade_rain:S": {"level": 5, "shards": 3}}, "skill_pool": [], "chests": {"cave": 1}}
	var chest := ChestData.new()
	chest.id = &"cave"
	chest.tier_weights = PackedFloat32Array([0, 0, 0, 1])
	chest.shards_per_duplicate = 2
	var hits := 0
	for i in 2000:
		var m := meta.duplicate(true)
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		if ChestOpener.open(m, {"prestige_balance": 0}, chest, 1, rng, _all_cards())[0]["card"] == &"blade_rain:S":
			hits += 1
	assert_true(absf(hits / 2000.0 - 1.0 / 14.0) < 0.02, "owned card drawn at weight 1 against six unowned at 2")
	var m2 := meta.duplicate(true)
	var profile := {"prestige_balance": 5}
	var rng2 := RandomNumberGenerator.new()
	var got := {}
	for seed_value in 200:
		rng2.seed = seed_value
		m2["chests"]["cave"] = 1
		var r := ChestOpener.open(m2, profile, chest, 1, rng2, _all_cards())[0]
		if r["card"] == &"blade_rain:S":
			got = r
			break
	assert_true(not got.is_empty() and got["prestige"] == 20 and got["shards"] == 0, "maxed duplicate pays prestige, no shards")
	assert_true(SkillCollection.get_shards(m2, &"blade_rain:S") == 3 and int(profile["prestige_balance"]) % 20 == 5, "shards kept, prestige added")
	# A duplicate below the top level pays the shards of the chest.
	var m3 := {"cards": {"fox_fire:C": {"level": 1, "shards": 1}}, "skill_pool": [], "chests": {"cave": 1}}
	var c := ChestData.new()
	c.id = &"cave"
	c.tier_weights = PackedFloat32Array([1, 0, 0, 0])
	c.shards_per_duplicate = 2
	var only: Array[StringName] = [&"fox_fire:C"]
	var rng3 := RandomNumberGenerator.new()
	var r3 := ChestOpener.open(m3, {"prestige_balance": 0}, c, 1, rng3, only)[0]
	assert_true(r3["shards"] == 2 and r3["shards_total"] == 3 and r3["level"] == 1 and not r3["is_new"], "duplicate pays shards")


func test_summary() -> void:
	var s := ChestOpener.summarize([
		{"card": &"a:C", "is_new": true, "shards": 0, "prestige": 0},
		{"card": &"b:B", "is_new": false, "shards": 2, "prestige": 0},
		{"card": &"b:B", "is_new": false, "shards": 2, "prestige": 0},
		{"card": &"c:S", "is_new": false, "shards": 0, "prestige": 20}])
	assert_true(s["new_cards"] == [&"a:C"] and s["shards"] == {&"b:B": 4} and s["prestige"] == 20, "summary")


func test_pool_edit() -> void:
	var meta := _meta()
	SkillCollection.set_pool(meta, SkillCollection.CONFIG.starter_cards.slice(0, SkillCollection.CONFIG.pool_min))
	assert_true(not SkillCollection.can_remove_from_pool(meta, &"whirlwind:C"), "no card leaves a pool of 20")
	assert_true(not SkillCollection.can_add_to_pool(meta, &"phantom_echo:S"), "a card not owned cannot join")
	SkillCollection.unlock(meta, &"phantom_echo:S")
	assert_true(SkillCollection.in_pool(meta, &"phantom_echo:S") and SkillCollection.get_pool(meta).size() == 21, "an unlocked card is in the pool")
	assert_true(SkillCollection.remove_from_pool(meta, &"phantom_echo:S") and SkillCollection.get_pool(meta).size() == 20, "it leaves, back to 20")
	assert_true(SkillCollection.add_to_pool(meta, &"phantom_echo:S") and not SkillCollection.add_to_pool(meta, &"phantom_echo:S"), "it joins once")
	for id in [&"fox_fire:C", &"wind_step:C", &"torrent:B", &"mirror_fox:B", &"arcane_lance:A"]:
		SkillCollection.unlock(meta, id)
		SkillCollection.add_to_pool(meta, id)
	assert_true(SkillCollection.get_pool(meta).size() == 24 and not SkillCollection.can_add_to_pool(meta, &"spirit_shield:A") , "a pool of 24 takes no more")
	SkillCollection.unlock(meta, &"spirit_shield:A")
	assert_true(not SkillCollection.add_to_pool(meta, &"spirit_shield:A"), "the 25th card is refused")
	assert_true(SkillCollection.remove_from_pool(meta, &"whirlwind:C") and SkillCollection.add_to_pool(meta, &"spirit_shield:A"), "a swap works: leave first, then join")


func test_pool_tier_min() -> void:
	var config := SkillCollection.CONFIG
	assert_true(config.tier_min(RewardConfig.Tier.C) == 5 and config.tier_min(RewardConfig.Tier.B) == 5
			and config.tier_min(RewardConfig.Tier.A) == 5 and config.tier_min(RewardConfig.Tier.S) == 2, "the deck needs C 5, B 5, A 5, S 2")
	var meta := _meta()
	var starter := SkillCollection.get_pool(meta)
	assert_true(SkillCollection.tier_counts(starter) == PackedInt32Array([7, 8, 5, 2]), "the starter deck holds C 7, B 8, A 5, S 2")
	assert_true(SkillCollection.short_tier(starter) == -1 and SkillCollection.is_valid_pool(meta, starter), "the starter deck is valid")
	SkillCollection.unlock(meta, &"phantom_echo:S")
	var no_c := SkillCollection.get_pool(meta)
	for id: StringName in [&"whirlwind:C", &"fox_fire:C", &"wind_step:C"]:
		no_c.erase(id)
	assert_true(no_c.size() == 20 and SkillCollection.short_tier(no_c) == RewardConfig.Tier.C, "20 cards with 4 of C are short of C")
	assert_true(not SkillCollection.apply_pool(meta, no_c) and SkillCollection.get_pool(meta).has(&"whirlwind:C"), "a deck short of a tier is not saved")
	var one_s := SkillCollection.get_pool(meta)
	one_s.erase(&"blade_rain:S")
	one_s.erase(&"gravity_well:S")
	assert_true(SkillCollection.short_tier(one_s) == RewardConfig.Tier.S, "one card of S is short of S")
	for id in [&"fox_fire:C", &"torrent:B", &"mirror_fox:B"]:
		SkillCollection.unlock(meta, id)
	var swap := SkillCollection.get_pool(meta)
	swap.erase(&"torrent:B")
	swap.erase(&"mirror_fox:B")
	swap.erase(&"whirlwind:B")
	assert_true(SkillCollection.apply_pool(meta, swap), "a deck over every least is saved")
	assert_true(SkillCollection.run_pool(meta) == swap, "a run takes the saved deck")
	meta["skill_pool"] = ["whirlwind:B", "sword_wave:B", "firebomb:B", "ground_pound:B", "sky_blade:B", "triple_dash:B",
			"vortex_pull:B", "blade_tempest:B", "torrent:B", "mirror_fox:B", "triple_dash:A", "vortex_pull:A",
			"blade_tempest:A", "blade_rain:A", "gravity_well:A", "blade_rain:S", "gravity_well:S", "phantom_echo:S",
			"fox_fire:C", "whirlwind:C"]
	assert_true(SkillCollection.get_pool(meta).size() == 20 and SkillCollection.short_tier(SkillCollection.get_pool(meta)) == RewardConfig.Tier.C,
			"an old save may hold a deck short of C")
	assert_true(SkillCollection.run_pool(meta) == config.starter_cards, "a run takes the starter cards instead of a deck short of a tier")


func test_auto_pool() -> void:
	var meta := _meta()
	var starter := SkillCollection.auto_pool(meta)
	assert_true(starter.size() == 22 and starter.all(func(id: StringName) -> bool: return id in SkillCollection.CONFIG.starter_cards),
			"with only the 22 starter cards, auto pick takes them all")
	for id in [&"phantom_echo:S", &"arcane_lance:A", &"spirit_shield:A", &"fox_fire:C", &"wind_step:C", &"torrent:B", &"mirror_fox:B"]:
		SkillCollection.unlock(meta, id)
	meta["cards"]["fox_fire:C"]["level"] = 2
	meta["cards"]["mirror_fox:B"]["level"] = 3
	var pool := SkillCollection.auto_pool(meta)
	assert_true(pool.size() == 24 and SkillCollection.is_valid_pool(meta, pool), "27 owned cards: auto pick fills a valid deck of 24")
	assert_true(SkillCollection.tier_counts(pool) == PackedInt32Array([5, 9, 7, 3]), "the least of each tier first, then the free places from the highest tier down")
	assert_true(pool.has(&"fox_fire:C") and not pool.has(&"sky_blade:C") and not pool.has(&"wind_step:C"),
			"inside C the higher level goes in, the level 0 cards last in the list stay out")
	assert_true(pool.has(&"mirror_fox:B") and not pool.has(&"torrent:B"), "inside B the level 3 card goes in, the last level 0 card stays out")
	assert_true(SkillCollection.auto_pool(meta) == pool, "the same collection picks the same deck")
