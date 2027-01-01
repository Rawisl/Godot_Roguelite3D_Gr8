extends Node3D
## Run headless: godot --headless res://tests/test_map_rosters_runner.tscn
## The waves of maps 2, 3 and 4: blocks of three waves that each lean on one kind of monster, within what a wave may
## send, paying what the rosters before them paid, and each kind with cards that answer it.

const MAPS: Array[String] = ["cave", "inferno", "dark_point"]
## The monsters each block of three waves leans on; an empty block mixes them all.
const BLOCKS := {
	"cave": [[&"bone_miner"], [&"ice_spider", &"ice_bat"], [&"frost_archer", &"frost_mage", &"spider_rider"],
			[&"frost_slime", &"bone_bomber"], [&"jade_guard", &"haunted_armour"], [&"snow_troll", &"fallen_barbarian"]],
	"inferno": [[&"fire_slime"], [&"ash_wolf", &"cinder_spider", &"ember_wasp"], [&"cinder_beetle", &"magma_crab"],
			[&"flame_elemental", &"spore_fiend"], [&"ash_wolf", &"ember_wasp", &"crimson_elemental"],
			[&"ember_golem", &"fire_golem", &"lava_elemental", &"basalt_golem"]],
	"dark_point": [[&"offerling"], [&"mana_leech", &"blade_breaker"], [&"meteor_caller", &"pillar_stalker", &"portal_warden"],
			[&"corpse_pile", &"life_trader"], [&"living_furnace", &"ward_bearer", &"blade_breaker"], []],
}
## Health a unit really takes to put down, where its base_hp says too little.
const TOUGHNESS := {&"frost_slime": 420, &"haunted_armour": 300, &"ash_wolf": 120}
## Units an event adds to a wave of a map.
const EVENT_UNITS := {"cave": {11: 7}, "inferno": {3: 2, 4: 2, 5: 2, 6: 2, 7: 2, 8: 2, 9: 2, 10: 2, 11: 2, 12: 2, 13: 2,
		14: 2, 15: 2, 16: 2, 17: 2, 18: 2}, "dark_point": {}}
## Gold and XP each wave paid before the rosters changed, at 1x, children and dropped riders counted.
const PAID := {
	"cave": [[90, 10], [96, 14], [126, 20], [147, 27], [202, 40], [239, 51], [253, 52], [299, 58], [281, 64], [344, 66],
			[281, 66], [308, 72], [347, 73], [348, 80], [439, 94], [438, 95], [337, 79], [392, 95]],
	"inferno": [[60, 12], [77, 17], [91, 21], [124, 30], [147, 36], [156, 37], [176, 44], [210, 52], [258, 62], [242, 57],
			[274, 69], [290, 70], [299, 71], [268, 64], [316, 77], [320, 74], [320, 77], [356, 87]],
	"dark_point": [[75, 16], [80, 18], [88, 19], [101, 22], [116, 26], [136, 30], [159, 36], [194, 43], [208, 46], [162, 37],
			[207, 45], [225, 49], [269, 62], [237, 55], [273, 66], [267, 62], [271, 65], [346, 76]],
}
## The cards of the common and second tiers that answer each kind.
const ANSWERS := {
	"swarm": [&"ground_pound", &"firebomb", &"whirlwind", &"blade_tempest", &"torrent", &"aftershock"],
	"rush": [&"sky_blade", &"chain_bolt", &"ice_lotus", &"mirror_fox", &"torrent", &"frost_edge"],
	"ranged": [&"fox_fire", &"wind_step", &"triple_dash", &"after_image", &"spell_echo"],
	"on_death": [&"sword_wave", &"fox_fire", &"firebomb", &"chain_bolt", &"corpse_blast"],
	"armour": [&"firebomb", &"sky_blade", &"sword_wave", &"triple_dash", &"fourth_edge"],
	"heavy": [&"sky_blade", &"sword_wave", &"whirlwind", &"lightning_strike"],
}
## Cards that gained monsters of the inferno to answer.
const INFERNO_CARDS: Array[StringName] = [&"aftershock", &"kill_streak", &"perfect_rhythm", &"spirit_charge", &"elemental_resonance"]

var _passed := 0
var _failed := 0


func _ready() -> void:
	for map in MAPS:
		test_map(map)
	test_answers()
	await test_inferno_counters()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _spawner(map: String) -> WaveManager:
	var game: Dictionary = (load("res://levels/%s/%s_game.gd" % [map, map]) as GDScript).get_script_constant_map()
	var waves := WaveManager.new()
	waves.set_process(false)
	waves.set_physics_process(false)
	waves.wave_script = game.WAVES
	waves.wave_table = game.TABLE
	# The dark point calls its units demons.
	waves.enemy_scenes.merge(game.get("UNITS", game.get("DEMONS", {})), true)
	waves.boss_scenes.merge(game.BOSSES, true)
	return waves


func _counts(units: Array[Dictionary]) -> Dictionary:
	var out := {}
	for unit in units:
		out[unit.id] = int(out.get(unit.id, 0)) + 1
	return out


