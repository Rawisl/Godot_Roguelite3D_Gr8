extends Node

# Units each block of five waves may use, boss left out.
const BLOCK_TYPES: Array = [
	"grunt archer suicide_squad",
	"undead archer grunt suicide_squad",
	"assassin archer undead suicide_squad grunt",
	"rider captain assassin archer undead suicide_squad",
	"sniper brute archer assassin rider captain undead",
	"knight sniper assassin captain rider undead archer",
]
# Wave in which each unit type first comes.
const FIRST_WAVE: Dictionary = {
	&"grunt": 1, &"archer": 2, &"suicide_squad": 3, &"undead": 6, &"assassin": 11,
	&"rider": 16, &"captain": 17, &"sniper": 21, &"brute": 21, &"knight": 26,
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
		test_boss_waves()
		test_boss_appearance_per_boss()
		test_boss_appearance_after_script()
		test_boss_appearance_fallback()
		test_boss_moveset_follows_own_appearance()
		test_every_enemy_row_has_data()
		test_new_enemy_traits()
		test_budget_within_10pct()
		test_wave_count_under_max_alive()
		test_coefficients_follow_scale_config()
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
	for wave in range(1, 31):
		var allowed := str(BLOCK_TYPES[floori((wave - 1) / 5.0)]).split(" ", false)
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


func test_boss_waves() -> void:
	for wave in range(1, 31):
		var expected_boss := &""
		if wave % 5 == 0:
			expected_boss = &"bulwark" if floori(wave / 5.0) % 2 == 1 else &"skeletal_centipede"
		var actual_boss := &""
		var boss_count := 0
		var escort_count := 0
		var escort_flags_valid := true
		for entry in waves.get_wave(wave):
			if bosses.has(entry.enemy_type):
				actual_boss = entry.enemy_type
				boss_count += entry.count
				escort_flags_valid = escort_flags_valid and not entry.is_escort
			else:
				if entry.is_escort:
					escort_count += entry.count
				escort_flags_valid = escort_flags_valid and (entry.is_escort == (expected_boss != &""))
		if expected_boss == &"":
			assert_true(boss_count == 0 and escort_count == 0 and escort_flags_valid,
				"Wave %d has no boss or escorts" % wave)
			continue
		assert_true(actual_boss == expected_boss and boss_count == 1
			and escort_count == GameConfig.boss_escort_count and escort_flags_valid,
			"Wave %d has its boss and valid escorts" % wave)


func test_boss_appearance_per_boss() -> void:
	var interval := GameConfig.boss_wave_interval
	var bulwark_waves := [5, 15, 25]
	var centipede_waves := [10, 20, 30]
	for index in range(3):
		assert_true(waves.get_boss_appearance(&"bulwark", bulwark_waves[index], interval) == index + 1,
			"Bulwark on wave %d is appearance %d" % [bulwark_waves[index], index + 1])
		assert_true(waves.get_boss_appearance(&"skeletal_centipede", centipede_waves[index], interval) == index + 1,
			"Centipede on wave %d is appearance %d" % [centipede_waves[index], index + 1])


func test_boss_appearance_after_script() -> void:
	var interval := GameConfig.boss_wave_interval
	assert_true(waves.get_last_wave() == 30, "The script ends on wave 30")
	assert_true(waves.get_boss_appearance(&"bulwark", 30, interval) == 3, "Bulwark still counts 3 on wave 30")
	assert_true(waves.get_boss_appearance(&"bulwark", 35, interval) == 4, "Bulwark on wave 35 is appearance 4")
	assert_true(waves.get_boss_appearance(&"bulwark", 40, interval) == 5, "Bulwark on wave 40 is appearance 5")


func test_boss_appearance_fallback() -> void:
	var interval := GameConfig.boss_wave_interval
	assert_true(WaveScript.new().get_boss_appearance(&"bulwark", 15, interval) == 0,
		"An empty script reports no appearance")
	assert_true(waves.get_boss_appearance(&"barrage", 15, interval) == 0, "A boss the script never names reports none")
	var boss := BossEnemy.new()
	boss.spawn_wave = 15
	assert_true(boss.get_appearance() == 3, "A boss without data falls back to wave / interval")
	boss.free()


func test_boss_moveset_follows_own_appearance() -> void:
	var data := bosses.get(&"bulwark") as BossData
	assert_true(data != null, "Bulwark boss data loads")
	if data == null:
		return
	var scene := load("res://entities/enemy/bulwark.tscn") as PackedScene
	var bulwark := scene.instantiate() as Bulwark
	add_child(bulwark)
	bulwark.set_physics_process(false)
	bulwark.set_process(false)
	var expected := {5: 1, 15: 2, 25: 3}
	for wave in expected:
		bulwark.spawn_wave = wave
		var appearance := bulwark.get_appearance()
		assert_true(appearance == expected[wave], "Bulwark node on wave %d is appearance %d" % [wave, expected[wave]])
		var stomp_x3 := appearance >= data.triple_stomp_unlock_appearance
		var combo := appearance >= data.combo_unlock_appearance
		assert_true(stomp_x3 == (wave >= 15), "Wave %d: Stomp x3 unlocked only from wave 15" % wave)
		assert_true(combo == (wave == 25), "Wave %d: Combo unlocked only on wave 25" % wave)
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


func test_budget_within_10pct() -> void:
	for wave in range(1, 31):
		var cost := 0
		var has_boss := false
		for entry in waves.get_wave(wave):
			if bosses.has(entry.enemy_type):
				has_boss = true
				continue
			var data: EnemyData = enemies.get(entry.enemy_type)
			if data != null:
				cost += entry.count * data.spawn_cost
		# A boss wave sends a fixed number of escorts instead (test_boss_waves).
		if has_boss:
			continue
		var target := float(scale.get_budget(wave))
		var tolerance := 0.1 * target
		assert_true(absf(float(cost) - target) <= tolerance,
			"Wave %d is within its budget" % wave)


func test_wave_count_under_max_alive() -> void:
	for wave in range(1, 31):
		var count := 0
		for entry in waves.get_wave(wave):
			if not bosses.has(entry.enemy_type):
				count += entry.count
		assert_true(count <= GameConfig.max_alive, "Wave %d stays under the living cap" % wave)


func test_coefficients_follow_scale_config() -> void:
	# Spawn time and speed follow the endless formula; health and damage come from the balance targets
	# (tools/balance/model.py), climb wave by wave and meet the formula at the last scripted wave.
	for wave in range(1, 31):
		assert_true(is_equal_approx(waves.get_spawn_duration(wave), scale.get_spawn_duration(wave))
			and is_equal_approx(waves.get_speed_mult(wave), scale.get_speed_mult(wave)),
			"Wave %d follows the scale configuration for spawn time and speed" % wave)
		if wave > 1:
			assert_true(waves.get_hp_mult(wave) >= waves.get_hp_mult(wave - 1)
				and waves.get_dmg_mult(wave) >= waves.get_dmg_mult(wave - 1),
				"Wave %d health and damage do not drop" % wave)
	assert_true(is_equal_approx(waves.get_hp_mult(30), scale.get_hp_mult(30))
		and is_equal_approx(waves.get_dmg_mult(30), scale.get_dmg_mult(30)),
		"Wave 30 health and damage meet the endless formula")
