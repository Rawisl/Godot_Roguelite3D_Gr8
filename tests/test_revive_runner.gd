extends Node
## Revive in the fortress quarter: the Fortress price, the countdown and buff pick, the state
## after landing, the buff, the quarter outline, and what the gate and management allow.

const PREP := &"PREP"
const COMBAT := &"COMBAT"
## Square quarter used here instead of the arena one: x -40..-20, z -10..10.
const OUTLINE := [Vector2(-40, -10), Vector2(-20, -10), Vector2(-20, 10), Vector2(-40, 10)]

var passes := 0
var fails := 0
var _deaths := 0
var _revivals := 0
var _picks: Array[StringName] = []
var _commander: CharacterBody3D
var _fortress: Fortress
var _area: TownArea


func _ready() -> void:
	EventBus.commander_died.connect(func() -> void: _deaths += 1)
	EventBus.commander_revived.connect(func() -> void: _revivals += 1)
	EventBus.revive_buff_picked.connect(func(id: StringName) -> void: _picks.append(id))
	_build_area()
	test_arena_area()
	test_penalty()
	test_speed_reset()
	test_lethal_penalty()
	test_countdown_and_pick()
	test_random_pick()
	await test_countdown_pause()
	test_buff()
	test_meta_items()
	test_town_rules()
	_area.free()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


func _marker(parent: Node, at: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	parent.add_child(marker)
	marker.global_position = at
	return marker


func _build_area() -> void:
	_area = TownArea.new()
	add_child(_area)
	_area.boundary = PackedVector2Array(OUTLINE)
	_area.revive_point = _marker(_area, Vector3(-35, 0, 0))
	_area.entry_point = _marker(_area, Vector3(-28, 0, 0))
	_area.inside_gate = _marker(_area, Vector3(-22, 0, 0))
	_area.outside_gate = _marker(_area, Vector3(-15, 0, 0))


func _setup(state := COMBAT) -> void:
	_fortress = preload("res://entities/fortress/fortress.tscn").instantiate()
	add_child(_fortress)
	_commander = preload("res://entities/commander/commander.tscn").instantiate()
	add_child(_commander)
	_commander.set_physics_process(false)
	for child in _commander.get_children():
		child.set_physics_process(false)
	_commander.revive_state.set_process(false)
	_state(state)
	_deaths = 0
	_revivals = 0
	_picks.clear()


func _teardown() -> void:
	_commander.free()
	_fortress.free()


func _state(state: StringName) -> void:
	EventBus.state_changed.emit(state, GameState.wave_state)


func _kill() -> void:
	_commander.take_damage(DamageInfo.true_damage(100000))


func _finish_countdown() -> void:
	_commander.revive_state.tick_countdown(GameConfig.revive_countdown)


## The marked places of the real arena lie where the rules need them.
func test_arena_area() -> void:
	var level: Node = (load("res://levels/arena/arena_level.tscn") as PackedScene).instantiate()
	var area := level.get_node_or_null(^"TownArea") as TownArea
	assert_true(area != null and area.boundary.size() > 3, "the arena has a town area with an outline")
	if area != null:
		for marker_name in ["RevivePoint", "EntryPoint", "InsideGate"]:
			var at: Vector3 = (area.get_node(marker_name) as Node3D).position
			assert_true(Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), area.boundary), "%s is inside the outline" % marker_name)
	assert_true(level.get_node_or_null(^"Markers/HazardPortal") == null, "the arena has no hazard portal for now")
	level.free()


func test_penalty() -> void:
	_setup(PREP)
	var max_hp := _fortress.health.max_hp
	var price := roundi(max_hp * GameConfig.revive_fortress_cost_pct)
	_kill()
	assert_true(_deaths == 1 and _commander.is_dead, "the commander falls once")
	assert_true(_fortress.health.hp == max_hp - price, "the Fortress pays %d even in PREP" % price)
	assert_true(_commander.revive_state.counting, "the countdown starts")
	_teardown()


## The countdown and the pick run on real time, so a fall puts the game back to x1.
func test_speed_reset() -> void:
	_setup(PREP)
	TimeManager.set_time_scale(3)
	assert_true(TimeManager.get_time_scale() == 3, "the run plays at x3 before the fall")
	_kill()
	assert_true(_commander.revive_state.counting and TimeManager.get_time_scale() == 1, "the fall puts the speed back to x1")
	TimeManager.reset_time_scale()
	_teardown()


