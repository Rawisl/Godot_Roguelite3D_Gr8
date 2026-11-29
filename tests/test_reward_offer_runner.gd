extends Node

## Automated test runner verifying the reward offer generator, the reward pool
## resource and the RewardService offer, skip and flag behaviour.

const WHIRLWIND: SkillData = preload("res://data/skills/whirlwind.tres")
const SWORD_WAVE: SkillData = preload("res://data/skills/sword_wave.tres")
const FIREBOMB: SkillData = preload("res://data/skills/firebomb.tres")
const SHARPNESS: SkillData = preload("res://data/skills/sharpness.tres")
const VITALITY: SkillData = preload("res://data/skills/vitality.tres")
const HEAL_STATION: SkillData = preload("res://data/skills/heal_station.tres")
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

	test_tc1_seed_reproducible()
	test_tc2_count_and_distinct()
	test_tc3_filters()
	test_tc4_heal_station_flag_filter()
	test_tc5_empty_and_small_pools()
	test_tc7_card_format()
	test_tc9_pool_and_main_scene()
	test_merge_recipe_validate()
	test_merge_eligibility()
	test_merge_state()
	test_merge_card_always_present()
	test_merge_pick_among_several()
	test_merge_rng_stream_kept()
	test_result_never_new()
	test_result_upgrades_after_owned()
	test_ingredients_gone_after_merge()
	test_hint_rules()
	test_hint_invalid_recipe()
	test_has_offer_only_merge()
	test_merge_pick_refused()
	test_tc10_offer_next_emits()
	await test_tc11_skip_and_pick()
	test_tc12_heal_station_flag_flow()
	test_tc15_request_signals_flow()
	test_tc16_listeners_see_new_state()
	test_tc17_unknown_id_ignored()
	await test_tc18_no_open_offer_ignored()
	test_pick_writes_run_state()
	test_picked_signal_ignores_ui_values()
	test_empty_pool_request_emits_empty_offer()
	await test_empty_pool_drains_pending_picks()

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

func _make_skill(id: StringName, kind: SkillData.Kind) -> SkillData:
	var d := SkillData.new()
	d.id = id
	d.kind = kind
	return d

## 3 ACTIVE, 4 PASSIVE and 2 STAT skills.
func _make_catalog() -> Array[SkillData]:
	var catalog: Array[SkillData] = []
	for i in 3:
		catalog.append(_make_skill(StringName("act%d" % i), SkillData.Kind.ACTIVE))
	for i in 4:
		catalog.append(_make_skill(StringName("pas%d" % i), SkillData.Kind.PASSIVE))
	for i in 2:
		catalog.append(_make_skill(StringName("stat%d" % i), SkillData.Kind.STAT))
	return catalog

func _ids(cards: Array[Dictionary]) -> Array[StringName]:
	var out: Array[StringName] = []
	for c in cards:
		out.append(c["id"])
	return out

func _has_id(cards: Array[Dictionary], id: StringName) -> bool:
	return _ids(cards).has(id)

func _all_distinct(ids: Array[StringName]) -> bool:
	for i in ids.size():
		if ids.find(ids[i]) != i:
			return false
	return true

## Same as _ids for the untyped arrays that signal handlers receive.
func _ids_any(cards: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for c in cards:
		out.append(c["id"])
	return out

func _pool() -> RewardPool:
	return load(POOL_PATH) as RewardPool

func _make_service() -> RewardService:
	var service := RewardService.new()
	service.pool = _pool()
	add_child(service)
	return service

## Fills every slot of one kind with ids that are not in any test catalog.
func _fill_slots(state: RunSkillState, kind: SkillData.Kind) -> void:
	var slots: Array[StringName] = state.active if kind == SkillData.Kind.ACTIVE else state.passive
	for i in slots.size():
		slots[i] = StringName("filler_%d_%d" % [kind, i])

## Runs generate for SEED_RUNS different seeds. Returns how many offers contained id.
func _count_appearances(state: RunSkillState, catalog: Array[SkillData], id: StringName, count: int) -> int:
	var hits := 0
	for s in SEED_RUNS:
		var cards := RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(s, 0), count)
		if _has_id(cards, id):
			hits += 1
	return hits

func test_tc1_seed_reproducible() -> void:
	var catalog := _make_catalog()
	var state := RunSkillState.new()
	var first := _ids(RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(777, 0), 3))
	var second := _ids(RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(777, 0), 3))
	assert_true(not first.is_empty() and first == second, "TC1: same seed gives the same ids in the same order: %s vs %s" % [first, second])
	assert_true(RewardOfferGenerator.make_rng(777, 3).randi() == RewardOfferGenerator.make_rng(777, 3).randi(), "TC1: make_rng gives the same first randi for the same inputs")

	var sequences: Array = []
	for picks in 10:
		var ids := _ids(RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(777, picks), 3))
		if not sequences.has(ids):
			sequences.append(ids)
	assert_true(sequences.size() >= 2, "TC1: picks_used 0..9 gives at least 2 different offers (%d)" % sequences.size())

	var seed_differs := false
	for s in range(1, 11):
		var ids := _ids(RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(s, 0), 3))
		if ids != first:
			seed_differs = true
	assert_true(seed_differs, "TC1: a different run_seed gives at least one different offer")

func test_tc2_count_and_distinct() -> void:
	var catalog := _make_catalog()
	var state := RunSkillState.new()
	var cards := RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(1, 0), 3)
	assert_true(cards.size() == 3, "TC2: count 3 returns 3 cards (%d)" % cards.size())
	assert_true(_all_distinct(_ids(cards)), "TC2: the 3 cards have different ids")
	assert_true(RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(1, 0), 0).is_empty(), "TC2: count 0 returns []")
	assert_true(RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(1, 0), -1).is_empty(), "TC2: count -1 returns []")

	var four: Array[SkillData] = [catalog[0], catalog[3], catalog[4], catalog[7]]
	var all_four := RewardOfferGenerator.generate(state, four, RewardOfferGenerator.make_rng(1, 0), 5)
	assert_true(all_four.size() == 4, "TC2: count 5 on 4 candidates returns 4 (%d)" % all_four.size())

	var messy: Array[SkillData] = [catalog[0], catalog[0], null, catalog[3]]
	var dedup := RewardOfferGenerator.generate(state, messy, RewardOfferGenerator.make_rng(1, 0), 3)
	assert_true(dedup.size() == 2 and _all_distinct(_ids(dedup)), "TC2: duplicate and null catalog entries give distinct cards (%s)" % [_ids(dedup)])

