extends Node

## W12-KT14: building, selling and reclaiming during combat (Update 1).
## - every building action works in COMBAT, BOSS_COMBAT and the opening countdown (BLD-13)
## - refused while paused, during the boss intro and in the Hazard Trial, gold untouched
## - a ground cell with a living enemy within build_enemy_clearance is refused (BLD-15)
## - sell refunds sell_refund_pct, raised by the SELL_REFUND meta item up to the cap (SELL-01, SHP-14)
## - reclaim refunds 100% inside the window of an unused tower, then closes for good (SELL-10)
## - starter towers have no reclaim and sell only from starter_sell_unlock_wave (SELL-09)
## - the path check covers every spawn zone, not only the grid's own (GRID-07, SPN-16)
## - the SELL_REFUND item is in the shop catalog with the SRS prices

const SLOT_SCENE: PackedScene = preload("res://systems/build/slot.tscn")
const ARROW: TowerData = preload("res://data/towers/arrow.tres")
const CANNON: TowerData = preload("res://data/towers/cannon.tres")
const BARRICADE: TowerData = preload("res://data/towers/barricade.tres")
const ARROW_SCENE: PackedScene = preload("res://entities/tower/arrow.tscn")
const CANNON_SCENE: PackedScene = preload("res://entities/tower/cannon.tscn")
const BARRICADE_SCENE: PackedScene = preload("res://entities/tower/barricade.tscn")

@export var quit_when_done := true

var passes: int = 0
var fails: int = 0

var _root: Node3D
var _gold: GoldManager
var _service: BuildService
var _run_state: RunState
var _denied: Array = []
var _reclaimed: Array = []

func _ready() -> void:
	print("\n=======================================================")
	print("       BUILD DURING COMBAT RUNNER (W12-KT14)           ")
	print("=======================================================")
	_setup()
	test_actions_in_every_phase()
	test_refused_when_paused_or_in_hazard()
	await test_enemy_in_cell()
	test_sell_refund_meta()
	test_reclaim_window()
	test_reclaim_after_use()
	test_starter_rules()
	test_side_spawn_path()
	test_shop_item()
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
		printerr("  [FAIL] %s" % test_name)

func _setup() -> void:
	_root = Node3D.new()
	add_child(_root)
	_gold = GoldManager.new()
	add_child(_gold)
	_run_state = RunState.new()
	add_child(_run_state)
	_service = BuildService.new()
	_service.towers = [ARROW, CANNON, BARRICADE]
	_service.tower_scenes = {&"arrow": ARROW_SCENE, &"cannon": CANNON_SCENE, &"barricade": BARRICADE_SCENE}
	add_child(_service)
	for id in [&"W1", &"W2"]:
		_make_slot(id, Enums.SlotZone.WALL, Vector3(0, 0, 0))
	_make_slot(&"G1", Enums.SlotZone.GROUND, Vector3(20, 0, 20))
	_make_slot(&"G2", Enums.SlotZone.GROUND, Vector3(40, 0, 20))
	EventBus.build_denied.connect(func(reason, shortfall): _denied.append([reason, shortfall]))
	EventBus.tower_reclaimed.connect(func(slot_id, refund): _reclaimed.append([slot_id, refund]))

func _make_slot(id: StringName, zone: Enums.SlotZone, pos: Vector3) -> Slot:
	var slot := SLOT_SCENE.instantiate() as Slot
	slot.name = String(id)
	slot.slot_id = id
	slot.zone = zone
	_root.add_child(slot)
	slot.global_position = pos
	return slot

func _reset(state: StringName = &"COMBAT") -> void:
	for node in get_tree().get_nodes_in_group(&"slot"):
		(node as Slot).set_state(Enums.SlotState.EMPTY)
	EventBus.run_started.emit()
	EventBus.state_changed.emit(state, GameState.wave_state)
	_run_state.sell_refund_pct = GameConfig.sell_refund_pct
	_run_state.wave_index = 5
	_gold.gold = 5000
	_denied.clear()
	_reclaimed.clear()

