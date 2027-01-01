extends Node

## Softening of unit damage on the commander from wave 10 on (late_damage_commander in balance.xlsx); the endless formula has none.
const LATE_DAMAGE := 0.9

# Units each block of three waves may use.
const BLOCK_TYPES: Array = [
	"grunt archer suicide_squad",
	"undead archer grunt suicide_squad",
	"assassin archer undead suicide_squad grunt",
	"rider captain assassin archer undead suicide_squad",
	"sniper brute archer assassin rider captain undead",
	"knight brute sniper assassin captain rider undead archer",
]
# Units each wave sends, once ScaleConfig.enemy_count_mult has grown the counts of the script.
const SENT: Array[Dictionary] = [
	{&"grunt": 20},
	{&"grunt": 25, &"archer": 10},
	{&"grunt": 15, &"archer": 10, &"suicide_squad": 4},
	{&"undead": 10, &"archer": 15, &"suicide_squad": 10},
	{&"undead": 20, &"archer": 15},
	{&"undead": 8, &"suicide_squad": 11, &"archer": 6, &"grunt": 4},
	{&"assassin": 6, &"undead": 10, &"archer": 10, &"suicide_squad": 4},
	{&"assassin": 7, &"undead": 7, &"archer": 10, &"suicide_squad": 6},
	{&"assassin": 15, &"archer": 7, &"suicide_squad": 7},
	{&"rider": 8, &"assassin": 10, &"archer": 6, &"suicide_squad": 6},
	{&"captain": 3, &"rider": 13, &"assassin": 13},
	{&"rider": 14, &"captain": 4, &"assassin": 6},
	{&"sniper": 6, &"brute": 8, &"assassin": 8, &"rider": 8},
	{&"captain": 4, &"undead": 6, &"sniper": 10, &"brute": 4, &"rider": 6},
	{&"assassin": 4, &"rider": 7, &"captain": 4, &"sniper": 7, &"brute": 7},
	{&"knight": 3, &"brute": 8, &"assassin": 7, &"captain": 4, &"rider": 7},
	{&"knight": 10, &"brute": 8, &"assassin": 11},
	{&"knight": 6, &"rider": 7, &"captain": 7, &"brute": 7},
]
# Wave in which each unit type first comes.
const FIRST_WAVE: Dictionary = {
	&"grunt": 1, &"archer": 2, &"suicide_squad": 3, &"undead": 4, &"assassin": 7,
	&"rider": 10, &"captain": 11, &"sniper": 13, &"brute": 13, &"knight": 16,
}
const ENEMY_IDS: Array[StringName] = [
	&"grunt", &"archer", &"brute", &"sniper", &"rider",
	&"assassin", &"suicide_squad", &"captain", &"knight", &"undead",
]
const NEW_TRAITS: Dictionary = {
	&"assassin": &"stealth", &"suicide_squad": &"explode",
	&"captain": &"explode", &"knight": &"undying", &"undead": &"revive",
}

var passes := 0
var fails := 0
var waves: WaveScript
var scale: ScaleConfig
var bosses: Dictionary = {}
var enemies: Dictionary = {}


func _ready() -> void:
	waves = load("res://data/waves/wave_script.tres") as WaveScript
	scale = load("res://data/config/scale_config.tres") as ScaleConfig
	if waves == null or scale == null:
		assert_true(false, "WaveScript and ScaleConfig load")
	else:
		for file in DirAccess.get_files_at("res://data/bosses"):
			if file.ends_with(".tres"):
				var resource := load("res://data/bosses".path_join(file)) as BossData
				if resource != null:
					bosses[resource.id] = resource
		for identifier in ENEMY_IDS:
			enemies[identifier] = load("res://data/enemies/%s.tres" % identifier) as EnemyData
		test_wave_types_follow_blocks()
		test_script_names_no_boss()
		test_boss_moveset_follows_the_run()
		test_every_enemy_row_has_data()
		test_new_enemy_traits()
		test_waves_send_the_set_units()
		test_shares_follow_the_wave()
		test_wave_stays_under_the_unit_cap()
		test_coefficients_climb()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] ", label)
	else:
		fails += 1
		print("[FAIL] ", label)


func test_wave_types_follow_blocks() -> void:
	var first_seen: Dictionary = {}
	for wave in range(1, GameConfig.victory_wave + 1):
		var allowed := str(BLOCK_TYPES[floori((wave - 1) / 3.0)]).split(" ", false)
		var in_block := true
		for entry in waves.get_wave(wave):
			var id: StringName = entry.enemy_type
			if not first_seen.has(id):
				first_seen[id] = wave
			if not bosses.has(id) and not allowed.has(str(id)):
				in_block = false
		assert_true(in_block, "Wave %d only uses the units of its block" % wave)
	for id: StringName in FIRST_WAVE:
		assert_true(first_seen.get(id, 0) == FIRST_WAVE[id], "%s first comes in wave %d" % [id, FIRST_WAVE[id]])