func test_tc3_filters() -> void:
	var catalog := _make_catalog()
	var count := catalog.size()

	# (a) maxed skill
	var maxed := catalog[0]
	var state_a := RunSkillState.new()
	state_a.levels[maxed.id] = maxed.get_max_level()
	assert_true(RewardOfferGenerator.get_weight(state_a, maxed) == 0, "TC3a: maxed skill has weight 0")
	assert_true(_count_appearances(state_a, catalog, maxed.id, count) == 0, "TC3a: maxed skill never offered")

	# (b) new ACTIVE with all active slots taken
	var new_active := catalog[1]
	var state_b := RunSkillState.new()
	_fill_slots(state_b, SkillData.Kind.ACTIVE)
	assert_true(RewardOfferGenerator.get_weight(state_b, new_active) == 0, "TC3b: new ACTIVE with full slots has weight 0")
	assert_true(_count_appearances(state_b, catalog, new_active.id, count) == 0, "TC3b: new ACTIVE with full slots never offered")

	# (c) ACTIVE already in a slot, slots full, not maxed
	var owned := catalog[2]
	var state_c := RunSkillState.new()
	state_c.take(owned)
	for i in range(1, state_c.active.size()):
		state_c.active[i] = StringName("filler_c_%d" % i)
	assert_true(state_c.free_slot_index(SkillData.Kind.ACTIVE) == -1, "TC3c: active slots are full")
	assert_true(RewardOfferGenerator.get_weight(state_c, owned) == GameConfig.reward_weight_owned, "TC3c: owned ACTIVE in a slot has the owned weight")
	assert_true(_count_appearances(state_c, catalog, owned.id, 3) > 0, "TC3c: owned ACTIVE is offered at least once")

	var fresh := RunSkillState.new()
	assert_true(RewardOfferGenerator.get_weight(fresh, catalog[0]) == GameConfig.reward_weight_new, "TC3c: new skill with a free slot has the new weight")
	assert_true(RewardOfferGenerator.get_weight(fresh, catalog[7]) == GameConfig.reward_weight_stat, "TC3c: unstacked STAT has the stat weight")

	# (d) new PASSIVE with all passive slots taken
	var new_passive := catalog[3]
	var state_d := RunSkillState.new()
	_fill_slots(state_d, SkillData.Kind.PASSIVE)
	assert_true(RewardOfferGenerator.get_weight(state_d, new_passive) == 0, "TC3d: new PASSIVE with full slots has weight 0")
	assert_true(_count_appearances(state_d, catalog, new_passive.id, count) == 0, "TC3d: new PASSIVE with full slots never offered")

	# (e) STAT at max stacks
	var stat := catalog[7]
	var state_e := RunSkillState.new()
	state_e.levels[stat.id] = GameConfig.stat_max_stacks
	assert_true(RewardOfferGenerator.get_weight(state_e, stat) == 0, "TC3e: STAT at max stacks has weight 0")
	assert_true(_count_appearances(state_e, catalog, stat.id, count) == 0, "TC3e: STAT at max stacks never offered")

	# (f) null data
	var with_null: Array[SkillData] = [null, catalog[0], catalog[3]]
	assert_true(RewardOfferGenerator.get_weight(RunSkillState.new(), null) == 0, "TC3f: null data has weight 0")
	var null_cards := RewardOfferGenerator.generate(RunSkillState.new(), with_null, RewardOfferGenerator.make_rng(1, 0), 3)
	var null_card := false
	for c in null_cards:
		if c["data"] == null:
			null_card = true
	assert_true(not null_card and null_cards.size() == 2, "TC3f: null data never becomes a card")

func test_tc4_heal_station_flag_filter() -> void:
	var catalog: Array[SkillData] = [HEAL_STATION, WHIRLWIND, SHARPNESS, VITALITY]
	var state := RunSkillState.new()
	assert_true(HEAL_STATION.requires_flag == RewardService.HEAL_STATION_FLAG, "TC4: heal_station requires the service flag")
	assert_true(RewardOfferGenerator.get_weight(state, HEAL_STATION) == 0, "TC4: no flag gives weight 0")
	assert_true(_count_appearances(state, catalog, HEAL_STATION.id, 3) == 0, "TC4: no flag, never offered")

	state.set_flag(HEAL_STATION.requires_flag)
	assert_true(RewardOfferGenerator.get_weight(state, HEAL_STATION) == GameConfig.reward_weight_new, "TC4: flag on gives the new weight")
	assert_true(_count_appearances(state, catalog, HEAL_STATION.id, 3) > 0, "TC4: flag on, offered at least once")

	state.set_flag(HEAL_STATION.requires_flag, false)
	assert_true(RewardOfferGenerator.get_weight(state, HEAL_STATION) == 0, "TC4: flag turned off gives weight 0 again")
	assert_true(_count_appearances(state, catalog, HEAL_STATION.id, 3) == 0, "TC4: flag turned off, never offered")

func test_tc5_empty_and_small_pools() -> void:
	var catalog := _make_catalog()
	var state := RunSkillState.new()

	var empty: Array[SkillData] = []
	assert_true(RewardOfferGenerator.generate(state, empty, RewardOfferGenerator.make_rng(1, 0), 3).is_empty(), "TC5a: empty catalog generates []")
	assert_true(not RewardOfferGenerator.has_offer(state, empty), "TC5a: empty catalog has no offer")

	var exhausted := RunSkillState.new()
	_fill_slots(exhausted, SkillData.Kind.ACTIVE)
	_fill_slots(exhausted, SkillData.Kind.PASSIVE)
	for d in catalog:
		if not d.is_slotted():
			exhausted.levels[d.id] = d.get_max_level()
	assert_true(RewardOfferGenerator.generate(exhausted, catalog, RewardOfferGenerator.make_rng(1, 0), 3).is_empty(), "TC5b: nothing offerable generates []")
	assert_true(not RewardOfferGenerator.has_offer(exhausted, catalog), "TC5b: nothing offerable has no offer")

	# One valid card, then two, next to cards that are filtered out.
	var maxed := catalog[0]
	var filtered_state := RunSkillState.new()
	filtered_state.levels[maxed.id] = maxed.get_max_level()
	var one: Array[SkillData] = [maxed, null, catalog[3]]
	var cards_one := RewardOfferGenerator.generate(filtered_state, one, RewardOfferGenerator.make_rng(1, 0), 3)
	assert_true(cards_one.size() == 1, "TC5c: one valid candidate gives 1 card (%d)" % cards_one.size())
	assert_true(RewardOfferGenerator.has_offer(filtered_state, one), "TC5c: has_offer true with one candidate")
	var two: Array[SkillData] = [maxed, null, catalog[3], catalog[7]]
	var cards_two := RewardOfferGenerator.generate(filtered_state, two, RewardOfferGenerator.make_rng(1, 0), 3)
	assert_true(cards_two.size() == 2, "TC5c: two valid candidates give 2 cards (%d)" % cards_two.size())
	assert_true(RewardOfferGenerator.has_offer(filtered_state, two), "TC5c: has_offer true with two candidates")

func test_tc7_card_format() -> void:
	var state := RunSkillState.new()
	state.take(WHIRLWIND)
	state.set_flag(HEAL_STATION.requires_flag)
	var catalog: Array[SkillData] = [WHIRLWIND, SHARPNESS, VITALITY, HEAL_STATION]
	var cards := RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(1, 0), catalog.size())
	assert_true(cards.size() == catalog.size(), "TC7: every candidate became a card (%d)" % cards.size())
	var keys_ok := true
	var kind_ok := true
	var level_ok := true
	var new_ok := true
	var data_ok := true
	for c in cards:
		var keys: Array = c.keys()
		keys.sort()
		keys_ok = keys_ok and keys == ["data", "hints", "id", "is_new", "kind", "level", "next_level"]
		var data: SkillData = c["data"]
		kind_ok = kind_ok and c["kind"] is StringName and c["kind"] == StringName(SkillData.Kind.keys()[data.kind])
		level_ok = level_ok and c["next_level"] == c["level"] + 1
		new_ok = new_ok and c["is_new"] == (c["level"] == 0)
		data_ok = data_ok and data.id == c["id"]
		data_ok = data_ok and c["hints"] is Array and c["hints"].is_empty()
	assert_true(keys_ok, "TC7: every card has exactly the 7 keys")
	assert_true(kind_ok, "TC7: kind is the StringName of SkillData.Kind")
	assert_true(level_ok, "TC7: next_level == level + 1")
	assert_true(new_ok, "TC7: is_new == (level == 0)")
	assert_true(data_ok, "TC7: data.id == id")
	for c in cards:
		match c["id"]:
			&"whirlwind":
				assert_true(c["kind"] == &"ACTIVE" and c["level"] == 1 and c["next_level"] == 2 and not c["is_new"], "TC7: owned level 1 card has next_level 2 and is_new false")
			&"sharpness", &"heal_station":
				assert_true(c["kind"] == &"PASSIVE" and c["is_new"], "TC7: new passive card is PASSIVE and is_new (%s)" % c["id"])
			&"vitality":
				assert_true(c["kind"] == &"STAT" and c["is_new"], "TC7: new stat card is STAT and is_new")