func _slot(id: StringName) -> Slot:
	return _service.find_slot(id)

func test_actions_in_every_phase() -> void:
	print("\n[GROUP 1] Every building action works in any wave phase (BLD-13)")
	for state in [&"COMBAT", &"BOSS_COMBAT", &"PREP"]:
		_reset(state)
		assert_true(_service.can_operate(), "%s: can_operate" % state)
		assert_true(_service.build(&"W1", &"arrow"), "%s: build" % state)
		assert_true(_service.upgrade(&"W1"), "%s: upgrade" % state)
		assert_true(_service.set_priority(&"W1", Enums.TargetPriority.NEAREST), "%s: change target priority" % state)
		assert_true(_service.sell(&"W1"), "%s: sell" % state)
		_service.build(&"G1", &"arrow")
		_slot(&"G1").ruin()
		assert_true(_service.clear_rubble(&"G1"), "%s: clear rubble" % state)

func test_refused_when_paused_or_in_hazard() -> void:
	print("\n[GROUP 2] Refused while paused, in the boss intro and in the Hazard Trial")
	_reset()
	_service.build(&"W1", &"arrow")
	var g := _gold.gold
	TimeManager.request_pause(TimeManager.REASON_USER)
	_denied.clear()
	assert_true(not _service.build(&"W2", &"arrow"), "build refused while paused")
	assert_true(_denied == [[BuildService.PAUSED, 0]], "build_denied says PAUSED")
	assert_true(not _service.sell(&"W1"), "sell refused while paused")
	assert_true(not _service.set_priority(&"W1", Enums.TargetPriority.NEAREST), "priority refused while paused")
	TimeManager.release_pause(TimeManager.REASON_USER)
	EventBus.state_changed.emit(&"BOSS_INTRO", GameState.wave_state)
	assert_true(not _service.can_operate(), "boss intro refuses")
	EventBus.state_changed.emit(&"BOSS_COMBAT", GameState.wave_state)
	EventBus.hazard_trial_entered.emit(5, [])
	assert_true(_service.get_operate_block_reason() == BuildService.IN_HAZARD, "in the Hazard Trial: IN_HAZARD")
	assert_true(not _service.upgrade(&"W1"), "upgrade refused in the Hazard Trial")
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)
	assert_true(_service.can_operate(), "allowed again after leaving the room")
	assert_true(_gold.gold == g, "gold unchanged by every refusal")

func test_enemy_in_cell() -> void:
	print("\n[GROUP 3] A living enemy near a ground cell refuses the build (BLD-15)")
	_reset()
	var enemy := Node3D.new()
	enemy.add_to_group(&"enemy")
	_root.add_child(enemy)
	var half := GameConfig.grid_cell_size * 0.5
	var reach := GameConfig.build_enemy_clearance
	var cell := _slot(&"G1").global_position
	enemy.global_position = cell + Vector3(half + reach - 0.1, 0, 0)
	assert_true(_service.has_enemy_near(_slot(&"G1")), "enemy just inside the clearance is found")
	var locked := true
	for o in _service.get_build_options(&"G1"):
		locked = locked and o["locked_reason"] == BuildService.ENEMY_IN_CELL
	assert_true(locked, "every build option says ENEMY_IN_CELL")
	var g := _gold.gold
	_denied.clear()
	assert_true(not _service.build(&"G1", &"arrow"), "build refused")
	assert_true(_denied == [[BuildService.ENEMY_IN_CELL, 0]], "build_denied says ENEMY_IN_CELL")
	assert_true(_gold.gold == g and _slot(&"G1").state == Enums.SlotState.EMPTY, "nothing spent, slot empty")
	assert_true(_service.build(&"W1", &"arrow"), "wall slots are not checked")
	enemy.global_position = cell + Vector3(half + reach + 0.2, 0, 0)
	assert_true(_service.build(&"G1", &"arrow"), "enemy just outside the clearance: build goes through")
	_service.sell(&"G1")
	enemy.global_position = cell
	enemy.queue_free()
	await get_tree().process_frame
	_denied.clear()
	_gold.gold = 5000
	var built := _service.build(&"G1", &"arrow")
	assert_true(built, "a freed enemy no longer blocks %s" % [_denied])

