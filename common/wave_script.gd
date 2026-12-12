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


## Which appearance of boss_id the boss of `wave` is: 1 on the first wave of the script that
## brings it in, 2 on the next. Waves after the script count every boss wave (a multiple of
## boss_wave_interval) as one more appearance. Returns 0 when the script never brings boss_id in.
func get_boss_appearance(boss_id: StringName, wave: int, boss_wave_interval: int) -> int:
	var last_wave := get_last_wave()
	var appearance := 0
	for scripted_wave in range(1, mini(wave, last_wave) + 1):
		for entry in get_wave(scripted_wave):
			if entry.enemy_type == boss_id and not entry.is_escort:
				appearance += 1
				break
	if appearance == 0:
		return 0
	var interval := maxi(1, boss_wave_interval)
	if wave > last_wave:
		appearance += wave / interval - last_wave / interval
	return appearance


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