## Which waves bring a boss is drawn for each run (BossSchedule).
func test_script_names_no_boss() -> void:
	assert_true(waves.get_last_wave() == GameConfig.victory_wave, "The script ends on the victory wave")
	var named := waves.enemy_ids.filter(func(id: StringName) -> bool: return bosses.has(id))
	assert_true(named.is_empty() and waves.escorts.count(1) == 0, "It names no boss and no escort")


func test_boss_moveset_follows_the_run() -> void:
	var data := bosses.get(&"bulwark") as BossData
	assert_true(data != null, "Bulwark boss data loads")
	if data == null:
		return
	var scene := load("res://entities/enemy/bulwark.tscn") as PackedScene
	var bulwark := scene.instantiate() as Bulwark
	add_child(bulwark)
	bulwark.set_physics_process(false)
	bulwark.set_process(false)
	var expected := {3: 1, 9: 2, 15: 3}
	for wave in expected:
		bulwark.spawn_wave = wave
		var appearance := bulwark.get_moveset_appearance()
		assert_true(appearance == expected[wave], "A Bulwark on wave %d has the moves of stage %d" % [wave, expected[wave]])
		var stomp_x3 := appearance >= data.triple_stomp_unlock_appearance
		var combo := appearance >= data.combo_unlock_appearance
		assert_true(stomp_x3, "Wave %d: Stomp x3 is there from the first boss on" % wave)
		assert_true(combo, "Wave %d: Combo is there from the first boss on" % wave)
	bulwark.free()


func test_every_enemy_row_has_data() -> void:
	for identifier in ENEMY_IDS:
		var data: EnemyData = enemies.get(identifier)
		assert_true(data != null and data.id == identifier and data.base_hp > 0
			and data.spawn_cost > 0 and data.gold_reward > 0
			and data.prestige_reward > 0 and data.xp_value > 0,
			"%s has positive stats and rewards" % identifier)


func test_new_enemy_traits() -> void:
	for identifier in NEW_TRAITS:
		var data: EnemyData = enemies.get(identifier)
		assert_true(data != null and NEW_TRAITS[identifier] in data.traits
			and data.display_name_key == "enemy.%s" % identifier
			and tr(data.display_name_key) != data.display_name_key,
			"%s has its trait and translated name" % identifier)


func test_waves_send_the_set_units() -> void:
	for wave in range(1, GameConfig.victory_wave + 1):
		var sent := {}
		for entry in waves.get_wave(wave):
			sent[entry.enemy_type] = roundi(entry.count * scale.enemy_count_mult)
		assert_true(sent == SENT[wave - 1], "Wave %d sends %s" % [wave, sent])


## A script without shares pays in full, and the ones of the late script keep their waves when an early one is put before it.
func test_shares_follow_the_wave() -> void:
	var early := load("res://data/waves/beginner_wave.tres") as WaveScript
	assert_true(early.get_reward_share(1) == Vector4.ONE, "A script without shares pays in full")
	assert_true(waves.get_reward_share(GameConfig.victory_wave + 1) == Vector4.ONE, "So does a wave past the script")
	var merged := WaveScript.merged(early, waves, 1)
	assert_true(merged.get_reward_share(1) == Vector4.ONE, "The early wave of a merged script pays in full")
	var kept := true
	for wave in range(2, GameConfig.victory_wave + 1):
		kept = kept and merged.get_reward_share(wave) == waves.get_reward_share(wave)
	assert_true(kept, "The later ones keep their share")


func test_wave_stays_under_the_unit_cap() -> void:
	for wave in range(1, GameConfig.victory_wave + 1):
		var count := 0
		for entry in waves.get_wave(wave):
			count += roundi(entry.count * scale.enemy_count_mult)
		assert_true(count <= GameConfig.wave_max_units, "Wave %d sends %d units" % [wave, count])


func test_coefficients_climb() -> void:
	# They come from the balance targets (tools/balance/model.py) and meet the endless formula at the last wave.
	for wave in range(2, GameConfig.victory_wave + 1):
		assert_true(waves.get_hp_mult(wave) >= waves.get_hp_mult(wave - 1) and waves.get_dmg_mult(wave) >= waves.get_dmg_mult(wave - 1)
				and waves.get_spawn_duration(wave) >= waves.get_spawn_duration(wave - 1) and waves.get_speed_mult(wave) >= waves.get_speed_mult(wave - 1),
				"Wave %d is no softer, shorter or slower than the one before" % wave)
	var last := GameConfig.victory_wave
	var at := last + scale.endless_wave_offset
	assert_true(absf(waves.get_hp_mult(last) - scale.get_hp_mult(at)) < 0.03 and absf(waves.get_dmg_mult(last) - scale.get_dmg_mult(at) * LATE_DAMAGE) < 0.1,
			"The last wave meets the endless formula (%.3f, %.3f)" % [waves.get_hp_mult(last) - scale.get_hp_mult(at), waves.get_dmg_mult(last) - scale.get_dmg_mult(at) * LATE_DAMAGE])
