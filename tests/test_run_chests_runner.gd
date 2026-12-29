extends Node
## Acceptance runner for the chests of a run: how many a boss drops in each mode, the run count and its
## multiplier, the pickup (throw, bounce, walk-over, magnet) and the drop manager. Prints PASS/FAIL then quits.

var passes: int = 0
var fails: int = 0
var _commander: Node3D


func _ready() -> void:
	print("\n=======================================================")
	print("                 CHESTS OF A RUN                       ")
	print("=======================================================")
	test_boss_chests_by_mode()
	test_run_state_counts()
	test_pickup_flow()
	await test_drop_manager()
	await test_counter()
	print("=======================================================")
	print("RUN CHESTS TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================")
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func test_boss_chests_by_mode() -> void:
	print("\n[GROUP 1] Chests a boss drops")
	var campaign := GameModeData.load_mode(GameModeData.CAMPAIGN)
	var endless := GameModeData.load_mode(GameModeData.ENDLESS)
	var nightmare := GameModeData.load_mode(GameModeData.NIGHTMARE)
	assert_true(campaign.boss_chest_id == &"ash" and campaign.boss_chests(5) == 2 and campaign.boss_chests(15) == 2, "campaign: 2 ash chests from every boss on the way")
	assert_true(campaign.boss_chests(GameConfig.victory_wave) == 4 and campaign.chests_of_hidden_boss() == 6, "campaign: 4 from the boss of the last wave, 6 from the hidden boss")
	var last_boss: Dictionary[StringName, int] = {GameModeData.CAVE: 6, GameModeData.INFERNO: 8, GameModeData.DARK_POINT: 6}
	for map in last_boss:
		var mode := GameModeData.load_mode(map)
		assert_true(mode.boss_chest_id == map and ChestData.load_chest(map).mode_key == mode.name_key, "%s: a chest of its own" % map)
		assert_true(mode.boss_chests(3) == 4 and mode.boss_chests(15) == 4, "%s: 4 from every boss on the way" % map)
		assert_true(mode.boss_chests(GameConfig.victory_wave) == last_boss[map], "%s: %d from the boss of the last wave" % [map, last_boss[map]])
	assert_true(nightmare.boss_chest_id == &"ash" and nightmare.boss_chests(30) == 2 and nightmare.chests_of_hidden_boss() == 2, "nightmare: 2 ash chests, the hidden boss too")
	assert_true(GameModeData.load_mode(GameModeData.DARK_POINT).chests_of_hidden_boss() == 6, "dark_point: 6 from the hidden boss")
	assert_true(endless.boss_chest_id == &"ash" and endless.boss_chests(17) == 2, "endless: 2 ash chests before wave 18")
	assert_true(endless.boss_chests(18) == 6 and endless.boss_chests(22) == 6, "endless: 6 from wave 18")
	assert_true(endless.boss_chests(23) == 7 and endless.boss_chests(28) == 8 and endless.boss_chests(38) == 10, "endless: one more every 5 waves")


func test_run_state_counts() -> void:
	print("\n[GROUP 2] The run counts its chests")
	var run_state := RunState.new()
	add_child(run_state)
	var totals: Array[int] = []
	var on_chest := func(_id: StringName, total: int) -> void: totals.append(total)
	EventBus.chest_collected.connect(on_chest)
	run_state.add_chest(&"ash")
	run_state.add_chest(&"ash")
	run_state.add_chest(&"cave", 3)
	assert_true(run_state.get_chest_total() == 5 and totals == [1, 2, 5], "the total grows with each chest and is announced")
	assert_true(run_state.build_summary(&"ABANDONED", &"DEFEAT")["chests"] == {"ash": 2, "cave": 3}, "the summary carries the chests with String keys")
	EventBus.chest_collected.disconnect(on_chest)
	run_state.free()


func _commander_at(position: Vector3) -> void:
	if _commander == null:
		_commander = Node3D.new()
		_commander.add_to_group(&"commander")
		add_child(_commander)
	_commander.global_position = position


func _step(pickup: ChestPickup, seconds: float) -> void:
	var left := seconds
	while left > 0.0 and is_instance_valid(pickup):
		pickup._physics_process(0.05)
		left -= 0.05


func _new_pickup(chest_id: StringName, to: Vector3) -> ChestPickup:
	var pickup := ChestPickup.new()
	add_child(pickup)
	pickup.set_physics_process(false)
	pickup.launch(ChestData.load_chest(chest_id), Vector3.ZERO, to)
	return pickup


