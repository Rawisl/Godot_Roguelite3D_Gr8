class_name RewardOfferGenerator
extends RefCounted
## Builds the three reward cards that always sit on the HUD: two different active cards, then one
## passive card. Each active card rolls a rarity tier from the commander level first, then a card
## type (level up or new) by weight, then a card of that type at random. The passive card rolls
## its rarity tier from the commander level the same way, then is drawn evenly from the passive,
## stat and tower cards of that tier that can be taken now (each of them has one fixed tier). A slot one side cannot fill (every passive, stat and tower card maxed, or no active card
## left) takes a card of the other side, so the offer keeps all its cards while any can be drawn.
## Pure: reads the state and catalog, changes nothing.

const TYPE_LEVEL_UP := &"LEVEL_UP"
const TYPE_NEW := &"NEW"

## Seeded by the run, the picks and the rerolls, so a reload rebuilds the same cards.
static func make_rng(run_seed: int, picks_used: int, rerolls_used: int = 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "reward", picks_used, rerolls_used])
	return rng

## False when the card cannot be offered now: maxed, gated by a run flag, or a tower card without a
## standing tower of its type. towers is tower type -> levels of the towers standing now.
static func can_offer(state: RunSkillState, data: SkillData, towers: Dictionary = {}) -> bool:
	if data == null or state.is_maxed(data):
		return false
	if not _tower_card_allowed(data, towers):
		return false
	return data.requires_flag == &"" or state.has_flag(data.requires_flag)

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

## The cards of one offer, active cards first. level is the commander level. The first pick of a
## run is free, so its cards cost 0.
static func generate(state: RunSkillState, catalog: Array[SkillData], rng: RandomNumberGenerator,
		level: int, config: RewardConfig, towers: Dictionary = {}) -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	if config == null:
		return cards
	var taken: Dictionary = {}
	for i in config.active_cards:
		var card := _draw_active(state, catalog, rng, level, config, taken)
		if card.is_empty():
			break
		taken[card["id"]] = true
		cards.append(card)
	for i in config.passive_cards:
		var card := _draw_passive(state, catalog, rng, level, config, towers, taken)
		if card.is_empty():
			break
		taken[card["id"]] = true
		cards.append(card)
	var total := config.active_cards + config.passive_cards
	while cards.size() < total:
		var card := _draw_active(state, catalog, rng, level, config, taken)
		if card.is_empty():
			card = _draw_passive(state, catalog, rng, level, config, towers, taken)
		if card.is_empty():
			break
		taken[card["id"]] = true
		cards.append(card)
	return cards

## Rarity first: a tier from the odds of the level. A tier without any candidate falls one tier at
## a time; when C is empty too, the lowest tier that has a candidate is used.
static func _draw_active(state: RunSkillState, catalog: Array[SkillData], rng: RandomNumberGenerator,
		level: int, config: RewardConfig, taken: Dictionary) -> Dictionary:
	var rolled := config.roll_tier(level, rng)
	var tier := -1
	for t in range(rolled, -1, -1):
		if _has_active_candidate(state, catalog, config, t, taken):
			tier = t
			break
	if tier < 0:
		for t in range(rolled + 1, RewardConfig.Tier.size()):
			if _has_active_candidate(state, catalog, config, t, taken):
				tier = t
				break
	if tier < 0:
		return {}
	var up := _level_up_candidates(state, catalog, config, tier, taken)
	var fresh := _new_candidates(state, catalog, config, tier, taken)
	var weights := _type_weights(state, config)
	var w_up: float = weights[TYPE_LEVEL_UP] if not up.is_empty() else 0.0
	var w_new: float = weights[TYPE_NEW] if not fresh.is_empty() else 0.0
	var pick_up := not up.is_empty()
	if w_up + w_new > 0.0:
		pick_up = rng.randf() * (w_up + w_new) < w_up
	var source := up if pick_up else fresh
	var data: SkillData = source[rng.randi_range(0, source.size() - 1)]
	return make_card(state, data, tier, config)

