class_name RewardConfig
extends Resource
## Numbers of the reward cards: the rarity odds by commander level, the card price by kind and rarity tier,
## the reroll price by level, the tier of every card and the make-up of an offer.
## A level row holds from its level up to the next row; there is no blend between two rows.

enum Tier { C, B, A, S }

## First level of each row of rarity_weights, ascending.
@export var rarity_levels: PackedInt32Array = PackedInt32Array([1, 5, 10, 15, 20, 30, 40, 60])
## Odds of C, B, A, S in percent, one row per entry of rarity_levels.
@export var rarity_weights: Array[PackedFloat32Array] = []
## Cooldown in seconds of an active skill held at each tier: C, B, A, S.
@export var tier_cooldowns: PackedFloat32Array = PackedFloat32Array([6.0, 7.0, 8.0, 10.0])
## Highest rarity tier a free pick ("free cards" meta item) pays for.
@export var free_pick_max_tier: Tier = Tier.B
## Price of a stat or tower card by tier: C, B, A, S.
@export var card_prices: PackedInt32Array = PackedInt32Array([100, 250, 500, 1000])
## Price of an active or passive skill card by tier: C, B, A, S.
@export var skill_card_prices: PackedInt32Array = PackedInt32Array([200, 500, 1000, 2000])
## First level of each reroll price, ascending, and the price from that level on.
@export var reroll_levels: PackedInt32Array = PackedInt32Array([1, 10, 20, 40, 50])
@export var reroll_prices: PackedInt32Array = PackedInt32Array([50, 100, 200, 300, 500])
## Card id -> tier. An active skill gives the low tier of its pair (it comes at that tier or the
## next one); a passive, stat or tower card gives the fixed tier its price is read from.
@export var card_tiers: Dictionary[StringName, int] = {}
## The passive card's slot, once its tier is rolled. Stat and tower cards have this share, times their part of all the passive,
## stat and tower cards of the tier.
@export var passive_slot_passive_share: float = 0.6
## What stat and tower cards leave: active cards have this share of the slot, and passive skills the rest of it. The second
## one counts once every passive slot is taken, when a passive skill only swaps the held one out.
@export var passive_slot_active_share: float = 0.15
@export var passive_slot_active_share_held: float = 0.25
## Cards of one offer by kind.
@export var active_cards: int = 2
@export var passive_cards: int = 1

## Odds of C, B, A, S at this level, from the last row whose level is not above it.
func odds_at(level: int) -> PackedFloat32Array:
	var row := _row_at(rarity_levels, level)
	if row < 0 or row >= rarity_weights.size():
		return PackedFloat32Array([100.0, 0.0, 0.0, 0.0])
	return rarity_weights[row]

func reroll_price(level: int) -> int:
	var row := _row_at(reroll_levels, level)
	return reroll_prices[row] if row >= 0 and row < reroll_prices.size() else 0

func card_price(tier: int, kind: SkillData.Kind) -> int:
	var prices := card_prices if kind == SkillData.Kind.STAT else skill_card_prices
	return prices[tier] if tier >= 0 and tier < prices.size() else 0

func tier_cooldown(tier: int) -> float:
	return tier_cooldowns[clampi(tier, 0, tier_cooldowns.size() - 1)] if not tier_cooldowns.is_empty() else 0.0

func tier_of(card_id: StringName) -> int:
	return card_tiers.get(card_id, Tier.C)

## True when an active skill with this id can come at this tier: its low tier or the one above. A single
## tier skill (SkillData.single_tier) only comes at its own tier.
func active_has_tier(card_id: StringName, tier: int, single_tier := false) -> bool:
	var low := tier_of(card_id)
	return tier == low or (not single_tier and tier == low + 1)

## Rolls a tier with the odds of this level.
func roll_tier(level: int, rng: RandomNumberGenerator) -> int:
	var odds := odds_at(level)
	var total := 0.0
	for weight in odds:
		total += maxf(weight, 0.0)
	if total <= 0.0:
		return Tier.C
	var r := rng.randf() * total
	var running := 0.0
	for tier in odds.size():
		running += maxf(odds[tier], 0.0)
		if r < running:
			return tier
	return odds.size() - 1

static func _row_at(levels: PackedInt32Array, level: int) -> int:
	var row := -1
	for i in levels.size():
		if level >= levels[i]:
			row = i
	return maxi(row, 0) if not levels.is_empty() else -1
