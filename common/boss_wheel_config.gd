class_name BossWheelConfig
extends Resource
## The skill wheel some bosses give: the skill cards on it, by how far the run is, and what the won card
## pays. Hand written (data/config/boss_wheel_config.tres).

## First wave of a row -> the skill cards (SkillCard ids) on its wheel, each with the same chance. A run draws its boss
## waves, so a row belongs to the first boss from its wave on, up to the next row. Bosses before the first row have no
## wheel, and neither has the one of the victory wave.
@export var cards_by_wave: Dictionary[int, PackedStringArray] = {}
## Shards of the won card.
@export var shards: int = 1


## The row a boss of this wave falls in, 0 for none.
func row_of(wave: int) -> int:
	var row := 0
	if wave < GameConfig.victory_wave:
		for from: int in cards_by_wave:
			if from <= wave:
				row = maxi(row, from)
	return row


func cards_for(row: int) -> Array[StringName]:
	var cards: Array[StringName] = []
	for card_id in cards_by_wave.get(row, PackedStringArray()):
		cards.append(StringName(card_id))
	return cards
