extends Node
## Acceptance runner for the skill card collection: card ids, the meta level numbers, the save keys,
## the chest opening. Prints PASS/FAIL then quits.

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
	assert_true(cards.size() == 29, "29 active skill cards")
	assert_true(cards.has(&"whirlwind:C") and cards.has(&"whirlwind:B"), "two-tier skill has two cards")
	assert_true(cards.has(&"phantom_echo:S") and not cards.has(&"phantom_echo:A"), "single-tier skill has one card")
	assert_true(cfg.starter_cards.size() == 20, "20 starter cards")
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
	var dusk := ChestData.load_chest(&"dusk")
	assert_true(ash.tier_weights == PackedFloat32Array([55, 30, 12, 3]) and ash.shards_per_duplicate == 1, "ash numbers")
	assert_true(dusk.tier_weights == PackedFloat32Array([35, 35, 22, 8]) and dusk.shards_per_duplicate == 2, "dusk numbers")


func _meta() -> Dictionary:
	return {"cards": {}, "skill_pool": [], "chests": {}}


func test_collection_defaults() -> void:
	var meta := _meta()
	assert_true(SkillCollection.is_owned(meta, &"whirlwind:C"), "starter owned on an empty save")
	assert_true(not SkillCollection.is_owned(meta, &"phantom_echo:S"), "new card not owned")
	assert_true(SkillCollection.get_pool(meta).size() == 20, "empty pool means the starter cards")
	assert_true(SkillCollection.owned_cards(meta).size() == 20, "20 owned")
	var old_meta: Dictionary = SaveManager._merge_defaults({"levels": {"FORT_HP": 2}}, SaveManager.DEFAULT_DATA["meta"])
	assert_true(old_meta.has("cards") and old_meta.has("skill_pool") and SkillCollection.chest_count(old_meta, &"ash") == 0, "old save gets the new keys")
	assert_true(SkillCollection.get_pool(old_meta).size() == 20 and SkillCollection.owned_cards(old_meta).size() == 20, "old save owns the 20 starter cards")
	old_meta["skill_pool"] = ["whirlwind:C"]
	assert_true(SkillCollection.get_pool(old_meta).size() == 1, "the merged pool array can be replaced")


func test_unlock_and_pool() -> void:
	var meta := _meta()
	SkillCollection.unlock(meta, &"phantom_echo:S")
	assert_true(SkillCollection.is_owned(meta, &"phantom_echo:S") and SkillCollection.get_pool(meta).size() == 21, "new card joins a pool under 24")
	for id in [&"fox_fire:C", &"wind_step:C", &"torrent:B", &"mirror_fox:B"]:
		SkillCollection.unlock(meta, id)
	SkillCollection.unlock(meta, &"arcane_lance:A")
	assert_true(SkillCollection.get_pool(meta).size() == 24 and not SkillCollection.get_pool(meta).has(&"arcane_lance:A"), "full pool takes no more")
	assert_true(SkillCollection.is_owned(meta, &"arcane_lance:A"), "the card is owned all the same")
	var fresh := _meta()
	SkillCollection.unlock(fresh, &"whirlwind:C")
	assert_true(SkillCollection.get_pool(fresh).size() == 20 and fresh["skill_pool"].is_empty(), "unlocking a starter card changes no pool")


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
	# Tier S has four cards: Blade Rain S and Gravity Well S are owned (weight 1), Phantom Echo and
	# Celestial Rupture are not (weight 2 each), so Blade Rain S comes up 1 time in 6.
	var meta := {"cards": {"blade_rain:S": {"level": 5, "shards": 3}}, "skill_pool": [], "chests": {"dusk": 1}}
	var chest := ChestData.new()
	chest.id = &"dusk"
	chest.tier_weights = PackedFloat32Array([0, 0, 0, 1])
	chest.shards_per_duplicate = 2
	var hits := 0
	for i in 2000:
		var m := meta.duplicate(true)
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		if ChestOpener.open(m, {"prestige_balance": 0}, chest, 1, rng, _all_cards())[0]["card"] == &"blade_rain:S":
			hits += 1
	assert_true(absf(hits / 2000.0 - 1.0 / 6.0) < 0.03, "owned card drawn at weight 1 against two unowned at 2")
	var m2 := meta.duplicate(true)
	var profile := {"prestige_balance": 5}
	var rng2 := RandomNumberGenerator.new()
	var got := {}
	for seed_value in 200:
		rng2.seed = seed_value
		m2["chests"]["dusk"] = 1
		var r := ChestOpener.open(m2, profile, chest, 1, rng2, _all_cards())[0]
		if r["card"] == &"blade_rain:S":
			got = r
			break
	assert_true(not got.is_empty() and got["prestige"] == 20 and got["shards"] == 0, "maxed duplicate pays prestige, no shards")
	assert_true(SkillCollection.get_shards(m2, &"blade_rain:S") == 3 and int(profile["prestige_balance"]) % 20 == 5, "shards kept, prestige added")
	# A duplicate below the top level pays the shards of the chest.
	var m3 := {"cards": {"fox_fire:C": {"level": 1, "shards": 1}}, "skill_pool": [], "chests": {"dusk": 1}}
	var c := ChestData.new()
	c.id = &"dusk"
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