func test_tc9_pool_and_main_scene() -> void:
	var pool := _pool()
	assert_true(pool != null, "TC9: reward_pool.tres loads as RewardPool")
	if pool == null:
		return
	var ids: Array[StringName] = []
	var no_null := true
	for d in pool.skills:
		if d == null:
			no_null = false
		else:
			ids.append(d.id)
	assert_true(no_null and pool.skills.size() == 9, "TC9: pool has 9 non-null skills (%d)" % pool.skills.size())
	assert_true(_all_distinct(ids), "TC9: pool ids are distinct")
	for id: StringName in [&"whirlwind", &"sword_wave", &"firebomb", &"sharpness", &"armored", &"lifesteal", &"heal_station", &"vitality", &"mastery"]:
		assert_true(ids.has(id), "TC9: pool contains %s" % id)
	assert_true(pool.cards_per_pick == 3, "TC9: cards_per_pick is 3")

	assert_true(pool.recipes.size() == 1, "TC9: pool has one merge recipe (%d)" % pool.recipes.size())
	if pool.recipes.size() == 1 and pool.recipes[0] != null:
		var recipe := pool.recipes[0]
		assert_true(recipe.ingredient_a != null and recipe.ingredient_b != null and recipe.result != null, "TC9: recipe has all three skills")
		if recipe.ingredient_a != null and recipe.ingredient_b != null and recipe.result != null:
			assert_true(recipe.ingredient_a.id == &"whirlwind" and recipe.ingredient_b.id == &"sword_wave" and recipe.result.id == &"blade_tempest", "TC9: recipe is whirlwind + sword_wave = blade_tempest")
			assert_true(recipe.validate().is_empty(), "TC9: recipe validates")
			assert_true(not ids.has(&"blade_tempest"), "TC9: pool skills do not contain the merge result")
			assert_true(pool.find_skill(&"blade_tempest") == recipe.result, "TC9: find_skill finds the merge result")
			assert_true(recipe.result.icon != null and recipe.result.icon.resource_path == "res://art/icons/skills/blade_tempest_icon.png" and recipe.result.icon != recipe.ingredient_a.icon, "TC9: the merge result has its own icon")
	var result_is_ingredient := false
	for r in pool.recipes:
		for other in pool.recipes:
			if other.has_ingredient(r.result.id):
				result_is_ingredient = true
	assert_true(not result_is_ingredient, "TC9: no merge result is an ingredient of a recipe")
	assert_true(pool.find_skill(&"whirlwind") != null and pool.find_skill(&"whirlwind").id == &"whirlwind", "TC9: find_skill finds a pool skill")
	assert_true(pool.find_skill(&"nope") == null, "TC9: find_skill returns null for an unknown id")
	assert_true(pool.find_skill(&"") == null, "TC9: find_skill returns null for an empty id")

	var scene := load("res://main.tscn") as PackedScene
	assert_true(scene != null, "TC9: main.tscn loads")
	if scene == null:
		return
	var scene_state := scene.get_state()
	var found := false
	var pool_ok := false
	for i in scene_state.get_node_count():
		if scene_state.get_node_name(i) != &"RewardService":
			continue
		found = true
		for p in scene_state.get_node_property_count(i):
			if scene_state.get_node_property_name(i, p) == &"pool":
				pool_ok = scene_state.get_node_property_value(i, p) != null
	assert_true(found, "TC9: main.tscn has a RewardService node")
	assert_true(pool_ok, "TC9: main.tscn RewardService has a pool")

func _make_recipe(a: SkillData, b: SkillData, r: SkillData) -> MergeRecipe:
	var recipe := MergeRecipe.new()
	recipe.ingredient_a = a
	recipe.ingredient_b = b
	recipe.result = r
	return recipe

func test_merge_recipe_validate() -> void:
	var a := _make_skill(&"ma", SkillData.Kind.ACTIVE)
	var b := _make_skill(&"mb", SkillData.Kind.ACTIVE)
	var r := _make_skill(&"mr", SkillData.Kind.ACTIVE)
	var good := _make_recipe(a, b, r)
	assert_true(good.validate().is_empty(), "merge recipe: three ACTIVE skills validate")
	assert_true(not _make_recipe(null, b, r).validate().is_empty(), "merge recipe: missing ingredient_a fails")
	assert_true(not _make_recipe(a, null, r).validate().is_empty(), "merge recipe: missing ingredient_b fails")
	assert_true(not _make_recipe(a, b, null).validate().is_empty(), "merge recipe: missing result fails")
	assert_true(not _make_recipe(a, a, r).validate().is_empty(), "merge recipe: same ingredient twice fails")
	var stat := _make_skill(&"ms", SkillData.Kind.STAT)
	assert_true(not _make_recipe(a, b, stat).validate().is_empty(), "merge recipe: STAT result fails")
	var passive := _make_skill(&"mp", SkillData.Kind.PASSIVE)
	assert_true(not _make_recipe(passive, b, r).validate().is_empty(), "merge recipe: PASSIVE ingredient with ACTIVE result fails")
	assert_true(not _make_recipe(a, b, a).validate().is_empty(), "merge recipe: result equal to an ingredient fails")
	assert_true(good.has_ingredient(a.id) and good.has_ingredient(b.id), "merge recipe: has_ingredient true for both ingredients")
	assert_true(not good.has_ingredient(r.id), "merge recipe: has_ingredient false for the result")

## Both ingredients of the real recipe in the active slots at max level.
func _merge_ready_state() -> RunSkillState:
	var state := RunSkillState.new()
	state.active[0] = &"whirlwind"
	state.active[1] = &"sword_wave"
	state.levels[&"whirlwind"] = WHIRLWIND.get_max_level()
	state.levels[&"sword_wave"] = SWORD_WAVE.get_max_level()
	return state

func test_merge_eligibility() -> void:
	var recipe := _pool().recipes[0]
	assert_true(not RunSkillState.new().can_merge(recipe), "merge eligibility: an empty state cannot merge")
	var state := _merge_ready_state()
	assert_true(state.can_merge(recipe), "merge eligibility: both maxed in slots can merge")
	state.levels[&"sword_wave"] = SWORD_WAVE.get_max_level() - 1
	assert_true(not state.can_merge(recipe), "merge eligibility: one ingredient below max cannot merge")
	state = _merge_ready_state()
	state.active[1] = &""
	assert_true(not state.can_merge(recipe), "merge eligibility: an ingredient with a level but no slot cannot merge")
	state = _merge_ready_state()
	state.levels[&"blade_tempest"] = 1
	assert_true(not state.can_merge(recipe), "merge eligibility: an owned result cannot merge again")
	var broken := _make_recipe(WHIRLWIND, WHIRLWIND, recipe.result)
	assert_true(not _merge_ready_state().can_merge(broken), "merge eligibility: an invalid recipe cannot merge")
	assert_true(not _merge_ready_state().can_merge(null), "merge eligibility: a null recipe cannot merge")