func test_lethal_penalty() -> void:
	_setup()
	var price := roundi(_fortress.health.max_hp * GameConfig.revive_fortress_cost_pct)
	_fortress.health.hp = price + 1
	_kill()
	assert_true(_fortress.health.hp == 1 and _commander.revive_state.counting, "1 HP above the price: revived with the Fortress at 1")
	_teardown()
	_setup()
	_fortress.health.hp = price
	_kill()
	assert_true(_fortress.is_destroyed() and not _commander.revive_state.counting, "the price takes the last HP: no countdown")
	_finish_countdown()
	assert_true(_commander.is_dead and _revivals == 0, "nobody comes back to a fallen Fortress")
	_teardown()


func test_countdown_and_pick() -> void:
	_setup()
	_commander.global_position = Vector3(5, 0, 0)
	_commander.apply_stun(5.0)
	_kill()
	var revive: CommanderRevive = _commander.revive_state
	assert_true(_commander.is_management_locked(), "no management while down")
	revive.tick_countdown(GameConfig.revive_countdown - 0.5)
	assert_true(revive.counting and _commander.is_dead, "still down before the time is up")
	revive.pick(CommanderRevive.BUFF_ARMOR)
	revive.pick(CommanderRevive.BUFF_BOSS)
	assert_true(revive.picked == CommanderRevive.BUFF_ARMOR and revive.counting, "the first pick stays and does not end the countdown")
	revive.tick_countdown(0.5)
	assert_true(not _commander.is_dead and _revivals == 1, "revived when the time is up")
	assert_true(_commander.health.hp == _commander.health.max_hp and not _commander.is_stunned, "full HP, effects cleared")
	assert_true(_commander.is_in_town() and _commander.global_position.is_equal_approx(Vector3(-35, 0, 0)), "lands inside the quarter")
	assert_true(revive.buff == CommanderRevive.BUFF_ARMOR and not revive.buff_running, "the buff waits for the gate")
	_teardown()


func test_random_pick() -> void:
	var rolled: Array[StringName] = []
	for i in 2:
		_setup()
		_kill()
		_finish_countdown()
		rolled.append(_commander.revive_state.buff)
		_teardown()
	assert_true(CommanderRevive.BUFFS.has(rolled[0]) and rolled[0] == rolled[1], "no pick: a seeded random buff, the same for the same seed")


func test_countdown_pause() -> void:
	_setup()
	_kill()
	var revive: CommanderRevive = _commander.revive_state
	revive.set_process(true)
	TimeManager.request_pause(TimeManager.REASON_USER)
	await get_tree().process_frame
	var left := revive.countdown_left
	for i in 10:
		await get_tree().process_frame
	assert_true(is_equal_approx(revive.countdown_left, left), "the countdown stands while paused")
	TimeManager.release_pause(TimeManager.REASON_USER)
	_teardown()


func _hit_mult(is_boss: bool) -> int:
	var target := Node.new()
	add_child(target)
	if is_boss:
		target.add_to_group(&"boss")
	var amount := DamageCalc.resolve(DamageInfo.outgoing(100.0, 1.0, Enums.DamageType.PHYSICAL, _commander), target)
	target.free()
	return amount


## The two meta items: the Fortress pays less for a fall and the buff lasts longer.
func test_meta_items() -> void:
	_setup()
	var run := RunState.new()
	add_child(run)
	run.init_from_config(RunConfig.create_default(1, MetaUpgrades.get_run_modifiers({"FALL_COST": 3, "REVIVE_BUFF": 3})))
	var max_hp := _fortress.health.max_hp
	var cost := GameModeData.of_run(get_tree()).get_fall_cost()
	var price := roundi(max_hp * cost * 0.55)
	var before := _fortress.health.hp
	_revive_with(CommanderRevive.BUFF_NORMAL)
	assert_true(price < roundi(max_hp * cost) and before - _fortress.health.hp == price,
			"level 3 pays 55%% of the price of a fall: %d" % price)
	assert_true(is_equal_approx(_commander.revive_state.buff_left, GameConfig.revive_buff_duration + 10.0),
			"and the buff lasts 10 seconds longer (%.1f)" % _commander.revive_state.buff_left)
	run.free()
	_teardown()


