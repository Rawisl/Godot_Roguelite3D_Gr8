class_name BossWheelConfig
extends Resource
## The skill wheel some bosses give: the skill cards on it, by which boss of the run it is, and what the won card
## pays. Hand written (data/config/boss_wheel_config.tres).

## 1 for the first boss beaten in the run, 2 for the second and so on, whatever their waves -> the skill cards
## (SkillCard ids) on its wheel, each with the same chance. Every boss after the last row has the mixed wheel: the
## cards of all rows together.
@export var cards_by_boss: Dictionary[int, PackedStringArray] = {}
## Chance of the mixed wheel to stop on an S card, whichever; else it stops on one of the others.
@export_range(0.0, 1.0, 0.01) var mixed_s_chance: float = 0.3
## Shards of the won card.
@export var shards: int = 1


func cards_for(boss: int) -> Array[StringName]:
	var cards: Array[StringName] = []
	for row: int in cards_by_boss:
		if row != boss and not is_mixed(boss):
			continue
		for card_id in cards_by_boss[row]:
			if not cards.has(StringName(card_id)):
				cards.append(StringName(card_id))
	return cards


func is_mixed(boss: int) -> bool:
	return not cards_by_boss.is_empty() and boss > cards_by_boss.keys().max()


## Chance of an S card on the wheel of this boss, below 0 where every card has the same chance.
func s_chance(boss: int) -> float:
	return mixed_s_chance if is_mixed(boss) else -1.0
