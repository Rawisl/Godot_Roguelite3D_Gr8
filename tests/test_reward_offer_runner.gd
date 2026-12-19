extends Node

## Automated test runner for the reward card numbers (RewardConfig: rarity odds by level, card price
## by tier, reroll price by level) and the offer generator (two active cards drawn rarity first, one
## passive card drawn evenly, prices, swap flag, tower and flag filters).

const WHIRLWIND: SkillData = preload("res://data/skills/whirlwind.tres")
const SWORD_WAVE: SkillData = preload("res://data/skills/sword_wave.tres")
const FIREBOMB: SkillData = preload("res://data/skills/firebomb.tres")
const GROUND_POUND: SkillData = preload("res://data/skills/ground_pound.tres")
const BLADE_TEMPEST: SkillData = preload("res://data/skills/blade_tempest.tres")
const GRAVITY_WELL: SkillData = preload("res://data/skills/gravity_well.tres")
const SHARPNESS: SkillData = preload("res://data/skills/sharpness.tres")
const VITALITY: SkillData = preload("res://data/skills/vitality.tres")
const ARMORED: SkillData = preload("res://data/skills/armored.tres")
const TOWER_WOUND: SkillData = preload("res://data/skills/tower_wound.tres")
const CONFIG: RewardConfig = preload("res://data/config/reward_config.tres")
const POOL_PATH := "res://data/config/reward_pool.tres"
const SEED_RUNS := 200

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var failed_names: PackedStringArray = []

func _ready() -> void:
	print("\n=======================================================")
	print("       AUTOMATED REWARD OFFER RUNNER TEST              ")
	print("=======================================================")

	test_odds_rows_hold_between_levels()
	test_reroll_price_by_level()
	test_card_price_and_tiers()
	test_offer_shape()
	test_card_prices()
	test_seed_reproducible()
	test_level_one_only_low_tier_c()
	test_tier_falls_down_then_up()
	test_level_up_keeps_held_tier()
	test_type_weights()
	test_needs_slot_when_full()
	test_passive_filters()
	test_slot_filled_when_one_side_is_empty()
	test_passive_tier_follows_level_odds()
	test_pool_holds_every_skill()
	test_passive_slot_share()
	test_passive_slot_takes_active_when_tier_has_no_passive()
	test_rank_up_chance_by_level()
	test_single_tier_skill()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)

func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		failed_names.append(test_name)
		printerr("  [FAIL] %s" % test_name)

func _config(odds: Array) -> RewardConfig:
	var config := CONFIG.duplicate() as RewardConfig
	config.rarity_levels = PackedInt32Array([1])
	var rows: Array[PackedFloat32Array] = [PackedFloat32Array(odds)]
	config.rarity_weights = rows
	return config

func _catalog(cards: Array) -> Array[SkillData]:
	var out: Array[SkillData] = []
	for data in cards:
		out.append(data)
	return out

func _held(ids: Array, levels: Array = []) -> RunSkillState:
	var state := RunSkillState.new()
	for i in ids.size():
		state.active[i] = ids[i]
		state.levels[ids[i]] = levels[i] if i < levels.size() else 1
		state.tiers[ids[i]] = CONFIG.tier_of(ids[i])
	return state

func _rng(seed_value: int) -> RandomNumberGenerator:
	return RewardOfferGenerator.make_rng(seed_value, 0, 0)

func test_odds_rows_hold_between_levels() -> void:
	print("\n--- Rarity odds by level ---")
	assert_true(CONFIG.odds_at(1) == PackedFloat32Array([100, 0, 0, 0]), "level 1 is all C")
	assert_true(CONFIG.odds_at(9) == PackedFloat32Array([100, 0, 0, 0]), "level 9 keeps the level 0 row")
	assert_true(CONFIG.odds_at(10) == PackedFloat32Array([85, 15, 0, 0]), "level 10 row")
	assert_true(CONFIG.odds_at(14) == PackedFloat32Array([85, 15, 0, 0]), "level 14 keeps the level 10 row, no blend")
	assert_true(CONFIG.odds_at(15) == PackedFloat32Array([75, 25, 0, 0]), "level 15 row")
	assert_true(CONFIG.odds_at(39)[3] == 0.0, "no S before level 40")
	assert_true(CONFIG.odds_at(40) == PackedFloat32Array([30, 45, 20, 5]), "level 40 row")
	assert_true(CONFIG.odds_at(60) == PackedFloat32Array([5, 25, 40, 30]), "level 60 row")
	assert_true(CONFIG.odds_at(99) == PackedFloat32Array([5, 25, 40, 30]), "past level 60 the odds stay")
	assert_true(CONFIG.odds_at(0) == PackedFloat32Array([100, 0, 0, 0]), "level 0 reads the first row")