## Level up 5, new 3 while an active skill is held; no active skill yet gives only new skills; all
## three slots at their top level give new skills a weight of 10.
static func _type_weights(state: RunSkillState, config: RewardConfig) -> Dictionary:
	var held := 0
	var maxed := 0
	for id in state.active:
		if id == &"":
			continue
		held += 1
		if state.get_level(id) >= GameConfig.skill_max_level:
			maxed += 1
	if held == 0:
		return {TYPE_LEVEL_UP: 0.0, TYPE_NEW: 1.0}
	if held == state.active.size() and maxed == held:
		return {TYPE_LEVEL_UP: config.weight_level_up, TYPE_NEW: config.weight_new_all_maxed}
	return {TYPE_LEVEL_UP: config.weight_level_up, TYPE_NEW: config.weight_new}

static func _has_active_candidate(state: RunSkillState, catalog: Array[SkillData], config: RewardConfig,
		tier: int, taken: Dictionary) -> bool:
	return not _level_up_candidates(state, catalog, config, tier, taken).is_empty() \
			or not _new_candidates(state, catalog, config, tier, taken).is_empty()

## Held active skills of this tier below their top level. No card moves a held skill to another tier.
static func _level_up_candidates(state: RunSkillState, catalog: Array[SkillData], config: RewardConfig,
		tier: int, taken: Dictionary) -> Array[SkillData]:
	var out: Array[SkillData] = []
	for data in catalog:
		if data == null or data.kind != SkillData.Kind.ACTIVE or taken.has(data.id):
			continue
		if not state.active.has(data.id) or state.is_maxed(data):
			continue
		if state.get_tier(data.id, config.tier_of(data.id)) == tier:
			out.append(data)
	return out

## Active skills not held whose pair has this tier. They are offered with full slots too: taking
## one then swaps a held skill out.
static func _new_candidates(state: RunSkillState, catalog: Array[SkillData], config: RewardConfig,
		tier: int, taken: Dictionary) -> Array[SkillData]:
	var out: Array[SkillData] = []
	for data in catalog:
		if data == null or data.kind != SkillData.Kind.ACTIVE or taken.has(data.id):
			continue
		if state.active.has(data.id):
			continue
		if data.requires_flag != &"" and not state.has_flag(data.requires_flag):
			continue
		if config.active_has_tier(data.id, tier):
			out.append(data)
	return out

## Rarity first, as for the active cards: a tier from the odds of the level, falling one tier at a
## time when no card has it, and the lowest tier that has one when C is empty too. Then evenly among
## the passive, stat and tower cards of that tier that can be taken now, held or not.
static func _draw_passive(state: RunSkillState, catalog: Array[SkillData], rng: RandomNumberGenerator,
		level: int, config: RewardConfig, towers: Dictionary, taken: Dictionary) -> Dictionary:
	var by_tier: Dictionary = {}
	for data in catalog:
		if data == null or data.kind == SkillData.Kind.ACTIVE or taken.has(data.id):
			continue
		if can_offer(state, data, towers):
			var tier := config.tier_of(data.id)
			if not by_tier.has(tier):
				by_tier[tier] = []
			by_tier[tier].append(data)
	if by_tier.is_empty():
		return {}
	var rolled := config.roll_tier(level, rng)
	var tier := -1
	for t in range(rolled, -1, -1):
		if by_tier.has(t):
			tier = t
			break
	if tier < 0:
		for t in range(rolled + 1, RewardConfig.Tier.size()):
			if by_tier.has(t):
				tier = t
				break
	var source: Array = by_tier[tier]
	var data: SkillData = source[rng.randi_range(0, source.size() - 1)]
	return make_card(state, data, tier, config)

## Card shared by the UI and reward_picked: next_level is the new_level that reward_picked carries.
## needs_slot is true for a slotted card that is not held while its slot group is full: taking it
## swaps out a held skill of that group.
static func make_card(state: RunSkillState, data: SkillData, tier: int, config: RewardConfig) -> Dictionary:
	var level := state.get_level(data.id)
	var slotted := data.is_slotted()
	var held := slotted and (state.active.has(data.id) or state.passive.has(data.id))
	return {
		"id": data.id,
		"kind": StringName(SkillData.Kind.keys()[data.kind]),
		"level": level,
		"next_level": level + 1,
		"is_new": level == 0,
		"data": data,
		"tier": tier,
		"price": 0 if state.picks_used == 0 else config.card_price(tier),
		"needs_slot": slotted and not held and state.free_slot_index(data.kind) == -1,
	}