func test_merge_state() -> void:
	var recipe := _pool().recipes[0]
	var recipes: Array[MergeRecipe] = [recipe]
	var state := RunSkillState.new()
	state.active = [&"", &"sword_wave", &"whirlwind"]
	state.levels[&"whirlwind"] = 3
	state.levels[&"sword_wave"] = 3
	state.picks_used = 4
	assert_true(not state.is_merged_away(&"whirlwind", recipes), "merge state: not merged away before the merge")
	var result := state.merge(recipe)
	var expected := {"slot_kind": &"ACTIVE", "slot_index": 1, "new_level": 1, "removed": [&"whirlwind", &"sword_wave"]}
	assert_true(result == expected, "merge state: result dictionary is right: %s" % [result])
	assert_true(state.active == [&"", &"blade_tempest", &""], "merge state: result sits in the lower slot, the other is empty: %s" % [state.active])
	assert_true(not state.levels.has(&"whirlwind") and not state.levels.has(&"sword_wave"), "merge state: ingredient levels are gone")
	assert_true(state.get_level(&"blade_tempest") == 1, "merge state: result is level 1")
	assert_true(state.picks_used == 4, "merge state: picks_used is untouched")
	var before := state.to_dict()
	assert_true(state.merge(recipe).is_empty() and state.to_dict() == before, "merge state: a second merge is refused and changes nothing")
	assert_true(state.is_merged_away(&"whirlwind", recipes) and state.is_merged_away(&"sword_wave", recipes), "merge state: both ingredients are merged away")
	assert_true(not state.is_merged_away(&"firebomb", recipes), "merge state: an unrelated skill is not merged away")
	assert_true(not state.is_merged_away(&"blade_tempest", recipes), "merge state: the result is not merged away")

	var restored := RunSkillState.new()
	restored.from_dict(state.to_dict())
	assert_true(not restored.can_merge(recipe), "merge state: cannot merge after a save round trip")
	assert_true(restored.is_merged_away(&"sword_wave", recipes), "merge state: merged away survives a save round trip")

	var other := RunSkillState.new()
	other.active = [&"whirlwind", &"firebomb", &"sword_wave"]
	other.levels[&"whirlwind"] = 3
	other.levels[&"sword_wave"] = 3
	other.levels[&"firebomb"] = 2
	var other_result := other.merge(recipe)
	assert_true(other_result.get("slot_index", -1) == 0, "merge state: result takes the lower slot 0")
	assert_true(other.active == [&"blade_tempest", &"firebomb", &""], "merge state: the third slot empties and firebomb stays: %s" % [other.active])
	assert_true(other.get_level(&"firebomb") == 2, "merge state: an unrelated skill keeps its level")

func _recipes_of(list: Array) -> Array[MergeRecipe]:
	var out: Array[MergeRecipe] = []
	for r in list:
		out.append(r)
	return out

func _real_catalog() -> Array[SkillData]:
	return _pool().skills

func _count_kind(cards: Array[Dictionary], kind: StringName) -> int:
	var n := 0
	for c in cards:
		if c["kind"] == kind:
			n += 1
	return n

func test_merge_card_always_present() -> void:
	var recipe := _pool().recipes[0]
	var recipes := _recipes_of([recipe])
	var catalog := _real_catalog()
	var state := _merge_ready_state()
	var all_ok := true
	var keys_ok := true
	for s in SEED_RUNS:
		var cards := RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(s, 0), 3, recipes)
		var ids := _ids(cards)
		var ok := cards.size() == 3 and _count_kind(cards, &"MERGE") == 1 and _all_distinct(ids)
		ok = ok and not ids.has(&"whirlwind") and not ids.has(&"sword_wave")
		if ok:
			var first := cards[0]
			ok = first["kind"] == &"MERGE" and first["id"] == &"blade_tempest" and first["recipe"] == recipe
			ok = ok and first["next_level"] == 1 and first["slot_kind"] == &"ACTIVE"
			var keys: Array = first.keys()
			keys.sort()
			keys_ok = keys_ok and keys == ["data", "hints", "id", "is_new", "kind", "level", "next_level", "recipe", "slot_kind"]
		all_ok = all_ok and ok
	assert_true(all_ok, "merge card: every offer has the merge card first, 3 distinct cards, no ingredient cards")
	assert_true(keys_ok, "merge card: the merge card has exactly the 9 keys")

func test_merge_pick_among_several() -> void:
	var recipe_one := _make_recipe(_make_skill(&"x1", SkillData.Kind.ACTIVE), _make_skill(&"y1", SkillData.Kind.ACTIVE), _make_skill(&"p1", SkillData.Kind.ACTIVE))
	var recipe_two := _make_recipe(recipe_one.ingredient_a, _make_skill(&"y2", SkillData.Kind.ACTIVE), _make_skill(&"p2", SkillData.Kind.ACTIVE))
	var recipes := _recipes_of([recipe_one, recipe_two])
	var state := RunSkillState.new()
	for r in recipes:
		var sub: MergeRecipe = r
		for ing in [sub.ingredient_a, sub.ingredient_b]:
			if not state.active.has(ing.id):
				state.active[state.active.find(&"")] = ing.id
			state.levels[ing.id] = ing.get_max_level()
	var catalog := _make_catalog()
	var one_ok := true
	var seen: Dictionary = {}
	var repeat_ok := true
	for s in SEED_RUNS:
		var cards := RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(s, 0), 3, recipes)
		one_ok = one_ok and _count_kind(cards, &"MERGE") == 1 and cards[0]["kind"] == &"MERGE"
		seen[cards[0]["recipe"]] = true
		var again := RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(s, 0), 3, recipes)
		repeat_ok = repeat_ok and again[0]["recipe"] == cards[0]["recipe"]
	assert_true(one_ok, "merge several: each offer has exactly one merge card, first")
	assert_true(seen.has(recipe_one) and seen.has(recipe_two), "merge several: both recipes show up over %d seeds" % SEED_RUNS)
	assert_true(repeat_ok, "merge several: the same seed picks the same recipe")

func test_merge_rng_stream_kept() -> void:
	var recipe := _pool().recipes[0]
	var recipes := _recipes_of([recipe])
	var catalog := _real_catalog()
	var none_ok := true
	var state := RunSkillState.new()
	state.take(WHIRLWIND)
	for s in SEED_RUNS:
		var with_recipes := _ids(RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(s, 0), 3, recipes))
		var without := _ids(RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(s, 0), 3))
		none_ok = none_ok and with_recipes == without
	assert_true(none_ok, "merge rng: no eligible recipe gives the same offer as no recipes on %d seeds" % SEED_RUNS)
	var ready := _merge_ready_state()
	var shift_ok := true
	for s in SEED_RUNS:
		var with_recipes := _ids(RewardOfferGenerator.generate(ready, catalog, RewardOfferGenerator.make_rng(s, 0), 3, recipes))
		var without := _ids(RewardOfferGenerator.generate(ready, catalog, RewardOfferGenerator.make_rng(s, 0), 3))
		shift_ok = shift_ok and with_recipes.size() == 3 and with_recipes[1] == without[0] and with_recipes[2] == without[1]
	assert_true(shift_ok, "merge rng: one eligible recipe leaves the ordinary cards unchanged, shifted by one")

func test_result_never_new() -> void:
	var recipe := _pool().recipes[0]
	var recipes := _recipes_of([recipe])
	var catalog := _real_catalog()
	var states: Array[RunSkillState] = [RunSkillState.new()]
	var one := RunSkillState.new()
	one.take(WHIRLWIND)
	states.append(one)
	var two := RunSkillState.new()
	two.active[0] = &"whirlwind"
	two.active[1] = &"sword_wave"
	two.levels[&"whirlwind"] = 2
	two.levels[&"sword_wave"] = 2
	states.append(two)
	var almost := _merge_ready_state()
	almost.levels[&"sword_wave"] = 2
	states.append(almost)
	var never := true
	for state in states:
		for s in SEED_RUNS:
			var cards := RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(s, 0), 3, recipes)
			never = never and not _has_id(cards, &"blade_tempest")
	assert_true(never, "result never new: blade_tempest is not offered before the merge")
	assert_true(RewardOfferGenerator.get_weight(RunSkillState.new(), recipe.result, recipes) == 0, "result never new: unowned result has weight 0")

