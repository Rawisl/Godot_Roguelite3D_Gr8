class_name RunSkillState
extends RefCounted
## Slots, levels, flags and picks of one run. RunState owns the single instance of a run;
## RewardService and SkillRunner use it, or keep a local one when no RunState is in the tree.

## Flag set once a heal station is built.
const HEAL_STATION_FLAG := &"heal_station_built"

var active: Array[StringName] = []  # size GameConfig.skill_slots_active, &"" = empty slot
var passive: Array[StringName] = []
var levels: Dictionary[StringName, int] = {}  # skill or stat id -> level / stacks
## Run flags that gate cards, e.g. &"heal_station_built". Never cleared during a run.
var flags: Dictionary[StringName, bool] = {}
## Picks used this run, skips included; seeds the reward RNG.
var picks_used: int = 0

func _init() -> void:
	reset()

func reset() -> void:
	active.clear()
	passive.clear()
	active.resize(GameConfig.skill_slots_active)
	passive.resize(GameConfig.skill_slots_passive)
	active.fill(&"")
	passive.fill(&"")
	levels.clear()
	flags.clear()
	picks_used = 0

func get_level(id: StringName) -> int:
	return levels.get(id, 0)

func set_flag(flag: StringName, value: bool = true) -> void:
	flags[flag] = value

func has_flag(flag: StringName) -> bool:
	return flags.get(flag, false)

func is_maxed(data: SkillData) -> bool:
	return get_level(data.id) >= data.get_max_level()

## Lowest empty slot index of the matching kind, -1 when full or for STAT.
func free_slot_index(kind: SkillData.Kind) -> int:
	match kind:
		SkillData.Kind.ACTIVE:
			return active.find(&"")
		SkillData.Kind.PASSIVE:
			return passive.find(&"")
	return -1

## Slotted skills already in a slot can level up; a slotted skill without a slot, owned or not, needs a free slot.
func can_take(data: SkillData) -> bool:
	if is_maxed(data):
		return false
	if not data.is_slotted() or _slot_array(data.kind).has(data.id):
		return true
	return free_slot_index(data.kind) != -1

## Pure state change, no signal. Returns {"slot_kind": &"ACTIVE"/&"PASSIVE"/&"STAT", "slot_index": int, "new_level": int}, {} when refused.
func take(data: SkillData) -> Dictionary:
	if not can_take(data):
		return {}
	var slot_index := -1
	if data.is_slotted():
		slot_index = _slot_array(data.kind).find(data.id)
		if slot_index == -1:
			slot_index = free_slot_index(data.kind)
			if slot_index == -1:
				return {}
			_slot_array(data.kind)[slot_index] = data.id
	var new_level := get_level(data.id) + 1
	levels[data.id] = new_level
	return {
		"slot_kind": StringName(SkillData.Kind.keys()[data.kind]),
		"slot_index": slot_index,
		"new_level": new_level,
	}

## True when the recipe is valid, both ingredients sit in slots of the result's group at max level,
## and the result is not owned.
func can_merge(recipe: MergeRecipe) -> bool:
	if recipe == null or not recipe.validate().is_empty():
		return false
	if get_level(recipe.result.id) > 0:
		return false
	return _is_maxed_in_slot(recipe.ingredient_a, recipe.result.kind) and _is_maxed_in_slot(recipe.ingredient_b, recipe.result.kind)

## Pure state change, no signal, picks_used untouched. Both ingredients leave their slots and levels;
## the result takes the lower of their two slots at level 1, the other slot stays empty.
## Returns {"slot_kind", "slot_index", "new_level": 1, "removed": [a.id, b.id]}, {} when can_merge is false.
func merge(recipe: MergeRecipe) -> Dictionary:
	if not can_merge(recipe):
		return {}
	var slots := _slot_array(recipe.result.kind)
	var index_a := slots.find(recipe.ingredient_a.id)
	var index_b := slots.find(recipe.ingredient_b.id)
	var slot_index := mini(index_a, index_b)
	slots[index_a] = &""
	slots[index_b] = &""
	slots[slot_index] = recipe.result.id
	levels.erase(recipe.ingredient_a.id)
	levels.erase(recipe.ingredient_b.id)
	levels[recipe.result.id] = 1
	return {
		"slot_kind": StringName(SkillData.Kind.keys()[recipe.result.kind]),
		"slot_index": slot_index,
		"new_level": 1,
		"removed": [recipe.ingredient_a.id, recipe.ingredient_b.id],
	}

## True when some recipe in the list has this id as an ingredient and its result is owned.
func is_merged_away(id: StringName, recipes: Array[MergeRecipe]) -> bool:
	for recipe in recipes:
		if recipe != null and recipe.result != null and recipe.has_ingredient(id) and get_level(recipe.result.id) > 0:
			return true
	return false

func _is_maxed_in_slot(data: SkillData, kind: SkillData.Kind) -> bool:
	return _slot_array(kind).has(data.id) and is_maxed(data)

func _slot_array(kind: SkillData.Kind) -> Array[StringName]:
	return active if kind == SkillData.Kind.ACTIVE else passive

func to_dict() -> Dictionary:
	return {
		"active": active.duplicate(),
		"passive": passive.duplicate(),
		"levels": levels.duplicate(),
		"flags": flags.duplicate(),
		"picks_used": picks_used,
	}

func from_dict(d: Dictionary) -> void:
	reset()
	for i in mini(active.size(), d.get("active", []).size()):
		active[i] = StringName(d["active"][i])
	for i in mini(passive.size(), d.get("passive", []).size()):
		passive[i] = StringName(d["passive"][i])
	var saved: Dictionary = d.get("levels", {})
	for key in saved:
		levels[StringName(key)] = int(saved[key])
	var saved_flags: Dictionary = d.get("flags", {})
	for key in saved_flags:
		flags[StringName(key)] = bool(saved_flags[key])
	picks_used = int(d.get("picks_used", 0))
