class_name SkillCollection
extends RefCounted
## The skill card collection of an account, read and written on the "meta" section of the save
## (SaveManager.get_section(META)): the cards that were unlocked with their meta level and shards, the
## pool of cards taken into a run, and the chests not opened yet. The cards every account starts with
## need no row until they get shards. Save keys come from JSON, so they are Strings.

const CONFIG: SkillMetaConfig = preload("res://data/config/skill_meta_config.tres")
## Chest types that are gone from the game, and the type an account gets for each one it still held.
const RETIRED_CHESTS: Dictionary[String, String] = {"dusk": "ash"}


static func is_owned(meta: Dictionary, card_id: StringName) -> bool:
	return _cards(meta).has(String(card_id)) or card_id in CONFIG.starter_cards


static func get_level(meta: Dictionary, card_id: StringName) -> int:
	return clampi(int(_row(meta, card_id, false).get("level", 0)), 0, CONFIG.max_level())


static func get_shards(meta: Dictionary, card_id: StringName) -> int:
	return maxi(0, int(_row(meta, card_id, false).get("shards", 0)))


## Every owned card: the starter cards first, then the cards unlocked from chests.
static func owned_cards(meta: Dictionary) -> Array[StringName]:
	var owned: Array[StringName] = CONFIG.starter_cards.duplicate()
	for key in _cards(meta):
		var card_id := StringName(key)
		if not owned.has(card_id):
			owned.append(card_id)
	return owned


## Gives the account a card at level 0. A card that was owned already is left as it is. A new card
## joins the pool while the pool is under its limit.
static func unlock(meta: Dictionary, card_id: StringName) -> void:
	if is_owned(meta, card_id):
		_row(meta, card_id, true)
		return
	_row(meta, card_id, true)
	var pool := get_pool(meta)
	if pool.size() < CONFIG.pool_max:
		pool.append(card_id)
		set_pool(meta, pool)


## Shards only go to a card the account owns; unlock it first.
static func add_shards(meta: Dictionary, card_id: StringName, amount: int) -> void:
	if not is_owned(meta, card_id):
		return
	var row := _row(meta, card_id, true)
	row["shards"] = maxi(0, int(row.get("shards", 0)) + amount)


static func can_level_up(meta: Dictionary, card_id: StringName) -> bool:
	if not is_owned(meta, card_id):
		return false
	var level := get_level(meta, card_id)
	return level < CONFIG.max_level() and get_shards(meta, card_id) >= CONFIG.shards_to_next(level)


## Spends the shards of the next level. The shards left stay on the card.
static func level_up(meta: Dictionary, card_id: StringName) -> bool:
	if not can_level_up(meta, card_id):
		return false
	var level := get_level(meta, card_id)
	var row := _row(meta, card_id, true)
	row["shards"] = get_shards(meta, card_id) - CONFIG.shards_to_next(level)
	row["level"] = level + 1
	return true


## The cards taken into a run: the saved pool, the starter cards while none was saved.
static func get_pool(meta: Dictionary) -> Array[StringName]:
	var pool: Array[StringName] = []
	var saved: Variant = meta.get("skill_pool", [])
	if saved is Array:
		for entry in saved:
			pool.append(StringName(entry))
	if pool.is_empty():
		return CONFIG.starter_cards.duplicate()
	# A pool saved under a bigger limit loses the cards past the new one.
	return pool.slice(0, CONFIG.pool_max)


static func set_pool(meta: Dictionary, pool: Array[StringName]) -> void:
	var saved: Array = []
	for card_id in pool:
		saved.append(String(card_id))
	meta["skill_pool"] = saved


## True when the cards can go into a run: from the least to the most, at least the least of each
## tier (SkillMetaConfig.pool_tier_min), every one owned, none twice.
static func is_valid_pool(meta: Dictionary, pool: Array[StringName]) -> bool:
	if pool.size() < CONFIG.pool_min or pool.size() > CONFIG.pool_max:
		return false
	if short_tier(pool) >= 0:
		return false
	var seen: Dictionary = {}
	for card_id in pool:
		if seen.has(card_id) or not is_owned(meta, card_id):
			return false
		seen[card_id] = true
	return true


## How many cards of each tier the pool holds, from C up.
static func tier_counts(pool: Array[StringName]) -> PackedInt32Array:
	var counts := PackedInt32Array()
	counts.resize(RewardConfig.Tier.size())
	for card_id in pool:
		var tier := SkillCard.tier_of(card_id)
		if tier >= 0:
			counts[tier] += 1
	return counts


## The lowest tier the pool holds fewer cards of than its least; -1 when every tier has enough.
static func short_tier(pool: Array[StringName]) -> int:
	var counts := tier_counts(pool)
	for tier in counts.size():
		if counts[tier] < CONFIG.tier_min(tier):
			return tier
	return -1