func test_result_upgrades_after_owned() -> void:
	var recipe := _pool().recipes[0]
	var recipes := _recipes_of([recipe])
	var catalog := _real_catalog()
	var state := _merge_ready_state()
	state.merge(recipe)
	var found := false
	for s in SEED_RUNS:
		var card := _card_by_id(RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(s, 0), 3, recipes), &"blade_tempest")
		if card.is_empty():
			continue
		found = card["kind"] == &"ACTIVE" and card["level"] == 1 and card["next_level"] == 2 and not card["is_new"]
		break
	assert_true(found, "result upgrade: the owned result is offered as a normal ACTIVE upgrade 1 -> 2")
	assert_true(RewardOfferGenerator.get_weight(state, recipe.result, recipes) == GameConfig.reward_weight_owned, "result upgrade: owned weight applies")
	state.levels[&"blade_tempest"] = recipe.result.get_max_level()
	var never := true
	for s in SEED_RUNS:
		never = never and not _has_id(RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(s, 0), 3, recipes), &"blade_tempest")
	assert_true(never, "result upgrade: a maxed result is not offered")

func _ingredients_gone(state: RunSkillState, recipes: Array[MergeRecipe], label: String) -> void:
	var catalog := _real_catalog()
	var recipe := recipes[0]
	assert_true(RewardOfferGenerator.get_weight(state, WHIRLWIND, recipes) == 0, "%s: whirlwind has weight 0" % label)
	assert_true(RewardOfferGenerator.get_weight(state, SWORD_WAVE, recipes) == 0, "%s: sword_wave has weight 0" % label)
	var clean := true
	for s in SEED_RUNS:
		var cards := RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(s, 0), 3, recipes)
		clean = clean and not _has_id(cards, &"whirlwind") and not _has_id(cards, &"sword_wave") and _count_kind(cards, &"MERGE") == 0
		for c in cards:
			clean = clean and not c["hints"].has(recipe)
	assert_true(clean, "%s: no ingredient card, merge card or hint on %d seeds" % [label, SEED_RUNS])

func test_ingredients_gone_after_merge() -> void:
	var recipe := _pool().recipes[0]
	var recipes := _recipes_of([recipe])
	var state := _merge_ready_state()
	state.merge(recipe)
	_ingredients_gone(state, recipes, "ingredients gone")
	var restored := RunSkillState.new()
	restored.from_dict(state.to_dict())
	_ingredients_gone(restored, recipes, "ingredients gone after reload")

func test_hint_invalid_recipe() -> void:
	var x := _make_skill(&"ix", SkillData.Kind.ACTIVE)
	var y := _make_skill(&"iy", SkillData.Kind.ACTIVE)
	var good := _make_recipe(x, y, _make_skill(&"ip", SkillData.Kind.ACTIVE))
	var no_result := MergeRecipe.new()
	no_result.ingredient_a = x
	no_result.ingredient_b = y
	var no_ingredient := MergeRecipe.new()
	no_ingredient.ingredient_a = x
	no_ingredient.result = _make_skill(&"iq", SkillData.Kind.ACTIVE)
	var state := RunSkillState.new()
	state.levels[&"ix"] = 1
	var hints := RewardOfferGenerator.hints_for(state, x, _recipes_of([no_result, no_ingredient, good]))
	assert_true(hints == _recipes_of([good]), "hints: invalid recipes are skipped, the valid one stays")

func test_hint_rules() -> void:
	var recipe := _pool().recipes[0]
	var recipes := _recipes_of([recipe])
	var state := RunSkillState.new()
	assert_true(RewardOfferGenerator.hints_for(state, WHIRLWIND, recipes).is_empty(), "hints: none for whirlwind with an empty state")
	assert_true(RewardOfferGenerator.hints_for(state, SWORD_WAVE, recipes).is_empty(), "hints: none for sword_wave with an empty state")
	state.take(WHIRLWIND)
	assert_true(RewardOfferGenerator.hints_for(state, WHIRLWIND, recipes) == recipes, "hints: whirlwind owned hints the recipe on its own card")
	assert_true(RewardOfferGenerator.hints_for(state, SWORD_WAVE, recipes) == recipes, "hints: whirlwind owned hints the recipe on the sword_wave card")
	assert_true(RewardOfferGenerator.hints_for(state, FIREBOMB, recipes).is_empty(), "hints: an unrelated skill gets none")
	var late := RunSkillState.new()
	late.active[0] = &"whirlwind"
	late.levels[&"whirlwind"] = 3
	late.active[1] = &"sword_wave"
	late.levels[&"sword_wave"] = 1
	assert_true(RewardOfferGenerator.hints_for(late, SWORD_WAVE, recipes) == recipes, "hints: sword_wave at level 1 still hints")
	late.levels[&"blade_tempest"] = 1
	assert_true(RewardOfferGenerator.hints_for(late, SWORD_WAVE, recipes).is_empty() and RewardOfferGenerator.hints_for(late, WHIRLWIND, recipes).is_empty(), "hints: an owned result removes the hints")

	var x := _make_skill(&"hx", SkillData.Kind.ACTIVE)
	var y := _make_skill(&"hy", SkillData.Kind.ACTIVE)
	var z := _make_skill(&"hz", SkillData.Kind.ACTIVE)
	var r1 := _make_recipe(x, y, _make_skill(&"hp", SkillData.Kind.ACTIVE))
	var r2 := _make_recipe(x, z, _make_skill(&"hq", SkillData.Kind.ACTIVE))
	var both := _recipes_of([r1, r2])
	var only_z := RunSkillState.new()
	only_z.levels[&"hz"] = 1
	assert_true(RewardOfferGenerator.hints_for(only_z, x, both) == _recipes_of([r2]), "hints: only the recipe with an owned ingredient shows")
	var y_and_z := RunSkillState.new()
	y_and_z.levels[&"hy"] = 1
	y_and_z.levels[&"hz"] = 1
	assert_true(RewardOfferGenerator.hints_for(y_and_z, x, both) == both, "hints: two recipes keep the list order")
	assert_true(RewardOfferGenerator.hints_for(y_and_z, x, _recipes_of([r2, r1])) == _recipes_of([r2, r1]), "hints: a reversed list reverses the hints")

	var offered_ok := true
	var ready := RunSkillState.new()
	ready.take(WHIRLWIND)
	for s in 20:
		for c in RewardOfferGenerator.generate(ready, _real_catalog(), RewardOfferGenerator.make_rng(s, 0), 3, recipes):
			offered_ok = offered_ok and c["hints"] == RewardOfferGenerator.hints_for(ready, c["data"], recipes)
	assert_true(offered_ok, "hints: generated cards carry hints_for of their skill")

func test_has_offer_only_merge() -> void:
	var recipe := _pool().recipes[0]
	var recipes := _recipes_of([recipe])
	var catalog: Array[SkillData] = [WHIRLWIND, SWORD_WAVE]
	var state := _merge_ready_state()
	assert_true(not RewardOfferGenerator.has_offer(state, catalog), "has_offer merge: maxed ingredients alone offer nothing")
	assert_true(RewardOfferGenerator.has_offer(state, catalog, recipes), "has_offer merge: the recipe makes an offer")
	var cards := RewardOfferGenerator.generate(state, catalog, RewardOfferGenerator.make_rng(1, 0), 3, recipes)
	assert_true(cards.size() == 1 and cards[0]["kind"] == &"MERGE", "has_offer merge: generate gives exactly the merge card")