func test_reroll_price_by_level() -> void:
	print("\n--- Reroll price by level ---")
	var cases := {1: 50, 19: 50, 20: 100, 39: 100, 40: 150, 59: 150, 60: 200, 99: 200}
	for level: int in cases:
		assert_true(CONFIG.reroll_price(level) == cases[level], "reroll at level %d costs %d" % [level, cases[level]])

func test_card_price_and_tiers() -> void:
	print("\n--- Card price and tiers ---")
	assert_true(CONFIG.card_price(0) == 100 and CONFIG.card_price(1) == 250, "C 100, B 250")
	assert_true(CONFIG.card_price(2) == 500 and CONFIG.card_price(3) == 1000, "A 500, S 1000")
	assert_true(CONFIG.tier_of(&"vitality") == 0 and CONFIG.tier_of(&"tower_upgrade_arrow") == 0, "passive C cards")
	assert_true(CONFIG.tier_of(&"mastery") == 1 and CONFIG.tier_of(&"tower_frost") == 1, "passive B cards")
	assert_true(CONFIG.tier_of(&"sharpness") == 2 and CONFIG.tier_of(&"tower_wound") == 2, "passive A cards")
	assert_true(CONFIG.active_has_tier(&"whirlwind", 0) and CONFIG.active_has_tier(&"whirlwind", 1), "Whirlwind comes at C or B")
	assert_true(not CONFIG.active_has_tier(&"whirlwind", 2), "Whirlwind never comes at A")
	assert_true(CONFIG.active_has_tier(&"gravity_well", 3), "Gravity Well comes at S")

func test_offer_shape() -> void:
	print("\n--- Offer shape ---")
	var pool: RewardPool = load(POOL_PATH)
	var ok_shape := true
	for s in SEED_RUNS:
		var cards := RewardOfferGenerator.generate(RunSkillState.new(), pool.skills, _rng(s), 30, CONFIG)
		if cards.size() != 3 or cards[0]["kind"] != &"ACTIVE" or cards[1]["kind"] != &"ACTIVE":
			ok_shape = false
		if cards.size() == 3 and (cards[0]["id"] == cards[1]["id"] or cards[2]["id"] == cards[0]["id"] \
				or cards[2]["id"] == cards[1]["id"]):
			ok_shape = false
	assert_true(ok_shape, "two different active cards then a third different card")

func test_card_prices() -> void:
	print("\n--- Prices, the first pick too ---")
	var pool: RewardPool = load(POOL_PATH)
	var ok := true
	for s in 50:
		for picks in [0, 1]:
			var state := RunSkillState.new()
			state.picks_used = picks
			for card in RewardOfferGenerator.generate(state, pool.skills, _rng(s), 40, CONFIG):
				if int(card["price"]) != CONFIG.card_price(int(card["tier"])):
					ok = false
				if card["kind"] != &"ACTIVE" and int(card["tier"]) != CONFIG.tier_of(card["id"]):
					ok = false
	assert_true(ok, "each card costs the price of its tier; a passive card keeps its fixed tier")

