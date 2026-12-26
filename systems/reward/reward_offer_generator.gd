class_name RewardOfferGenerator
extends RefCounted
## Builds the three reward cards that always sit on the HUD: two different active cards, then one
## passive card. A skill has one level: a held skill never comes again, at either tier of its pair, so
## every active card is a skill the commander does not hold. Each active card rolls a rarity tier from
## the commander level first, then a skill of that tier at random. The passive card's slot rolls its rarity
## tier the same way first, then what kind of card of that tier it is: a stat or tower card, an active card or
## a passive skill (see _draw_passive_slot). A slot one side cannot fill (every passive, stat
## and tower card maxed, or no active card left) takes a card of the other side, so the offer keeps
## all its cards while any can be drawn.
## Pure: reads the state and catalog, changes nothing.

## Seeded by the run, the picks, the rerolls and the sets a won card was put on, so a reload rebuilds the
## same cards.
static func make_rng(run_seed: int, picks_used: int, rerolls_used: int = 0, featured_sets: int = 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	var parts := [run_seed, "reward", picks_used, rerolls_used]
	if featured_sets > 0:
		parts.append(featured_sets)
	rng.seed = hash(parts)
	return rng

## False when the card cannot be offered now: a held skill, a stat or tower card at its top, a card
## gated by a run flag, or a tower card without a standing tower of its type. towers is tower type -> levels of the towers standing now.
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
## run is free, so its cards cost 0. featured, when it is not empty, is a card made already that takes the
## place of the first active card.
static func generate(state: RunSkillState, catalog: Array[SkillData], rng: RandomNumberGenerator,
		level: int, config: RewardConfig, towers: Dictionary = {}, featured: Dictionary = {}) -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	if config == null:
		return cards
	var taken: Dictionary = {}
	if not featured.is_empty():
		taken[featured["id"]] = true
		cards.append(featured)
	for i in config.active_cards - cards.size():
		var card := _draw_active(state, catalog, rng, level, config, taken)
		if card.is_empty():
			break
		taken[card["id"]] = true
		cards.append(card)
	for i in config.passive_cards:
		var card := _draw_passive_slot(state, catalog, rng, level, config, towers, taken)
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
	return _draw_active_from(state, catalog, rng, config.roll_tier(level, rng), config, taken)

## An active card for a rolled tier; the tier falls as in _draw_active.
static func _draw_active_from(state: RunSkillState, catalog: Array[SkillData], rng: RandomNumberGenerator,
		rolled: int, config: RewardConfig, taken: Dictionary) -> Dictionary:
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
	var source := _new_candidates(state, catalog, config, tier, taken)
	var data: SkillData = source[rng.randi_range(0, source.size() - 1)]
	return make_card(state, data, tier, config)

## The passive card's slot: rarity first, then the kind of the card.
## - A stat or tower card of that tier: passive_slot_passive_share, times their part of all its passive, stat and tower cards.
## - An active card of that tier: passive_slot_active_share, or passive_slot_active_share_held once every passive slot is taken.
## - A passive skill of that tier: all the rest.
## A tier without passive skills left gives an active card for them, one without active cards the other way round. With
## neither, the card falls as in _draw_passive.
static func _draw_passive_slot(state: RunSkillState, catalog: Array[SkillData], rng: RandomNumberGenerator,
		level: int, config: RewardConfig, towers: Dictionary, taken: Dictionary) -> Dictionary:
	var rolled := config.roll_tier(level, rng)
	var all := _passive_candidates(state, catalog, rolled, config, towers, taken)
	var skills := all.filter(func(data: SkillData) -> bool: return data.kind == SkillData.Kind.PASSIVE)
	var others := all.filter(func(data: SkillData) -> bool: return data.kind != SkillData.Kind.PASSIVE)
	var other_share := config.passive_slot_passive_share * others.size() / maxi(all.size(), 1)
	var has_slot := state.free_slot_index(SkillData.Kind.PASSIVE) != -1
	var active_share := config.passive_slot_active_share if has_slot else config.passive_slot_active_share_held
	var has_active := _has_active_candidate(state, catalog, config, rolled, taken)
	var roll := rng.randf()
	var picked := skills
	if roll < other_share or (skills.is_empty() and not has_active):
		picked = others
	elif has_active and (skills.is_empty() or roll >= 1.0 - active_share):
		return _draw_active_from(state, catalog, rng, rolled, config, taken)
	if picked.is_empty():
		return _draw_passive(state, catalog, rng, level, config, towers, taken)
	return make_card(state, picked[rng.randi_range(0, picked.size() - 1)], rolled, config)

## Passive, stat and tower cards of a tier that can be taken now.
static func _passive_candidates(state: RunSkillState, catalog: Array[SkillData], tier: int, config: RewardConfig,
		towers: Dictionary, taken: Dictionary) -> Array[SkillData]:
	var out: Array[SkillData] = []
	for data in catalog:
		if data == null or data.kind == SkillData.Kind.ACTIVE or taken.has(data.id):
			continue
		if config.tier_of(data.id) == tier and can_offer(state, data, towers):
			out.append(data)
	return out

static func _has_active_candidate(state: RunSkillState, catalog: Array[SkillData], config: RewardConfig,
		tier: int, taken: Dictionary) -> bool:
	return not _new_candidates(state, catalog, config, tier, taken).is_empty()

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
		if config.active_has_tier(data.id, tier, data.single_tier) and state.pool_allows(data.id, tier):
			out.append(data)
	return out

## Rarity first, as for the active cards: a tier from the odds of the level, falling one tier at a
## time when no card has it, and the lowest tier that has one when C is empty too. Then evenly among
## the passive, stat and tower cards of that tier that can be taken now.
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
		"price": 0 if state.free_picks_left > 0 and tier <= config.free_pick_max_tier else config.card_price(tier),
		"needs_slot": slotted and not held and state.free_slot_index(data.kind) == -1,
	}
