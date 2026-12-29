class_name StructureDamage
extends RefCounted
## Unit hits on the Fortress and the towers. A unit's damage is scaled by the WaveScript dmg_mult,
## which follows the commander's health; a structure takes the hit on the structure_dmg_mult curve
## instead, so the walls do not take that climb, times the unit's own structure_damage_mult and less while it is weakened. True damage, hits with no unit source and Hazard
## room units are left as they are.


## Rescales a unit hit for a structure, in place, and returns it.
static func apply(info: DamageInfo, tree: SceneTree) -> DamageInfo:
	if info == null or info.is_true:
		return info
	var unit := info.source as Enemy
	if unit == null or unit.in_hazard_room:
		return info
	return _scale(info, factor_for_wave(unit.spawn_wave, tree) * unit_factor(unit) * unit.get_weaken_mult())


## The same for the Fortress, where some units hit softer (fortress_factor).
static func apply_fortress(info: DamageInfo, tree: SceneTree) -> DamageInfo:
	if info == null or info.is_true:
		return info
	var unit := info.source as Enemy
	if unit == null or unit.in_hazard_room:
		return info
	return _scale(info, factor_for_wave(unit.spawn_wave, tree) * unit_factor(unit) * fortress_factor(unit) * unit.get_weaken_mult())


static func _scale(info: DamageInfo, factor: float) -> DamageInfo:
	if is_equal_approx(factor, 1.0):
		return info
	info.amount = maxi(1, roundi(float(info.amount) * factor))
	info.raw = float(info.amount)
	return info


## Share of its damage to structures a unit keeps on the Fortress: GameConfig.boss_fortress_damage_mult for a boss,
## Enemy.elite_fortress_factor for any other, times the unit's own EnemyData.fortress_damage_mult.
static func fortress_factor(unit: Enemy) -> float:
	var own := unit.data.fortress_damage_mult if unit.data != null else 1.0
	return own * (GameConfig.boss_fortress_damage_mult if unit.is_boss() else unit.elite_fortress_factor)


## EnemyData.structure_damage_mult of the unit; 1.0 for a unit with no data.
static func unit_factor(unit: Enemy) -> float:
	return unit.data.structure_damage_mult if unit.data != null else 1.0


## structure_dmg_mult over dmg_mult of the wave, from the WaveScript of the wave manager; 1.0
## without one.
static func factor_for_wave(wave: int, tree: SceneTree) -> float:
	if tree == null:
		return 1.0
	var manager := tree.get_first_node_in_group(&"wave_manager")
	var script: WaveScript = manager.get(&"wave_script") if manager != null else null
	return script.get_structure_damage_factor(wave) if script != null else 1.0