func test_seed_reproducible() -> void:
	print("\n--- Seed ---")
	var pool: RewardPool = load(POOL_PATH)
	var a := RewardOfferGenerator.generate(RunSkillState.new(), pool.skills, RewardOfferGenerator.make_rng(7, 2, 3), 20, CONFIG)
	var b := RewardOfferGenerator.generate(RunSkillState.new(), pool.skills, RewardOfferGenerator.make_rng(7, 2, 3), 20, CONFIG)
	assert_true(_ids(a) == _ids(b), "same run, picks and rerolls give the same cards")
	var differs := false
	for r in 10:
		var c := RewardOfferGenerator.generate(RunSkillState.new(), pool.skills, RewardOfferGenerator.make_rng(7, 2, 4 + r), 20, CONFIG)
		if _ids(c) != _ids(a):
			differs = true
	assert_true(differs, "another reroll count gives other cards")

func test_level_one_only_low_tier_c() -> void:
	print("\n--- Level 1 ---")
	var pool: RewardPool = load(POOL_PATH)
	var ok := true
	for s in SEED_RUNS:
		for card in RewardOfferGenerator.generate(RunSkillState.new(), pool.skills, _rng(s), 1, CONFIG):
			if card["kind"] == &"ACTIVE" and (int(card["tier"]) != 0 or CONFIG.tier_of(card["id"]) != 0):
				ok = false
	assert_true(ok, "at level 1 only skills of a C pair come, at tier C")

func test_tier_falls_down_then_up() -> void:
	print("\n--- Tier without candidates ---")
	var only_s := _config([0, 0, 0, 100])
	var cards := RewardOfferGenerator.generate(RunSkillState.new(), _catalog([WHIRLWIND, SWORD_WAVE]), _rng(1), 1, only_s)
	assert_true(cards.size() == 2 and int(cards[0]["tier"]) == 1, "S rolled for C-pair skills falls to B")
	var only_c := _config([100, 0, 0, 0])
	cards = RewardOfferGenerator.generate(RunSkillState.new(), _catalog([GRAVITY_WELL]), _rng(1), 1, only_c)
	assert_true(cards.size() == 1 and int(cards[0]["tier"]) == 2, "C rolled for an A-pair skill goes up to A")

func test_level_up_keeps_held_tier() -> void:
	print("\n--- Level up cards ---")
	var only_b := _config([0, 100, 0, 0])
	only_b.rank_up_chances = PackedFloat32Array()
	var state := _held([&"whirlwind"])
	var cards := RewardOfferGenerator.generate(state, _catalog([WHIRLWIND]), _rng(3), 1, only_b)
	assert_true(cards.size() == 1, "the held skill still has a card")
	assert_true(not cards.is_empty() and not cards[0]["is_new"] and int(cards[0]["next_level"]) == 2, "it is a level up")
	assert_true(not cards.is_empty() and int(cards[0]["tier"]) == 0, "it stays at the tier it was taken at")
	var maxed := _held([&"whirlwind"], [3])
	cards = RewardOfferGenerator.generate(maxed, _catalog([WHIRLWIND]), _rng(3), 1, _config([100, 0, 0, 0]))
	assert_true(cards.is_empty(), "a skill at its top level gets no card")

func test_type_weights() -> void:
	print("\n--- Card type weights ---")
	var none := RewardOfferGenerator._type_weights(RunSkillState.new(), CONFIG)
	assert_true(none[RewardOfferGenerator.TYPE_LEVEL_UP] == 0.0, "no active skill held: only new skills")
	var one := RewardOfferGenerator._type_weights(_held([&"whirlwind"]), CONFIG)
	assert_true(one[RewardOfferGenerator.TYPE_LEVEL_UP] == 5.0 and one[RewardOfferGenerator.TYPE_NEW] == 3.0, "level up 5, new 3")
	var full := RewardOfferGenerator._type_weights(_held([&"whirlwind", &"sword_wave", &"firebomb"], [3, 3, 3]), CONFIG)
	assert_true(full[RewardOfferGenerator.TYPE_NEW] == 10.0, "three slots at the top level: new 10")

