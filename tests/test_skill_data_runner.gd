extends Node

## Automated test runner verifying SkillData, RunSkillState, the progression
## signals on EventBus and the sample skill locale keys.

const WHIRLWIND: SkillData = preload("res://data/skills/whirlwind.tres")
const SWORD_WAVE: SkillData = preload("res://data/skills/sword_wave.tres")
const FIREBOMB: SkillData = preload("res://data/skills/firebomb.tres")
const SHARPNESS: SkillData = preload("res://data/skills/sharpness.tres")
const VITALITY: SkillData = preload("res://data/skills/vitality.tres")
const ARMORED: SkillData = preload("res://data/skills/armored.tres")
const LIFESTEAL: SkillData = preload("res://data/skills/lifesteal.tres")
const MASTERY: SkillData = preload("res://data/skills/mastery.tres")
const SKILLS: Array[SkillData] = [WHIRLWIND, SWORD_WAVE, FIREBOMB, SHARPNESS, VITALITY, ARMORED, LIFESTEAL, MASTERY]

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var failed_names: PackedStringArray = []

func _ready() -> void:
	print("\n=======================================================")
	print("       AUTOMATED SKILL DATA RUNNER TEST                ")
	print("=======================================================")

	test_resources_load()
	test_max_level()
	test_get_value()
	test_new_state()
	test_single_tier_default()
	test_take_same_skill()
	test_slots_full()
	test_owned_without_slot()
	test_stat_does_not_slot()
	test_dict_roundtrip()
	test_event_bus_signals()
	test_locale_keys()
	test_skill_text()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")

	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)

func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		failed_names.append(test_name)
		printerr("  [FAIL] %s" % test_name)

func _make_skill(id: StringName, kind: SkillData.Kind) -> SkillData:
	var d := SkillData.new()
	d.id = id
	d.kind = kind
	return d

func test_resources_load() -> void:
	for d in SKILLS:
		assert_true(d is SkillData, "%s loads as SkillData" % d.id)
		assert_true(d.validate().is_empty(), "%s validate() is empty: %s" % [d.id, d.validate()])

func test_max_level() -> void:
	assert_true(WHIRLWIND.get_max_level() == GameConfig.skill_max_level, "skill max level from GameConfig")
	assert_true(VITALITY.get_max_level() == GameConfig.stat_max_stacks, "stat max level from GameConfig")
	var d := _make_skill(&"override", SkillData.Kind.ACTIVE)
	d.max_level_override = GameConfig.skill_max_level + 2
	assert_true(d.get_max_level() == GameConfig.skill_max_level + 2, "max_level_override wins")

func test_get_value() -> void:
	# Expected numbers come from a sample table, not from the balance sheet.
	var sample := _make_skill(&"sample", SkillData.Kind.ACTIVE)
	sample.values = {&"damage": PackedFloat32Array([150.0, 190.0, 230.0]), &"damage_high": PackedFloat32Array([160.0, 200.0, 240.0]),
		&"radius": PackedFloat32Array([4.0, 4.0, 4.0])}
	assert_true(is_equal_approx(sample.get_value(&"damage", 1), 150.0), "damage lv1 = 150%")
	assert_true(is_equal_approx(sample.get_value(&"damage", 2), 190.0), "damage lv2 = 190%")
	assert_true(is_equal_approx(sample.get_value(&"damage", 3), 230.0), "damage lv3 = 230%")
	assert_true(sample.get_value(&"damage", 0) == 0.0, "level 0 gives 0.0 (skill not owned)")
	assert_true(sample.get_value(&"damage", -1) == 0.0, "negative level gives 0.0")
	assert_true(is_equal_approx(sample.get_value(&"damage", 4), 230.0), "level 4 clamps to last")
	assert_true(WHIRLWIND.get_value(&"missing", 1) == 0.0, "missing key returns 0.0")
	assert_true(is_equal_approx(sample.get_tier_value(&"damage", 2, true), 200.0) and is_equal_approx(sample.get_tier_value(&"damage", 2, false), 190.0),
		"the high tier reads the _high row")
	assert_true(is_equal_approx(sample.get_tier_value(&"radius", 1, true), 4.0), "a key with no _high row is the same on both tiers")
	var d := _make_skill(&"bad", SkillData.Kind.PASSIVE)
	d.values = {&"x": PackedFloat32Array([1.0])}
	assert_true(d.validate().size() == 1, "validate flags wrong value count")
	# Passive and stat numbers live in the stat card table, not in SkillData.
	for card: SkillData in [SHARPNESS, VITALITY, ARMORED, LIFESTEAL, MASTERY]:
		assert_true(not card.values.is_empty() and card.validate().is_empty(), "%s has valid balance values" % card.id)

