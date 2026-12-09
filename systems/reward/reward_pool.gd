class_name RewardPool
extends Resource
## Cards REWARD_PICK can offer, and how many cards one pick shows.

@export var skills: Array[SkillData] = []
@export var cards_per_pick: int = 3

## The card with this id in skills. Null for an empty or unknown id.
func find_skill(id: StringName) -> SkillData:
	if id == &"":
		return null
	for data in skills:
		if data != null and data.id == id:
			return data
	return null