func test_needs_slot_when_full() -> void:
	print("\n--- Swap flag ---")
	var state := _held([&"whirlwind", &"sword_wave", &"firebomb"], [3, 3, 3])
	var cards := RewardOfferGenerator.generate(state, _catalog([WHIRLWIND, SWORD_WAVE, FIREBOMB, GROUND_POUND]), _rng(5), 1, _config([100, 0, 0, 0]))
	assert_true(cards.size() == 1 and cards[0]["id"] == &"ground_pound", "a new skill is offered with full slots")
	assert_true(not cards.is_empty() and cards[0]["needs_slot"], "and it needs a slot swapped out")
	var free := _held([&"whirlwind"])
	cards = RewardOfferGenerator.generate(free, _catalog([GROUND_POUND]), _rng(5), 1, _config([100, 0, 0, 0]))
	assert_true(not cards.is_empty() and not cards[0]["needs_slot"], "with a free slot no swap is needed")

func test_passive_filters() -> void:
	print("\n--- Passive card ---")
	var state := RunSkillState.new()
	state.levels[&"vitality"] = VITALITY.get_max_level()
	var seen := {}
	for s in 60:
		for card in RewardOfferGenerator.generate(state, _catalog([VITALITY, SHARPNESS, TOWER_WOUND]), _rng(s), 1, CONFIG):
			seen[card["id"]] = true
	assert_true(not seen.has(&"vitality"), "a maxed card is not offered")
	assert_true(not seen.has(&"tower_wound"), "a tower card needs a standing tower of its type")
	assert_true(seen.has(&"sharpness"), "the other passive card is offered")
	assert_true(RewardOfferGenerator.can_offer(RunSkillState.new(), TOWER_WOUND, {&"arrow": [1]}), "Wound is offered with an Arrow tower")
	var flagged := VITALITY.duplicate() as SkillData
	flagged.requires_flag = &"test_flag"
	assert_true(not RewardOfferGenerator.can_offer(RunSkillState.new(), flagged, {}), "a flagged card waits for its flag")

func test_slot_filled_when_one_side_is_empty() -> void:
	print("\n--- No empty card slot ---")
	var maxed := RunSkillState.new()
	maxed.levels[&"vitality"] = VITALITY.get_max_level()
	maxed.levels[&"sharpness"] = SHARPNESS.get_max_level()
	var catalog := _catalog([WHIRLWIND, SWORD_WAVE, FIREBOMB, GROUND_POUND, VITALITY, SHARPNESS])
	var full_offers := true
	var all_active := true
	var distinct := true
	for s in 40:
		var cards := RewardOfferGenerator.generate(maxed, catalog, _rng(s), 1, _config([100, 0, 0, 0]))
		full_offers = full_offers and cards.size() == 3
		var ids := {}
		for card in cards:
			all_active = all_active and card["kind"] == &"ACTIVE"
			ids[card["id"]] = true
		distinct = distinct and ids.size() == cards.size()
	assert_true(full_offers, "every passive and stat card maxed: the offer still has three cards")
	assert_true(all_active, "the passive slot takes an active card instead")
	assert_true(distinct, "the extra active card is not one already on the offer")
	var only_passive := RewardOfferGenerator.generate(RunSkillState.new(), _catalog([WHIRLWIND, VITALITY, SHARPNESS]), _rng(2), 1, _config([100, 0, 0, 0]))
	assert_true(only_passive.size() == 3, "one active card left: a passive card fills the second active slot")
	var nothing_left := RewardOfferGenerator.generate(maxed, _catalog([WHIRLWIND, VITALITY, SHARPNESS]), _rng(2), 1, _config([100, 0, 0, 0]))
	assert_true(nothing_left.size() == 1, "with nothing else to draw the offer is short")