func test_merge_pick_refused() -> void:
	var service := _make_service()
	service.state.active[0] = &"whirlwind"
	service.state.active[1] = &"sword_wave"
	service.state.levels[&"whirlwind"] = WHIRLWIND.get_max_level()
	service.state.levels[&"sword_wave"] = SWORD_WAVE.get_max_level()
	var offer := service.offer_next()
	assert_true(not offer.is_empty() and offer[0]["kind"] == &"MERGE", "merge refused: the offer holds the merge card")
	var picked: Array = []
	var on_picked := func(card_id: StringName, slot_kind: StringName, new_level: int) -> void:
		picked.append([card_id, slot_kind, new_level])
	EventBus.reward_picked.connect(on_picked)
	service.state.levels[&"whirlwind"] = 2
	assert_true(not service.pick(&"blade_tempest", &"MERGE", 1), "merge refused: pick returns false once an ingredient is no longer maxed")
	assert_true(picked.is_empty() and service.state.picks_used == 0, "merge refused: no reward_picked and picks_used unchanged")
	assert_true(not service.get_current_offer().is_empty(), "merge refused: the offer stays open")
	EventBus.reward_picked.disconnect(on_picked)
	service.free()

func test_tc10_offer_next_emits() -> void:
	var service := _make_service()
	var emitted: Array = []
	var on_offered := func(cards: Array, rerolls_left: int) -> void:
		emitted.append({"cards": cards, "rerolls_left": rerolls_left})
	EventBus.reward_offered.connect(on_offered)

	var first := service.offer_next()
	assert_true(emitted.size() == 1, "TC10: first offer_next emits reward_offered once (%d)" % emitted.size())
	var second := service.offer_next()
	assert_true(emitted.size() == 2, "TC10: second offer_next emits reward_offered once more (%d)" % emitted.size())
	EventBus.reward_offered.disconnect(on_offered)

	var expected := RewardOfferGenerator.generate(RunSkillState.new(), service.get_catalog(), RewardOfferGenerator.make_rng(0, 0), service.pool.cards_per_pick)
	assert_true(emitted.size() == 2 and emitted[0]["rerolls_left"] == 0 and emitted[1]["rerolls_left"] == 0, "TC10: rerolls_left is 0")
	assert_true(first.size() <= service.pool.cards_per_pick and not first.is_empty(), "TC10: card count is within cards_per_pick (%d)" % first.size())
	assert_true(emitted.size() == 2 and emitted[0]["cards"] == first and emitted[1]["cards"] == second, "TC10: emitted cards equal the returned cards")
	assert_true(_ids(first) == _ids(second), "TC10: two offers before a pick have the same ids")
	assert_true(_ids(first) == _ids(expected), "TC10: offer matches generate with make_rng(0, 0)")
	assert_true(_ids(service.get_current_offer()) == _ids(second), "TC10: get_current_offer returns the same cards")
	assert_true(service.has_offer(), "TC10: has_offer is true")
	service.free()

func test_tc11_skip_and_pick() -> void:
	var xp := XpTracker.new()
	add_child(xp)
	xp.pending_picks = 2
	var service := _make_service()
	var picked: Array = []
	var on_picked := func(card_id: StringName, slot_kind: StringName, new_level: int) -> void:
		picked.append([card_id, slot_kind, new_level])
	EventBus.reward_picked.connect(on_picked)

	assert_true(not service.skip(), "TC11: skip before any offer_next returns false")
	assert_true(picked.is_empty(), "TC11: skip before any offer emits nothing")

	service.offer_next()
	assert_true(service.skip(), "TC11: first skip returns true")
	assert_true(picked.size() == 1 and picked[0] == [&"", &"SKIP", 0], "TC11: skip emits reward_picked(&\"\", &\"SKIP\", 0): %s" % [picked])
	assert_true(service.state.picks_used == 1, "TC11: picks_used is 1 after a skip (%d)" % service.state.picks_used)
	assert_true(service.get_current_offer().is_empty(), "TC11: skip closes the offer")
	assert_true(not service.skip(), "TC11: second skip returns false")
	assert_true(picked.size() == 1, "TC11: second skip emits nothing")
	assert_true(xp.pending_picks == 1, "TC11: XpTracker pending_picks went 2 -> 1 (%d)" % xp.pending_picks)

	var next_offer := service.offer_next()
	var expected := RewardOfferGenerator.generate(RunSkillState.new(), service.get_catalog(), RewardOfferGenerator.make_rng(0, 1), service.pool.cards_per_pick)
	assert_true(_ids(next_offer) == _ids(expected), "TC11: next offer uses make_rng(seed, picks_used 1)")

	var card := next_offer[0]
	assert_true(service.pick(card["id"], card["kind"], card["next_level"]), "TC11: pick of a card in the offer returns true")
	EventBus.reward_picked.disconnect(on_picked)
	assert_true(service.state.picks_used == 2, "TC11: a picked card adds to picks_used (%d)" % service.state.picks_used)
	assert_true(not service.skip(), "TC11: skip after a picked card returns false")
	assert_true(service.get_current_offer().is_empty(), "TC11: a picked card closes the offer")
	# A pick writes the card to the run state.
	assert_true(service.state.get_level(card["id"]) == 1, "TC11: a picked card is written to the run state at level 1 (%d)" % service.state.get_level(card["id"]))

	service.free()
	# XpTracker defers its first xp_changed, so let that call run before freeing it.
	await get_tree().process_frame
	xp.free()

func test_tc12_heal_station_flag_flow() -> void:
	var flag := RewardService.HEAL_STATION_FLAG

	# Before the flag: 20 offers, none holds heal_station.
	var before := _make_service()
	var seen_before := false
	for i in 20:
		if _has_id(before.offer_next(), HEAL_STATION.id):
			seen_before = true
		before.skip()
	before.free()
	assert_true(not seen_before, "TC12: no offer holds heal_station before the flag")

	var service := _make_service()
	EventBus.tower_built.emit(&"G1", &"arrow")
	assert_true(not service.state.has_flag(flag), "TC12: building an arrow tower does not set the flag")
	EventBus.tower_built.emit(&"G1", &"heal_station")
	assert_true(service.state.flags.get(flag, false), "TC12: building heal_station sets the flag")
	EventBus.tower_sold.emit(&"G1")
	assert_true(service.state.has_flag(flag), "TC12: selling the tower keeps the flag")
	EventBus.tower_destroyed.emit(&"G1")
	assert_true(service.state.has_flag(flag), "TC12: a destroyed tower keeps the flag")

	var seen_after := false
	for i in 20:
		if _has_id(service.offer_next(), HEAL_STATION.id):
			seen_after = true
		service.skip()
	assert_true(seen_after, "TC12: heal_station shows up in an offer once the flag is on")

	service.offer_next()
	assert_true(service.state.picks_used > 0, "TC12: picks_used is above 0 before run_started")
	EventBus.run_started.emit()
	assert_true(not service.state.has_flag(flag), "TC12: run_started clears the flag")
	assert_true(service.state.picks_used == 0, "TC12: run_started resets picks_used")
	assert_true(service.state.levels.is_empty(), "TC12: run_started clears levels")
	assert_true(not service.skip(), "TC12: run_started closes the open offer")
	service.free()

