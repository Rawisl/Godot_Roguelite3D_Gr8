class_name BossWheel
extends RefCounted
## The rules of the skill wheel a boss gives (BossWheelConfig): the draw, and what the won card pays the
## account. Pure: works on the "meta" save section it is given; the caller saves it.


## The card the wheel stops on: every card has the same chance. Seeded by the run and the wave.
static func draw(cards: Array[StringName], run_seed: int, wave: int) -> StringName:
	if cards.is_empty():
		return &""
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "boss_wheel", wave])
	return cards[rng.randi_range(0, cards.size() - 1)]


## Pays the won card: a card the account does not own is unlocked, and either way it gets the shards. The
## card joins the saved deck while the deck has room; in a full deck it stays owned but out of it. Returns
## a result ChestResultCard can show, with "in_deck" (after this) and "joined_deck" (by this).
static func award(meta: Dictionary, card_id: StringName, shards: int) -> Dictionary:
	var is_new := not SkillCollection.is_owned(meta, card_id)
	var was_in_deck := SkillCollection.in_pool(meta, card_id)
	SkillCollection.unlock(meta, card_id)
	SkillCollection.add_to_pool(meta, card_id)
	SkillCollection.add_shards(meta, card_id, shards)
	var in_deck := SkillCollection.in_pool(meta, card_id)
	return {
		"card": card_id,
		"tier": SkillCard.tier_of(card_id),
		"is_new": is_new,
		"shards": shards,
		"prestige": 0,
		"level": SkillCollection.get_level(meta, card_id),
		"shards_total": SkillCollection.get_shards(meta, card_id),
		"in_deck": in_deck,
		"joined_deck": in_deck and not was_in_deck,
	}
