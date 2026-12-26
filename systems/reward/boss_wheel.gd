class_name BossWheel
extends RefCounted
## The rules of the skill wheel a boss gives (BossWheelConfig): the draw, and what the won card pays the
## account. Pure: works on the "meta" save section it is given; the caller saves it.


## The card the wheel stops on: first its tier by the weights (C, B, A, S), among the tiers that have a card on the
## wheel, then whether it is a card the account owns (unowned_chance; the kind that is there when the tier has only one),
## then any of those. Empty when no card can come. Seeded by the run and the wave of the boss.
static func draw(cards: Array[StringName], run_seed: int, wave: int, chances: PackedFloat32Array,
		owned: Array[StringName] = [], unowned_chance := 1.0) -> StringName:
	var by_tier: Dictionary[int, Array] = {}
	var total := 0.0
	for card in cards:
		var tier := SkillCard.tier_of(card)
		if tier < 0 or tier >= chances.size() or chances[tier] <= 0.0:
			continue
		if not by_tier.has(tier):
			by_tier[tier] = []
			total += chances[tier]
		by_tier[tier].append(card)
	if by_tier.is_empty():
		return &""
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "boss_wheel", wave])
	var roll := rng.randf() * total
	var won: Array = []
	for tier in by_tier:
		won = by_tier[tier]
		roll -= chances[tier]
		if roll < 0.0:
			break
	var is_new := rng.randf() < unowned_chance
	var some := won.filter(func(card: StringName) -> bool: return owned.has(card) != is_new)
	if not some.is_empty():
		won = some
	return won[rng.randi_range(0, won.size() - 1)]


## Pays the won card: a card the account does not own is unlocked; it never gets shards. The
## card joins the saved deck while the deck has room; in a full deck it stays owned but out of it. Returns
## a result ChestResultCard can show, with "in_deck" (after this) and "joined_deck" (by this).
static func award(meta: Dictionary, card_id: StringName) -> Dictionary:
	var is_new := not SkillCollection.is_owned(meta, card_id)
	var was_in_deck := SkillCollection.in_pool(meta, card_id)
	SkillCollection.unlock(meta, card_id)
	SkillCollection.add_to_pool(meta, card_id)
	var in_deck := SkillCollection.in_pool(meta, card_id)
	return {
		"card": card_id,
		"tier": SkillCard.tier_of(card_id),
		"is_new": is_new,
		"shards": 0,
		"has_shards": false,
		"prestige": 0,
		"level": SkillCollection.get_level(meta, card_id),
		"shards_total": SkillCollection.get_shards(meta, card_id),
		"in_deck": in_deck,
		"joined_deck": in_deck and not was_in_deck,
	}
