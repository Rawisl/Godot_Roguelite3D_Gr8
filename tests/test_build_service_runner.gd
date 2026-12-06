extends Node

## Automated test runner verifying BuildService after the tower rework:
## - free placements on WALL slots only in the opening window, 2 turns by default
## - the window closes for good when wave 1 starts and the unused turns are lost
## - a ruined slot is lost for the run
## - tower upgrade cards raise one random standing tower of their type, seeded by the run
## - the wall repair heals standing towers and never rebuilds a destroyed one
## - the tower data: Arrow and Cannon, three levels, arrows per volley and shell scale

const SLOT_SCENE: PackedScene = preload("res://systems/build/slot.tscn")
const ARROW: TowerData = preload("res://data/towers/arrow.tres")
const CANNON: TowerData = preload("res://data/towers/cannon.tres")
const ARROW_SCENE: PackedScene = preload("res://entities/tower/arrow.tscn")
const CANNON_SCENE: PackedScene = preload("res://entities/tower/cannon.tscn")

@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var failed_names: PackedStringArray = []

var _root: Node3D
var _service: BuildService
var _denied: Array[StringName] = []
var _built: Array[StringName] = []

func _ready() -> void:
	print("\n=======================================================")
	print("       AUTOMATED BUILD SERVICE RUNNER TEST             ")
	print("=======================================================")
	EventBus.build_denied.connect(func(reason: StringName, _s: int) -> void: _denied.append(reason))
	EventBus.tower_built.connect(func(_id: StringName, type: StringName) -> void: _built.append(type))
	test_tower_data()
	test_placements_and_window()
	test_window_closes_on_wave_start()
	test_ruined_slot_is_lost()
	test_upgrade_card()
	test_wall_repair_heals_only()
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

## A fresh service and four WALL slots; the run starts, so the window opens.
func _setup() -> void:
	if _root != null:
		remove_child(_root)
		_root.free()
	_root = Node3D.new()
	add_child(_root)
	_service = BuildService.new()
	_service.towers = [ARROW, CANNON]
	_service.tower_scenes = {&"arrow": ARROW_SCENE, &"cannon": CANNON_SCENE}
	_root.add_child(_service)
	for id in [&"W1", &"W2", &"W3", &"W4"]:
		var slot := SLOT_SCENE.instantiate() as Slot
		slot.slot_id = id
		slot.zone = Enums.SlotZone.WALL
		_root.add_child(slot)
	_denied.clear()
	_built.clear()
	EventBus.run_started.emit()

func test_tower_data() -> void:
	print("\n--- Tower data ---")
	assert_true(GameConfig.tower_max_level == 3, "tower_max_level is 3")
	assert_true(ARROW.levels.size() == 3 and CANNON.levels.size() == 3, "both towers have three levels")
	assert_true(ARROW.levels[0].arrows_per_volley == 1 and ARROW.levels[1].arrows_per_volley == 2
			and ARROW.levels[2].arrows_per_volley == 3, "Arrow fires 1 / 2 / 3 arrows")
	assert_true(is_equal_approx(CANNON.levels[1].projectile_scale, 1.3)
			and is_equal_approx(CANNON.levels[2].projectile_scale, 1.6), "Cannon shells scale 1.0 / 1.3 / 1.6")
	assert_true(CANNON.levels[0].splash_radius < CANNON.levels[2].splash_radius, "Cannon splash grows per level")
	assert_true(TowerData.model_tier(1) == 1 and TowerData.model_tier(2) == 2 and TowerData.model_tier(3) == 3,
			"one model tier per level")

func test_placements_and_window() -> void:
	print("\n--- Placements and window ---")
	_setup()
	assert_true(_service.is_placement_window_open(), "window opens with the run")
	assert_true(_service.get_placements_left() == GameConfig.tower_placements_base, "default turns")
	var options := _service.get_build_options(&"W1")
	assert_true(options.size() == 2 and options[0].locked_reason == &"", "both towers offered on a free wall slot")
	assert_true(_service.build(&"W1", &"arrow"), "first placement works")
	assert_true(_service.build(&"W2", &"cannon"), "second placement works")
	assert_true(_service.get_placements_left() == 0, "no turns left")
	assert_true(not _service.build(&"W3", &"arrow"), "third placement refused")
	assert_true(_denied.has(BuildService.NO_PLACEMENTS), "refusal says no placements")
	assert_true(_service.find_slot(&"W1").tower.level == 1, "new tower starts at level 1")
	assert_true(not _service.build(&"W1", &"cannon"), "an occupied slot refuses")
	assert_true(_built == [&"arrow", &"cannon"], "tower_built sent for each")

