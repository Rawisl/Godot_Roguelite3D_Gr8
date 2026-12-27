class_name BossInfo
extends RefCounted
## Boss lookups shared by the boss bar and the boss intro card, so both name the boss and its
## resisted types the same way.

## The boss with this id: of the list, else of data/bosses; the first one when the id is empty or unknown.
static func find(bosses: Array[BossData], boss_id: StringName) -> BossData:
	for data in bosses:
		if data != null and data.id == boss_id:
			return data
	var known := BossData.find(boss_id) if boss_id != &"" else null
	if known != null:
		return known
	return bosses[0] if not bosses.is_empty() else null

## Damage type names the boss resists, joined for one label; empty when none.
static func resist_text(data: BossData) -> String:
	if data == null:
		return ""
	var names: PackedStringArray = []
	for damage_type: int in Enums.DamageType.values():
		if data.resists(damage_type):
			var key := "damage." + Enums.damage_type_key(damage_type).to_lower()
			names.append(TranslationServer.translate(StringName(key)))
	return ", ".join(names)

## ARMORED, TRANSITION or EXPOSED as sent on EventBus; an unknown name counts as ARMORED.
static func phase_from_name(phase: StringName) -> Enums.BossPhase:
	var index := Enums.BossPhase.keys().find(String(phase))
	return index as Enums.BossPhase if index >= 0 else Enums.BossPhase.ARMORED