func test_sell_refund_meta() -> void:
	print("\n[GROUP 4] Sell share and the SELL_REFUND meta item (SELL-01, SHP-14)")
	_reset()
	_service.build(&"W1", &"arrow")
	var invested := _slot(&"W1").tower.invested_gold
	assert_true(_slot(&"W1").tower.get_sell_value() == floori(invested * 0.90 + 0.0001), "level 0: 90%")
	var mods := MetaUpgrades.get_run_modifiers({"SELL_REFUND": 3})
	assert_true(is_equal_approx(mods["sell_refund_pct"], 0.93), "3 levels give 93%")
	mods = MetaUpgrades.get_run_modifiers({"SELL_REFUND": 99})
	assert_true(is_equal_approx(mods["sell_refund_pct"], GameConfig.sell_refund_cap), "capped at sell_refund_cap")
	var cfg := RunConfig.create_default(1, MetaUpgrades.get_run_modifiers({"SELL_REFUND": 5}))
	assert_true(is_equal_approx(cfg.sell_refund_pct, 0.95), "RunConfig carries 95% for 5 levels")
	_run_state.sell_refund_pct = cfg.sell_refund_pct
	var expected := floori(invested * 0.95 + 0.0001)
	assert_true(_slot(&"W1").tower.get_sell_value() == expected, "the tower reads the run's sell share")
	var g := _gold.gold
	assert_true(_service.sell(&"W1") and _gold.gold == g + expected, "sale pays 95%")

func test_reclaim_window() -> void:
	print("\n[GROUP 5] Reclaim inside the window refunds everything (SELL-10)")
	_reset()
	var g := _gold.gold
	_service.build(&"W1", &"arrow")
	_service.upgrade(&"W1")
	var t := _slot(&"W1").tower
	assert_true(t.can_reclaim() and _service.can_reclaim(&"W1"), "fresh tower can be reclaimed")
	assert_true(is_equal_approx(t.get_reclaim_time_left(), GameConfig.reclaim_window), "window is reclaim_window game seconds")
	assert_true(_service.get_tower_info(&"W1")["can_reclaim"], "tower info reports the reclaim")
	_run_state.sell_refund_pct = 0.5
	assert_true(_service.reclaim(&"W1"), "reclaim goes through")
	assert_true(_gold.gold == g, "gold fully back, build and upgrade, sell share ignored")
	assert_true(_slot(&"W1").state == Enums.SlotState.EMPTY, "slot empty")
	assert_true(_reclaimed.size() == 1 and _reclaimed[0][0] == &"W1", "tower_reclaimed sent once")
	_service.build(&"W1", &"arrow")
	t = _slot(&"W1").tower
	t.reclaim_until = TimeManager.game_time - 0.01
	_denied.clear()
	assert_true(not _service.reclaim(&"W1"), "window over: reclaim refused")
	assert_true(_denied == [[BuildService.RECLAIM_CLOSED, 0]], "build_denied says RECLAIM_CLOSED")
	assert_true(_slot(&"W1").state == Enums.SlotState.OCCUPIED, "tower still standing")

func test_reclaim_after_use() -> void:
	print("\n[GROUP 6] A used tower has no reclaim")
	_reset()
	_service.build(&"G2", &"barricade")
	var t := _slot(&"G2").tower
	assert_true(t.can_reclaim(), "unhurt barricade can be reclaimed")
	t.take_damage(5)
	assert_true(t.has_been_used and not t.can_reclaim(), "losing HP closes the reclaim")
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	assert_true(not t.can_reclaim(), "the PREP heal does not reopen it")
	_service.build(&"W2", &"arrow")
	var arrow := _slot(&"W2").tower
	arrow.has_been_used = true
	assert_true(not _service.reclaim(&"W2"), "an Arrow that fired is refused")
	assert_true(_service.sell(&"W2"), "it can still be sold")

