extends Node

## Automated test runner verifying BuildService:
## - build / upgrade / sell prices and invested_gold on the Tower
## - commander level limits on upgrades, and rebuild level checks
## - slot lock during a transaction, HP refill at the start of PREP
## - one gold_changed per finished transaction, none when refused
## - a missing GoldManager refuses everything, and the wallet has no interest or cap
## - rubble clearing and the ground building cap
## - upgrade gates only at the first level of tiers 2 and 3, and the level cap
## - commander level from the real XpTracker (level_up and xp_changed)
## - ground builds that would seal the path are refused before any gold is spent
## - every tower type has one level per tower_max_level and a positive price
## - every tower type upgrades from level 1 to the top level with the real data
## - a level 14 tower is rebuilt from the real data at the summed price

const SLOT_SCENE: PackedScene = preload("res://systems/build/slot.tscn")
const ARROW: TowerData = preload("res://data/towers/arrow.tres")
const CANNON: TowerData = preload("res://data/towers/cannon.tres")
const BARRICADE: TowerData = preload("res://data/towers/barricade.tres")
const HEAL_STATION: TowerData = preload("res://data/towers/heal_station.tres")
const ARROW_SCENE: PackedScene = preload("res://entities/tower/arrow.tscn")
const CANNON_SCENE: PackedScene = preload("res://entities/tower/cannon.tscn")
const BARRICADE_SCENE: PackedScene = preload("res://entities/tower/barricade.tscn")
## Same ids as the corridor level's SlotManager.required_wall_ids override (the default is W1-W4).
const WALL_IDS: Array[StringName] = [&"W1", &"W2", &"W3"]
const HEAL_STATION_SCENE: PackedScene = preload("res://entities/tower/heal_station.tscn")
const LONG_ID := &"arrow_long"
const OVER_ID := &"arrow_over"
## Level lost and rebuilt in the real data rebuild group.
const REBUILD_LEVEL := 14

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var failed_names: PackedStringArray = []

var _root: Node3D
var _gold: GoldManager
var _service: BuildService
var _built: Array[StringName] = []
var _sold: Array[StringName] = []
var _denied: Array = []
var _nested_result := true
var _nested_ran := false
var _nested_results: Array = []
var _slot_changes: Array = []

## Arrow copies with many levels and a price of 1 gold per level, to try the gates and the level cap cheaply.
## Built from scenes packed with this data, so build, rebuild and apply_level all read the same levels.
var _long: TowerData
var _over: TowerData

func _ready() -> void:
	print("\n=======================================================")
	print("       AUTOMATED BUILD SERVICE RUNNER TEST             ")
	print("=======================================================")

	_setup()
	test_build_level_one()
	test_upgrade_to_max()
	test_sell_refund()
	test_sell_refused()
	test_sell_not_earned()
	test_not_prep()
	test_not_enough_gold()
	test_commander_level()
	test_rebuild()
	test_upgrade_all_types_to_max()
	test_rebuild_level14_real_data()
	test_arrow_tier_path_real_data()
	test_heal_station_tier_gate()
	test_rebuild_heal_station_real_data()
	test_level_range()
	test_tier_gate_table()
	test_level_cap()
	test_tower_data_sanity()
	test_transaction_lock()
	test_heal_on_prep()
	test_clear_rubble()
	test_ground_cap()
	test_ground_cap_ruined()
	test_ground_cap_clear()
	test_ground_cap_sell()
	test_clear_rubble_lock()
	test_real_xp_tracker()
	test_gold_changed_once()
	test_missing_gold_manager()
	test_wallet()
	test_scene_data()
	test_blocks_path()
	test_blocks_boss_point_path()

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

func _setup() -> void:
	_root = Node3D.new()
	add_child(_root)
	_gold = GoldManager.new()
	add_child(_gold)
	_service = BuildService.new()
	_long = _long_arrow(LONG_ID, GameConfig.tower_max_level)
	_over = _long_arrow(OVER_ID, GameConfig.tower_max_level + 4)
	_service.towers = [ARROW, CANNON, BARRICADE, _long, _over]
	_service.tower_scenes = {
		&"arrow": ARROW_SCENE,
		&"cannon": CANNON_SCENE,
		&"barricade": BARRICADE_SCENE,
		LONG_ID: _scene_with(_long),
		OVER_ID: _scene_with(_over),
	}
	add_child(_service)
	for id in WALL_IDS:
		_make_slot(id, Enums.SlotZone.WALL)
	# One more GROUND slot than the cap allows.
	for i in GameConfig.max_ground_buildings + 1:
		_make_slot(_ground_id(i), Enums.SlotZone.GROUND)
	EventBus.tower_built.connect(func(slot_id, _type): _built.append(slot_id))
	EventBus.tower_sold.connect(func(slot_id): _sold.append(slot_id))
	EventBus.build_denied.connect(func(reason, shortfall): _denied.append([reason, shortfall]))
	_reset()

func _make_slot(id: StringName, zone: Enums.SlotZone) -> Slot:
	var slot := SLOT_SCENE.instantiate() as Slot
	slot.name = String(id)
	slot.slot_id = id
	slot.zone = zone
	_root.add_child(slot)
	return slot

## Empty slots, PREP, commander level 0, lots of gold, no recorded events.
func _reset() -> void:
	for node in get_tree().get_nodes_in_group(&"slot"):
		(node as Slot).set_state(Enums.SlotState.EMPTY)
	EventBus.run_started.emit()
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	_gold.gold = 5000
	_built.clear()
	_sold.clear()
	_denied.clear()

func _slot(id: StringName) -> Slot:
	return _service.find_slot(id)

func _long_arrow(id: StringName, count: int) -> TowerData:
	var data := ARROW.duplicate() as TowerData
	data.id = id
	var levels: Array[TowerLevelData] = []
	for i in count:
		var lv := ARROW.levels[0].duplicate() as TowerLevelData
		lv.build_cost = 1
		levels.append(lv)
	data.levels = levels
	return data

func _scene_with(data: TowerData) -> PackedScene:
	var proto := ARROW_SCENE.instantiate() as Tower
	proto.data = data
	var ps := PackedScene.new()
	ps.pack(proto)
	proto.free()
	return ps

## Upgrades until the tower on the slot reaches `level`; false as soon as one upgrade fails.
func _upgrade_to(slot_id: StringName, level: int) -> bool:
	if _slot(slot_id) == null or _slot(slot_id).tower == null:
		return false
	while _slot(slot_id).tower.level < level:
		if not _service.upgrade(slot_id):
			return false
	return true

func test_build_level_one() -> void:
	print("\n[GROUP 1] Build Arrow at level 1")
	_reset()
	var cost := ARROW.levels[0].build_cost
	assert_true(_service.build(&"W1", &"arrow"), "build returns true")
	assert_true(_gold.gold == 5000 - cost, "gold dropped by the level 1 cost")
	assert_true(_slot(&"W1").tower.invested_gold == cost, "invested_gold equals the price")
	assert_true(_built.size() == 1, "tower_built emitted once")

func test_upgrade_to_max() -> void:
	print("\n[GROUP 2] Upgrade Arrow to its last level")
	_reset()
	EventBus.level_up.emit(GameConfig.tower_gate_tier3, 0)
	_service.build(&"W1", &"arrow")
	var before := _gold.gold
	assert_true(_service.upgrade(&"W1"), "first upgrade")
	assert_true(_service.upgrade(&"W1"), "second upgrade")
	var t := _slot(&"W1").tower
	assert_true(t.level == 3, "tower is level 3")
	assert_true(t.invested_gold == ARROW.get_total_cost(3), "invested_gold equals total cost to level 3")
	# Totals are summed level by level from the data files, so a rebalance needs no test edit.
	for data in [ARROW, CANNON, BARRICADE]:
		var summed := 0
		for lv in data.levels.slice(0, 3):
			summed += lv.build_cost
		assert_true(summed > 0 and data.get_total_cost(3) == summed, "%s level 3 total is the sum of its first 3 level prices" % data.id)
	assert_true(before - _gold.gold == ARROW.levels[1].build_cost + ARROW.levels[2].build_cost, "gold dropped by both upgrade prices")
	_gold.gold = 100000
	assert_true(_upgrade_to(&"W1", GameConfig.tower_max_level), "Arrow upgrades up to tower_max_level")
	assert_true(_service.get_upgrade_block_reason(&"W1") == &"MAX_LEVEL", "reason is MAX_LEVEL at the top")
	var g := _gold.gold
	assert_true(not _service.upgrade(&"W1"), "upgrade past tower_max_level refused")
	assert_true(_gold.gold == g, "gold unchanged after the refused upgrade")

