class_name BossWheelConfig
extends Resource
## The skill wheel a boss gives: which rank the won card has, by the wave the boss came on. The cards
## on it are those of min_tier and up that the deck of the run lacks. Hand written (data/config/boss_wheel_config.tres).

## Lowest rarity tier (RewardConfig.Tier) on the wheel.
@export var min_tier: RewardConfig.Tier = RewardConfig.Tier.B
## Wave of the boss -> weight of each tier (C, B, A, S) for the won card. A wave without a row takes the one before it,
## a wave before the first row the first. The wheel never stops on a tier at 0.
@export var tier_chances: Dictionary[int, PackedFloat32Array] = {}
## The same, for how often the cards of each tier run past while the wheel turns. It says nothing about the won card.
@export var tier_shown: Dictionary[int, PackedFloat32Array] = {}
## Chance that the won card is one the account does not own, when its tier has both kinds on the wheel. Cards of one
## tier and kind share their chance evenly.
@export_range(0.0, 1.0, 0.01) var unowned_chance: float = 0.7


## The cards on the wheel: every card of min_tier and up, without those of the deck.
func cards_for(all_cards: Array[StringName], deck: Array[StringName]) -> Array[StringName]:
	return all_cards.filter(func(card: StringName) -> bool: return SkillCard.tier_of(card) >= min_tier and not deck.has(card))


## The weights of the tiers for the card won from a boss of this wave.
func chances_at(wave: int) -> PackedFloat32Array:
	return _row_at(tier_chances, wave)


## The weights of the tiers for the cards that run past on that wheel.
func shown_at(wave: int) -> PackedFloat32Array:
	return _row_at(tier_shown, wave)


func _row_at(rows: Dictionary[int, PackedFloat32Array], wave: int) -> PackedFloat32Array:
	var waves := rows.keys()
	if waves.is_empty():
		return PackedFloat32Array()
	waves.sort()
	var row: int = waves[0]
	for from: int in waves:
		if from <= wave:
			row = from
	return rows[row]
