class_name RunSkillState
extends RefCounted
## Slots, levels, flags and picks of one run. RunState owns the single instance of a run;
## RewardService and SkillRunner use it, or keep a local one when no RunState is in the tree.

var active: Array[StringName] = []  # size GameConfig.skill_slots_active, &"" = empty slot
var passive: Array[StringName] = []
var levels: Dictionary[StringName, int] = {}  # skill or stat id -> level / stacks
## Run flags that gate cards, Never cleared during a run.
var flags: Dictionary[StringName, bool] = {}
## Picks used this run, skips included; seeds the reward RNG.
var picks_used: int = 0
## Rerolls made this run; seeds the reward RNG with picks_used.
var rerolls_used: int = 0
## Sets a card won in the run was put on (RewardService.feature_card); seeds the reward RNG too, and is no reroll.
var featured_sets: int = 0
## Free reward cards the run was given. RunState sets it with the run config; reset() keeps it, as
## several systems reset the shared state when a run starts.
var free_picks_granted: int = 0
var free_picks_used: int = 0
## Reward cards of a low enough tier that still cost nothing.
var free_picks_left: int:
	get: return maxi(0, free_picks_granted - free_picks_used)
## Rarity tier (RewardConfig.Tier) of each skill in a slot and each stat card taken, fixed from the
## card that brought it.
var tiers: Dictionary[StringName, int] = {}
## Skill cards (SkillCard ids) that may come as a new active skill: the pool the account took into the
## run. Empty offers every card. RunState sets it with the run config; reset() keeps it.
var pool: Array[StringName] = []

## True when a new active skill may come at this tier: no pool, or its card is in the pool.
func pool_allows(skill_id: StringName, tier: int) -> bool:
	return pool.is_empty() or pool.has(SkillCard.make_id(skill_id, tier))

## A card gained during the run may come from now on. An empty pool already offers every card.
func add_to_pool(card_id: StringName) -> void:
	if not pool.is_empty() and not pool.has(card_id):
		pool.append(card_id)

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
	tiers.clear()
	picks_used = 0
	rerolls_used = 0
	featured_sets = 0
	free_picks_used = 0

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

func get_tier(id: StringName, fallback: int = 0) -> int:
	return tiers.get(id, fallback)

## Puts a slotted card into slot_index of its group at level 1, taking out the card that sat there.
## Pure state change, no signal. Returns {"slot_kind", "slot_index", "new_level": 1, "removed": id or &""},
## {} for a stat card, a bad slot or a card already in a slot.
func swap_in(data: SkillData, slot_index: int) -> Dictionary:
	if data == null or not data.is_slotted():
		return {}
	var slots := _slot_array(data.kind)
	if slot_index < 0 or slot_index >= slots.size() or slots.has(data.id):
		return {}
	var removed := slots[slot_index]
	if removed != &"":
		levels.erase(removed)
		tiers.erase(removed)
	slots[slot_index] = data.id
	levels[data.id] = 1
	return {
		"slot_kind": StringName(SkillData.Kind.keys()[data.kind]),
		"slot_index": slot_index,
		"new_level": 1,
		"removed": removed,
	}

func _slot_array(kind: SkillData.Kind) -> Array[StringName]:
	return active if kind == SkillData.Kind.ACTIVE else passive

func to_dict() -> Dictionary:
	return {
		"active": active.duplicate(),
		"passive": passive.duplicate(),
		"levels": levels.duplicate(),
		"flags": flags.duplicate(),
		"picks_used": picks_used,
		"rerolls_used": rerolls_used,
		"featured_sets": featured_sets,
		"free_picks_used": free_picks_used,
		"tiers": tiers.duplicate(),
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
	rerolls_used = int(d.get("rerolls_used", 0))
	featured_sets = int(d.get("featured_sets", 0))
	free_picks_used = int(d.get("free_picks_used", 0))
	var saved_tiers: Dictionary = d.get("tiers", {})
	for key in saved_tiers:
		tiers[StringName(key)] = int(saved_tiers[key])