func test_sell_refund() -> void:
	print("\n[GROUP 3] Sell at level 1, 2 and 3")
	_reset()
	EventBus.level_up.emit(GameConfig.tower_gate_tier3, 0)
	var ids: Array[StringName] = [&"W1", &"W2", &"W3"]
	for i in 3:
		_service.build(ids[i], &"arrow")
		for n in i:
			_service.upgrade(ids[i])
	_sold.clear()
	for i in 3:
		var invested := _slot(ids[i]).tower.invested_gold
		var g := _gold.gold
		assert_true(_service.sell(ids[i]), "sell level %d" % (i + 1))
		assert_true(_gold.gold - g == floori(float(invested) * GameConfig.sell_refund_pct), "refund at level %d is the set share of invested" % (i + 1))
		assert_true(_slot(ids[i]).state == Enums.SlotState.EMPTY, "slot empty after selling level %d" % (i + 1))
	assert_true(_sold.size() == 3, "tower_sold emitted three times")

func test_sell_refused() -> void:
	print("\n[GROUP 4] Sell refused on RUINED and EMPTY slots")
	_reset()
	_service.build(&"W1", &"arrow")
	_slot(&"W1").ruin()
	var g := _gold.gold
	assert_true(not _service.sell(&"W1"), "RUINED slot cannot be sold")
	assert_true(not _service.sell(&"W2"), "EMPTY slot cannot be sold")
	assert_true(_gold.gold == g, "gold unchanged")

func test_sell_not_earned() -> void:
	print("\n[GROUP 4b] Sell refunds are not counted as earned gold")
	_reset()
	var rs := RunState.new()
	add_child(rs)
	_gold.gold = 5000
	_service.build(&"W1", &"arrow")
	var expected: int = _service.get_tower_info(&"W1").sell_value
	var g := _gold.gold
	var earned := rs.run_gold_earned
	assert_true(_service.sell(&"W1"), "sell works with a RunState in the tree")
	assert_true(_gold.gold - g == expected and expected > 0, "gold rises by the shown sell value")
	assert_true(rs.run_gold_earned == earned, "run_gold_earned unchanged after the sell")
	_gold.add(40)
	assert_true(rs.run_gold_earned == earned + 40, "other gold still counts as earned")

	# Heal station, refunded by its remaining HP.
	var saved_towers := _service.towers.duplicate()
	var saved_scenes := _service.tower_scenes.duplicate()
	_service.towers.append(_service.heal_station_data)
	_service.tower_scenes[&"heal_station"] = HEAL_STATION_SCENE
	var gid := _ground_id(0)
	assert_true(_service.build(gid, &"heal_station"), "heal station built")
	var station = _slot(gid).tower
	station.drain(float(station.health.max_hp) / 2.0)
	var heal_value: int = _service.get_tower_info(gid).sell_value
	g = _gold.gold
	earned = rs.run_gold_earned
	assert_true(_service.sell(gid), "heal station sold")
	assert_true(_gold.gold - g == heal_value and heal_value > 0, "gold rises by the HP-based refund")
	assert_true(rs.run_gold_earned == earned, "run_gold_earned unchanged after selling the heal station")
	_service.towers.assign(saved_towers)
	_service.tower_scenes = saved_scenes
	remove_child(rs)
	rs.free()

func test_not_prep() -> void:
	print("\n[GROUP 5] Building works in combat, not while paused or in the Hazard Trial (BLD-13)")
	_reset()
	_service.build(&"W1", &"arrow")
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	assert_true(_service.build(&"W2", &"arrow"), "build in COMBAT")
	assert_true(_service.upgrade(&"W1"), "upgrade in COMBAT")
	assert_true(_service.sell(&"W2"), "sell in COMBAT")
	TimeManager.request_pause(TimeManager.REASON_USER)
	var g := _gold.gold
	assert_true(not _service.build(&"W2", &"arrow"), "build refused while paused")
	assert_true(not _service.upgrade(&"W1"), "upgrade refused while paused")
	assert_true(not _service.sell(&"W1"), "sell refused while paused")
	assert_true(_service.get_upgrade_block_reason(&"W1") == BuildService.PAUSED, "reason is PAUSED")
	TimeManager.release_pause(TimeManager.REASON_USER)
	EventBus.state_changed.emit(&"HAZARD_TRIAL", GameState.wave_state)
	assert_true(not _service.build(&"W2", &"arrow"), "build refused in the Hazard Trial")
	assert_true(_service.get_upgrade_block_reason(&"W1") == BuildService.IN_HAZARD, "reason is IN_HAZARD")
	assert_true(_gold.gold == g, "gold unchanged by the refusals")
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)

func test_not_enough_gold() -> void:
	print("\n[GROUP 6] Not enough gold")
	_reset()
	_gold.gold = ARROW.levels[0].build_cost - 1
	assert_true(not _service.build(&"W1", &"arrow"), "build refused")
	assert_true(_denied.size() == 1 and _denied[0] == [&"NOT_ENOUGH_GOLD", 1], "build_denied has the exact shortfall")
	_reset()
	EventBus.level_up.emit(GameConfig.tower_gate_tier3, 0)
	_service.build(&"W1", &"arrow")
	_gold.gold = ARROW.levels[1].build_cost - 3
	_denied.clear()
	assert_true(not _service.upgrade(&"W1"), "upgrade refused")
	assert_true(_denied.size() == 1 and _denied[0] == [&"NOT_ENOUGH_GOLD", 3], "upgrade denied with the exact shortfall")
	assert_true(_service.get_upgrade_block_reason(&"W1") == &"NOT_ENOUGH_GOLD", "reason is NOT_ENOUGH_GOLD")

func test_commander_level() -> void:
	print("\n[GROUP 7] Commander level limits")
	var t2 := GameConfig.tower_tier2_level
	var t3 := GameConfig.tower_tier3_level
	var g2 := GameConfig.tower_gate_tier2
	var g3 := GameConfig.tower_gate_tier3
	_reset()
	assert_true(_service.get_commander_level() == 0, "TC1: a new run starts at commander level 0")
	_service.build(&"W1", LONG_ID)
	assert_true(_upgrade_to(&"W1", t2 - 1), "TC1: upgrades below the tier 2 level need no commander level")
	var g := _gold.gold
	assert_true(not _service.can_upgrade(&"W1"), "TC1: can_upgrade false below the tier 2 gate")
	_denied.clear()
	assert_true(not _service.upgrade(&"W1"), "TC1: upgrade onto the tier 2 level blocked")
	assert_true(_denied == [[&"COMMANDER_LEVEL", 0]], "TC1: build_denied COMMANDER_LEVEL, 0")
	assert_true(_gold.gold == g, "TC1: gold unchanged when blocked")
	var info := _service.get_tower_info(&"W1")
	assert_true(info.get("upgrade_required_level") == g2, "TC1: info has the tier 2 requirement")
	assert_true(info.get("upgrade_locked") == true, "TC1: info says locked")
	EventBus.level_up.emit(g2, 0)
	assert_true(_service.upgrade(&"W1") and _slot(&"W1").tower.level == t2, "upgrade onto the tier 2 level allowed at the gate")
	info = _service.get_tower_info(&"W1")
	assert_true(info.get("upgrade_required_level") == 0 and info.get("upgrade_locked") == false, "levels inside a tier have no requirement")
	assert_true(_upgrade_to(&"W1", t3 - 1), "upgrades up to the tier 3 level go through")
	assert_true(not _service.upgrade(&"W1") and _service.get_upgrade_block_reason(&"W1") == &"COMMANDER_LEVEL", "upgrade onto the tier 3 level blocked")
	info = _service.get_tower_info(&"W1")
	assert_true(info.get("upgrade_required_level") == g3, "info has the tier 3 requirement")
	EventBus.level_up.emit(g3, 0)
	assert_true(_upgrade_to(&"W1", GameConfig.tower_max_level), "upgrades reach the level cap once the tier 3 gate is open")
	info = _service.get_tower_info(&"W1")
	assert_true(_service.get_upgrade_block_reason(&"W1") == &"MAX_LEVEL" and info.get("is_max") == true, "reason is MAX_LEVEL at the level cap")
	EventBus.level_up.emit(g2, 0)
	assert_true(_service.get_commander_level() == g3, "a lower level_up does not lower the level")
	EventBus.run_started.emit()
	assert_true(_service.get_commander_level() == 0, "TC2: run_started resets the level")
	# A tower below the tier 2 level is gated again after the reset.
	_gold.gold = 5000
	_service.build(&"W2", LONG_ID)
	assert_true(_upgrade_to(&"W2", t2 - 1), "TC2: tower reaches the level below the tier 2 level")
	assert_true(not _service.upgrade(&"W2"), "TC2: upgrade blocked again after run_started")
	assert_true(_service.get_upgrade_block_reason(&"W2") == &"COMMANDER_LEVEL", "TC2: reason is COMMANDER_LEVEL after run_started")