func test_passive_tier_follows_level_odds() -> void:
	print("\n--- Passive card rarity ---")
	# Sharpness is an A card, Vitality a C card, Armored a B card.
	var catalog := _catalog([WHIRLWIND, VITALITY, SHARPNESS, ARMORED])
	var level_one_a := 0
	var level_one_c := 0
	for s in 200:
		var cards := RewardOfferGenerator.generate(RunSkillState.new(), catalog, _rng(s), 1, CONFIG)
		for card in cards:
			if card["kind"] == &"ACTIVE":
				continue
			if card["id"] == &"sharpness":
				level_one_a += 1
			if int(card["tier"]) == 0:
				level_one_c += 1
	assert_true(level_one_a == 0, "at level 1 (C odds only) no A passive card comes (got %d)" % level_one_a)
	assert_true(level_one_c > 0, "at level 1 the passive card is a C card")
	# With one active skill in the catalog the passive card comes second.
	var only_a := _config([0, 0, 100, 0])
	var cards := RewardOfferGenerator.generate(RunSkillState.new(), catalog, _rng(3), 1, only_a)
	assert_true(cards.size() >= 2 and cards[1]["id"] == &"sharpness" and int(cards[1]["tier"]) == 2, "A odds bring the A passive card")
	var only_s := _config([0, 0, 0, 100])
	cards = RewardOfferGenerator.generate(RunSkillState.new(), _catalog([WHIRLWIND, VITALITY, ARMORED]), _rng(3), 1, only_s)
	assert_true(cards.size() >= 2 and cards[1]["id"] == &"armored", "S rolled with no A or S passive falls to the B card")
	var only_c := _config([100, 0, 0, 0])
	cards = RewardOfferGenerator.generate(RunSkillState.new(), _catalog([WHIRLWIND, SHARPNESS]), _rng(3), 1, only_c)
	assert_true(cards.size() == 2 and cards[1]["id"] == &"sharpness", "C rolled with only an A passive goes up to it")


func test_pool_holds_every_skill() -> void:
	print("\n--- Pool ---")
	var pool: RewardPool = load(POOL_PATH)
	var ids := {}
	for data in pool.skills:
		ids[data.id] = true
	var ok := true
	for data in SkillRunner.SKILLS:
		if not ids.has(data.id) or not CONFIG.card_tiers.has(data.id):
			ok = false
	assert_true(ok, "every active skill is in the pool and has a tier")

func _ids(cards: Array) -> Array:
	var out := []
	for card in cards:
		out.append(card["id"])
	return out

func test_passive_slot_share() -> void:
	print("\n--- Passive slot: rarity first, then passive or active by passive_slot_passive_share ---")
	var config := _config([100, 0, 0, 0])
	config.active_cards = 0
	config.passive_cards = 1
	var catalog := _catalog([WHIRLWIND, SWORD_WAVE, VITALITY, SHARPNESS])
	var passive := 0
	var runs := 1000
	var ok_tier := true
	for s in runs:
		var cards := RewardOfferGenerator.generate(RunSkillState.new(), catalog, _rng(s), 1, config)
		if cards.size() != 1:
			ok_tier = false
			continue
		if int(cards[0]["tier"]) != RewardConfig.Tier.C:
			ok_tier = false
		if cards[0]["kind"] != &"ACTIVE":
			passive += 1
	var share := float(passive) / float(runs)
	assert_true(ok_tier, "the passive slot keeps the rolled tier")
	assert_true(absf(share - config.passive_slot_passive_share) < 0.05,
		"the passive slot gives a passive card about %d%% of the time (%.2f)" % [roundi(config.passive_slot_passive_share * 100), share])

func test_passive_slot_takes_active_when_tier_has_no_passive() -> void:
	print("\n--- Passive slot: an active card when the rolled tier has no passive card ---")
	var config := _config([0, 0, 0, 100])
	config.active_cards = 0
	config.passive_cards = 1
	config.passive_slot_passive_share = 1.0
	var ok := true
	for s in 50:
		var cards := RewardOfferGenerator.generate(RunSkillState.new(), _catalog([GRAVITY_WELL, VITALITY]), _rng(s), 1, config)
		if cards.size() != 1 or cards[0]["id"] != &"gravity_well" or int(cards[0]["tier"]) != RewardConfig.Tier.S:
			ok = false
	assert_true(ok, "an S roll with no S passive card gives the S active card")