func test_tc15_request_signals_flow() -> void:
	var service := _make_service()
	var offered: Array = []
	var picked: Array = []
	var on_offered := func(cards: Array, rerolls_left: int) -> void:
		offered.append({"ids": _ids_any(cards), "rerolls_left": rerolls_left})
	var on_picked := func(card_id: StringName, slot_kind: StringName, new_level: int) -> void:
		picked.append([card_id, slot_kind, new_level])
	EventBus.reward_offered.connect(on_offered)
	EventBus.reward_picked.connect(on_picked)
	var per_pick := service.pool.cards_per_pick

	EventBus.reward_offer_requested.emit()
	var expected_first := _ids(RewardOfferGenerator.generate(RunSkillState.new(), service.get_catalog(), RewardOfferGenerator.make_rng(0, 0), per_pick))
	assert_true(offered.size() == 1, "TC15: first reward_offer_requested emits reward_offered once (%d)" % offered.size())
	assert_true(offered.size() == 1 and offered[0]["rerolls_left"] == 0, "TC15: rerolls_left is 0")
	assert_true(offered.size() == 1 and offered[0]["ids"] == expected_first and not expected_first.is_empty(), "TC15: first offer matches generate with make_rng(0, 0)")
	var card := service.get_current_offer()[0]

	EventBus.reward_offer_requested.emit()
	assert_true(offered.size() == 2 and offered[1]["ids"] == expected_first, "TC15: a second request re-emits the same offer in the same order")
	assert_true(service.state.picks_used == 0 and picked.is_empty(), "TC15: a second request neither counts a pick nor emits reward_picked")

	EventBus.reward_pick_requested.emit(card["id"], card["kind"], card["next_level"])
	assert_true(picked.size() == 1 and picked[0] == [card["id"], card["kind"], card["next_level"]], "TC15: pick request emits reward_picked with the card values: %s" % [picked])
	assert_true(service.state.picks_used == 1, "TC15: picks_used is 1 after the pick request (%d)" % service.state.picks_used)
	assert_true(service.get_current_offer().is_empty(), "TC15: the pick request closes the offer")

	EventBus.reward_offer_requested.emit()
	var expected_next := _ids(RewardOfferGenerator.generate(RunSkillState.new(), service.get_catalog(), RewardOfferGenerator.make_rng(0, 1), per_pick))
	assert_true(offered.size() == 3 and offered[2]["ids"] == expected_next, "TC15: the next request builds a new offer with make_rng(0, 1)")

	EventBus.reward_skip_requested.emit()
	assert_true(picked.size() == 2 and picked[1] == [&"", &"SKIP", 0], "TC15: skip request emits reward_picked(&\"\", &\"SKIP\", 0): %s" % [picked])
	assert_true(service.state.picks_used == 2, "TC15: picks_used is 2 after the skip request (%d)" % service.state.picks_used)
	assert_true(service.get_current_offer().is_empty(), "TC15: the skip request closes the offer")

	EventBus.reward_offered.disconnect(on_offered)
	EventBus.reward_picked.disconnect(on_picked)
	service.free()

func test_tc16_listeners_see_new_state() -> void:
	var service := _make_service()
	var seen_a: Array = []
	var seen_b: Array = []
	var on_picked_a := func(_card_id: StringName, _slot_kind: StringName, _new_level: int) -> void:
		seen_a.append([service.state.picks_used, service.get_current_offer().size()])
	var on_picked_b := func(_card_id: StringName, _slot_kind: StringName, _new_level: int) -> void:
		seen_b.append([service.state.picks_used, service.get_current_offer().size()])
	EventBus.reward_picked.connect(on_picked_a)
	EventBus.reward_picked.connect(on_picked_b)

	# Round 1: pick through the request signal.
	var card := service.offer_next()[0]
	EventBus.reward_pick_requested.emit(card["id"], card["kind"], card["next_level"])
	assert_true(seen_a == [[1, 0]], "TC16: listener A sees picks_used 1 and an empty offer after a pick request: %s" % [seen_a])
	assert_true(seen_b == [[1, 0]], "TC16: listener B connected later sees the same values: %s" % [seen_b])

	# Round 2: skip through the request signal.
	service.offer_next()
	EventBus.reward_skip_requested.emit()
	assert_true(seen_a == [[1, 0], [2, 0]], "TC16: listener A sees picks_used 2 after a skip request: %s" % [seen_a])
	assert_true(seen_b == [[1, 0], [2, 0]], "TC16: listener B sees picks_used 2 after a skip request: %s" % [seen_b])

	# Round 3: direct call.
	card = service.offer_next()[0]
	assert_true(service.pick(card["id"], card["kind"], card["next_level"]), "TC16: direct pick returns true")
	assert_true(seen_a == [[1, 0], [2, 0], [3, 0]], "TC16: listener A sees picks_used 3 after a direct pick: %s" % [seen_a])
	assert_true(seen_b == [[1, 0], [2, 0], [3, 0]], "TC16: listener B sees picks_used 3 after a direct pick: %s" % [seen_b])

	EventBus.reward_picked.disconnect(on_picked_a)
	EventBus.reward_picked.disconnect(on_picked_b)
	service.free()

func test_tc17_unknown_id_ignored() -> void:
	var service := _make_service()
	var picked: Array = []
	var on_picked := func(card_id: StringName, slot_kind: StringName, new_level: int) -> void:
		picked.append([card_id, slot_kind, new_level])
	EventBus.reward_picked.connect(on_picked)

	var offer := service.offer_next()
	var offer_ids := _ids(offer)
	EventBus.reward_pick_requested.emit(&"missing_id", &"ACTIVE", 1)
	assert_true(picked.is_empty(), "TC17: a pick request with an unknown id emits nothing")
	assert_true(not service.pick(&"missing_id", &"ACTIVE", 1), "TC17: pick with an unknown id returns false")
	assert_true(not service.pick(&"", &"SKIP", 0), "TC17: pick with an empty id returns false")
	assert_true(picked.is_empty(), "TC17: rejected picks emit nothing")
	assert_true(service.state.picks_used == 0, "TC17: picks_used stays 0 after rejected picks (%d)" % service.state.picks_used)
	assert_true(_ids(service.get_current_offer()) == offer_ids and not offer_ids.is_empty(), "TC17: the open offer is unchanged")
	assert_true(service.has_offer(), "TC17: has_offer is still true")

	var card := offer[0]
	assert_true(service.pick(card["id"], card["kind"], card["next_level"]), "TC17: a valid card is still accepted afterwards")
	assert_true(picked.size() == 1 and service.state.picks_used == 1, "TC17: the valid pick emits once and counts once (%d, %d)" % [picked.size(), service.state.picks_used])
	assert_true(service.get_current_offer().is_empty(), "TC17: the valid pick closes the offer")

	EventBus.reward_picked.disconnect(on_picked)
	service.free()

func test_tc18_no_open_offer_ignored() -> void:
	var xp := XpTracker.new()
	add_child(xp)
	xp.pending_picks = 2
	var service := _make_service()
	var picked: Array = []
	var on_picked := func(card_id: StringName, slot_kind: StringName, new_level: int) -> void:
		picked.append([card_id, slot_kind, new_level])
	EventBus.reward_picked.connect(on_picked)

	# No offer was ever opened.
	EventBus.reward_pick_requested.emit(&"whirlwind", &"ACTIVE", 1)
	EventBus.reward_skip_requested.emit()
	assert_true(not service.pick(&"whirlwind", &"ACTIVE", 1), "TC18: pick before any offer returns false")
	assert_true(not service.skip(), "TC18: skip before any offer returns false")
	assert_true(picked.is_empty(), "TC18: nothing is emitted before any offer")
	assert_true(service.state.picks_used == 0, "TC18: picks_used stays 0 before any offer (%d)" % service.state.picks_used)
	assert_true(xp.pending_picks == 2, "TC18: pending_picks is untouched before any offer (%d)" % xp.pending_picks)

	# One valid skip, then requests against the closed offer.
	var closed_id: StringName = service.offer_next()[0]["id"]
	EventBus.reward_skip_requested.emit()
	assert_true(picked.size() == 1 and service.state.picks_used == 1, "TC18: the one valid skip emits once and counts once (%d, %d)" % [picked.size(), service.state.picks_used])
	assert_true(xp.pending_picks == 1, "TC18: pending_picks went 2 -> 1 after the valid skip (%d)" % xp.pending_picks)
	EventBus.reward_skip_requested.emit()
	EventBus.reward_pick_requested.emit(closed_id, &"ACTIVE", 1)
	assert_true(not service.skip() and not service.pick(closed_id, &"ACTIVE", 1), "TC18: skip and pick on the closed offer return false")
	assert_true(picked.size() == 1, "TC18: requests on the closed offer emit nothing")
	assert_true(service.state.picks_used == 1, "TC18: picks_used stays 1 after the closed offer is hit again (%d)" % service.state.picks_used)
	assert_true(xp.pending_picks == 1, "TC18: pending_picks stays 1 after the closed offer is hit again (%d)" % xp.pending_picks)

	# run_started closes an open offer.
	service.offer_next()
	EventBus.run_started.emit()
	assert_true(service.get_current_offer().is_empty(), "TC18: run_started closes the open offer")
	assert_true(service.state.picks_used == 0, "TC18: run_started resets picks_used (%d)" % service.state.picks_used)
	EventBus.reward_skip_requested.emit()
	assert_true(picked.size() == 1 and service.state.picks_used == 0, "TC18: skip request after run_started emits nothing and counts nothing (%d, %d)" % [picked.size(), service.state.picks_used])

	EventBus.reward_picked.disconnect(on_picked)
	service.free()
	# XpTracker defers its first xp_changed, so let that call run before freeing it.
	await get_tree().process_frame
	xp.free()

