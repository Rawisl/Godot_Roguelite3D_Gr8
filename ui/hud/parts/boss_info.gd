class_name BossInfo
extends RefCounted
## Boss lookups of the boss bar.

## The boss with this id: of the list, else of data/bosses; the first one when the id is empty or unknown.
static func find(bosses: Array[BossData], boss_id: StringName) -> BossData:
	for data in bosses:
		if data != null and data.id == boss_id:
			return data
	var known := BossData.find(boss_id) if boss_id != &"" else null
	if known != null:
		return known
	return bosses[0] if not bosses.is_empty() else null

## ARMORED, TRANSITION or EXPOSED as sent on EventBus; an unknown name counts as ARMORED.
static func phase_from_name(phase: StringName) -> Enums.BossPhase:
	var index := Enums.BossPhase.keys().find(String(phase))
	return index as Enums.BossPhase if index >= 0 else Enums.BossPhase.ARMORED
