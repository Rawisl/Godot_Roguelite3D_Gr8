class_name ChestOpener
extends RefCounted
## Opens chests of the skill collection. Each chest rolls the tier of its card from the chest's odds,
## then draws a card of that tier; a card the account does not own yet weighs
## SkillMetaConfig.unowned_weight against 1 for an owned one. A new card is unlocked, a duplicate pays
## shards, and a duplicate of a card at the top level pays prestige instead.


## Opens count chests of the type and returns one result per chest, in the order they were opened.
## Nothing changes and the array is empty when fewer chests are held than asked for. A result:
## {"card", "tier", "is_new", "shards" (paid now), "prestige" (paid now), "level", "shards_total"
## (of the card after the opening)}. meta and profile are the save sections of the same names; the
## caller saves them and announces the prestige. cards is every card that can be drawn.
static func open(meta: Dictionary, profile: Dictionary, chest: ChestData, count: int,
		rng: RandomNumberGenerator, cards: Array[StringName]) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if chest == null or count <= 0 or not SkillCollection.take_chests(meta, chest.id, count):
		return results
	for i in count:
		results.append(_open_one(meta, profile, chest, rng, cards))
	return results


## The results with the same card gathered into one entry, the low tiers first and, inside a tier, in the
## order the cards came. An entry: the fields of a result, with "count" (how many chests gave the card),
## "is_new" true when any of them unlocked it, "shards" and "prestige" added up, and "level" and
## "shards_total" as the card stood after the last one.
static func merge(results: Array[Dictionary]) -> Array[Dictionary]:
	var by_card: Dictionary = {}
	var order: Array[StringName] = []
	for result in results:
		var card: StringName = result["card"]
		if not by_card.has(card):
			var entry: Dictionary = result.duplicate()
			entry["count"] = 0
			entry["is_new"] = false
			entry["shards"] = 0
			entry["prestige"] = 0
			by_card[card] = entry
			order.append(card)
		var merged: Dictionary = by_card[card]
		merged["count"] = int(merged["count"]) + 1
		merged["is_new"] = merged["is_new"] or result["is_new"]
		merged["shards"] = int(merged["shards"]) + int(result["shards"])
		merged["prestige"] = int(merged["prestige"]) + int(result["prestige"])
		merged["level"] = result["level"]
		merged["shards_total"] = result["shards_total"]
	var merged_list: Array[Dictionary] = []
	for tier in RewardConfig.Tier.size():
		for card in order:
			if int(by_card[card]["tier"]) == tier:
				merged_list.append(by_card[card])
	return merged_list


## Splits merged entries into screens: one tier at a time, low to high, at most per_page cards on a
## screen. A page: {"tier", "cards", "first" (the first page of its tier), "final" (a page of the highest
## tier that came)}.
static func paginate(merged: Array[Dictionary], per_page: int) -> Array[Dictionary]:
	var top := -1
	for entry in merged:
		top = maxi(top, int(entry["tier"]))
	var pages: Array[Dictionary] = []
	for tier in RewardConfig.Tier.size():
		var of_tier: Array[Dictionary] = []
		for entry in merged:
			if int(entry["tier"]) == tier:
				of_tier.append(entry)
		var start := 0
		while start < of_tier.size():
			pages.append({"tier": tier, "cards": of_tier.slice(start, start + maxi(per_page, 1)),
					"first": start == 0, "final": tier == top})
			start += maxi(per_page, 1)
	return pages


## What a batch of results gave: the cards that were new, the shards by card and the prestige.
static func summarize(results: Array[Dictionary]) -> Dictionary:
	var new_cards: Array[StringName] = []
	var shards: Dictionary[StringName, int] = {}
	var prestige := 0
	for result in results:
		var card: StringName = result["card"]
		if result["is_new"]:
			new_cards.append(card)
		if int(result["shards"]) > 0:
			shards[card] = shards.get(card, 0) + int(result["shards"])
		prestige += int(result["prestige"])
	return {"new_cards": new_cards, "shards": shards, "prestige": prestige}


static func _open_one(meta: Dictionary, profile: Dictionary, chest: ChestData,
		rng: RandomNumberGenerator, cards: Array[StringName]) -> Dictionary:
	var config := SkillCollection.CONFIG
	var tier := _roll_tier(chest, cards, rng)
	var card := _draw_card(meta, cards, tier, rng)
	var result := {"card": card, "tier": tier, "is_new": false, "shards": 0, "prestige": 0, "level": 0, "shards_total": 0}
	if not SkillCollection.is_owned(meta, card):
		SkillCollection.unlock(meta, card)
		result["is_new"] = true
	elif SkillCollection.get_level(meta, card) >= config.max_level():
		result["prestige"] = config.prestige_per_maxed_duplicate
		profile["prestige_balance"] = int(profile.get("prestige_balance", 0)) + config.prestige_per_maxed_duplicate
	else:
		result["shards"] = chest.shards_per_duplicate
		SkillCollection.add_shards(meta, card, chest.shards_per_duplicate)
	result["level"] = SkillCollection.get_level(meta, card)
	result["shards_total"] = SkillCollection.get_shards(meta, card)
	return result


## The tier by the chest's odds. A tier with no card to draw gives its place to the next lower one.
static func _roll_tier(chest: ChestData, cards: Array[StringName], rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for weight in chest.tier_weights:
		total += maxf(weight, 0.0)
	var tier := 0
	if total > 0.0:
		var roll := rng.randf() * total
		var running := 0.0
		for i in chest.tier_weights.size():
			running += maxf(chest.tier_weights[i], 0.0)
			if roll < running:
				tier = i
				break
	while tier > 0 and _cards_of_tier(cards, tier).is_empty():
		tier -= 1
	return tier


static func _draw_card(meta: Dictionary, cards: Array[StringName], tier: int, rng: RandomNumberGenerator) -> StringName:
	var pool := _cards_of_tier(cards, tier)
	var total := 0.0
	var weights: Array[float] = []
	for card in pool:
		var weight := 1.0 if SkillCollection.is_owned(meta, card) else SkillCollection.CONFIG.unowned_weight
		weights.append(weight)
		total += weight
	var roll := rng.randf() * total
	var running := 0.0
	for i in pool.size():
		running += weights[i]
		if roll < running:
			return pool[i]
	return pool[pool.size() - 1]


static func _cards_of_tier(cards: Array[StringName], tier: int) -> Array[StringName]:
	var found: Array[StringName] = []
	for card in cards:
		if SkillCard.tier_of(card) == tier:
			found.append(card)
	return found
