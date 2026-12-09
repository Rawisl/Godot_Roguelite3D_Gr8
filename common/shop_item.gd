class_name ShopItem
extends Resource
## One permanent upgrade in the meta shop: its cost per level and what each level adds.
## Edited by hand in data/config/meta_shop/ (not generated from the balance sheet).

const MAX_INT := 9223372036854775807

## Same id as the key in the save's meta.levels, for example &"FORT_HP".
@export var id: StringName
@export var name_key: StringName
## Effect line, filled with {value}: the total at a level, effect_base + level x effect_step.
@export var effect_key: StringName
## Fixed note under the effect, for limits such as the 3 Emergency repair charges. Optional.
@export var note_key: StringName
## Prestige cost of each level, in order. Its size is the max level.
@export var costs: PackedInt32Array = PackedInt32Array()
@export var effect_base: float = 0.0
@export var effect_step: float = 0.0
## Optional total per level, index 0 = level 0. When filled it replaces effect_base + level x effect_step,
## for items whose steps are not equal (for example 60, 120, 200).
@export var effect_values: PackedFloat32Array = PackedFloat32Array()
@export var repeatable: bool = false
@export var first_cost: int = 0
@export var cost_step: int = 0

func get_max_level() -> int:
	return costs.size()

## Cost of the next level, or -1 when it cannot be purchased.
func get_next_cost(level: int) -> int:
	if repeatable:
		if level < 0 or level == MAX_INT or first_cost <= 0 or cost_step < 0:
			return -1
		if cost_step == 0:
			return first_cost
		@warning_ignore("integer_division")
		var last_priced_level := (MAX_INT - first_cost) / cost_step
		return first_cost + level * cost_step if level <= last_priced_level else -1
	return costs[level] if level >= 0 and level < costs.size() else -1

func get_effect(level: int) -> float:
	var rank := maxi(0, level) if repeatable else clampi(level, 0, costs.size())
	if not effect_values.is_empty():
		return effect_values[clampi(rank, 0, effect_values.size() - 1)]
	return effect_base + effect_step * rank
