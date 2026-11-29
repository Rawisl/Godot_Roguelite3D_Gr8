class_name MergeRecipe
extends Resource
## Two slotted skills at max level that turn into one result skill at a REWARD_PICK.

## Shown first (top / left) on the merge card and in the hint tooltip.
@export var ingredient_a: SkillData
@export var ingredient_b: SkillData
@export var result: SkillData

func has_ingredient(id: StringName) -> bool:
	if ingredient_a != null and ingredient_a.id == id:
		return true
	return ingredient_b != null and ingredient_b.id == id

## Empty means the recipe is usable.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if ingredient_a == null:
		errors.append("missing ingredient_a")
	if ingredient_b == null:
		errors.append("missing ingredient_b")
	if result == null:
		errors.append("missing result")
	if not errors.is_empty():
		return errors
	if ingredient_a.id == ingredient_b.id:
		errors.append("ingredients share id '%s'" % ingredient_a.id)
	if result.id == ingredient_a.id or result.id == ingredient_b.id:
		errors.append("result '%s' is also an ingredient" % result.id)
	if not result.is_slotted():
		errors.append("result '%s' does not take a slot" % result.id)
	if ingredient_a.kind != result.kind or ingredient_b.kind != result.kind:
		errors.append("ingredients and result must share one kind")
	return errors
