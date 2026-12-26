class_name BossWheelConfig
extends Resource
## The skill wheel some bosses give: the skill cards on it, by the wave of the boss, and what the won card
## pays. Hand written (data/config/boss_wheel_config.tres).

## Boss wave -> the skill cards (SkillCard ids) on its wheel, each with the same chance. A boss wave without
## a row has no wheel.
@export var cards_by_wave: Dictionary[int, PackedStringArray] = {}
## Shards of the won card.
@export var shards: int = 1


func cards_for(wave: int) -> Array[StringName]:
	var cards: Array[StringName] = []
	for card_id in cards_by_wave.get(wave, PackedStringArray()):
		cards.append(StringName(card_id))
	return cards