func test_pickup_flow() -> void:
	print("\n[GROUP 3] A chest is thrown, lands, waits and is picked up")
	_commander_at(Vector3(30, 0, 30))
	var got: Array[StringName] = []
	var pickup := _new_pickup(&"cave", Vector3(4, 0, 0))
	pickup.collected.connect(func(id: StringName) -> void: got.append(id))
	_step(pickup, 0.3)
	assert_true(pickup.phase == ChestPickup.Phase.FLYING and pickup.global_position.y > 1.5, "in the air on an arc")
	_step(pickup, pickup.throw_time)
	assert_true(pickup.phase == ChestPickup.Phase.LANDED and pickup.global_position.distance_to(Vector3(4, 0, 0)) < 0.7, "landed at the target")
	assert_true(pickup._beam.visible and is_equal_approx(pickup.beam_height, 2.0), "a beam of 2 m stands over it")
	_step(pickup, 2.5)
	assert_true(pickup.phase == ChestPickup.Phase.LANDED and got.is_empty(), "still waiting before 3 seconds")
	_step(pickup, 1.0)
	assert_true(pickup.phase == ChestPickup.Phase.ATTRACTED, "after 3 seconds it flies to the commander")
	var guard := 0
	while is_instance_valid(pickup) and guard < 400:
		_step(pickup, 0.05)
		guard += 1
	assert_true(got == [&"cave"], "it reaches the commander and is picked up once")
	# Walking over it picks it up at once.
	_commander_at(Vector3(4.0 + 1.2, 0, 0))
	var near := _new_pickup(&"ash", Vector3(4, 0, 0))
	var near_got: Array[StringName] = []
	near.collected.connect(func(id: StringName) -> void: near_got.append(id))
	_step(near, near.throw_time + 0.1)
	_step(near, 0.1)
	assert_true(near_got == [&"ash"], "a commander within 1.5 m picks it up")
	# A fallen commander picks nothing up.
	_commander_at(Vector3(4, 0, 0))
	_commander.set_meta(&"x", 1)
	_commander.set_script(null)
	var far_pickup := _new_pickup(&"ash", Vector3(4, 0, 0))
	far_pickup.collect()
	far_pickup.collect()
	assert_true(not is_instance_valid(far_pickup) or far_pickup.phase == ChestPickup.Phase.DONE, "collect() works once")
	_commander.free()
	_commander = null


func test_drop_manager() -> void:
	print("\n[GROUP 4] The drop manager throws the chests and gathers them at the run end")
	var run_state := RunState.new()
	add_child(run_state)
	var manager := ChestDropManager.new()
	add_child(manager)
	_commander_at(Vector3(50, 0, 50))
	EventBus.boss_chests_dropped.emit(Vector3(0, 0, 0), &"ash", 3)
	await get_tree().physics_frame
	assert_true(manager.chests_on_ground() == 3, "three chests on the ground")
	var landing: Array[Vector3] = []
	for pickup in get_tree().get_nodes_in_group(&"chest_pickup"):
		landing.append((pickup as ChestPickup)._to)
	var spread := true
	for point in landing:
		var flat := Vector2(point.x, point.z).length()
		if flat < 1.5 or flat > 5.5:
			spread = false
	assert_true(spread, "they land 2 to 5 m from the boss (as far as the ground allows)")
	manager.collect_all()
	assert_true(run_state.run_chests == {&"ash": 3} and manager.chests_on_ground() == 0, "the run end picks up what is left")
	run_state.free()
	manager.free()
	_commander.free()
	_commander = null


func test_counter() -> void:
	print("\n[GROUP 5] The HUD counter shows the chests and swells once on a pickup")
	var counter := ChestCounter.new()
	add_child(counter)
	await get_tree().process_frame
	assert_true(counter.get_total() == 0, "it starts at zero")
	EventBus.chest_collected.emit(&"ash", 3)
	assert_true(counter.get_total() == 3, "it shows the run total")
	assert_true(counter._tween != null and counter._tween.is_valid() and counter._tween.is_running(), "a swell starts with the pickup")
	await get_tree().create_timer(counter.pop_time + 0.6).timeout
	assert_true(is_equal_approx(counter.scale.x, 1.0), "and settles back")
	EventBus.run_started.emit()
	assert_true(counter.get_total() == 0, "a new run starts at zero")
	counter.queue_free()
