extends Node
## The town shop and smithy: prices and carry caps, the potion, the teleport scroll and its cast,
## the full repair of the Fortress and the wall towers, the whole weapon repair and the panels.

const COMBAT := &"COMBAT"
const OUTLINE := [Vector2(-40, -10), Vector2(-20, -10), Vector2(-20, 10), Vector2(-40, 10)]
const SLOT_SCENE := preload("res://systems/build/slot.tscn")
const ARROW := preload("res://data/towers/arrow.tres")
const ARROW_SCENE := preload("res://entities/tower/arrow.tscn")

var passes := 0
var fails := 0
var _commander: CharacterBody3D
var _fortress: Fortress
var _gold: GoldManager
var _run: RunState
var _supplies: TownSupplies
var _area: TownArea
var _service: BuildService
var _slot: Slot


func _ready() -> void:
	# The scroll is tested as if it were in the game; test_scroll_off covers the game without it.
	var was_enabled: bool = GameConfig.recall_scroll_enabled
	GameConfig.recall_scroll_enabled = true
	_setup()
	test_buying()
	test_potion()
	test_scroll()
	test_locked_in_hazard_room()
	test_full_repair()
	test_smithy()
	GameConfig.recall_scroll_enabled = false
	test_scroll_off()
	GameConfig.recall_scroll_enabled = was_enabled
	test_start_potions()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