func test_rank_up_chance_by_level() -> void:
	print("\n--- Rank up: a held low tier skill comes at its high tier by its level ---")
	var config := _config([0, 100, 0, 0])
	config.active_cards = 1
	config.passive_cards = 0
	var runs := 2000
	for level in [1, 2, 3]:
		var ups := 0
		var ok_card := true
		for s in runs:
			var state := _held([&"whirlwind"], [level])
			# One draw: the offer would draw again to fill an empty slot.
			var card := RewardOfferGenerator._draw_active(state, _catalog([WHIRLWIND]), _rng(s), 1, config, {})
			if card.is_empty() or not card.get("rank_up", false):
				continue
			ups += 1
			if int(card["tier"]) != RewardConfig.Tier.B or int(card["next_level"]) != 1:
				ok_card = false
		var want: float = config.rank_up_chances[level - 1]
		var got := float(ups) / float(runs)
		assert_true(absf(got - want) < 0.03, "level %d rolls the high tier about %d%% of the time (%.3f)" % [level, roundi(want * 100), got])
		assert_true(ok_card, "level %d rank up card has the high tier and restarts at level 1" % level)
	var low_roll := _config([100, 0, 0, 0])
	low_roll.active_cards = 1
	low_roll.passive_cards = 0
	var any_up := false
	for s in 300:
		var cards := RewardOfferGenerator.generate(_held([&"whirlwind"], [3]), _catalog([WHIRLWIND]), _rng(s), 1, low_roll)
		if not cards.is_empty() and cards[0].get("rank_up", false):
			any_up = true
	assert_true(not any_up, "no rank up card when the rolled tier is not the high tier")
	var high := _held([&"whirlwind"], [2])
	high.tiers[&"whirlwind"] = RewardConfig.Tier.B
	assert_true(not RewardOfferGenerator.can_rank_up(high, WHIRLWIND, config), "a skill already at its high tier cannot rank up")

	var service := RewardService.new()
	service.config = config
	add_child(service)
	service.state = _held([&"whirlwind"], [2])
	var card := RewardOfferGenerator.make_rank_up_card(service.state, WHIRLWIND, RewardConfig.Tier.B, config)
	card["price"] = 0  # no gold manager here
	service._offer = [card]
	var picked := service.pick(&"whirlwind")
	assert_true(picked and service.state.get_tier(&"whirlwind") == RewardConfig.Tier.B and service.state.get_level(&"whirlwind") == 1,
		"taking a rank up card moves the skill from level 2 to the high tier at level 1")
	service.queue_free()


func _single_tier_skill() -> SkillData:
	var data := SkillData.new()
	data.id = &"single_test"
	data.single_tier = true
	return data

func test_single_tier_skill() -> void:
	print("\n--- Single tier skill: one rarity, no rank up ---")
	var data := _single_tier_skill()
	var config := _config([0, 100, 0, 0])
	config.card_tiers[data.id] = RewardConfig.Tier.B
	assert_true(config.active_has_tier(data.id, RewardConfig.Tier.B, true), "a single tier B skill comes at B")
	assert_true(not config.active_has_tier(data.id, RewardConfig.Tier.A, true), "a single tier B skill never comes at A")
	assert_true(config.active_has_tier(data.id, RewardConfig.Tier.A, false), "a pair keeps its high tier")
	var state := _held([data.id], [1])
	state.tiers[data.id] = RewardConfig.Tier.B
	assert_true(not RewardOfferGenerator.can_rank_up(state, data, config), "a single tier skill cannot rank up")
	var other := _config([0, 0, 100, 0])
	other.card_tiers[data.id] = RewardConfig.Tier.B
	var bad := 0
	for s in SEED_RUNS:
		for card in RewardOfferGenerator.generate(RunSkillState.new(), _catalog([data]), _rng(s), 1, config, {}):
			if card["id"] == data.id and (int(card["tier"]) != RewardConfig.Tier.B or card.get("rank_up", false)):
				bad += 1
		for card in RewardOfferGenerator.generate(RunSkillState.new(), _catalog([data]), _rng(s), 1, other, {}):
			if card["id"] == data.id and int(card["tier"]) != RewardConfig.Tier.B:
				bad += 1
		for card in RewardOfferGenerator.generate(_held([data.id], [3]), _catalog([data]), _rng(s), 1, other, {}):
			if card["id"] == data.id and card.get("rank_up", false):
				bad += 1
	assert_true(bad == 0, "a single tier skill only comes as a plain card at its own tier")