func test_rebuild() -> void:
	print("\n[GROUP 8] Rebuild")
	_reset()
	EventBus.level_up.emit(GameConfig.tower_gate_tier3, 0)
	_service.build(&"G1", &"arrow")
	_service.upgrade(&"G1")
	_service.upgrade(&"G1")
	_slot(&"G1").ruin()
	# Back to commander level 0: rebuilding must not need the level again.
	EventBus.run_started.emit()
	_gold.gold = 5000
	assert_true(not _service.build(&"G1", &"arrow", 2), "wrong level refused")
	assert_true(_gold.gold == 5000, "gold unchanged after the wrong level")
	assert_true(_service.build(&"G1", &"arrow", 3), "rebuild at the lost level works at commander level 0")
	var t := _slot(&"G1").tower
	assert_true(_gold.gold == 5000 - ARROW.get_total_cost(3), "rebuild costs the total up to the level")
	assert_true(t.invested_gold == ARROW.get_total_cost(3), "invested_gold equals the rebuild price")
	assert_true(t.level == 3, "rebuilt at level 3")
	assert_true(t.priority == Enums.TargetPriority.FIRST, "priority is back to the default")

	# A tower above the tier 2 level is rebuilt without any commander level.
	var t2 := GameConfig.tower_tier2_level
	_reset()
	EventBus.level_up.emit(GameConfig.tower_gate_tier2, 0)
	_service.build(&"W2", LONG_ID)
	_upgrade_to(&"W2", t2 + 1)
	_slot(&"W2").ruin()
	EventBus.run_started.emit()
	_gold.gold = 5000
	assert_true(_service.build(&"W2", LONG_ID, t2 + 1), "rebuild above the tier 2 level works at commander level 0")
	assert_true(_slot(&"W2").tower.level == t2 + 1, "rebuilt long tower keeps its level")
	assert_true(5000 - _gold.gold == _long.get_total_cost(t2 + 1), "long rebuild costs the total up to the level")

