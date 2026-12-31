extends Node

## Automated test runner for the reward card numbers (RewardConfig: rarity odds by level, card price
## by kind and tier, reroll price by level) and the offer generator (two active cards drawn rarity first, one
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
	test_held_skills_never_come_again()
	test_needs_slot_when_full()
	test_passive_filters()
	test_slot_filled_when_one_side_is_empty()
	test_passive_tier_follows_level_odds()
	test_pool_holds_every_skill()
	test_passive_slot_share()
	test_passive_slot_kinds()
	test_passive_slot_takes_active_when_tier_has_no_passive()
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

func _held(ids: Array) -> RunSkillState:
	var state := RunSkillState.new()
	for i in ids.size():
		state.active[i] = ids[i]
		state.levels[ids[i]] = 1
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
	assert_true(CONFIG.odds_at(40) == PackedFloat32Array([25, 45, 20, 10]), "level 40 row")
	assert_true(CONFIG.odds_at(60) == PackedFloat32Array([0, 20, 40, 40]), "level 60 row")
	assert_true(CONFIG.odds_at(99) == PackedFloat32Array([0, 20, 40, 40]), "past level 60 the odds stay")
	assert_true(CONFIG.odds_at(0) == PackedFloat32Array([100, 0, 0, 0]), "level 0 reads the first row")

func test_reroll_price_by_level() -> void:
	print("\n--- Reroll price by level ---")
	var cases := {1: 50, 19: 50, 20: 100, 39: 100, 40: 150, 59: 150, 60: 200, 99: 200}
	for level: int in cases:
		assert_true(CONFIG.reroll_price(level) == cases[level], "reroll at level %d costs %d" % [level, cases[level]])

func test_card_price_and_tiers() -> void:
	print("\n--- Card price and tiers ---")
	var prices := {
		SkillData.Kind.ACTIVE: [200, 500, 1000, 2000],
		SkillData.Kind.PASSIVE: [200, 500, 1000, 2000],
		SkillData.Kind.STAT: [100, 250, 500, 1000],
	}
	for kind: SkillData.Kind in prices:
		var by_tier := range(RewardConfig.Tier.size()).map(func(tier: int) -> int: return CONFIG.card_price(tier, kind))
		assert_true(by_tier == prices[kind], "%s cards cost %s at C, B, A, S" % [SkillData.Kind.keys()[kind], prices[kind]])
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
	var kinds := {}
	for s in 50:
		for picks in [0, 1]:
			var state := RunSkillState.new()
			state.picks_used = picks
			for card in RewardOfferGenerator.generate(state, pool.skills, _rng(s), 40, CONFIG):
				var kind := (card["data"] as SkillData).kind
				kinds[kind] = true
				if int(card["price"]) != CONFIG.card_price(int(card["tier"]), kind):
					ok = false
				if card["kind"] != &"ACTIVE" and int(card["tier"]) != CONFIG.tier_of(card["id"]):
					ok = false
	assert_true(ok, "each card costs the price of its kind and tier; a passive card keeps its fixed tier")
	assert_true(kinds.size() == SkillData.Kind.size(), "active, passive and stat cards were all priced")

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

## A skill has one level: a held one is never offered, at either tier of its pair, whatever the level.
func test_held_skills_never_come_again() -> void:
	print("\n--- Held skills ---")
	var pool: RewardPool = load(POOL_PATH)
	var state := _held([&"whirlwind", &"gravity_well", &"blade_tempest"])
	state.passive[0] = &"kill_streak"
	state.levels[&"kill_streak"] = 1
	var held := state.active + state.passive
	var again := 0
	var short := 0
	for s in 1000:
		var cards := RewardOfferGenerator.generate(state, pool.skills, _rng(s), 1 + s % 70, CONFIG)
		short += int(cards.size() != 3)
		for card in cards:
			again += int(held.has(card["id"]))
	assert_true(again == 0, "no held skill in 1000 sets, at any commander level (%d)" % again)
	assert_true(short == 0, "with every slot full a set still has three cards (%d short)" % short)
	assert_true(RewardOfferGenerator.generate(_held([&"whirlwind"]), _catalog([WHIRLWIND]), _rng(3), 1, _config([0, 100, 0, 0])).is_empty(),
		"the high tier of a held skill does not come either")