func _marker(at: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	_area.add_child(marker)
	marker.global_position = at
	return marker


func _setup() -> void:
	_area = TownArea.new()
	add_child(_area)
	_area.boundary = PackedVector2Array(OUTLINE)
	_area.revive_point = _marker(Vector3(-35, 0, 0))
	_area.entry_point = _marker(Vector3(-28, 0, 0))
	_area.inside_gate = _marker(Vector3(-22, 0, 0))
	_area.outside_gate = _marker(Vector3(-15, 0, 0))
	_run = RunState.new()
	add_child(_run)
	_gold = GoldManager.new()
	add_child(_gold)
	_service = BuildService.new()
	_service.towers = [ARROW]
	_service.tower_scenes = {&"arrow": ARROW_SCENE}
	add_child(_service)
	_slot = SLOT_SCENE.instantiate() as Slot
	_slot.slot_id = &"wall_test"
	_slot.zone = Enums.SlotZone.WALL
	add_child(_slot)
	_fortress = preload("res://entities/fortress/fortress.tscn").instantiate()
	add_child(_fortress)
	_commander = preload("res://entities/commander/commander.tscn").instantiate()
	add_child(_commander)
	_commander.set_physics_process(false)
	for child in _commander.get_children():
		child.set_physics_process(false)
	_supplies = _commander.town_supplies
	EventBus.state_changed.emit(COMBAT, GameState.wave_state)


func _go_inside() -> void:
	_commander.town_state.enter(_area.revive_point.global_position)


func _go_outside() -> void:
	_commander.town_state.reset()
	_commander.global_position = Vector3(5, 0, 0)


func test_buying() -> void:
	_go_outside()
	_gold.gold = 5000
	assert_true(not _supplies.buy(TownSupplies.POTION) and _gold.gold == 5000, "nothing is sold outside the quarter")
	_go_inside()
	assert_true(_supplies.buy(TownSupplies.POTION) and _supplies.potions == 1 and _gold.gold == 5000 - GameConfig.potion_price, "a potion costs its price, during a wave too")
	for i in GameConfig.potion_max_carry:
		_supplies.buy(TownSupplies.POTION)
	assert_true(_supplies.potions == GameConfig.potion_max_carry and _supplies.block_reason(TownSupplies.POTION) == TownSupplies.BLOCK_CARRY_FULL, "potions stop at the carry cap")
	_gold.gold = GameConfig.scroll_price - 1
	assert_true(not _supplies.buy(TownSupplies.SCROLL) and _supplies.block_reason(TownSupplies.SCROLL) == TownSupplies.BLOCK_NO_GOLD, "not enough gold changes nothing")


func test_potion() -> void:
	_go_outside()
	var health: HealthComponent = _commander.health
	var count := _supplies.potions
	assert_true(not _supplies.use_potion() and _supplies.potions == count, "a potion is kept at full HP")
	health.hp = 1
	assert_true(_supplies.use_potion() and health.hp == 1 + roundi(health.max_hp * GameConfig.potion_heal_pct) and _supplies.potions == count - 1, "a potion heals its share")


func test_scroll() -> void:
	_go_inside()
	_gold.gold = 5000
	_supplies.buy(TownSupplies.SCROLL)
	_supplies.buy(TownSupplies.SCROLL)
	assert_true(not _supplies.start_cast(), "no cast inside the quarter")
	_go_outside()
	assert_true(_supplies.start_cast() and _supplies.is_casting(), "the cast starts during a wave")
	_commander.take_damage(DamageInfo.true_damage(5))
	assert_true(not _supplies.is_casting() and _supplies.scrolls == 2 and not _commander.is_in_town(), "a hit breaks the cast and keeps the scroll")
	_supplies.start_cast()
	_supplies.tick_cast(GameConfig.scroll_cast_time - 0.1)
	assert_true(_supplies.is_casting() and not _commander.is_in_town(), "still casting just before the end")
	_supplies.tick_cast(0.1)
	assert_true(_commander.is_in_town() and _commander.global_position.is_equal_approx(_area.revive_point.global_position) and _supplies.scrolls == 1, "the finished cast lands in the quarter and spends the scroll")


## The scroll out of the game: not sold, not handed over, not read, and no slot, row or key line for it.
func test_scroll_off() -> void:
	_supplies.reset()
	_go_inside()
	_gold.gold = 5000
	assert_true(not TownSupplies.items().has(TownSupplies.SCROLL) and not _supplies.buy(TownSupplies.SCROLL) and _gold.gold == 5000, "the scroll is not sold")
	assert_true(_supplies.buy(TownSupplies.POTION), "the potion still is")
	_supplies.reset()
	_supplies.give_practice_supplies()
	assert_true(_supplies.potions == 2 and _supplies.scrolls == 0, "practice hands over potions only")
	_go_outside()
	_supplies.scrolls = 1
	assert_true(not _supplies.start_cast() and not _supplies.is_casting(), "a scroll cannot be read")
	_supplies.scrolls = 0
	var bar := preload("res://ui/hud/parts/supplies_bar.tscn").instantiate() as SuppliesBar
	add_child(bar)
	assert_true(bar.get_slot(TownSupplies.POTION).visible and not bar.get_slot(TownSupplies.SCROLL).visible, "the HUD has no slot for it")
	bar.free()
	var shop := load("res://ui/hud/parts/town_stall_panel.tscn").instantiate() as TownStallPanel
	shop.stall = TownArea.STALL_SHOP
	add_child(shop)
	shop.refresh()
	assert_true(shop.get_row(TownSupplies.SCROLL) == null and shop.get_row(TownSupplies.POTION) != null and shop.get_row(TownSupplies.FULL_REPAIR) != null, "the shop has no row for it")
	shop.free()
	var keys := (load("res://ui/screens/control_list.gd") as GDScript).new() as Control
	add_child(keys)
	var labels := keys.find_children("*", "Label", true, false).map(func(label: Node) -> String: return (label as Label).text)
	assert_true(not labels.has(tr(&"controls.use_scroll")) and labels.has(tr(&"controls.use_potion")), "the key list leaves it out")
	keys.free()


## Potions bought in the meta shop are in the bag from the start and are not counted as bought in the run.
func test_start_potions() -> void:
	var recorder := RunStatsRecorder.new()
	recorder.write_log = false
	add_child(recorder)
	# The second pass lets the recorder hear the start of the run before the bag is filled.
	for bag_last in [false, true]:
		if bag_last:
			EventBus.run_started.disconnect(_supplies.reset)
			EventBus.run_started.connect(_supplies.reset)
		for level in 3:
			_run.init_from_config(RunConfig.create_default(1, MetaUpgrades.get_run_modifiers({"START_POTIONS": level})))
			EventBus.run_started.emit()
			EventBus.wave_started.emit(1, false)
			var order := "bag filled %s" % ("last" if bag_last else "first")
			assert_true(_supplies.potions == level, "level %d starts with %d potions, %s" % [level, level, order])
			var row: Dictionary = recorder.get_waves()[0]
			assert_true(int(row["potions_bought"]) == 0, "none of them counts as bought, %s" % order)
	_go_inside()
	_gold.gold = 5000
	assert_true(_supplies.buy(TownSupplies.POTION) and int(recorder.get_waves()[0]["potions_bought"]) == 1, "one bought in the run does")
	_go_outside()
	recorder.free()
	_run.init_from_config(RunConfig.create_default(1))
	_supplies.reset()
	assert_true(_supplies.potions == 0, "a run without the item starts with none")


func test_locked_in_hazard_room() -> void:
	var bar := preload("res://ui/hud/parts/supplies_bar.tscn").instantiate() as SuppliesBar
	add_child(bar)
	var potion := bar.get_slot(TownSupplies.POTION)
	var scroll := bar.get_slot(TownSupplies.SCROLL)
	_go_outside()
	_supplies.give_practice_supplies()
	_commander.health.hp = 1
	assert_true(not potion.disabled and not scroll.disabled, "carried items light their slots")
	EventBus.hazard_trial_entered.emit(5, [])
	var count := _supplies.potions
	assert_true(potion.disabled and scroll.disabled, "both slots are grey in the Hazard room")
	assert_true(not _supplies.use_potion() and not _supplies.start_cast() and _supplies.potions == count, "neither item works in the Hazard room")
	EventBus.supplies_changed.emit(_supplies.potions, _supplies.scrolls)
	assert_true(potion.disabled and scroll.disabled, "a new count does not light them there")
	EventBus.hazard_trial_exited.emit(&"BOSS_DIED", 0, 0, 0.0, 0)
	assert_true(not potion.disabled and not scroll.disabled, "they light up again outside")
	EventBus.supplies_changed.emit(0, 0)
	assert_true(potion.disabled and scroll.disabled, "with none carried they stay grey")
	bar.free()
	_supplies.reset()


func test_full_repair() -> void:
	_go_inside()
	_gold.gold = 5000
	_fortress.health.hp = _fortress.health.max_hp
	assert_true(_supplies.block_reason(TownSupplies.FULL_REPAIR) == TownSupplies.BLOCK_NOTHING, "nothing to repair is not sold")
	var tower := ARROW_SCENE.instantiate() as Tower
	_slot.place_tower(tower)
	tower.apply_level(2)
	tower.health.hp = 1
	_fortress.health.hp = 10
	assert_true(_supplies.buy(TownSupplies.FULL_REPAIR) and _gold.gold == 5000 - GameConfig.full_repair_price, "the full repair is paid once")
	assert_true(_fortress.health.hp == _fortress.health.max_hp, "the Fortress is full")
	var back := _slot.tower
	assert_true(_slot.state == Enums.SlotState.OCCUPIED and back != null and back.level == 2 and back.health.hp == back.health.max_hp, "the standing wall tower is healed")
	back.health.hp = 1
	assert_true(_supplies.block_reason(TownSupplies.FULL_REPAIR) == TownSupplies.BLOCK_USED, "once per run")
	EventBus.wave_started.emit(2, false)
	assert_true(not _supplies.buy(TownSupplies.FULL_REPAIR) and back.health.hp == 1, "the next wave does not open it again")
	_supplies.reset()
	assert_true(_supplies.buy(TownSupplies.FULL_REPAIR) and back.health.hp == back.health.max_hp, "a new run does; a hurt tower is healed")


func test_smithy() -> void:
	_run.grant_weapon(&"frost")
	var max_value := _run.get_max_durability(&"frost")
	_run.weapon_durability[&"frost"] = max_value - 15
	_run.mithril = 1
	assert_true(_run.repair_full_cost(&"frost") == 2 and not _run.repair_weapon_full(&"frost") and _run.mithril == 1, "the whole repair needs all of its Mithril")
	_run.mithril = 3
	var panel := load("res://ui/hud/parts/town_stall_panel.tscn").instantiate() as TownStallPanel
	panel.stall = TownArea.STALL_SMITHY
	add_child(panel)
	panel.refresh()
	panel.get_button(&"frost", &"RepairFull").pressed.emit()
	assert_true(_run.get_durability(&"frost") == max_value and _run.mithril == 1, "the full button repairs to the max")
	assert_true(panel.get_button(&"frost", &"Repair").disabled, "a full weapon cannot be repaired")
	panel.free()

	var shop := load("res://ui/hud/parts/town_stall_panel.tscn").instantiate() as TownStallPanel
	shop.stall = TownArea.STALL_SHOP
	add_child(shop)
	_go_inside()
	_gold.gold = 5000
	var scrolls := _supplies.scrolls
	shop.refresh()
	shop.get_button(TownSupplies.SCROLL, &"Buy").pressed.emit()
	assert_true(_supplies.scrolls == scrolls + 1, "the shop button buys")
	shop.free()