func test_window_closes_on_wave_start() -> void:
	print("\n--- Window closes ---")
	_setup()
	assert_true(_service.build(&"W1", &"arrow"), "one placement before wave 1")
	EventBus.wave_started.emit(1, false)
	assert_true(not _service.is_placement_window_open(), "window closed")
	assert_true(_service.get_placements_left() == 0, "unused turn lost")
	assert_true(not _service.build(&"W2", &"arrow"), "no placement after wave 1 starts")
	assert_true(_denied.has(BuildService.WINDOW_CLOSED), "refusal says window closed")
	EventBus.state_changed.emit(&"PREP", &"COMBAT")
	assert_true(not _service.can_place_now(), "a later PREP does not reopen it")

func test_ruined_slot_is_lost() -> void:
	print("\n--- Ruined slot ---")
	_setup()
	_service.build(&"W1", &"arrow")
	var slot := _service.find_slot(&"W1")
	slot.tower.health.take_damage(DamageInfo.new(99999, Enums.DamageType.TRUE))
	assert_true(slot.state == Enums.SlotState.RUINED, "destroyed tower leaves rubble")
	assert_true(not slot.is_free(), "ruined slot is not free")
	assert_true(_service.get_build_options(&"W1").is_empty(), "no options on rubble")
	assert_true(not _service.build(&"W1", &"arrow"), "rubble cannot be built on")

func test_upgrade_card() -> void:
	print("\n--- Upgrade card ---")
	_setup()
	_service.build(&"W1", &"arrow")
	_service.build(&"W2", &"cannon")
	EventBus.reward_picked.emit(TowerCards.UPGRADE_ARROW, &"STAT", 1)
	assert_true(_service.find_slot(&"W1").tower.level == 2, "arrow card upgrades the arrow tower")
	assert_true(_service.find_slot(&"W2").tower.level == 1, "cannon untouched")
	EventBus.reward_picked.emit(TowerCards.UPGRADE_ARROW, &"STAT", 2)
	EventBus.reward_picked.emit(TowerCards.UPGRADE_ARROW, &"STAT", 3)
	assert_true(_service.find_slot(&"W1").tower.level == 3, "capped at level 3")
	assert_true(_service.get_tower_levels() == {&"arrow": [3], &"cannon": [1]}, "tower levels by type")
	EventBus.reward_picked.emit(TowerCards.UPGRADE_CANNON, &"STAT", 1)
	assert_true(_service.find_slot(&"W2").tower.level == 2, "cannon card upgrades the cannon tower")
	var generator_ok := not RewardOfferGenerator.get_weight(RunSkillState.new(),
			load("res://data/skills/tower_upgrade_arrow.tres"), [], {&"arrow": [3]}) > 0
	assert_true(generator_ok, "upgrade card not offered when every tower of the type is maxed")
	assert_true(RewardOfferGenerator.get_weight(RunSkillState.new(),
			load("res://data/skills/tower_wound.tres"), [], {&"arrow": [3]}) > 0, "wound card offered with an arrow tower")
	assert_true(RewardOfferGenerator.get_weight(RunSkillState.new(),
			load("res://data/skills/tower_frost.tres"), [], {&"arrow": [1]}) == 0, "frost card needs a cannon tower")

func test_wall_repair_heals_only() -> void:
	print("\n--- Wall repair ---")
	_setup()
	_service.build(&"W1", &"arrow")
	_service.build(&"W2", &"cannon")
	var hurt := _service.find_slot(&"W1").tower
	hurt.health.take_damage(DamageInfo.new(50, Enums.DamageType.TRUE))
	_service.find_slot(&"W2").tower.health.take_damage(DamageInfo.new(99999, Enums.DamageType.TRUE))
	assert_true(_service.has_damaged_wall_tower(), "a hurt standing tower counts")
	assert_true(_service.restore_wall_towers() == 1, "one tower healed")
	assert_true(hurt.health.hp == hurt.health.max_hp, "healed to full")
	assert_true(_service.find_slot(&"W2").state == Enums.SlotState.RUINED, "destroyed tower stays rubble")
	assert_true(not _service.has_damaged_wall_tower(), "nothing left to heal")