func test_needs_slot_when_full() -> void:
	print("\n--- Swap flag ---")
	var state := _held([&"whirlwind", &"sword_wave", &"firebomb"])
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
	print("\n--- Passive slot: rarity first, then stat cards by passive_slot_passive_share ---")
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
		"without passive skills the slot gives a stat card about %d%% of the time (%.2f)" % [roundi(config.passive_slot_passive_share * 100), share])

## Shares of the kinds the passive slot gives with a passive skill, a stat card and an active card of the same tier to draw.
func test_passive_slot_kinds() -> void:
	print("\n--- Passive slot: passive skills come more than active ones, stat cards as before ---")
	var config := _config([100, 0, 0, 0])
	config.active_cards = 0
	config.passive_cards = 1
	config.card_tiers[&"frost_edge"] = RewardConfig.Tier.C
	var catalog := _catalog([WHIRLWIND, load("res://data/skills/aftershock.tres"), load("res://data/skills/frost_edge.tres"), VITALITY])
	for held: bool in [false, true]:
		var state := RunSkillState.new()
		if held:
			state.passive[0] = &"fourth_edge"
			state.levels[&"fourth_edge"] = 1
		var seen: Dictionary[StringName, int] = {&"ACTIVE": 0, &"PASSIVE": 0, &"STAT": 0}
		var swaps := true
		for s in 2000:
			var card := RewardOfferGenerator.generate(state, catalog, _rng(s), 1, config)[0]
			seen[card["kind"]] += 1
			if card["kind"] == &"PASSIVE":
				swaps = swaps and card["needs_slot"] == held
		var active_share := config.passive_slot_active_share_held if held else config.passive_slot_active_share
		var stat_share := config.passive_slot_passive_share / 3.0
		var words := "slot taken" if held else "slot free"
		assert_true(absf(seen[&"STAT"] / 2000.0 - stat_share) < 0.03, "%s: stat cards keep their part, one of three cards (%d)" % [words, seen[&"STAT"]])
		assert_true(absf(seen[&"ACTIVE"] / 2000.0 - active_share) < 0.03, "%s: active cards have theirs (%d)" % [words, seen[&"ACTIVE"]])
		assert_true(seen[&"PASSIVE"] > seen[&"ACTIVE"] and swaps, "%s: passive skills have the rest (%d)" % [words, seen[&"PASSIVE"]])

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

func _single_tier_skill() -> SkillData:
	var data := SkillData.new()
	data.id = &"single_test"
	data.single_tier = true
	return data

func test_single_tier_skill() -> void:
	print("\n--- Single tier skill: one rarity ---")
	var data := _single_tier_skill()
	var config := _config([0, 100, 0, 0])
	config.card_tiers[data.id] = RewardConfig.Tier.B
	assert_true(config.active_has_tier(data.id, RewardConfig.Tier.B, true), "a single tier B skill comes at B")
	assert_true(not config.active_has_tier(data.id, RewardConfig.Tier.A, true), "a single tier B skill never comes at A")
	assert_true(config.active_has_tier(data.id, RewardConfig.Tier.A, false), "a pair keeps its high tier")
	var other := _config([0, 0, 100, 0])
	other.card_tiers[data.id] = RewardConfig.Tier.B
	var bad := 0
	for s in SEED_RUNS:
		for card in RewardOfferGenerator.generate(RunSkillState.new(), _catalog([data]), _rng(s), 1, config, {}):
			if card["id"] == data.id and int(card["tier"]) != RewardConfig.Tier.B:
				bad += 1
		for card in RewardOfferGenerator.generate(RunSkillState.new(), _catalog([data]), _rng(s), 1, other, {}):
			if card["id"] == data.id and int(card["tier"]) != RewardConfig.Tier.B:
				bad += 1
	assert_true(bad == 0, "a single tier skill only comes as a plain card at its own tier")