func _revive_with(id: StringName) -> void:
	_kill()
	_commander.revive_state.pick(id)
	_finish_countdown()
	_commander.town_state.lock_input(0.0)


func _walk_out() -> void:
	_commander.global_position = _area.inside_gate.global_position
	assert_true(_commander.town_state.try_use_gate() and not _commander.is_in_town(), "walks out through the gate")


func test_buff() -> void:
	_setup()
	var revive: CommanderRevive = _commander.revive_state
	_revive_with(CommanderRevive.BUFF_NORMAL)
	revive.tick_buff(1000.0)
	assert_true(is_equal_approx(revive.buff_left, GameConfig.revive_buff_duration) and _hit_mult(false) == 100, "inside: no clock and no effect")
	_walk_out()
	assert_true(_hit_mult(false) == roundi(100.0 * (1.0 + GameConfig.revive_buff_normal_damage_pct)) and _hit_mult(true) == 100, "non-boss damage buff")
	revive.tick_buff(GameConfig.revive_buff_duration - 0.1)
	assert_true(revive.buff == CommanderRevive.BUFF_NORMAL, "still on just before the end")
	revive.tick_buff(0.1)
	assert_true(revive.buff == CommanderRevive.BUFF_NONE and _hit_mult(false) == 100, "ends after its game time")

	_revive_with(CommanderRevive.BUFF_BOSS)
	_walk_out()
	assert_true(_hit_mult(true) == roundi(100.0 * (1.0 + GameConfig.revive_buff_boss_damage_pct)) and _hit_mult(false) == 100, "boss damage buff")
	_kill()
	assert_true(revive.buff == CommanderRevive.BUFF_NONE, "falling again drops the buff")
	_finish_countdown()
	_commander.town_state.lock_input(0.0)

	_walk_out()
	# A fourth fall would take the last of the Fortress.
	_fortress.health.hp = _fortress.health.max_hp
	_revive_with(CommanderRevive.BUFF_ARMOR)
	_walk_out()
	var base: float = _commander.stat_block.get_value(&"armor_pct")
	var cap := maxf(GameConfig.commander_armor_cap, GameConfig.revive_buff_armor_pct)
	var armor := minf(base + GameConfig.revive_buff_armor_pct, cap)
	var before: int = _commander.health.hp
	_commander.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL))
	assert_true(before - _commander.health.hp == maxi(1, ceili(50.0 * (1.0 - armor))), "armor buff adds to the armor")
	_commander.stat_block.set_add(&"armor_pct", &"test", 1.0)
	before = _commander.health.hp
	_commander.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL))
	assert_true(before - _commander.health.hp == maxi(1, ceili(40.0 * (1.0 - cap))), "armor stays under the buff's cap")
	_commander.stat_block.clear_source(&"test")
	_teardown()


func test_town_rules() -> void:
	assert_true(_area.clamp_point(Vector3(-30, 1, 3)).is_equal_approx(Vector3(-30, 1, 3)), "a point inside stays")
	assert_true(_area.clamp_point(Vector3(-10, 1, 3)).is_equal_approx(Vector3(-20, 1, 3)), "a point outside goes to the outline")

	_setup(COMBAT)
	var town: TownState = _commander.town_state
	_commander.global_position = _area.outside_gate.global_position
	assert_true(town.gate_refusal() == TownState.REASON_NONE and town.try_use_gate() and town.in_town, "walks in during a wave")
	_state(PREP)
	assert_true(town.can_manage() and not _commander.is_management_locked(), "management from inside in PREP")
	_state(COMBAT)
	assert_true(_commander.is_management_locked() and town.in_town, "a new wave locks management; the commander may stay")
	var hp: int = _commander.health.hp
	_commander.take_damage(DamageInfo.true_damage(1000))
	assert_true(_commander.health.hp == hp and not _commander.is_dead, "nothing hurts the commander inside")
	_commander.global_position = _area.inside_gate.global_position
	assert_true(town.try_use_gate() and not town.in_town and not _commander.is_management_locked(), "walks out any time")
	_commander.global_position = _area.outside_gate.global_position
	assert_true(town.gate_refusal() == TownState.REASON_COOLDOWN and not town.try_use_gate(), "no way back in right after")
	town.reopen_left = 0.0
	assert_true(town.try_use_gate() and town.in_town, "and back in after the cooldown")
	_teardown()
