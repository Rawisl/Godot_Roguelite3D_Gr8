extends Node

## Automated test runner verifying:
## - Towers only go on WALL slots (ids W*); the corridor has 3 of them and no ground slot
## - WALL menu has Arrow and Cannon
## - Slot.allowed_types narrows the zone, never widens it
## - Missing W slot, wrong prefix and duplicate slot_id are logged on load

const LEVEL_SCENE: PackedScene = preload("res://levels/corridor/level.tscn")
const SLOT_SCENE: PackedScene = preload("res://systems/build/slot.tscn")
const ARROW: TowerData = preload("res://data/towers/arrow.tres")
const CANNON: TowerData = preload("res://data/towers/cannon.tres")

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var failed_names: PackedStringArray = []

func _ready() -> void:
	print("\n=======================================================")
	print("       AUTOMATED SLOT ZONE RUNNER TEST                 ")
	print("=======================================================")

	test_corridor_layout()
	test_buildable_types()
	test_allowed_types_narrow()
	test_layout_validation_logs()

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

func _ids(list: Array[TowerData]) -> String:
	var out: PackedStringArray = []
	for d in list:
		out.append(String(d.id))
	return ",".join(out)

func _make_slot(parent: Node, id: StringName, zone: Enums.SlotZone) -> Slot:
	var slot := SLOT_SCENE.instantiate() as Slot
	slot.name = String(id)
	slot.slot_id = id
	slot.zone = zone
	parent.add_child(slot)
	return slot

## require_walls = false skips the required WALL id check for small hand-made layouts.
## wall_ids, when given, replaces the default required WALL ids (a level that sets its own).
func _make_manager(root: Node, require_walls := true, wall_ids: Array[StringName] = []) -> SlotManager:
	var mgr := SlotManager.new()
	mgr.slot_root = root
	if not require_walls:
		mgr.required_wall_ids = []
	elif not wall_ids.is_empty():
		mgr.required_wall_ids = wall_ids
	add_child(mgr)
	return mgr

func test_corridor_layout() -> void:
	print("
[GROUP 1] Corridor layout: WALL slots only")
	var level := LEVEL_SCENE.instantiate()
	add_child(level)
	var mgr := _make_manager(level, true, (level.get_node("Slots") as SlotManager).required_wall_ids)
	assert_true(mgr.get_all_slots().size() == 3, "corridor has 3 slots (got %d)" % mgr.get_all_slots().size())
	assert_true(mgr.get_slots_in_zone(Enums.SlotZone.WALL).size() == 3, "3 WALL slots")
	assert_true(mgr.get_layout_problems().is_empty(), "no layout problems: %s" % ", ".join(mgr.get_layout_problems()))
	var order: PackedStringArray = []
	for s in mgr.get_all_slots():
		order.append(String(s.slot_id))
	assert_true(",".join(order) == "W1,W2,W3", "WALL slots listed W1..W3")
	mgr.free()
	level.free()

func test_buildable_types() -> void:
	print("
[GROUP 2] Build menu")
	var root := Node3D.new()
	add_child(root)
	_make_slot(root, &"W1", Enums.SlotZone.WALL)
	var mgr := _make_manager(root, false)
	var all: Array[TowerData] = [ARROW, CANNON]
	assert_true(_ids(mgr.get_buildable_types(&"W1", all)) == "arrow,cannon", "WALL: Arrow, Cannon")
	mgr.get_slot(&"W1").set_state(Enums.SlotState.OCCUPIED)
	assert_true(mgr.get_buildable_types(&"W1", all).is_empty(), "OCCUPIED slot offers nothing")
	mgr.get_slot(&"W1").set_state(Enums.SlotState.RUINED)
	assert_true(mgr.get_buildable_types(&"W1", all).is_empty(), "RUINED slot is lost for good")
	mgr.free()
	root.free()

func test_allowed_types_narrow() -> void:
	print("
[GROUP 3] allowed_types narrows the slot")
	var root := Node3D.new()
	add_child(root)
	var w := _make_slot(root, &"W1", Enums.SlotZone.WALL)
	w.allowed_types = [&"cannon"]
	var mgr := _make_manager(root, false)
	var all: Array[TowerData] = [ARROW, CANNON]
	assert_true(_ids(mgr.get_buildable_types(&"W1", all)) == "cannon", "WALL slot limited to Cannon")
	mgr.free()
	root.free()

func test_layout_validation_logs() -> void:
	print("
[GROUP 4] Load-time checks ([LOG])")
	var root := Node3D.new()
	add_child(root)
	for i in range(1, 4):  # W4 left out on purpose
		_make_slot(root, StringName("W%d" % i), Enums.SlotZone.WALL)
	_make_slot(root, &"W2", Enums.SlotZone.WALL).name = "W2_copy"  # duplicate id
	_make_slot(root, &"G_0_0", Enums.SlotZone.GROUND)   # no ground slot any more
	_make_slot(root, &"X1", Enums.SlotZone.WALL)        # unknown prefix
	_make_slot(root, &"W9", 2 as Enums.SlotZone)        # old FAR value left in a scene
	var mgr := _make_manager(root)
	var problems := "
".join(mgr.get_layout_problems())
	assert_true("missing slot 'W4'" in problems, "missing W4 is logged")
	assert_true("duplicate slot_id 'W2'" in problems, "duplicate W2 is logged")
	assert_true("slot 'G_0_0' must be a WALL slot" in problems, "a GROUND slot is logged")
	assert_true("slot 'X1' must be a WALL slot" in problems, "unknown prefix is logged")
	assert_true("slot 'W9' has invalid zone value 2" in problems, "old NEAR/FAR value is logged")
	assert_true(mgr.get_all_slots().size() == 6, "duplicate is skipped, 6 slots kept")
	mgr.free()
	root.free()
