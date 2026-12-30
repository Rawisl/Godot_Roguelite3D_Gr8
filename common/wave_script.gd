class_name WaveScript
extends Resource

@export var wave_of_entry: PackedInt32Array = PackedInt32Array()
@export var enemy_ids: Array[StringName] = []
@export var counts: PackedInt32Array = PackedInt32Array()
@export var escorts: PackedByteArray = PackedByteArray()
## Per-wave arrays use index wave - 1; entry arrays above share the same entry index.
@export var spawn_duration: PackedFloat32Array = PackedFloat32Array()
@export var hp_mult: PackedFloat32Array = PackedFloat32Array()
@export var dmg_mult: PackedFloat32Array = PackedFloat32Array()
@export var speed_mult: PackedFloat32Array = PackedFloat32Array()
## Unit damage multiplier on the Fortress and the towers; dmg_mult is the one on the commander.
@export var structure_dmg_mult: PackedFloat32Array = PackedFloat32Array()
## Share of its kill rewards a unit of the wave pays: gold, and everything else (XP, prestige, Mithril chance). It keeps
## what a wave pays in all when its units are set by hand. Empty: they pay in full.
@export var gold_share: PackedFloat32Array = PackedFloat32Array()
@export var xp_share: PackedFloat32Array = PackedFloat32Array()


## A script that takes waves 1 to last_early from `early` and every later wave from `late`.
static func merged(early: WaveScript, late: WaveScript, last_early: int) -> WaveScript:
	var out := WaveScript.new()
	for source: WaveScript in [early, late]:
		for i in source.wave_of_entry.size():
			if (source.wave_of_entry[i] <= last_early) != (source == early):
				continue
			out.wave_of_entry.append(source.wave_of_entry[i])
			out.enemy_ids.append(source.enemy_ids[i])
			out.counts.append(source.counts[i])
			out.escorts.append(source.escorts[i])
	for row: StringName in [&"spawn_duration", &"hp_mult", &"dmg_mult", &"speed_mult", &"structure_dmg_mult"]:
		var first: PackedFloat32Array = early.get(row)
		var rest: PackedFloat32Array = late.get(row)
		out.set(row, first.slice(0, last_early) + rest.slice(last_early))
	for row: StringName in [&"gold_share", &"xp_share"]:
		var first: PackedFloat32Array = early.get(row).duplicate()
		var known := first.size()
		first.resize(last_early)
		for i in range(known, last_early):
			first[i] = 1.0
		out.set(row, first + (late.get(row) as PackedFloat32Array).slice(last_early))
	return out


func get_wave(wave: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if wave < 1:
		return entries
	var entry_count := mini(wave_of_entry.size(), mini(enemy_ids.size(), mini(counts.size(), escorts.size())))
	for index in range(entry_count):
		if wave_of_entry[index] == wave:
			entries.append({
				"enemy_type": enemy_ids[index],
				"count": counts[index],
				"is_escort": escorts[index] != 0,
			})
	return entries


## Last wave that has entries; waves after it are not scripted.
func get_last_wave() -> int:
	var last := 0
	for wave in wave_of_entry:
		last = maxi(last, wave)
	return last


func get_spawn_duration(wave: int) -> float:
	# The leaderboard floor is real time; a wave lasts at least that long at the top speed.
	return _get_value(spawn_duration, wave, GameConfig.lbd_min_seconds_per_wave * TimeManager.SCALE_MAX)


func get_hp_mult(wave: int) -> float:
	return _get_value(hp_mult, wave, 1.0)


func get_dmg_mult(wave: int) -> float:
	return _get_value(dmg_mult, wave, 1.0)


func get_speed_mult(wave: int) -> float:
	return _get_value(speed_mult, wave, 1.0)


func get_structure_dmg_mult(wave: int) -> float:
	return _get_value(structure_dmg_mult, wave, get_dmg_mult(wave))


## The share as (gold, XP, prestige, Mithril chance).
func get_reward_share(wave: int) -> Vector4:
	var other := _get_value(xp_share, wave, 1.0)
	return Vector4(_get_value(gold_share, wave, 1.0), other, other, other)


## What a unit hit scaled by dmg_mult is multiplied by when it lands on a structure, so the hit
## follows structure_dmg_mult instead. Past the scripted waves the ratio of the last one holds; 1.0
## when the script has no structure row.
func get_structure_damage_factor(wave: int) -> float:
	var last := mini(structure_dmg_mult.size(), dmg_mult.size())
	if last == 0:
		return 1.0
	var w := clampi(wave, 1, last)
	var unit_mult := _get_value(dmg_mult, w, 1.0)
	if unit_mult <= 0.0:
		return 1.0
	return _get_value(structure_dmg_mult, w, unit_mult) / unit_mult


## True when the script has a spawn duration for this wave.
func has_spawn_duration(wave: int) -> bool:
	return wave >= 1 and wave <= spawn_duration.size()


## True when the script has all three multipliers for this wave.
func has_mults(wave: int) -> bool:
	return wave >= 1 and wave <= mini(hp_mult.size(), mini(dmg_mult.size(), speed_mult.size()))


func _get_value(values: PackedFloat32Array, wave: int, fallback: float) -> float:
	if wave < 1 or wave > values.size():
		return fallback
	return snappedf(values[wave - 1], 0.0001)