func test_starter_rules() -> void:
	print("\n[GROUP 7] Starter towers: no reclaim, sale from wave 3 (SELL-09)")
	_reset()
	var tower := ARROW_SCENE.instantiate() as Tower
	tower.is_starter = true
	_slot(&"W1").place_tower(tower)
	tower.open_reclaim_window()
	assert_true(not tower.can_reclaim(), "starter tower never opens a reclaim window")
	_run_state.wave_index = GameConfig.starter_sell_unlock_wave - 1
	_denied.clear()
	assert_true(not _service.sell(&"W1"), "starter refused before the unlock wave")
	assert_true(_denied.is_empty(), "no build_denied, the greyed Sell button says why")
	_run_state.wave_index = GameConfig.starter_sell_unlock_wave
	assert_true(_service.sell(&"W1"), "starter sold from the unlock wave, in combat")

func test_side_spawn_path() -> void:
	print("\n[GROUP 8] Path check from every spawn zone (GRID-07)")
	_reset()
	# Main spawn between the grid columns and the gate; a side spawn beyond the last column.
	var holder := _make_path_grid(6.25)
	var main_ok := _service.build(&"G_2_0", &"arrow") and _service.build(&"G_2_1", &"arrow")
	assert_true(main_ok, "two cells of the far column are built")
	assert_true(not _service.would_block_path(_slot(&"G_2_2"), ARROW), "with one spawn zone the third cell is allowed")
	var side := Area3D.new()
	side.add_to_group(&"spawn_zone")
	holder.add_child(side)
	side.global_position = Vector3(30, 0, 0)
	assert_true(_service.would_block_path(_slot(&"G_2_2"), ARROW), "the side spawn zone makes it seal a lane")
	_denied.clear()
	assert_true(not _service.build(&"G_2_2", &"arrow"), "build refused")
	assert_true(_denied == [[BuildService.BLOCKS_PATH, 0]], "build_denied says BLOCKS_PATH")
	_reset()
	_root.remove_child(holder)
	holder.free()

func _make_path_grid(spawn_x: float) -> Node3D:
	var holder := Node3D.new()
	_root.add_child(holder)
	var spawn := Area3D.new()
	var box := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	# Thin, so it sits in the gap between columns 0 and 1 and no cell is dropped.
	shape.size = Vector3(0.2, 4, 0.2)
	box.shape = shape
	spawn.add_child(box)
	holder.add_child(spawn)
	spawn.global_position = Vector3(spawn_x, 0, 0)
	var lane := Path3D.new()
	lane.curve = Curve3D.new()
	lane.curve.add_point(Vector3(30, 0, 0))
	lane.curve.add_point(Vector3(-4, 0, 0))
	holder.add_child(lane)
	var boss := Marker3D.new()
	holder.add_child(boss)
	boss.global_position = Vector3(-2, 0, 0)
	var data := GridData.new()
	data.origin = Vector3(5, 0, 0)
	data.column_dir = Vector3.RIGHT
	data.columns = 3
	data.row_offsets = PackedFloat32Array([-5, 0, 5])
	data.corridor_width = 16.0
	var grid := GroundGrid.new()
	grid.name = "PathGrid"
	grid.grid_data = data
	grid.spawn_zone = spawn
	grid.lane = lane
	grid.boss_melee_point = boss
	holder.add_child(grid)
	return holder

func test_shop_item() -> void:
	print("\n[GROUP 9] SELL_REFUND in the meta shop catalog")
	var item := MetaUpgrades.find_item(&"SELL_REFUND")
	assert_true(item != null, "catalog has SELL_REFUND")
	if item == null:
		return
	assert_true(item.costs == PackedInt32Array([30, 50, 70, 100, 140]), "prices 30 / 50 / 70 / 100 / 140")
	assert_true(is_equal_approx(item.get_effect(0), 90.0) and is_equal_approx(item.get_effect(5), 95.0), "effect 90% to 95%")
	assert_true(MetaUpgrades.get_max_levels().get("SELL_REFUND", 0) == 5, "5 levels")