func test_upgrade_all_types_to_max() -> void:
	print("
[GROUP 8b] Every tower type upgrades from level 1 to the top")
	var cases := [[ARROW, &"W1"], [CANNON, &"W2"], [BARRICADE, &"G1"]]
	for c in cases:
		var data: TowerData = c[0]
		var slot_id: StringName = c[1]
		_reset()
		EventBus.level_up.emit(GameConfig.tower_gate_tier3, 0)
		_gold.gold = 1000000
		assert_true(_service.build(slot_id, data.id), "%s builds at level 1" % data.id)
		var t := _slot(slot_id).tower
		var bad_step := 0
		var bad_hp := 0
		var bad_cost := 0
		for n in range(2, GameConfig.tower_max_level + 1):
			var gold0 := _gold.gold
			if not _service.upgrade(slot_id) or t.level != n:
				bad_step = n
				break
			if bad_cost == 0 and gold0 - _gold.gold != data.levels[n - 1].build_cost:
				bad_cost = n
			if bad_hp == 0 and not (t.health.hp == t.health.max_hp and t.health.max_hp == data.levels[n - 1].max_hp):
				bad_hp = n
		assert_true(bad_step == 0, "%s: every upgrade to the top succeeds (first miss at level %d)" % [data.id, bad_step])
		assert_true(bad_cost == 0, "%s: gold spent equals the level cost (first miss at level %d)" % [data.id, bad_cost])
		assert_true(bad_hp == 0, "%s: HP is full at the new max after each upgrade (first miss at level %d)" % [data.id, bad_hp])
		assert_true(t.invested_gold == data.get_total_cost(GameConfig.tower_max_level), "%s: invested gold is the total cost of all levels" % data.id)
		assert_true(_service.get_upgrade_block_reason(slot_id) == &"MAX_LEVEL", "%s: reason is MAX_LEVEL at the top" % data.id)
		var info := _service.get_tower_info(slot_id)
		assert_true(info.is_max and not info.has("upgrade_cost"), "%s: info reports the top level and no upgrade price" % data.id)
	# Gates with the real data: only the first level of tier 2 and tier 3 needs a commander level.
	var t2 := GameConfig.tower_tier2_level
	var t3 := GameConfig.tower_tier3_level
	_reset()
	_gold.gold = 1000000
	_service.build(&"W1", &"arrow")
	assert_true(_upgrade_to(&"W1", t2 - 1), "upgrades run up to just below the tier 2 level")
	assert_true(not _service.upgrade(&"W1"), "the tier 2 level is refused at commander level 0")
	assert_true(_service.get_upgrade_block_reason(&"W1") == &"COMMANDER_LEVEL", "tier 2 reason is COMMANDER_LEVEL")
	EventBus.level_up.emit(GameConfig.tower_gate_tier2, 0)
	assert_true(_upgrade_to(&"W1", t3 - 1), "upgrades run up to just below the tier 3 level")
	assert_true(not _service.upgrade(&"W1"), "the tier 3 level is refused at the tier 2 gate")
	assert_true(_service.get_upgrade_block_reason(&"W1") == &"COMMANDER_LEVEL", "tier 3 reason is COMMANDER_LEVEL")
	EventBus.level_up.emit(GameConfig.tower_gate_tier3, 0)
	assert_true(_upgrade_to(&"W1", GameConfig.tower_max_level), "upgrades reach the top once the tier 3 gate is open")

func test_rebuild_level14_real_data() -> void:
	print("
[GROUP 8c] Rebuild a level 14 tower from the real data")
	var cases := [[ARROW, &"W1"], [CANNON, &"W2"], [BARRICADE, &"G1"]]
	for c in cases:
		var data: TowerData = c[0]
		var slot_id: StringName = c[1]
		_reset()
		EventBus.level_up.emit(GameConfig.tower_gate_tier3, 0)
		_gold.gold = 1000000
		_service.build(slot_id, data.id)
		assert_true(_upgrade_to(slot_id, REBUILD_LEVEL), "%s reaches the level to lose" % data.id)
		_slot(slot_id).ruin()
		# Back to commander level 0: rebuilding must not need the level again.
		EventBus.run_started.emit()
		EventBus.state_changed.emit(&"PREP", GameState.wave_state)
		_gold.gold = 1000000
		var opts := _service.get_build_options(slot_id)
		var summed := 0
		for lv in data.levels.slice(0, REBUILD_LEVEL):
			summed += lv.build_cost
		var o: Dictionary = opts[0] if not opts.is_empty() else {}
		assert_true(o.get("rebuild") == true and o.get("data") == data, "%s: first option is the rebuild of the same type" % data.id)
		assert_true(o.get("level") == REBUILD_LEVEL, "%s: rebuild option is at level %d" % [data.id, REBUILD_LEVEL])
		assert_true(o.get("cost") == data.get_total_cost(REBUILD_LEVEL), "%s: rebuild cost is the total cost" % data.id)
		assert_true(o.get("cost") == summed, "%s: rebuild cost equals the summed level costs" % data.id)
		assert_true(not _service.build(slot_id, data.id, REBUILD_LEVEL - 1), "%s: wrong level refused" % data.id)
		assert_true(_gold.gold == 1000000, "%s: gold unchanged by the wrong level" % data.id)
		assert_true(_service.build(slot_id, data.id, REBUILD_LEVEL), "%s: rebuild works at commander level 0" % data.id)
		var t := _slot(slot_id).tower
		var cost: int = summed
		assert_true(t.level == REBUILD_LEVEL, "%s: rebuilt at level %d" % [data.id, REBUILD_LEVEL])
		assert_true(t.model_tier == TowerData.model_tier(REBUILD_LEVEL), "%s: rebuilt tower shows the tier of its level" % data.id)
		assert_true(1000000 - _gold.gold == cost, "%s: gold spent equals the rebuild cost" % data.id)
		assert_true(t.invested_gold == cost, "%s: invested gold equals the rebuild cost" % data.id)
		assert_true(t.health.hp == t.health.max_hp and t.health.max_hp == data.levels[REBUILD_LEVEL - 1].max_hp, "%s: HP is full at the level 14 max" % data.id)
		assert_true(t.priority == data.default_priority, "%s: priority is back to the default" % data.id)
		assert_true(_service.get_tower_info(slot_id).sell_value == floori(float(cost) * GameConfig.sell_refund_pct), "%s: sell value follows the rebuild cost" % data.id)
		if data == BARRICADE:
			var shown: Array[String] = []
			for i in range(1, 4):
				var n := t.find_child("Level%d" % i, true, false) as Node3D
				if n != null and n.visible:
					shown.append("Level%d" % i)
			assert_true(shown == ["Level2"], "barricade rebuilt at level 14 shows only Level2 (shows %s)" % [shown])

func test_arrow_tier_path_real_data() -> void:
	print("
[GROUP 8d] Arrow tier path with the real data")
	var t2 := GameConfig.tower_tier2_level
	var t3 := GameConfig.tower_tier3_level
	_reset()
	_gold.gold = 1000000
	_service.build(&"W1", &"arrow")
	var t := _slot(&"W1").tower
	assert_true(_upgrade_to(&"W1", t2 - 1) and t.model_tier == 1, "arrow: model tier 1 below the tier 2 level")
	assert_true(not _service.upgrade(&"W1") and _service.get_upgrade_block_reason(&"W1") == &"COMMANDER_LEVEL", "arrow: tier 2 level blocked by COMMANDER_LEVEL below the gate")
	assert_true(t.level == t2 - 1 and t.model_tier == 1, "arrow: refused upgrade leaves level and model tier alone")
	EventBus.level_up.emit(GameConfig.tower_gate_tier2, 0)
	assert_true(_service.upgrade(&"W1") and t.level == t2 and t.model_tier == 2, "arrow: tier 2 level upgrades at the gate and shows model tier 2")
	assert_true(_upgrade_to(&"W1", t3 - 1) and t.model_tier == 2, "arrow: levels inside tier 2 need no further gate")
	assert_true(not _service.upgrade(&"W1") and _service.get_upgrade_block_reason(&"W1") == &"COMMANDER_LEVEL", "arrow: tier 3 level blocked at the tier 2 gate")
	EventBus.level_up.emit(GameConfig.tower_gate_tier3, 0)
	assert_true(_service.upgrade(&"W1") and t.level == t3 and t.model_tier == 3, "arrow: tier 3 level upgrades at the gate and shows model tier 3")
	assert_true(_upgrade_to(&"W1", GameConfig.tower_max_level) and t.model_tier == 3, "arrow: levels inside tier 3 need no further gate")
	assert_true(not _service.upgrade(&"W1") and _service.get_upgrade_block_reason(&"W1") == &"MAX_LEVEL", "arrow: top level reports MAX_LEVEL")

## Runs `action` with the heal station data registered in the service, then restores the lists.
func _with_heal_station(action: Callable) -> void:
	var saved_towers := _service.towers.duplicate()
	var saved_scenes := _service.tower_scenes.duplicate()
	_service.towers.append(_service.heal_station_data)
	_service.tower_scenes[&"heal_station"] = HEAL_STATION_SCENE
	action.call()
	_service.towers.assign(saved_towers)
	_service.tower_scenes = saved_scenes

func test_heal_station_tier_gate() -> void:
	print("
[GROUP 8e] The tier gate also applies to the heal station")
	_with_heal_station(_check_heal_station_gate)

func _check_heal_station_gate() -> void:
	var t2 := GameConfig.tower_tier2_level
	var t3 := GameConfig.tower_tier3_level
	var gid := _ground_id(0)
	_reset()
	_gold.gold = 1000000
	assert_true(_service.build(gid, &"heal_station"), "heal station builds at level 1")
	var t := _slot(gid).tower
	assert_true(_upgrade_to(gid, t2 - 1), "heal station reaches the level below the tier 2 level")
	_denied.clear()
	assert_true(not _service.upgrade(gid), "heal station: tier 2 level refused below the gate")
	assert_true(_service.get_upgrade_block_reason(gid) == &"COMMANDER_LEVEL", "heal station: reason is COMMANDER_LEVEL for tier 2")
	assert_true(_denied == [[&"COMMANDER_LEVEL", 0]], "heal station: build_denied COMMANDER_LEVEL, 0")
	EventBus.level_up.emit(GameConfig.tower_gate_tier2, 0)
	assert_true(_service.upgrade(gid) and t.level == t2 and t.model_tier == 2, "heal station: tier 2 level allowed at the gate")
	assert_true(_upgrade_to(gid, t3 - 1), "heal station reaches the level below the tier 3 level")
	assert_true(not _service.upgrade(gid) and _service.get_upgrade_block_reason(gid) == &"COMMANDER_LEVEL", "heal station: tier 3 level refused at the tier 2 gate")
	EventBus.level_up.emit(GameConfig.tower_gate_tier3, 0)
	assert_true(_service.upgrade(gid) and t.level == t3 and t.model_tier == 3, "heal station: tier 3 level allowed at the gate")

func test_rebuild_heal_station_real_data() -> void:
	print("
[GROUP 8f] Rebuild a level 14 heal station from the real data")
	_with_heal_station(_check_heal_station_rebuild)

func _check_heal_station_rebuild() -> void:
	var gid := _ground_id(0)
	_reset()
	EventBus.level_up.emit(GameConfig.tower_gate_tier3, 0)
	_gold.gold = 1000000
	_service.build(gid, &"heal_station")
	assert_true(_upgrade_to(gid, REBUILD_LEVEL), "heal station reaches the level to lose")
	_slot(gid).ruin()
	# Back to commander level 0: rebuilding must not need the level again.
	EventBus.run_started.emit()
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	_gold.gold = 1000000
	assert_true(_service.build(gid, &"heal_station", REBUILD_LEVEL), "heal station rebuild works at commander level 0")
	var t := _slot(gid).tower
	assert_true(t.level == REBUILD_LEVEL and t.model_tier == TowerData.model_tier(REBUILD_LEVEL), "heal station rebuilt at level %d with its model tier" % REBUILD_LEVEL)
	assert_true(1000000 - _gold.gold == HEAL_STATION.get_total_cost(REBUILD_LEVEL), "heal station rebuild costs the summed level costs")
	assert_true(t.priority == HEAL_STATION.default_priority, "heal station priority is back to the default")

func test_tier_gate_table() -> void:
	print("\n[GROUP 9a] Upgrade gate table")
	var t2 := GameConfig.tower_tier2_level
	var t3 := GameConfig.tower_tier3_level
	assert_true(1 < t2 and t2 < t3 and t3 <= GameConfig.tower_max_level, "tier levels sit inside the level range")
	assert_true(_service.get_upgrade_required_level(t2) == GameConfig.tower_gate_tier2, "the tier 2 level needs the tier 2 gate")
	assert_true(_service.get_upgrade_required_level(t3) == GameConfig.tower_gate_tier3, "the tier 3 level needs the tier 3 gate")
	var next_to_tiers := [t2 - 1, t2 + 1, t3 - 1, t3 + 1]
	assert_true(next_to_tiers.all(func(n): return _service.get_upgrade_required_level(n) == 0), "levels next to the tier levels need nothing")
	var gated := 0
	for n in range(2, GameConfig.tower_max_level + 1):
		if _service.get_upgrade_required_level(n) > 0:
			gated += 1
	assert_true(gated == 2, "exactly two levels have a gate")

func test_tower_data_sanity() -> void:
	print("\n[GROUP 9c] Tower data covers every level")
	for data in [ARROW, CANNON, BARRICADE, HEAL_STATION]:
		assert_true(data.levels.size() == GameConfig.tower_max_level, "%s: one level per tower_max_level" % data.id)
		assert_true(data.levels.all(func(lv): return lv.build_cost > 0), "%s: every build_cost is above 0" % data.id)

func test_level_cap() -> void:
	print("\n[GROUP 9b] Level cap")
	var cap := GameConfig.tower_max_level
	assert_true(_service.get_max_level(_over) == cap, "get_max_level caps long data at tower_max_level")
	assert_true(_service.get_max_level(ARROW) == ARROW.levels.size(), "get_max_level keeps short data as is")
	_reset()
	EventBus.level_up.emit(GameConfig.tower_gate_tier3, 0)
	_service.build(&"W1", OVER_ID)
	assert_true(_upgrade_to(&"W1", cap), "upgrades stop at tower_max_level")
	assert_true(_service.get_upgrade_block_reason(&"W1") == &"MAX_LEVEL", "reason is MAX_LEVEL at the cap even with levels left in the data")
	var info := _service.get_tower_info(&"W1")
	assert_true(info.get("is_max") == true and not info.has("upgrade_cost"), "info is_max at the cap, no upgrade price")
	assert_true(not _service.upgrade(&"W1") and _slot(&"W1").tower.level == cap, "upgrade past the cap refused")
	var g := _gold.gold
	assert_true(not _service.build(&"W2", OVER_ID, cap + 1), "build above the cap refused")
	assert_true(_gold.gold == g, "gold unchanged after the refused build")

func test_scene_data() -> void:
	print("\n[GROUP 22] Tower scenes carry the data BuildService uses")
	for type in [&"arrow", &"cannon", &"barricade", LONG_ID, OVER_ID]:
		var inst = _service.tower_scenes[type].instantiate()
		assert_true(inst.data == _service.get_data(type), "%s scene carries the data BuildService uses" % type)
		inst.free()
	var heal = HEAL_STATION_SCENE.instantiate()
	assert_true(heal.data == _service.heal_station_data, "heal station scene carries heal_station_data")
	heal.free()

func test_level_range() -> void:
	print("\n[GROUP 9] Level out of range")
	_reset()
	assert_true(not _service.build(&"W1", &"arrow", 0), "level 0 refused")
	assert_true(not _service.build(&"W1", &"arrow", ARROW.levels.size() + 1), "level above max refused")
	assert_true(_gold.gold == 5000, "gold unchanged")

## Runs `action` from inside `signal_ref`, so it only succeeds when the slot is not locked.
## The result of each nested call lands in _nested_results.
func _connect_nested(signal_ref: Signal, action: Callable) -> Callable:
	var handler := func(slot_id: StringName, _a = null, _b = null) -> void:
		_nested_results.append(action.call(slot_id))
	signal_ref.connect(handler)
	return handler

func test_transaction_lock() -> void:
	print("\n[GROUP 10] Slot lock during a transaction")
	var cost1 := ARROW.levels[0].build_cost

	# build -> nested sell on the same slot.
	_reset()
	_nested_results.clear()
	var handler := _connect_nested(EventBus.tower_built, func(id): return _service.sell(id))
	var ok := _service.build(&"W1", &"arrow")
	EventBus.tower_built.disconnect(handler)
	assert_true(ok, "outer build works")
	assert_true(_nested_results == [false], "nested sell during build refused")
	assert_true(_slot(&"W1").state == Enums.SlotState.OCCUPIED, "tower still stands after the nested sell")
	assert_true(_gold.gold == 5000 - cost1, "gold spent once, nothing refunded")

	# build -> nested upgrade on the same slot (would succeed with every gate open).
	_reset()
	EventBus.level_up.emit(GameConfig.tower_gate_tier3, 0)
	_nested_results.clear()
	handler = _connect_nested(EventBus.tower_built, func(id): return _service.upgrade(id))
	ok = _service.build(&"W1", &"arrow")
	EventBus.tower_built.disconnect(handler)
	assert_true(ok, "outer build works with the upgrade handler")
	assert_true(_nested_results == [false], "nested upgrade during build refused")
	assert_true(_slot(&"W1").tower.level == 1, "tower stays at level 1")
	assert_true(_gold.gold == 5000 - cost1, "gold spent once for the build")

	# upgrade -> nested sell on the same slot.
	_reset()
	EventBus.level_up.emit(GameConfig.tower_gate_tier3, 0)
	_service.build(&"W1", &"arrow")
	_nested_results.clear()
	handler = _connect_nested(EventBus.tower_upgraded, func(id): return _service.sell(id))
	ok = _service.upgrade(&"W1")
	EventBus.tower_upgraded.disconnect(handler)
	assert_true(ok, "outer upgrade works")
	assert_true(_nested_results == [false], "nested sell during upgrade refused")
	assert_true(_slot(&"W1").state == Enums.SlotState.OCCUPIED and _slot(&"W1").tower.level == 2, "level 2 tower still stands")

	# sell -> nested build on the same slot (the slot is already EMPTY, so it would succeed).
	_reset()
	_service.build(&"W1", &"arrow")
	var before := _gold.gold
	var refund := floori(float(_slot(&"W1").tower.invested_gold) * GameConfig.sell_refund_pct)
	_nested_results.clear()
	handler = _connect_nested(EventBus.tower_sold, func(id): return _service.build(id, &"arrow"))
	ok = _service.sell(&"W1")
	EventBus.tower_sold.disconnect(handler)
	assert_true(ok, "outer sell works")
	assert_true(_nested_results == [false], "nested build during sell refused")
	assert_true(_slot(&"W1").state == Enums.SlotState.EMPTY, "slot is EMPTY after the sell")
	assert_true(_gold.gold == before + refund, "gold rose by the refund only")

	# sell -> nested sell on the same slot and on another slot. The same slot is already EMPTY when
	# tower_sold fires, so that refusal does not depend on the lock; the other slot checks that the
	# lock is per slot and that no tower is refunded twice.
	_reset()
	_service.build(&"W1", &"arrow")
	_service.build(&"W2", &"arrow")
	before = _gold.gold
	refund = floori(float(_slot(&"W1").tower.invested_gold) * GameConfig.sell_refund_pct)
	var refund_other := floori(float(_slot(&"W2").tower.invested_gold) * GameConfig.sell_refund_pct)
	_nested_results.clear()
	handler = _connect_nested(EventBus.tower_sold, func(id): return _service.sell(id) if id == &"W1" else false)
	var handler_other := _connect_nested(EventBus.tower_sold, func(id): return _service.sell(&"W2") if id == &"W1" else false)
	ok = _service.sell(&"W1")
	EventBus.tower_sold.disconnect(handler)
	EventBus.tower_sold.disconnect(handler_other)
	assert_true(ok, "outer sell works with the nested sell handlers")
	# The sell of W2 emits tower_sold too, so the handlers run again for it; only that one call succeeds.
	assert_true(_nested_results[0] == false, "nested sell of the same slot during sell refused")
	assert_true(_slot(&"W1").state == Enums.SlotState.EMPTY, "slot is EMPTY after the sell")
	assert_true(_nested_results.count(true) == 1 and _slot(&"W2").state == Enums.SlotState.EMPTY, "nested sell of another slot has its own lock and goes through")
	assert_true(_gold.gold == before + refund + refund_other, "each tower refunded exactly once")
	assert_true(_service.build(&"W1", &"arrow"), "build on the slot works after the transaction")

func test_heal_on_prep() -> void:
	print("
[GROUP 11] PREP reward heal: prep_tower_heal_pct of max HP (TWR-18)")
	_reset()
	_service.build(&"W1", &"arrow")
	var t := _slot(&"W1").tower
	var max_hp: int = t.health.max_hp
	var step: int = floori(GameConfig.prep_tower_heal_pct * float(max_hp))
	t.take_damage(max_hp - 1)
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	assert_true(t.health.hp == 1 + step, "a conditional PREP heals floor(35% x max HP), not to full")
	t.take_damage(1)
	var low: int = t.health.hp
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	assert_true(t.health.hp == low, "a PREP not reached from a fight (the opening countdown) does not heal")
	EventBus.state_changed.emit(&"HAZARD_TRIAL", GameState.wave_state)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	assert_true(t.health.hp == low, "coming back from the Hazard Trial room is the same PREP: no second heal")
	EventBus.state_changed.emit(&"BOSS_COMBAT", GameState.wave_state)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	assert_true(t.health.hp == max_hp, "the heal stops at max HP")

func _ground_id(i: int) -> StringName:
	return StringName("G%d" % (i + 1))

## Fills the first max_ground_buildings GROUND slots with Arrow towers.
func _fill_ground() -> void:
	for i in GameConfig.max_ground_buildings:
		_service.build(_ground_id(i), &"arrow")

func _on_slot_changed(slot_id: StringName, new_state: StringName) -> void:
	_slot_changes.append([slot_id, new_state])

func test_clear_rubble() -> void:
	print("\n[GROUP 12] Clear rubble")
	_reset()
	_service.build(&"G1", &"arrow")
	_slot(&"G1").ruin()
	var g := _gold.gold
	_slot_changes.clear()
	EventBus.slot_state_changed.connect(_on_slot_changed)
	var ok := _service.clear_rubble(&"G1")
	EventBus.slot_state_changed.disconnect(_on_slot_changed)
	var slot := _slot(&"G1")
	assert_true(ok, "clear_rubble returns true")
	assert_true(slot.state == Enums.SlotState.EMPTY, "slot is EMPTY")
	assert_true(slot.last_data == null and slot.last_level == 0, "lost tower forgotten")
	assert_true(_gold.gold == g, "gold unchanged")
	assert_true(_slot_changes == [[&"G1", &"EMPTY"]], "slot_state_changed(EMPTY) emitted once")
	var has_rebuild := false
	for option in _service.get_build_options(&"G1"):
		has_rebuild = has_rebuild or option.rebuild
	assert_true(not has_rebuild, "no rebuild entry left")
	assert_true(not slot.rubble.visible, "rubble hidden")
	assert_true(not _service.clear_rubble(&"G1"), "EMPTY slot refused")
	_service.build(&"G1", &"arrow")
	assert_true(not _service.clear_rubble(&"G1"), "OCCUPIED slot refused")
	_slot(&"G1").ruin()
	TimeManager.request_pause(TimeManager.REASON_USER)
	assert_true(not _service.clear_rubble(&"G1"), "refused while paused (CLR-05: any phase otherwise)")
	assert_true(_slot(&"G1").state == Enums.SlotState.RUINED, "still RUINED after the refusal")
	TimeManager.release_pause(TimeManager.REASON_USER)
	assert_true(not _service.clear_rubble(&"missing"), "unknown slot refused")

func test_ground_cap() -> void:
	print("\n[GROUP 13] Ground building cap")
	_reset()
	_fill_ground()
	assert_true(_service.get_ground_used() == GameConfig.max_ground_buildings, "ground used reaches the cap")
	assert_true(_service.is_ground_full(), "ground is full")
	var extra := _ground_id(GameConfig.max_ground_buildings)
	var g := _gold.gold
	_denied.clear()
	assert_true(not _service.build(extra, &"arrow"), "build on an EMPTY ground slot refused")
	assert_true(_denied.size() == 1 and _denied[0] == [&"GROUND_FULL", 0], "build_denied GROUND_FULL")
	assert_true(_gold.gold == g, "gold unchanged")
	var options := _service.get_build_options(extra)
	assert_true(not options.is_empty() and options.all(func(o): return o.locked_reason == &"GROUND_FULL"), "options carry locked_reason GROUND_FULL")
	assert_true(_service.build(&"W1", &"arrow"), "WALL slot still builds")
	assert_true(_service.get_ground_used() == GameConfig.max_ground_buildings, "WALL does not count")
	_reset()
	options = _service.get_build_options(&"G1")
	assert_true(not options.is_empty() and options.all(func(o): return o.locked_reason == &""), "no locked_reason when not full")

func test_ground_cap_ruined() -> void:
	print("\n[GROUP 14] Ruined slots keep their place")
	_reset()
	_fill_ground()
	var extra := _ground_id(GameConfig.max_ground_buildings)
	_slot(&"G1").ruin()
	assert_true(_service.get_ground_used() == GameConfig.max_ground_buildings, "ground used unchanged by ruin")
	assert_true(not _service.build(extra, &"arrow"), "extra slot still refused")
	assert_true(_service.build(&"G1", &"arrow"), "build on a RUINED ground slot works when full")

func test_ground_cap_clear() -> void:
	print("\n[GROUP 15] Clearing frees a place")
	_reset()
	_fill_ground()
	var extra := _ground_id(GameConfig.max_ground_buildings)
	var cap := GameConfig.max_ground_buildings
	_slot(&"G1").ruin()
	assert_true(_service.clear_rubble(&"G1"), "rubble cleared")
	assert_true(_service.get_ground_used() == cap - 1, "ground used dropped by 1")
	assert_true(_service.build(extra, &"arrow"), "extra slot builds now")
	assert_true(GameConfig.max_ground_buildings == cap, "cap setting unchanged")

func test_ground_cap_sell() -> void:
	print("\n[GROUP 16] Selling frees a place")
	_reset()
	_fill_ground()
	assert_true(_service.sell(&"G2"), "sold a ground tower")
	assert_true(_service.get_ground_used() == GameConfig.max_ground_buildings - 1, "ground used dropped by 1")

func _nested_clear(_slot_id: StringName, _new_state: StringName) -> void:
	_nested_result = _service.build(&"G1", &"arrow")
	_nested_ran = true

func test_clear_rubble_lock() -> void:
	print("\n[GROUP 17] Slot lock while clearing")
	_reset()
	_service.build(&"G1", &"arrow")
	_slot(&"G1").ruin()
	_nested_ran = false
	var gold_before := _gold.gold
	EventBus.slot_state_changed.connect(_nested_clear)
	var ok := _service.clear_rubble(&"G1")
	EventBus.slot_state_changed.disconnect(_nested_clear)
	assert_true(ok, "outer clear works")
	assert_true(_nested_ran, "nested handler ran")
	assert_true(not _nested_result, "nested build on the slot being cleared refused")
	assert_true(_slot(&"G1").state == Enums.SlotState.EMPTY, "slot is EMPTY after the outer clear")
	assert_true(_gold.gold == gold_before, "gold unchanged")

## Total XP a fresh tracker needs to reach the given commander level.
func _xp_to_reach(level: int) -> float:
	var stats: CharacterStats = load("res://data/config/commander_stats.tres")
	var total := 0.0
	for n in range(1, level + 1):
		total += float(stats.get_xp_to_level(n))
	return total

func test_real_xp_tracker() -> void:
	print("\n[GROUP 18] Commander level from the real XpTracker")
	var g2 := GameConfig.tower_gate_tier2
	var g3 := GameConfig.tower_gate_tier3
	var t2 := GameConfig.tower_tier2_level
	var t3 := GameConfig.tower_tier3_level
	# Stays in the tree until the runner quits, so its deferred first emit has a live node.
	var tracker := XpTracker.new()
	add_child(tracker)

	# Just below the tier 2 gate.
	_reset()
	_service.build(&"W1", LONG_ID)
	assert_true(_upgrade_to(&"W1", t2 - 1), "TC3: tower reaches the level below the tier 2 level")
	_denied.clear()
	var g := _gold.gold
	tracker.add_xp(_xp_to_reach(g2 - 1))
	assert_true(tracker.commander_level == g2 - 1, "TC3: tracker reaches the level below the tier 2 gate")
	assert_true(_service.get_commander_level() == g2 - 1, "TC3: service level matches the tracker")
	assert_true(_service.get_upgrade_block_reason(&"W1") == &"COMMANDER_LEVEL", "TC3: reason is COMMANDER_LEVEL")
	assert_true(_service.get_tower_info(&"W1").get("upgrade_locked") == true, "TC3: info says locked")
	assert_true(not _service.upgrade(&"W1"), "TC3: upgrade onto the tier 2 level refused")
	assert_true(_denied == [[&"COMMANDER_LEVEL", 0]], "TC3: build_denied COMMANDER_LEVEL, 0")
	assert_true(_slot(&"W1").tower.level == t2 - 1, "TC3: tower stays below the tier 2 level")
	assert_true(_gold.gold == g, "TC3: gold unchanged")

	# Exactly on the tier 2 gate.
	var xp_stats: CharacterStats = load("res://data/config/commander_stats.tres")
	if xp_stats.xp_base == 5 and xp_stats.xp_step == 4:
		assert_true(_xp_to_reach(g2) == 44.0, "TC4: total XP to the tier 2 gate is 44")
	else:
		print("  [SKIP] TC4: XP milestone check needs xp_base 5 and xp_step 4")
	tracker.add_xp(_xp_to_reach(g2) - _xp_to_reach(g2 - 1))
	assert_true(_service.get_commander_level() == g2, "TC4: service reaches the tier 2 gate")
	assert_true(_service.get_tower_info(&"W1").get("upgrade_locked") == false, "TC4: info says unlocked")
	assert_true(_service.upgrade(&"W1"), "TC4: upgrade onto the tier 2 level allowed")
	assert_true(_slot(&"W1").tower.level == t2, "TC4: tower is at the tier 2 level")
	assert_true(_upgrade_to(&"W1", t3 - 1), "TC4: tower reaches the level below the tier 3 level")
	var info := _service.get_tower_info(&"W1")
	assert_true(info.get("upgrade_required_level") == g3, "TC4: next requirement is the tier 3 gate")
	assert_true(info.get("upgrade_locked") == true, "TC4: tier 3 upgrade is locked")

	# Exactly on the tier 3 gate.
	tracker.add_xp(_xp_to_reach(g3) - _xp_to_reach(g2))
	assert_true(_service.get_commander_level() == g3, "TC5: service reaches the tier 3 gate")
	assert_true(_service.upgrade(&"W1"), "TC5: upgrade onto the tier 3 level allowed")
	assert_true(_slot(&"W1").tower.level == t3, "TC5: tower reaches the tier 3 level")

	# xp_changed alone, as after restoring a run.
	_reset()
	var level_ups: Array = []
	var count_level_up := func(level: int, _picks: int) -> void: level_ups.append(level)
	EventBus.level_up.connect(count_level_up)
	EventBus.xp_changed.emit(0.0, g2, 17.0, 0)
	EventBus.level_up.disconnect(count_level_up)
	assert_true(_service.get_commander_level() == g2, "TC6: xp_changed alone sets the level")
	assert_true(level_ups.is_empty(), "TC6: no level_up was emitted")
	_service.build(&"W2", LONG_ID)
	assert_true(_upgrade_to(&"W2", t2), "TC6: upgrade onto the tier 2 level allowed after xp_changed alone")

	# One add_xp call crossing several levels.
	_reset()
	level_ups.clear()
	EventBus.level_up.connect(count_level_up)
	tracker.add_xp(_xp_to_reach(g3))
	EventBus.level_up.disconnect(count_level_up)
	assert_true(level_ups.size() == g3, "TC8: level_up emitted once per level gained")
	assert_true(tracker.commander_level == g3, "TC8: tracker reaches the tier 3 gate")
	assert_true(_service.get_commander_level() == g3, "TC8: service level matches the tracker")
	assert_true(tracker.pending_picks == g3, "TC8: one pending pick per level gained")

	# run_started resets both the tracker and the service.
	_reset()
	tracker.add_xp(_xp_to_reach(g3))
	_service.build(&"W3", LONG_ID)
	_upgrade_to(&"W3", t2 - 1)
	EventBus.run_started.emit()
	_gold.gold = 5000
	assert_true(tracker.commander_level == 0 and tracker.xp == 0.0, "TC9: tracker is reset by run_started")
	assert_true(_service.get_commander_level() == 0, "TC9: service level is reset by run_started")
	assert_true(_service.get_tower_info(&"W3").get("upgrade_locked") == true, "TC9: tower below the tier 2 level is locked again")
	assert_true(not _service.upgrade(&"W3"), "TC9: upgrade blocked again")
	assert_true(_service.get_upgrade_block_reason(&"W3") == &"COMMANDER_LEVEL", "TC9: reason is COMMANDER_LEVEL")

## Counts gold_changed while `action` runs. The counter is an Array so the lambda can fill it.
func _count_gold_changes(action: Callable) -> int:
	var changes: Array = []
	var counter := func(_g: int) -> void: changes.append(_g)
	EventBus.gold_changed.connect(counter)
	action.call()
	EventBus.gold_changed.disconnect(counter)
	return changes.size()

func test_gold_changed_once() -> void:
	print("\n[GROUP 19] One gold_changed per finished transaction")
	_reset()
	EventBus.level_up.emit(GameConfig.tower_gate_tier3, 0)
	assert_true(_count_gold_changes(func(): _service.build(&"W1", &"arrow")) == 1, "build emits gold_changed once")
	assert_true(_count_gold_changes(func(): _service.upgrade(&"W1")) == 1, "upgrade emits gold_changed once")
	assert_true(_count_gold_changes(func(): _service.sell(&"W1")) == 1, "sell emits gold_changed once")

	_reset()
	_gold.gold = ARROW.levels[0].build_cost - 1
	assert_true(_count_gold_changes(func(): _service.build(&"W1", &"arrow")) == 0, "refused build (not enough gold) emits none")

	_reset()
	_service.build(&"W1", LONG_ID)
	_upgrade_to(&"W1", GameConfig.tower_tier2_level - 1)
	assert_true(_count_gold_changes(func(): _service.upgrade(&"W1")) == 0, "upgrade blocked by commander level emits none")

	_reset()
	_service.build(&"W1", &"arrow")
	_slot(&"W1").ruin()
	assert_true(_count_gold_changes(func(): _service.sell(&"W1")) == 0, "sell on a RUINED slot emits none")

	_reset()
	TimeManager.request_pause(TimeManager.REASON_USER)
	assert_true(_count_gold_changes(func(): _service.build(&"W1", &"arrow")) == 0, "build while paused emits none")
	TimeManager.release_pause(TimeManager.REASON_USER)

func test_missing_gold_manager() -> void:
	print("\n[GROUP 20] Missing GoldManager")
	_reset()
	_service.build(&"W1", &"arrow")
	remove_child(_gold)
	assert_true(_service.get_upgrade_block_reason(&"W1") == &"NO_GOLD_MANAGER", "reason is NO_GOLD_MANAGER")
	assert_true(not _service.build(&"W2", &"arrow"), "build refused")
	assert_true(not _service.sell(&"W1"), "sell refused")
	assert_true(not _service.upgrade(&"W1"), "upgrade refused")
	assert_true(_slot(&"W1").state == Enums.SlotState.OCCUPIED and _slot(&"W2").state == Enums.SlotState.EMPTY, "slots unchanged")
	add_child(_gold)
	assert_true(_service.get_upgrade_block_reason(&"W1") != &"NO_GOLD_MANAGER", "reason clears when the GoldManager is back")
	assert_true(_service.sell(&"W1"), "sell works again")

func test_wallet() -> void:
	print("\n[GROUP 21] Wallet: no interest, no cap, never negative")
	_reset()
	_gold.gold = 1000
	for state in [&"COMBAT", &"SUMMARY", &"PREP"]:
		EventBus.state_changed.emit(state, GameState.wave_state)
	assert_true(_gold.gold == 1000, "BuildService adds no gold across a wave")
	_gold.add(1_000_000)
	assert_true(_gold.gold == 1_001_000, "no cap on the wallet")
	EventBus.run_started.emit()
	assert_true(_gold.gold == GameConfig.starting_gold, "run_started resets to the starting gold")
	var g := _gold.gold
	assert_true(not _gold.try_spend(g + 1), "cannot spend more than the wallet holds")
	assert_true(_gold.gold == g, "gold unchanged after the refused spend")

## A 16 m corridor with rows at -5, 0 and +5 m: one column of three cells seals it, two do not.
## boss_pos is where the boss melee marker stands, columns how many cell columns the grid has, rows the row offsets
## and holes the cells left out.
func _make_path_grid(boss_pos: Vector3 = Vector3(-2, 0, 0), columns: int = 3,
		rows: PackedFloat32Array = PackedFloat32Array([-5, 0, 5]), holes: Array[Vector2i] = []) -> Node3D:
	var holder := Node3D.new()
	_root.add_child(holder)
	var spawn := Area3D.new()
	var box := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4, 4, 16)
	box.shape = shape
	spawn.add_child(box)
	holder.add_child(spawn)
	spawn.global_position = Vector3(30, 0, 0)
	var lane := Path3D.new()
	lane.curve = Curve3D.new()
	lane.curve.add_point(Vector3(30, 0, 0))
	lane.curve.add_point(Vector3(-4, 0, 0))
	holder.add_child(lane)
	var boss := Marker3D.new()
	holder.add_child(boss)
	boss.global_position = boss_pos
	var data := GridData.new()
	data.origin = Vector3(5, 0, 0)
	data.column_dir = Vector3.RIGHT
	data.columns = columns
	data.row_offsets = rows
	data.holes = holes
	data.corridor_width = 16.0
	var grid := GroundGrid.new()
	grid.name = "PathGrid"
	grid.grid_data = data
	grid.spawn_zone = spawn
	grid.lane = lane
	grid.boss_melee_point = boss
	# The cells are checked and spawned in GroundGrid._ready, so its markers must be in the tree first.
	holder.add_child(grid)
	return holder

## Puts a tower on slot_id and ruins it at level 2, as a tower placed outside BuildService would be.
func _seal_with_rubble(slot_id: StringName) -> void:
	var s := _slot(slot_id)
	s.place_tower(ARROW_SCENE.instantiate())
	s.tower.apply_level(2)
	s.ruin()

func test_blocks_path() -> void:
	print("
[GROUP 23] Ground builds that seal the path")
	_reset()
	var holder := _make_path_grid()
	var w := GameConfig.path_check_min_width
	var grid := holder.get_node("PathGrid") as GroundGrid
	var data := grid.grid_data
	var premise := grid.cells.size() == 9 and GameConfig.max_ground_buildings >= 3
	premise = premise and _cell_gap(data, Vector2i(0, 0), Vector2i(0, 1)) < w
	premise = premise and _cell_gap(data, Vector2i(0, 1), Vector2i(0, 2)) < w
	premise = premise and data.corridor_width * 0.5 - (data.row_offsets[2] + GameConfig.grid_cell_size * 0.5) < w
	premise = premise and _cell_gap(data, Vector2i(0, 0), Vector2i(0, 2)) >= w
	assert_true(premise, "premise: 9 cells, cap >= 3, gaps in the 16 m corridor fit the test")
	if not premise:
		holder.free()
		return

	# 1-3: two cells leave the lane, the third of the column is refused.
	assert_true(_service.build(&"G_0_0", &"arrow") and _service.build(&"G_0_1", &"arrow"), "two cells of a column are built")
	assert_true(_denied.is_empty(), "no denial for the first two")
	var opts := _service.get_build_options(&"G_0_2")
	var all_locked := not opts.is_empty()
	for o in opts:
		all_locked = all_locked and o["locked_reason"] == BuildService.BLOCKS_PATH
	assert_true(all_locked, "every menu entry of the sealing cell is locked with BLOCKS_PATH")
	var g := _gold.gold
	_denied.clear()
	assert_true(not _service.build(&"G_0_2", &"arrow"), "the sealing build is refused")
	assert_true(_denied == [[&"BLOCKS_PATH", 0]], "build_denied carries BLOCKS_PATH and no shortfall")
	assert_true(_gold.gold == g, "gold unchanged after the refusal")
	assert_true(_slot(&"G_0_2").state == Enums.SlotState.EMPTY and _slot(&"G_0_2").tower == null, "the sealing cell stays empty")
	assert_true(not _built.has(&"G_0_2"), "no tower_built for the refused cell")

	# 4-5: a diagonal neighbour seals too, a far cell does not.
	assert_true(_service.would_block_path(_slot(&"G_1_2"), ARROW), "the diagonal cell (gap under min_width) is blocked")
	var far_ok := true
	for o in _service.get_build_options(&"G_2_2"):
		far_ok = far_ok and o["locked_reason"] == &""
	assert_true(far_ok, "no entry of the far cell is locked")
	assert_true(_service.build(&"G_2_2", &"arrow"), "the far cell is built")

	# 6: with the cap reached the ground reason wins.
	var full_opts := _service.get_build_options(&"G_0_2")
	assert_true(not full_opts.is_empty() and full_opts[0]["locked_reason"] == &"GROUND_FULL", "GROUND_FULL takes priority over BLOCKS_PATH")

	# 7-8: walls and slots outside the grid are not checked.
	assert_true(not _service.would_block_path(_slot(&"W1"), ARROW), "wall slots never block")
	_denied.clear()
	assert_true(_service.build(&"W1", &"arrow") and _denied.is_empty(), "a wall build goes ahead")
	assert_true(not _service.would_block_path(_slot(&"G1"), ARROW), "a ground slot outside the grid is not checked")

	# 9-12: rubble closing the layout.
	_reset()
	assert_true(_service.build(&"G_0_0", &"arrow") and _service.build(&"G_0_1", &"arrow"), "two cells built again")
	_seal_with_rubble(&"G_0_2")
	var ruin := _slot(&"G_0_2")
	assert_true(ruin.state == Enums.SlotState.RUINED and ruin.last_level == 2, "the third cell is rubble at level 2")
	var rubble_ok := true
	for o in _service.get_build_options(&"G_0_2"):
		var data_id: StringName = o["data"].id
		var expected: StringName = &"" if data_id == &"arrow" else BuildService.BLOCKS_PATH
		rubble_ok = rubble_ok and o["locked_reason"] == expected
	assert_true(rubble_ok, "rebuild and arrow stay open, every other type is BLOCKS_PATH")
	g = _gold.gold
	_denied.clear()
	assert_true(not _service.build(&"G_0_2", &"cannon"), "another type on the sealed rubble is refused")
	assert_true(_denied == [[&"BLOCKS_PATH", 0]], "the refusal is BLOCKS_PATH")
	assert_true(_gold.gold == g and ruin.state == Enums.SlotState.RUINED and ruin.last_data == ARROW, "gold and rubble unchanged")
	assert_true(_service.build(&"G_0_2", &"arrow", 2), "rebuilding the same type is not checked")
	assert_true(g - _gold.gold == ARROW.get_total_cost(2), "the rebuild costs the summed price")
	assert_true(_denied == [[&"BLOCKS_PATH", 0]], "the rebuild adds no denial")

	# 13: clean up so later groups see no grid slots.
	_reset()
	_root.remove_child(holder)
	holder.free()
	assert_true(_service.find_slot(&"G_0_0") == null, "grid slots are gone after cleanup")

## Five columns, rows at -5, -2.125 and 5 m. The boss stands in the wall-side strip, 3.2 m clear of every cell, so the
## pocket around it is shut only by the two outer cells of the wall-side row and the cell of the second row above it
## (each pair of them is closer than the path width). Any two leave it reachable, the third closes it, and the gate
## stays open the whole time through the free side of the corridor.
func test_blocks_boss_point_path() -> void:
	print("
[GROUP 24] Ground builds that cut the path to the boss point only")
	_reset()
	var boss_pos := Vector3(10, 0, -6.4)
	# The wall-side cells within the boss clear zone are left out, as the clear zone would drop them.
	var boss_holes: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	var holder := _make_path_grid(boss_pos, 5, PackedFloat32Array([-5, -2.125, 5]), boss_holes)
	var w := GameConfig.path_check_min_width
	var grid := holder.get_node("PathGrid") as GroundGrid
	var data := grid.grid_data
	var gate := Vector3(-4, 0, 0)
	var spawn := Vector3(30, 0, 0)
	var goals: Array[Vector3] = [data.gate_goal(gate, w), boss_pos]
	var gate_only: Array[Vector3] = [goals[0]]
	var pair: Array[Vector2i] = [Vector2i(0, 0), Vector2i(4, 0)]
	var trio: Array[Vector2i] = [Vector2i(0, 0), Vector2i(4, 0), Vector2i(2, 1)]
	var premise := GameConfig.max_ground_buildings >= 3
	for id in [&"G_0_0", &"G_4_0", &"G_2_1", &"G_0_2"]:
		premise = premise and grid.cells.has(id)
	premise = premise and not grid.cells.has(&"G_2_0")
	premise = premise and grid.get_boss_point().is_equal_approx(boss_pos)
	premise = premise and data.is_path_open([] as Array[Vector2i], spawn, gate, goals, w)
	premise = premise and data.is_path_open(pair, spawn, gate, goals, w)
	# The third building closes the boss point only: the gate goal is still reachable on its own.
	premise = premise and data.unreachable_goals(trio, spawn, gate, goals, w) == PackedInt32Array([1])
	premise = premise and data.is_path_open(trio, spawn, gate, gate_only, w)
	assert_true(premise, "premise: the third cell closes the boss point and leaves the gate reachable")
	if not premise:
		holder.free()
		return

	# 1-2: two cells leave both goals open.
	assert_true(_service.build(&"G_0_0", &"arrow") and _service.build(&"G_4_0", &"arrow"), "the two outer cells of the wall-side row are built")
	assert_true(_denied.is_empty(), "no denial for the first two")

	# 3-7: the third cell is refused for the boss point alone.
	var opts := _service.get_build_options(&"G_2_1")
	var all_locked := not opts.is_empty()
	for o in opts:
		all_locked = all_locked and o["locked_reason"] == BuildService.BLOCKS_PATH
	assert_true(all_locked, "every menu entry of the boss-sealing cell is locked with BLOCKS_PATH")
	var g := _gold.gold
	_denied.clear()
	assert_true(not _service.build(&"G_2_1", &"arrow"), "the build that cuts the boss point is refused")
	assert_true(_denied == [[&"BLOCKS_PATH", 0]], "build_denied carries BLOCKS_PATH and no shortfall")
	assert_true(_gold.gold == g, "gold unchanged after the refusal")
	assert_true(_slot(&"G_2_1").state == Enums.SlotState.EMPTY and _slot(&"G_2_1").tower == null, "the refused cell stays empty")
	assert_true(not _built.has(&"G_2_1"), "no tower_built for the refused cell")

	# 8-9: a cell that leaves the pocket open is still buildable.
	assert_true(not _service.would_block_path(_slot(&"G_0_2"), ARROW), "a cell away from the pocket is not blocked")
	assert_true(_service.build(&"G_0_2", &"arrow"), "that cell is built")

	# 10: clean up so later groups see no grid slots.
	_reset()
	_root.remove_child(holder)
	holder.free()
	assert_true(_service.find_slot(&"G_0_0") == null, "grid slots are gone after cleanup")

## Edge-to-edge distance between two cell squares of data.
func _cell_gap(data: GridData, a: Vector2i, b: Vector2i) -> float:
	var h: float = GameConfig.grid_cell_size * 0.5
	var d := data.cell_position(a) - data.cell_position(b)
	return Vector2(maxf(absf(d.x) - 2.0 * h, 0.0), maxf(absf(d.z) - 2.0 * h, 0.0)).length()
