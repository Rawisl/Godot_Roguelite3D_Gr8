class_name SkillMetaConfig
extends Resource
## Numbers of the skill card meta levels: the shards each level costs and what each level adds to a
## skill held in a run. Hand written (data/config/skill_meta_config.tres).

## Shards to reach level 1, 2, ...; its size is the top level.
@export var shard_costs: PackedInt32Array = PackedInt32Array([2, 4, 8, 16, 32])
## Damage added per level, by the tier of the card: C, B, A, S.
@export var damage_step_by_tier: PackedFloat32Array = PackedFloat32Array([0.03, 0.04, 0.06, 0.08])
## Area and duration added per level.
@export var area_step: float = 0.08
@export var duration_step: float = 0.08
## Keys of SkillData.values that are an area (radius, width, length) and a duration. The "_high"
## row of a key follows the key.
@export var area_keys: Array[StringName] = [&"radius", &"width", &"range", &"burst_radius", &"reach"]
@export var duration_keys: Array[StringName] = [&"duration", &"burn_duration", &"burn_time", &"pool_time", &"slow_time", &"taunt_time", &"stun"]
## Extra keys one skill grows per level: skill id -> {key: share added per level}.
@export var extra_steps: Dictionary = {}
## Cards every account owns from the start.
@export var starter_cards: Array[StringName] = []
@export var pool_min: int = 20
@export var pool_max: int = 24
## Least cards of each rarity tier the pool holds (C, B, A, S). The offer rolls the tier first, so a
## tier left out or cut to one card would turn its rolls into another tier or into that one card.
@export var pool_tier_min: PackedInt32Array = PackedInt32Array([5, 5, 5, 2])
## Weight of a card the account does not own yet next to an owned one in the same tier.
@export var unowned_weight: float = 2.0
## Prestige a duplicate of a card at the top level pays.
@export var prestige_per_maxed_duplicate: int = 20


## Least cards of the tier the pool holds; 0 for a tier without a row.
func tier_min(tier: int) -> int:
	return pool_tier_min[tier] if tier >= 0 and tier < pool_tier_min.size() else 0


func max_level() -> int:
	return shard_costs.size()


## Shards the next level costs; 0 at the top level.
func shards_to_next(level: int) -> int:
	return shard_costs[level] if level >= 0 and level < shard_costs.size() else 0


func damage_mult(tier: int, level: int) -> float:
	if damage_step_by_tier.is_empty():
		return 1.0
	return 1.0 + damage_step_by_tier[clampi(tier, 0, damage_step_by_tier.size() - 1)] * clampi(level, 0, max_level())


func area_mult(level: int) -> float:
	return 1.0 + area_step * clampi(level, 0, max_level())


func duration_mult(level: int) -> float:
	return 1.0 + duration_step * clampi(level, 0, max_level())


## The factor a key of a skill grows by at a level: an area key by area_mult, a duration key by
## duration_mult, a key of extra_steps by its own step, every other key (the damage keys too) by 1.
func key_mult(skill_id: StringName, key: StringName, level: int) -> float:
	var base := StringName(String(key).trim_suffix("_high"))
	if base in area_keys:
		return area_mult(level)
	if base in duration_keys:
		return duration_mult(level)
	var extra: Dictionary = extra_steps.get(skill_id, {})
	if extra.has(base):
		return 1.0 + float(extra[base]) * clampi(level, 0, max_level())
	return 1.0


## A copy of the skill with its areas and durations grown for the level. The damage keys are not
## touched (the caster multiplies the damage with damage_mult). Level 0 gives the skill itself.
func boost(data: SkillData, level: int) -> SkillData:
	if data == null or level <= 0:
		return data
	var grown: Dictionary[StringName, PackedFloat32Array] = {}
	for key in data.values:
		var mult := key_mult(data.id, key, level)
		var row: PackedFloat32Array = data.values[key].duplicate()
		for i in row.size():
			row[i] *= mult
		grown[key] = row
	var copy := data.duplicate() as SkillData
	copy.values = grown
	return copy
