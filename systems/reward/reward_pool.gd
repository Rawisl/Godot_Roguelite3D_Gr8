class_name RewardPool
extends Resource
## Cards REWARD_PICK can offer, and how many cards one pick shows.

@export var skills: Array[SkillData] = []
@export var cards_per_pick: int = 3
## Merge results are not in skills: they only reach the player through a merge card.
@export var recipes: Array[MergeRecipe] = []

## Looks in skills first, then in the recipe results. Null for an empty or unknown id.
func find_skill(id: StringName) -> SkillData:
	if id == &"":
		return null
	for data in skills:
		if data != null and data.id == id:
			return data
	for recipe in recipes:
		if recipe != null and recipe.result != null and recipe.result.id == id:
			return recipe.result
	return null
