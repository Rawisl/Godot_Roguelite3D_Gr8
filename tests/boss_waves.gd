extends RefCounted
## Waves for tests that need to know them: a boss every five waves, then the victory wave, and a script whose
## first waves have no undead, which would stand up again. A run draws its own bosses (BossSchedule).

const FIVES: Dictionary[int, StringName] = {5: &"gatebreaker", 10: &"white_bone", 15: &"iron_wall", 18: &"night_blade"}


## Gives a wave manager both. Call it before the manager enters the tree.
static func fix(waves: WaveManager) -> void:
	waves.fixed_bosses = FIVES
	var script := waves.wave_script.duplicate() as WaveScript
	var ids := script.enemy_ids.duplicate()
	for i in ids.size():
		if ids[i] == &"undead" and script.wave_of_entry[i] <= 10:
			ids[i] = &"grunt"
	script.enemy_ids = ids
	waves.wave_script = script


## Gold the boss of a wave pays by itself, before any bonus.
static func boss_gold(wave: int) -> float:
	var waves := WaveManager.new()
	fix(waves)
	var worth := waves._wave_worth(wave).x
	waves.free()
	return worth * GameConfig.wave_rewards.get_gold_mult(wave) * GameConfig.boss_gold_share * GameConfig.boss_reward_share
