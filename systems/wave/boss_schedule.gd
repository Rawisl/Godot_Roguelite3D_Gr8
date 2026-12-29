class_name BossSchedule
extends RefCounted
## Which waves of a run bring a boss, and which one. Between the start and the victory wave a run meets
## GameConfig.mid_boss_min to mid_boss_max bosses, on waves drawn for that run and never closer than
## boss_min_gap; each is another one of the mode's pool (of the wave's
## own stretch of the map, where the mode splits it), so no boss comes twice and some do not come at all. The
## victory wave always has the last boss. Past it a boss comes every boss_wave_interval waves.
## Worked out from the seed alone, so the preview, the spawn and a replay of the seed agree.
##
## An entry is a boss id, or one of the looks of campaign 1's bosses (BossLooks), which are bosses of their own here.


## Most times the waves are drawn again. At worst five of eight draws miss, in the guided run, so this never runs out.
const REDRAWS := 100


## Wave -> entry of every boss up to the victory wave. A guided run has its first boss on first_wave with first_entry.
static func build(run_seed: int, mode: GameModeData, first_wave := 0, first_entry: StringName = &"") -> Dictionary[int, StringName]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "boss_schedule"])
	var pool: Array[StringName] = mode.boss_pool.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	if mode.final_boss != &"":
		pool.erase(mode.final_boss)
	var result: Dictionary[int, StringName] = {}
	# Without a last boss of its own the mode takes one of the pool, so one is always left for it.
	var most := pool.size() - (1 if mode.final_boss == &"" else 0)
	var count := mini(rng.randi_range(GameConfig.mid_boss_min, GameConfig.mid_boss_max), most)
	var from := GameConfig.mid_boss_first_wave
	if first_wave > 0:
		pool.erase(first_entry)
		result[first_wave] = first_entry
		count -= 1
		from = first_wave + GameConfig.boss_min_gap
	var waves := _pick_waves(count, from, GameConfig.mid_boss_last_wave, rng)
	# A draw without a boss on the waves that always have one is made again: every other way stays as likely.
	for i in REDRAWS:
		if _has_sure_boss(waves, first_wave, mode):
			break
		waves = _pick_waves(count, from, GameConfig.mid_boss_last_wave, rng)
	for wave in waves:
		result[wave] = _draw(pool, mode, wave)
	result[GameConfig.victory_wave] = mode.final_boss if mode.final_boss != &"" else _draw(pool, mode, GameConfig.victory_wave)
	return result


## Takes the next boss for wave out of the shuffled pool: one of the wave's stretch (GameModeData.boss_pool_from), or any
## when the mode has no stretches or that one has nobody left.
static func _draw(pool: Array[StringName], mode: GameModeData, wave: int) -> StringName:
	var stretch := 0
	for from in mode.boss_pool_from:
		if from <= wave:
			stretch = maxi(stretch, from)
	for i in pool.size():
		var place := mode.boss_pool.find(pool[i])
		if place >= 0 and place < mode.boss_pool_from.size() and mode.boss_pool_from[place] == stretch:
			return pool.pop_at(i)
	return pool.pop_front()


static func _has_sure_boss(waves: Array[int], first_wave: int, mode: GameModeData) -> bool:
	if mode.sure_boss_to <= 0 or waves.is_empty():
		return true
	var is_sure := func(wave: int) -> bool: return wave >= mode.sure_boss_from and wave <= mode.sure_boss_to
	return is_sure.call(first_wave) or waves.any(is_sure)


## The last boss wave among those that always have one, 0 when there is none.
static func last_sure_wave(schedule: Dictionary[int, StringName], mode: GameModeData) -> int:
	var last := 0
	for wave in schedule:
		if wave >= mode.sure_boss_from and wave <= mode.sure_boss_to:
			last = maxi(last, wave)
	return last


## True for an endless boss wave.
static func is_endless_boss_wave(wave: int) -> bool:
	var past := wave - GameConfig.victory_wave
	return past > 0 and past % maxi(1, GameConfig.boss_wave_interval) == 0


## How many boss waves have come up to and with this one, at least 1.
static func order_of(wave: int, schedule: Dictionary[int, StringName]) -> int:
	var order := 0
	for at in schedule:
		if at <= wave:
			order += 1
	if wave > GameConfig.victory_wave:
		order += floori(float(wave - GameConfig.victory_wave) / float(maxi(1, GameConfig.boss_wave_interval)))
	return maxi(1, order)


## count waves from first to last, boss_min_gap or more apart; fewer when they do not fit. Every way to lay them
## out is as likely: the gaps are taken out, the waves drawn from what is left, and the gaps put back.
static func _pick_waves(count: int, first: int, last: int, rng: RandomNumberGenerator) -> Array[int]:
	var spare := GameConfig.boss_min_gap - 1
	while count > 0 and last - first + 1 - (count - 1) * spare < count:
		count -= 1
	var room: Array[int] = []
	for i in last - first + 1 - maxi(0, count - 1) * spare:
		room.append(first + i)
	var picked: Array[int] = []
	for i in maxi(0, count):
		picked.append(room.pop_at(rng.randi_range(0, room.size() - 1)))
	picked.sort()
	for i in picked.size():
		picked[i] += i * spare
	return picked
