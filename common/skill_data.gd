class_name SkillData
extends Resource

enum Kind { ACTIVE, PASSIVE, STAT }

## Default height of the area skills' hit volumes: tall enough to touch every hurt part of the biggest boss.
const DEFAULT_HIT_HEIGHT := 8.0

@export var id: StringName
@export var kind: Kind = Kind.ACTIVE
@export var name_key: StringName  # locale key, UI calls tr(name_key)
@export var description_key: StringName
@export var icon: Texture2D
## The icon without its drawn ring, for the places that draw a ring of the card's tier under it
## (reward cards, HUD slots). Empty = those places show icon as it is.
@export var icon_plain: Texture2D
## The plain icon of the higher tier of a skill with a tier pair. Empty = icon_plain at both tiers.
@export var icon_high: Texture2D
@export var damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL  # only read for ACTIVE
@export var tags: Array[StringName] = []
## Height of the hit volume of an area skill, from the feet up. Only read for ACTIVE.
@export var hit_height: float = DEFAULT_HIT_HEIGHT
## A single tier skill comes at one rarity only (the tier of its card): it always plays
## and reads the numbers of the high tier, which are written under the plain keys (no "_high" rows).
@export var single_tier: bool = false
## An instant active skill goes off at the key press and asks nothing of the commander: no cast clip, no root,
## no cut swing, and it may be cast during a swing (Commander._try_skill).
@export var instant: bool = false
## Keys of values that only the higher tier of the pair uses: the detail panel leaves them out of the lower tier's card.
@export var high_only_values: Array[StringName] = []
## 0 = use GameConfig (skill_max_level, or stat_max_stacks for STAT).
@export var max_level_override: int = 0
## Run flag that must be true before the card can be offered, Empty = always.
@export var requires_flag: StringName = &""
## Tower cards: the tower type that must be standing before the card is offered ("" = none) ...
@export var tower_type: StringName = &""
## ... and whether the card upgrades one random standing tower of that type, so it is only offered
## while one of them is below the top level.
@export var tower_upgrade: bool = false
## PASSIVE cards: ids of the enemies the card answers best, over all maps. The reward card names those of the run's map.
@export var counters: Array[StringName] = []
## PASSIVE cards: the PassiveEffect script that plays the card while it sits in a passive slot. Null = none.
@export var passive_effect: Script
## Balance values indexed by key and level. Index 0 is level 1. The damage keys of an active skill
## (damage, wave_damage, dps, ...) are percents of the commander's base damage, read by DamageInfo.skill_hit.
## An active skill held at the high tier of its card pair reads "<key>_high" where there is one
## (get_tier_value); its cooldown comes from its tier (RewardConfig.tier_cooldowns), not from here.
@export var values: Dictionary[StringName, PackedFloat32Array] = {}

func get_max_level() -> int:
	if max_level_override > 0:
		return max_level_override
	return GameConfig.stat_max_stacks if kind == Kind.STAT else GameConfig.skill_max_level

## The value on the skill's tier: "<key>_high" on the high tier when the skill has that row, else key.
func get_tier_value(key: StringName, level: int, high_tier: bool) -> float:
	if high_tier:
		var high_key := StringName(String(key) + "_high")
		if values.has(high_key):
			return get_value(high_key, level)
	return get_value(key, level)

## Level 0 or below means the skill is not owned and gives 0.0; levels past the table read the last value.
func get_value(key: StringName, level: int) -> float:
	if not values.has(key):
		push_warning("SkillData '%s' has no value '%s'" % [id, key])
		return 0.0
	var arr: PackedFloat32Array = values[key]
	if arr.is_empty() or level < 1:
		return 0.0
	return arr[mini(level, arr.size()) - 1]

## ACTIVE and PASSIVE take a slot; STAT only stacks.
func is_slotted() -> bool:
	return kind != Kind.STAT

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id == &"":
		errors.append("empty id")
	var max_level := get_max_level()
	for key in values:
		var size: int = values[key].size()
		if size != max_level:
			errors.append("'%s' has %d values, expected %d" % [key, size, max_level])
	return errors
