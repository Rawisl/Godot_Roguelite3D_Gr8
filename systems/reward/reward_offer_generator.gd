class_name RewardOfferGenerator
extends RefCounted
## Builds one REWARD_PICK offer: up to count different cards drawn by weight without replacement.
## When a merge recipe is ready, the offer opens with its merge card, then the ordinary cards follow.
## Pure: reads the state and catalog, changes nothing.

const MERGE_KIND := &"MERGE"

static func make_rng(run_seed: int, picks_used: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "reward", picks_used])
	return rng

## 0 when the card cannot be offered now. A merge result is never offered as a new card, and the
## ingredients of a recipe whose result is owned are gone for the rest of the run.
## towers is the build state for the tower cards: tower type -> levels of the towers standing now.
static func get_weight(state: RunSkillState, data: SkillData, recipes: Array[MergeRecipe] = [], towers: Dictionary = {}) -> int:
	if data == null:
		return 0
	if not _tower_card_allowed(data, towers):
		return 0
	if data.requires_flag != &"" and not state.has_flag(data.requires_flag):
		return 0
	if state.is_merged_away(data.id, recipes):
		return 0
	if state.get_level(data.id) == 0 and _is_merge_result(data, recipes):
		return 0
	if not state.can_take(data):
		return 0
	if not data.is_slotted():
		return GameConfig.reward_weight_stat
	if state.get_level(data.id) > 0:
		return GameConfig.reward_weight_owned
	return GameConfig.reward_weight_new

## A tower card needs a standing tower of its type; an upgrade card also one below the top level.
static func _tower_card_allowed(data: SkillData, towers: Dictionary) -> bool:
	if data.tower_type == &"":
		return true
	var levels: Array = towers.get(data.tower_type, [])
	if levels.is_empty():
		return false
	if data.tower_upgrade:
		for level in levels:
			if int(level) < GameConfig.tower_max_level:
				return true
		return false
	return true

static func has_offer(state: RunSkillState, catalog: Array[SkillData], recipes: Array[MergeRecipe] = [], towers: Dictionary = {}) -> bool:
	if not _eligible_recipes(state, recipes).is_empty():
		return true
	for data in _candidates_source(catalog, recipes):
		if get_weight(state, data, recipes, towers) > 0:
			return true
	return false

## The merge card goes first and takes one of the count places. With several ready recipes one is drawn
## from rng; with one, rng is not touched, so the ordinary cards keep the stream they had without recipes.
static func generate(state: RunSkillState, catalog: Array[SkillData], rng: RandomNumberGenerator, count: int, recipes: Array[MergeRecipe] = [], towers: Dictionary = {}) -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	if count <= 0:
		return cards
	var eligible := _eligible_recipes(state, recipes)
	if not eligible.is_empty():
		var index := 0 if eligible.size() == 1 else rng.randi_range(0, eligible.size() - 1)
		cards.append(make_merge_card(eligible[index]))
	var candidates: Array[SkillData] = []
	var seen: Dictionary[StringName, bool] = {}
	for data in _candidates_source(catalog, recipes):
		if data == null or seen.has(data.id):
			continue
		seen[data.id] = true
		if get_weight(state, data, recipes, towers) > 0:
			candidates.append(data)
	while cards.size() < count and not candidates.is_empty():
		var total := 0.0
		for data in candidates:
			total += get_weight(state, data, recipes, towers)
		var r := rng.randf() * total
		var chosen := candidates.size() - 1
		var running := 0.0
		for i in candidates.size():
			running += get_weight(state, candidates[i], recipes, towers)
			if running > r:
				chosen = i
				break
		cards.append(make_card(state, candidates[chosen], recipes))
		candidates.remove_at(chosen)
	return cards

## Card shared by the UI and reward_picked: next_level is the new_level that reward_picked carries.
## hints lists the recipes worth showing on this card (see hints_for).
static func make_card(state: RunSkillState, data: SkillData, recipes: Array[MergeRecipe] = []) -> Dictionary:
	var level := state.get_level(data.id)
	return {
		"id": data.id,
		"kind": StringName(SkillData.Kind.keys()[data.kind]),
		"level": level,
		"next_level": level + 1,
		"is_new": level == 0,
		"data": data,
		"hints": hints_for(state, data, recipes),
	}

## Card for a ready recipe: kind is MERGE, the skill is the recipe result and it lands at level 1.
static func make_merge_card(recipe: MergeRecipe) -> Dictionary:
	return {
		"id": recipe.result.id,
		"kind": MERGE_KIND,
		"slot_kind": StringName(SkillData.Kind.keys()[recipe.result.kind]),
		"level": 0,
		"next_level": 1,
		"is_new": true,
		"data": recipe.result,
		"recipe": recipe,
		"hints": [],
	}

## Recipes (in list order) that data is an ingredient of, when at least one ingredient is owned
## and the result is not.
static func hints_for(state: RunSkillState, data: SkillData, recipes: Array[MergeRecipe]) -> Array[MergeRecipe]:
	var out: Array[MergeRecipe] = []
	for recipe in recipes:
		if recipe == null or not recipe.validate().is_empty() or not recipe.has_ingredient(data.id):
			continue
		if state.get_level(recipe.result.id) > 0:
			continue
		if state.get_level(recipe.ingredient_a.id) > 0 or state.get_level(recipe.ingredient_b.id) > 0:
			out.append(recipe)
	return out

static func _eligible_recipes(state: RunSkillState, recipes: Array[MergeRecipe]) -> Array[MergeRecipe]:
	var out: Array[MergeRecipe] = []
	for recipe in recipes:
		if state.can_merge(recipe):
			out.append(recipe)
	return out

static func _is_merge_result(data: SkillData, recipes: Array[MergeRecipe]) -> bool:
	for recipe in recipes:
		if recipe != null and recipe.result != null and recipe.result.id == data.id:
			return true
	return false

## The catalog, then the recipe results (an owned result still levels up like a normal card).
static func _candidates_source(catalog: Array[SkillData], recipes: Array[MergeRecipe]) -> Array[SkillData]:
	var out: Array[SkillData] = catalog.duplicate()
	for recipe in recipes:
		if recipe != null and recipe.result != null:
			out.append(recipe.result)
	return out