func test_new_state() -> void:
	var s := RunSkillState.new()
	var all_empty := true
	for id in s.active:
		all_empty = all_empty and id == &""
	assert_true(s.active.size() == GameConfig.skill_slots_active, "active sized from GameConfig")
	assert_true(s.passive.size() == GameConfig.skill_slots_passive, "passive sized from GameConfig")
	assert_true(all_empty, "all active slots empty")

func test_single_tier_default() -> void:
	assert_true(not SkillData.new().single_tier, "a skill has two tiers unless it is marked single tier")

func test_take_same_skill() -> void:
	var s := RunSkillState.new()
	var r := s.take(WHIRLWIND)
	assert_true(r == {"slot_kind": &"ACTIVE", "slot_index": 0, "new_level": 1}, "first take -> ACTIVE slot 0 lv1: %s" % r)
	r = s.take(WHIRLWIND)
	assert_true(r.get("new_level") == 2 and r.get("slot_index") == 0, "second take levels up, same slot")
	r = s.take(WHIRLWIND)
	assert_true(r.get("new_level") == 3, "third take -> lv3")
	assert_true(s.take(WHIRLWIND).is_empty(), "fourth take refused")
	assert_true(s.is_maxed(WHIRLWIND), "whirlwind maxed")

func test_slots_full() -> void:
	var s := RunSkillState.new()
	var extras: Array[SkillData] = []
	for i in GameConfig.skill_slots_active:
		var d := _make_skill(StringName("a%d" % i), SkillData.Kind.ACTIVE)
		extras.append(d)
		s.take(d)
	var overflow := _make_skill(&"overflow", SkillData.Kind.ACTIVE)
	assert_true(s.take(overflow).is_empty(), "take refused when slots full")
	assert_true(not s.can_take(overflow), "can_take false when slots full")
	assert_true(s.can_take(extras[0]), "owned skill still can_take below max")
	assert_true(s.free_slot_index(SkillData.Kind.ACTIVE) == -1, "no free active slot")
	assert_true(s.free_slot_index(SkillData.Kind.PASSIVE) == 0, "passive slot still free")
	# Slots do not compact: a hole stays where it is and is filled first.
	s.active[1] = &""
	assert_true(s.free_slot_index(SkillData.Kind.ACTIVE) == 1, "lowest empty index reused")
	assert_true(s.free_slot_index(SkillData.Kind.STAT) == -1, "STAT has no slot")

func test_owned_without_slot() -> void:
	# Restored state where a slotted skill has a level but no slot, with every active slot taken.
	var full: Array[StringName] = []
	for i in GameConfig.skill_slots_active:
		full.append(StringName("a%d" % i))
	var s := RunSkillState.new()
	s.from_dict({"active": full, "passive": [], "levels": {&"orphan": 1, VITALITY.id: 1}})
	var orphan := _make_skill(&"orphan", SkillData.Kind.ACTIVE)
	assert_true(not s.can_take(orphan), "owned skill without a slot needs a free slot")
	assert_true(s.take(orphan).is_empty(), "take refused for owned skill without a slot")
	assert_true(s.active == full, "slots unchanged after the refusal")
	assert_true(s.get_level(&"orphan") == 1, "level unchanged after the refusal")
	assert_true(s.can_take(VITALITY), "STAT still can_take with full slots")
	s.active[1] = &""
	var r := s.take(orphan)
	assert_true(r.get("slot_index") == 1 and r.get("new_level") == 2, "owned skill takes the lowest free slot and levels up: %s" % r)

func test_stat_does_not_slot() -> void:
	var s := RunSkillState.new()
	var active_before := s.active.duplicate()
	var passive_before := s.passive.duplicate()
	var r := s.take(VITALITY)
	assert_true(r.get("slot_kind") == &"STAT" and r.get("slot_index") == -1, "STAT result has no slot")
	for i in GameConfig.stat_max_stacks - 1:
		s.take(VITALITY)
	assert_true(s.get_level(VITALITY.id) == GameConfig.stat_max_stacks, "stat stacks to max")
	assert_true(s.take(VITALITY).is_empty(), "stat stops at max")
	assert_true(s.get_level(VITALITY.id) == GameConfig.stat_max_stacks, "stat level unchanged after refusal")
	assert_true(s.active == active_before and s.passive == passive_before, "STAT leaves slots untouched")

func test_dict_roundtrip() -> void:
	var s := RunSkillState.new()
	s.take(WHIRLWIND)
	s.take(WHIRLWIND)
	s.take(SHARPNESS)
	s.take(VITALITY)
	var copy := RunSkillState.new()
	copy.from_dict(s.to_dict())
	assert_true(copy.active == s.active, "roundtrip active")
	assert_true(copy.passive == s.passive, "roundtrip passive")
	assert_true(copy.levels == s.levels, "roundtrip levels")

