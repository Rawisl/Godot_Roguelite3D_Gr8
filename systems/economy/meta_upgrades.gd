class_name MetaUpgrades
extends RefCounted
## The permanent meta shop upgrades and what their levels add to a run. Static only:
## the shop service, the save clamp and run loading read the same data from here.

const COMMANDER_LEVEL_CAP: ShopItem = preload("res://data/config/meta_shop/cmd_level_cap.tres")

## In shop order.
const ITEMS: Array[ShopItem] = [
	preload("res://data/config/meta_shop/fort_hp.tres"),
	preload("res://data/config/meta_shop/gold_pct.tres"),
	preload("res://data/config/meta_shop/cmd_hp.tres"),
	preload("res://data/config/meta_shop/emg_repair.tres"),
	COMMANDER_LEVEL_CAP,
	preload("res://data/config/meta_shop/extra_towers.tres"),
	preload("res://data/config/meta_shop/start_gold.tres"),
	preload("res://data/config/meta_shop/start_level.tres"),
	preload("res://data/config/meta_shop/free_cards.tres"),
	preload("res://data/config/meta_shop/start_potions.tres"),
	preload("res://data/config/meta_shop/free_rerolls.tres"),
	preload("res://data/config/meta_shop/swap_cooldown.tres"),
	preload("res://data/config/meta_shop/fall_cost.tres"),
	preload("res://data/config/meta_shop/revive_buff.tres"),
]
const FORTRESS_STATS: FortressStats = preload("res://data/config/fortress_stats.tres")
const COMMANDER_STATS: CharacterStats = preload("res://data/config/commander_stats.tres")

## Null when the id is not one of the shop items.
static func find_item(item_id: StringName) -> ShopItem:
	for item in ITEMS:
		if item.id == item_id:
			return item
	return null

## Max level per item id, keyed by String like meta.levels in the save.
static func get_max_levels() -> Dictionary:
	var result := {}
	for item in ITEMS:
		if not item.repeatable:
			result[String(item.id)] = item.get_max_level()
	return result

static func get_commander_level_cap(rank: int = 0) -> int:
	var cap := COMMANDER_LEVEL_CAP.get_effect(rank)
	if cap >= float(ShopItem.MAX_INT):
		return ShopItem.MAX_INT
	return maxi(1, int(cap))

## Values for RunConfig.create_default (its p_meta) from the saved meta.levels. The effect
## steps in the shop data are display numbers (percent or points), so they are divided here.
static func get_run_modifiers(levels: Dictionary) -> Dictionary:
	var fort_add := _effect_added(&"FORT_HP", levels)
	var cmd_add := _effect_added(&"CMD_HP", levels)
	var emg_add := _effect_added(&"EMG_REPAIR", levels)
	var gold_add := _effect_added(&"GOLD_PCT", levels)
	var towers_add := _effect_added(&"EXTRA_TOWERS", levels)
	var start_gold_add := _effect_added(&"START_GOLD", levels)
	return {
		"fortress_max_hp": roundi(FORTRESS_STATS.max_hp * (1.0 + fort_add / 100.0)),
		"commander_max_hp": float(COMMANDER_STATS.commander_max_hp) + cmd_add,
		"commander_level_cap": get_commander_level_cap(int(levels.get(String(COMMANDER_LEVEL_CAP.id), 0))),
		"emg_repair_heal_pct": GameConfig.emg_repair_base_heal_pct + emg_add / 100.0,
		"gold_pct_meta": gold_add / 100.0,
		# Extra free tower placements; RunConfig caps the total at GameConfig.tower_placements_max.
		"extra_tower_placements": roundi(towers_add),
		# Flat gold at the start of a run, on top of the base; the GOLD_PCT bonus does not apply to it.
		"starting_gold": GameConfig.starting_gold + roundi(start_gold_add),
		# Commander level the run starts at, and the first reward cards that cost nothing.
		"start_level": roundi(_effect_added(&"START_LEVEL", levels)),
		"free_cards": roundi(_effect_added(&"FREE_CARDS", levels)),
		# Healing potions carried into the run and the first rerolls that cost nothing.
		"start_potions": roundi(_effect_added(&"START_POTIONS", levels)),
		"free_rerolls": roundi(_effect_added(&"FREE_REROLLS", levels)),
		# The shop data lists the seconds of the cooldown, so what it adds is below 0.
		"weapon_swap_cooldown": maxf(0.0, GameConfig.weapon_swap_cooldown + _effect_added(&"SWAP_COOLDOWN", levels)),
		# Share of the Fortress's price for a fall that is still paid, and seconds on top of the revive buff.
		"fall_cost_mult": 1.0 - _effect_added(&"FALL_COST", levels) / 100.0,
		"revive_buff_add": _effect_added(&"REVIVE_BUFF", levels),
	}

## What the saved level of an item adds on top of level 0, in the item's display unit.
static func _effect_added(item_id: StringName, levels: Dictionary) -> float:
	var item := find_item(item_id)
	if item == null:
		return 0.0
	var level := int(levels.get(String(item_id), 0))
	return item.get_effect(level) - item.get_effect(0)