func test_map(map: String) -> void:
	var waves := _spawner(map)
	var too_many: PackedStringArray = []
	var off_kind: PackedStringArray = []
	var crowd: PackedStringArray = []
	var boss_bad: PackedStringArray = []
	var paid_bad: PackedStringArray = []
	var seen := {}
	var opening: Array = BLOCKS[map][0] + BLOCKS[map][1] + BLOCKS[map][2]
	var boss: StringName = waves.boss_scenes.keys()[0]
	for wave in range(1, GameConfig.victory_wave + 1):
		var sent := _counts(waves.call(&"_scripted_units", wave, waves.get_count_mult(wave)))
		var total := 0
		for id: StringName in sent:
			total += sent[id]
		if sent.size() > 5 or total + EVENT_UNITS[map].get(wave, 0) > 30:
			too_many.append("w%d %d of %d kinds" % [wave, total, sent.size()])
		for id: StringName in sent:
			if not seen.has(id) and sent[id] > 8 and id not in opening:
				crowd.append("w%d %d %s" % [wave, sent[id], id])
			seen[id] = true
		var kind: Array = BLOCKS[map][(wave - 1) / 3]
		if not kind.is_empty():
			var all := 0.0
			var own := 0.0
			for row: Dictionary in waves.wave_script.get_wave(wave):
				var health: float = row.count * TOUGHNESS.get(row.enemy_type, waves.get_enemy_data(row.enemy_type).base_hp)
				all += health
				if row.enemy_type in kind:
					own += health
			if own < 0.45 * all:
				off_kind.append("w%d %.0f%%" % [wave, 100.0 * own / maxf(all, 1.0)])
		if (wave >= 3 and wave <= 15) or wave == GameConfig.victory_wave:
			waves.fixed_bosses = {wave: boss}
			var escorts := _counts(waves.generate_wave_composition(wave, 7))
			var facing := 0
			for id: StringName in escorts:
				if waves.boss_scenes.has(id):
					continue
				var data := waves.get_enemy_data(id)
				if not data.ignores_hero:
					facing += 1
				if data.is_ranged and escorts[id] > 14:
					boss_bad.append("w%d %d %s" % [wave, escorts[id], id])
			if facing < 2:
				boss_bad.append("w%d %d kinds face the commander" % [wave, facing])
			waves.fixed_bosses = {}
		var worth: Vector4 = waves.call(&"_wave_worth", wave)
		var share := waves.wave_script.get_reward_share(wave)
		var gold := worth.x
		var xp := worth.y
		for row: Dictionary in waves.wave_script.get_wave(wave):
			var children: Array = []
			if row.enemy_type == &"frost_slime":
				children = [[&"frost_slime_medium", 2], [&"frost_slime_small", 4]]
			elif row.enemy_type == &"spider_rider":
				children = [[&"frost_archer", 1]]
			for child: Array in children:
				var data := waves.get_enemy_data(child[0])
				gold += row.count * child[1] * data.gold_reward * share.x
				xp += row.count * child[1] * data.xp_value * share.y
		var paid: Array = PAID[map][wave - 1]
		if absf(gold - paid[0]) > paid[0] * 0.01 or absf(xp - paid[1]) > paid[1] * 0.01:
			paid_bad.append("w%d %.1f/%.1f for %d/%d" % [wave, gold, xp, paid[0], paid[1]])
	assert_true(too_many.is_empty(), "%s: five kinds and thirty units a wave at most %s" % [map, ", ".join(too_many)])
	assert_true(off_kind.is_empty(), "%s: every wave of a block leans on its kind %s" % [map, ", ".join(off_kind)])
	assert_true(crowd.is_empty(), "%s: a monster is met first in small numbers %s" % [map, ", ".join(crowd)])
	assert_true(boss_bad.is_empty(), "%s: a boss brings monsters that face the commander %s" % [map, ", ".join(boss_bad)])
	assert_true(paid_bad.is_empty(), "%s: every wave pays what it paid before %s" % [map, ", ".join(paid_bad)])
	var same: PackedStringArray = []
	for i in range(1, BLOCKS[map].size()):
		if not BLOCKS[map][i].is_empty() and BLOCKS[map][i] == BLOCKS[map][i - 1]:
			same.append(str(i))
	assert_true(same.is_empty(), "%s: a block leans on another kind than the one before" % map)
	waves.free()


func test_answers() -> void:
	var rewards := load("res://data/config/reward_config.tres") as RewardConfig
	for kind: String in ANSWERS:
		var early := 0
		for id: StringName in ANSWERS[kind]:
			if ResourceLoader.exists("res://data/skills/%s.tres" % id) and rewards.card_tiers.get(id, RewardConfig.Tier.C) <= 1:
				early += 1
		assert_true(early >= 2, "%s: at least two cards of the first tiers answer it (%d)" % [kind, early])


func test_inferno_counters() -> void:
	var waves := _spawner("inferno")
	add_child(waves)
	waves.add_to_group(&"wave_manager")
	for id in INFERNO_CARDS:
		var card := load("res://data/skills/%s.tres" % id) as SkillData
		assert_true(SkillText.counters(card, get_tree()) != "" and not card.counters.has(&"ember_wasp"), "%s: says what it answers on the inferno" % id)
	assert_true(SkillText.counters(load("res://data/skills/spell_echo.tres") as SkillData, get_tree()) == "", "spell_echo answers nothing there")
	var commander: CharacterBody3D = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	add_child(commander)
	commander.set_physics_process(false)
	await get_tree().process_frame
	var runner: PassiveRunner = commander.passive_runner
	runner.set_card_level(&"elemental_resonance", 1)
	var card := runner.get_effect(&"elemental_resonance") as ElementalResonancePassive
	assert_true(not commander.apply_slow_status() and card.is_active(), "the resonance takes the slow of the spores")
	commander.queue_free()
	waves.queue_free()