func test_event_bus_signals() -> void:
	var expected := {
		&"xp_changed": 4, &"level_up": 2, &"reward_offered": 2,
		&"reward_picked": 3, &"skill_slots_changed": 3, &"aura_changed": 1,
	}
	for sig: StringName in expected:
		assert_true(EventBus.has_signal(sig), "EventBus has %s" % sig)
		var args := -1
		for info in EventBus.get_signal_list():
			if info["name"] == sig:
				args = info["args"].size()
		assert_true(args == expected[sig], "%s has %d args" % [sig, expected[sig]])

func test_locale_keys() -> void:
	TranslationServer.set_locale("vi")
	for d in SKILLS:
		assert_true(tr(d.name_key) != String(d.name_key), "%s name translated" % d.id)
		assert_true(tr(d.description_key) != String(d.description_key), "%s description translated" % d.id)


func test_skill_text() -> void:
	TranslationServer.set_locale("vi")
	var data := _make_skill(&"text_probe", SkillData.Kind.ACTIVE)
	data.values[&"damage"] = PackedFloat32Array([40, 52, 64])
	data.values[&"radius"] = PackedFloat32Array([2.5, 2.5, 2.5])
	data.values[&"radius_high"] = PackedFloat32Array([3.5, 3.5, 3.5])
	data.values[&"stun"] = PackedFloat32Array([0.5, 0.5, 0.5])
	data.values[&"slow"] = PackedFloat32Array([0.4, 0.4, 0.4])
	data.values[&"bounces"] = PackedFloat32Array([2, 2, 2])
	assert_true(SkillText.fill("{damage} / {radius} / {stun}", data) == "40% / 2.5 m / 0.5 s", "a key reads with the detail panel's unit")
	assert_true(SkillText.fill("{damage}", data, 3) == "64%" and SkillText.fill("{radius}", data, 1, true) == "3.5 m", "the level and the high tier pick the value")
	assert_true(SkillText.fill("{slow:pct} {bounces:num}", data) == "40% 2", "pct writes a share as a percent, num the plain number")
	assert_true(SkillText.fill("{missing} {damage}", data) == "{missing} 40%", "a key the skill does not have stays as it is")
	assert_true(SkillText.value_text(&"slow", 0.3) == "30%" and SkillText.value_text(&"attack_speed", 0.5) == "50%", "a slow and an attack speed read as percents")
	var rain := load("res://data/skills/blade_rain.tres") as SkillData
	assert_true(is_equal_approx(SkillText.tier_value(rain, &"damage", 1, true), rain.get_tier_value(&"damage", 1, true) * 12.0 / 5.0)
			and is_equal_approx(SkillText.tier_value(rain, &"damage", 1, false), rain.get_value(&"damage", 1))
			and is_equal_approx(SkillText.tier_value(rain, &"big_damage", 1, true), rain.get_tier_value(&"big_damage", 1, true)),
			"Blade Rain's high tier shows the hit of one of its five big swords; the great sword and the low tier read the table")
	var fox := load("res://data/skills/fox_fire.tres") as SkillData
	assert_true(SkillText.fill("{burn}", fox) == "%s%%" % UiFormat.num(fox.get_value(&"burn", 1)), "a burn is a share of the attack, so it reads as a percent")
	assert_true(SkillText.value_text(&"reflect", 120.0) == "120%" and SkillText.value_text(&"launch_damage", 52.0) == "52%"
			and SkillText.value_text(&"back", 3.0) == "3 m" and SkillText.value_text(&"pull_speed", 4.5) == "4.5 m/s", "reflect and launch hits read as percents, a step back in metres, a pull in metres a second")
	var placeholder := RegEx.create_from_string("\\{[a-z_]+(:[a-z]+)?\\}")
	# The numbers live in the notes and the detail rows; a description only says what the skill does.
	var digit := RegEx.create_from_string("[0-9]")
	for file in DirAccess.get_files_at("res://data/skills"):
		if not file.ends_with(".tres"):
			continue
		var d := load("res://data/skills/" + file) as SkillData
		if d == null:
			continue
		var desc := SkillText.description(d)
		assert_true(placeholder.search(desc) == null and digit.search(desc) == null,
				"%s description tells what the skill does without numbers (%s)" % [d.id, desc])
		for field in ["notes", "notes_high", "high"]:
			var notes_key := "bestiary.skill.%s.%s" % [d.id, field]
			if tr(notes_key) == notes_key:
				continue
			var notes := SkillText.fill(tr(notes_key), d, 1, field != "notes")
			assert_true(placeholder.search(notes) == null, "%s %s have every number filled (%s)" % [d.id, field, notes])
	var chain := load("res://data/skills/chain_bolt.tres") as SkillData
	var chain_notes := SkillText.fill(tr("bestiary.skill.chain_bolt.notes"), chain)
	assert_true(chain_notes.contains(UiFormat.num(chain.get_value(&"strikes", 1))) and chain_notes.contains(SkillText.value_text(&"jump_range", chain.get_value(&"jump_range", 1))),
			"Chain Bolt's notes read its strikes and jump range from the data")