func _make_service_with(skills: Array[SkillData]) -> RewardService:
	var service := RewardService.new()
	var pool := RewardPool.new()
	pool.skills = skills
	service.pool = pool
	add_child(service)
	return service

func _card_by_id(cards: Array[Dictionary], id: StringName) -> Dictionary:
	for c in cards:
		if c["id"] == id:
			return c
	return {}

func test_pick_writes_run_state() -> void:
	var service := _make_service_with([WHIRLWIND, SHARPNESS, VITALITY])
	var first := service.offer_next()
	var card := _card_by_id(first, &"whirlwind")
	assert_true(not card.is_empty(), "pick state: whirlwind is in the first offer")
	assert_true(service.pick(&"whirlwind", &"ACTIVE", 1), "pick state: pick returns true")
	assert_true(service.state.get_level(&"whirlwind") == 1, "pick state: whirlwind level is 1 after the pick (%d)" % service.state.get_level(&"whirlwind"))
	assert_true(service.state.active.has(&"whirlwind"), "pick state: whirlwind sits in an active slot")
	assert_true(service.state.picks_used == 1, "pick state: picks_used is 1")

	var next_offer := service.offer_next()
	var owned := _card_by_id(next_offer, &"whirlwind")
	assert_true(not owned.is_empty() and owned["level"] == 1 and owned["next_level"] == 2 and owned["kind"] == &"ACTIVE" and not owned["is_new"], "pick state: next offer shows whirlwind as owned level 1 -> 2: %s" % [owned])
	assert_true(RewardOfferGenerator.get_weight(service.state, WHIRLWIND) == GameConfig.reward_weight_owned, "pick state: owned weight applies to the picked skill")

	# A pool with one skill: it keeps coming back until max, then the pool is empty.
	var single := _make_service_with([WHIRLWIND])
	var max_level := WHIRLWIND.get_max_level()
	for i in max_level:
		var offer := single.offer_next()
		assert_true(_ids(offer) == [&"whirlwind"], "pick state: round %d still offers whirlwind" % (i + 1))
		single.pick(&"whirlwind", &"", 0)
	assert_true(single.state.get_level(&"whirlwind") == max_level, "pick state: level reaches max (%d)" % single.state.get_level(&"whirlwind"))
	assert_true(single.offer_next().is_empty() and not single.has_offer(), "pick state: a maxed skill is not offered again")
	single.free()
	service.free()

func test_picked_signal_ignores_ui_values() -> void:
	var service := _make_service_with([WHIRLWIND, SHARPNESS, VITALITY])
	var picked: Array = []
	var on_picked := func(card_id: StringName, slot_kind: StringName, new_level: int) -> void:
		picked.append([card_id, slot_kind, new_level])
	EventBus.reward_picked.connect(on_picked)

	service.offer_next()
	EventBus.reward_pick_requested.emit(&"whirlwind", &"PASSIVE", 0)
	assert_true(picked == [[&"whirlwind", &"ACTIVE", 1]], "ui values: wrong kind and level 0 are replaced by the card's: %s" % [picked])

	service.offer_next()
	EventBus.reward_pick_requested.emit(&"whirlwind", &"STAT", 99)
	assert_true(picked.size() == 2 and picked[1] == [&"whirlwind", &"ACTIVE", 2], "ui values: second pick reports level 2 from the state: %s" % [picked])

	service.offer_next()
	EventBus.reward_pick_requested.emit(&"vitality", &"", -5)
	assert_true(picked.size() == 3 and picked[2] == [&"vitality", &"STAT", 1], "ui values: a stat card reports STAT level 1: %s" % [picked])

	EventBus.reward_picked.disconnect(on_picked)
	service.free()

func test_empty_pool_request_emits_empty_offer() -> void:
	var service := _make_service_with([])
	var offered: Array = []
	var picked: Array = []
	var on_offered := func(cards: Array, rerolls_left: int) -> void:
		offered.append([cards.size(), rerolls_left])
	var on_picked := func(card_id: StringName, slot_kind: StringName, new_level: int) -> void:
		picked.append([card_id, slot_kind, new_level])
	EventBus.reward_offered.connect(on_offered)
	EventBus.reward_picked.connect(on_picked)

	EventBus.reward_offer_requested.emit()
	assert_true(offered == [[0, 0]], "empty pool: the request emits reward_offered([], 0) once: %s" % [offered])
	assert_true(picked == [[&"", &"SKIP", 0]], "empty pool: the request emits reward_picked skip once: %s" % [picked])
	assert_true(service.state.picks_used == 1, "empty pool: the request counts as one skip (%d)" % service.state.picks_used)
	assert_true(service.get_current_offer().is_empty(), "empty pool: no offer is opened")
	assert_true(not service.skip(), "empty pool: skip() still returns false without an open offer")

	EventBus.reward_offer_requested.emit()
	assert_true(offered.size() == 2 and picked.size() == 2 and service.state.picks_used == 2, "empty pool: each request is answered once and skipped once")

	service.offer_next()
	assert_true(offered.size() == 2 and picked.size() == 2, "empty pool: offer_next called directly stays silent (%d)" % offered.size())

	EventBus.reward_offered.disconnect(on_offered)
	EventBus.reward_picked.disconnect(on_picked)
	service.free()

## Real XpTracker with 3 pending picks and an empty pool: a listener standing in for the screen asks again
## after every pick until the tracker has nothing pending.
func test_empty_pool_drains_pending_picks() -> void:
	var service := _make_service_with([])
	var tracker := XpTracker.new()
	add_child(tracker)
	tracker.pending_picks = 3
	var skips := [0]
	var requests := [0]
	var max_requests := 10
	var ask_next := func() -> void:
		if tracker.pending_picks > 0 and requests[0] < max_requests:
			requests[0] += 1
			EventBus.reward_offer_requested.emit()
	var on_picked := func(_card_id: StringName, slot_kind: StringName, _new_level: int) -> void:
		if slot_kind == &"SKIP":
			skips[0] += 1
		ask_next.call_deferred()
	EventBus.reward_picked.connect(on_picked)

	requests[0] += 1
	EventBus.reward_offer_requested.emit()
	for i in 20:
		await get_tree().process_frame

	assert_true(tracker.pending_picks == 0, "empty pool drain: pending_picks reaches 0 (%d)" % tracker.pending_picks)
	assert_true(skips[0] == 3, "empty pool drain: three skips are reported (%d)" % skips[0])
	assert_true(requests[0] == 3, "empty pool drain: no request beyond the pending picks (%d)" % requests[0])

	EventBus.reward_picked.disconnect(on_picked)
	tracker.free()
	service.free()

