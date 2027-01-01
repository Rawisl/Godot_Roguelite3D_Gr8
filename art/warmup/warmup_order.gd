class_name WarmupOrder
extends RefCounted
## Says how early in a run a warm-up file can show, so the warm-ups draw the soonest first and, where shaders can compile
## while the game goes on, leave the rest to the fight (LateWarmup): a card by its rarity tier, an enemy's effect by the
## first wave of the map's script that sends it. A file that names neither can show at once.

const REWARDS: RewardConfig = preload("res://data/config/reward_config.tres")
## Wave from which cards of each tier (C, B, A, S) are to be expected. C and B are on offer from the first levels on; A needs
## level 20 and S level 40 (RewardConfig.rarity_weights).
const TIER_WAVES: Array[int] = [1, 3, 8, 12]
## What shows up to this wave is drawn behind the loading screen; what comes later can wait for the fight.
const OPENING_WAVES := 5


## First wave that can show the file, `unnamed` for one that names no card and no enemy of the script (null: no map is open).
static func first_wave(path: String, list: ShaderWarmupList, script: WaveScript, unnamed := 1) -> int:
	var file := path.get_file()
	var first := 0
	for cards: Dictionary in [list.skill_files, list.passive_files]:
		for id: StringName in cards:
			for start: String in cards[id]:
				if file.begins_with(start) and path.get_base_dir() + "/" in ShaderWarmupList.SKILL_FOLDERS:
					# Two cards may draw one file: the sooner one counts.
					var wave := card_wave(id)
					first = wave if first == 0 else mini(first, wave)
	if first > 0:
		return first
	return _enemy_wave(file, script, unnamed)


static func card_wave(id: StringName) -> int:
	return TIER_WAVES[clampi(REWARDS.tier_of(id), 0, TIER_WAVES.size() - 1)]


static func is_late(wave: int) -> bool:
	return wave > OPENING_WAVES


## The same files, the soonest first; those of one wave keep their order.
static func sorted(part: ShaderWarmupList, list: ShaderWarmupList, script: WaveScript, unnamed := 1) -> ShaderWarmupList:
	var out := ShaderWarmupList.new()
	for kind: StringName in [&"scenes", &"shader_files", &"code_built_scripts"]:
		var by_wave: Dictionary[int, PackedStringArray] = {}
		for path: String in part.get(kind):
			var wave := first_wave(path, list, script, unnamed)
			var files: PackedStringArray = by_wave.get(wave, PackedStringArray())
			files.append(path)
			by_wave[wave] = files
		var waves := by_wave.keys()
		waves.sort()
		var ordered := PackedStringArray()
		for wave: int in waves:
			ordered.append_array(by_wave[wave])
		out.set(kind, ordered)
	return out


## Takes the shader files that can wait for the fight out of part and returns them. Scenes stay: building one takes longer
## than a frame of the fight has.
static func take_late(part: ShaderWarmupList, list: ShaderWarmupList, script: WaveScript) -> ShaderWarmupList:
	var late := ShaderWarmupList.new()
	var soon := PackedStringArray()
	for path in part.shader_files:
		if is_late(first_wave(path, list, script)):
			late.shader_files.append(path)
		else:
			soon.append(path)
	part.shader_files = soon
	return late


## The longest enemy id in the file name decides: spider_rider is no rider.
static func _enemy_wave(file: String, script: WaveScript, unnamed: int) -> int:
	if script == null:
		return unnamed
	var name := ""
	var first := unnamed
	for i in mini(script.enemy_ids.size(), script.wave_of_entry.size()):
		var id := String(script.enemy_ids[i])
		if id.length() < name.length() or not file.contains(id):
			continue
		first = script.wave_of_entry[i] if id != name else mini(first, script.wave_of_entry[i])
		name = id
	return first
