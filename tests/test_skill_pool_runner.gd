extends Node
## Acceptance runner for the skill pool of a run: a new active skill comes only as a card of the pool.
## Prints PASS/FAIL then quits.

const CONFIG: RewardConfig = preload("res://data/config/reward_config.tres")
const POOL_PATH := "res://data/config/reward_pool.tres"

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	print("\n=======================================================")
	print("                 SKILL POOL OF A RUN                   ")
	print("=======================================================")
	test_pool_allows()
	test_offers_stay_in_pool()
	test_empty_pool_offers_everything()
	test_run_config_takes_the_pool()
	print("=======================================================")
	print("SKILL POOL TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================")
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _catalog() -> Array[SkillData]:
	var pool: RewardPool = load(POOL_PATH)
	var catalog: Array[SkillData] = []
	catalog.assign(pool.skills)
	return catalog


func test_pool_allows() -> void:
	print("\n[GROUP 1] pool_allows")
	var state := RunSkillState.new()
	assert_true(state.pool_allows(&"whirlwind", RewardConfig.Tier.B), "an empty pool allows every card")
	state.pool = [&"whirlwind:C"]
	assert_true(state.pool_allows(&"whirlwind", RewardConfig.Tier.C), "whirlwind:C is in the pool")
	assert_true(not state.pool_allows(&"whirlwind", RewardConfig.Tier.B), "whirlwind:B is not")
	assert_true(not state.pool_allows(&"sword_wave", RewardConfig.Tier.C), "sword_wave:C is not")
	state.reset()
	assert_true(state.pool == [&"whirlwind:C"], "reset keeps the pool")


func test_offers_stay_in_pool() -> void:
	print("\n[GROUP 2] An offer takes a new active skill from the pool only")
	var state := RunSkillState.new()
	state.pool = SkillCollection.CONFIG.starter_cards.duplicate()
	var catalog := _catalog()
	var outside := 0
	var new_cards := 0
	for seed_value in 300:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		for level in [1, 12, 25, 45, 60]:
			for card in RewardOfferGenerator.generate(state, catalog, rng, level, CONFIG):
				var data: SkillData = card["data"]
				if data.kind != SkillData.Kind.ACTIVE or not card["is_new"]:
					continue
				new_cards += 1
				if not state.pool.has(SkillCard.make_id(data.id, card["tier"])):
					outside += 1
	assert_true(new_cards > 500, "new active cards were drawn (%d)" % new_cards)
	assert_true(outside == 0, "none of them outside the pool (%d outside)" % outside)


func test_empty_pool_offers_everything() -> void:
	print("\n[GROUP 3] With no pool the nine chest skills can come")
	var state := RunSkillState.new()
	var catalog := _catalog()
	var seen: Dictionary = {}
	for seed_value in 400:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		for card in RewardOfferGenerator.generate(state, catalog, rng, 60, CONFIG):
			seen[card["id"]] = true
	assert_true(seen.has(&"phantom_echo") or seen.has(&"celestial_rupture"), "a single-tier skill comes with an empty pool")


func test_run_config_takes_the_pool() -> void:
	print("\n[GROUP 4] RunConfig takes the pool once")
	var config := RunConfig.new()
	var meta := {"cards": {}, "skill_pool": ["whirlwind:C", "sword_wave:C"], "chests": {}}
	config.skill_pool = SkillCollection.get_pool(meta)
	var run_state := RunState.new()
	run_state.init_from_config(config)
	assert_true(run_state.skill_state.pool == [&"whirlwind:C", &"sword_wave:C"], "RunState hands the pool to the shared skill state")
	run_state.free()
	assert_true(RunLoader.build_config({}).skill_pool.is_empty(), "tools and tests are offered every card")