## A deck picked from the owned cards: first the least of each tier, then the free places up to the
## most. Each step takes the highest tier first, and inside a tier the highest meta level; cards that
## tie keep the order of owned_cards. A tier the account owns too few cards of gets all it has.
static func auto_pool(meta: Dictionary) -> Array[StringName]:
	var owned := owned_cards(meta)
	var ranked := owned.duplicate()
	ranked.sort_custom(func(a: StringName, b: StringName) -> bool:
		var tier_a := SkillCard.tier_of(a)
		var tier_b := SkillCard.tier_of(b)
		if tier_a != tier_b:
			return tier_a > tier_b
		var level_a := get_level(meta, a)
		var level_b := get_level(meta, b)
		if level_a != level_b:
			return level_a > level_b
		return owned.find(a) < owned.find(b))
	var pool: Array[StringName] = []
	for tier in RewardConfig.Tier.size():
		var taken := 0
		for card_id in ranked:
			if taken >= CONFIG.tier_min(tier) or pool.size() >= CONFIG.pool_max:
				break
			if SkillCard.tier_of(card_id) == tier:
				pool.append(card_id)
				taken += 1
	for card_id in ranked:
		if pool.size() >= CONFIG.pool_max:
			break
		if not pool.has(card_id):
			pool.append(card_id)
	return pool


## The cards a run takes: the pool, or the starter cards when the saved pool cannot go into a run
## (a save from before a rule it breaks).
static func run_pool(meta: Dictionary) -> Array[StringName]:
	var pool := get_pool(meta)
	return pool if is_valid_pool(meta, pool) else CONFIG.starter_cards.duplicate()


## Saves the cards as the pool when they are valid (is_valid_pool); false and nothing changed otherwise.
static func apply_pool(meta: Dictionary, pool: Array[StringName]) -> bool:
	if not is_valid_pool(meta, pool):
		return false
	set_pool(meta, pool)
	return true


static func in_pool(meta: Dictionary, card_id: StringName) -> bool:
	return get_pool(meta).has(card_id)


## False when the card is not owned, already in the pool, or the pool is full.
static func can_add_to_pool(meta: Dictionary, card_id: StringName) -> bool:
	return is_owned(meta, card_id) and not in_pool(meta, card_id) and get_pool(meta).size() < CONFIG.pool_max


## False when the card is not in the pool or the pool is at its smallest size.
static func can_remove_from_pool(meta: Dictionary, card_id: StringName) -> bool:
	return in_pool(meta, card_id) and get_pool(meta).size() > CONFIG.pool_min


static func add_to_pool(meta: Dictionary, card_id: StringName) -> bool:
	if not can_add_to_pool(meta, card_id):
		return false
	var pool := get_pool(meta)
	pool.append(card_id)
	set_pool(meta, pool)
	return true


static func remove_from_pool(meta: Dictionary, card_id: StringName) -> bool:
	if not can_remove_from_pool(meta, card_id):
		return false
	var pool := get_pool(meta)
	pool.erase(card_id)
	set_pool(meta, pool)
	return true


static func chest_count(meta: Dictionary, chest_id: StringName) -> int:
	return maxi(0, int(_chests(meta).get(String(chest_id), 0)))


static func add_chests(meta: Dictionary, chest_id: StringName, amount: int) -> void:
	_chests(meta)[String(chest_id)] = maxi(0, chest_count(meta, chest_id) + amount)


## False, with nothing taken, when fewer chests are held than asked for.
static func take_chests(meta: Dictionary, chest_id: StringName, amount: int) -> bool:
	if amount < 0 or chest_count(meta, chest_id) < amount:
		return false
	add_chests(meta, chest_id, -amount)
	return true


## Swaps the chests of a save whose type is gone, one for one (RETIRED_CHESTS).
static func swap_retired_chests(meta: Dictionary) -> void:
	var chests := _chests(meta)
	for old_id in RETIRED_CHESTS:
		if chests.has(old_id):
			add_chests(meta, StringName(RETIRED_CHESTS[old_id]), chest_count(meta, StringName(old_id)))
			chests.erase(old_id)


## The meta level of every card above level 0, for the config of a run.
static func meta_levels(meta: Dictionary) -> Dictionary[StringName, int]:
	var levels: Dictionary[StringName, int] = {}
	for key in _cards(meta):
		var card_id := StringName(key)
		var level := get_level(meta, card_id)
		if level > 0:
			levels[card_id] = level
	return levels


static func _cards(meta: Dictionary) -> Dictionary:
	if not meta.get("cards") is Dictionary:
		meta["cards"] = {}
	return meta["cards"]


static func _chests(meta: Dictionary) -> Dictionary:
	if not meta.get("chests") is Dictionary:
		meta["chests"] = {}
	return meta["chests"]


## The row of a card. A missing row is made when create is true, else an empty row comes back.
static func _row(meta: Dictionary, card_id: StringName, create: bool) -> Dictionary:
	var cards := _cards(meta)
	var key := String(card_id)
	if not cards.get(key) is Dictionary:
		if not create:
			return {}
		cards[key] = {"level": 0, "shards": 0}
	return cards[key]
