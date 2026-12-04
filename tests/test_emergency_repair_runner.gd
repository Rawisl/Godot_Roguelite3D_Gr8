extends Node
## F6 acceptance scene for the one Fortress repair: three conditions (a charge off
## cooldown, Mithril, near the Fortress), refusals that cost nothing and list every missing
## condition, the R key and the Fortress panel's entry point giving the same result, the charge
## on a boss death and the cooldown in game time. Prints PASS/FAIL then quits.

const FORTRESS_SCENE: PackedScene = preload("res://entities/fortress/fortress.tscn")
const COMMANDER_SCENE: PackedScene = preload("res://entities/commander/commander.tscn")
const PANEL_SCENE: PackedScene = preload("res://ui/panels/fortress_panel.tscn")
const ZONE_CENTRE := Vector3(-14.0, 0.0, 0.0)

var passes: int = 0
var fails: int = 0

var _commander: CharacterBody3D
var _repair: EmergencyRepair
var _fortress: Fortress
var _rs: RunState
var _service: BuildService
var _denied: Array[StringName] = []
var _denied_lists: Array = []
var _states: Array = []
var _cooldowns: Array = []
var _granted: Array[int] = []
var _repaired: Array = []


func _ready() -> void:
	print("\n=======================================================")
	print("          FORTRESS REPAIR VERIFICATION                   ")
	print("=======================================================")

	_rs = RunState.new()
	add_child(_rs)
	_service = BuildService.new()
	add_child(_service)
	_fortress = FORTRESS_SCENE.instantiate()
	add_child(_fortress)
	_add_return_zone()
	_commander = COMMANDER_SCENE.instantiate()
	add_child(_commander)
	_commander.set_physics_process(false)
	_repair = _commander.get_node("EmergencyRepair")
	EventBus.emergency_repair_denied.connect(func(reason: StringName) -> void: _denied.append(reason))
	EventBus.fortress_repair_denied.connect(func(reasons: Array) -> void: _denied_lists.append(reasons))
	EventBus.emergency_repair_state_changed.connect(func(c: int, cd: float, pct: float) -> void: _states.append([c, cd, pct]))
	EventBus.skill_cooldown_changed.connect(func(id: StringName, left: float, total: float) -> void:
		if id == &"emg_repair":
			_cooldowns.append([left, total]))
	EventBus.emergency_repair_charge_granted.connect(func(c: int) -> void: _granted.append(c))
	EventBus.fortress_repaired.connect(func(amount: int, charges_left: int) -> void: _repaired.append([amount, charges_left]))
	await get_tree().process_frame

	test_start_state()
	test_three_conditions()
	test_other_refusals()
	test_use_and_cooldown()
	test_overheal()
	test_exhausted()
	test_near_fortress()
	test_panel_entry_point()
	await test_panel_tracks_eligibility()
	await test_boss_refund()
	await test_no_charge_on_same_frame_loss()
	test_run_reset_and_bonus()
	await test_key_press()
	await test_cooldown_time_scale()

	print("=======================================================")
	print("EMERGENCY REPAIR TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================")
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


## The marker ModeSwitch reads: a 5 m cylinder around ZONE_CENTRE, found by name in the scene.
func _add_return_zone() -> void:
	var zone := Area3D.new()
	zone.name = "ReturnZone"
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 5.0
	shape.shape = cylinder
	zone.add_child(shape)
	add_child(zone)
	zone.global_position = ZONE_CENTRE


## commander_mode true: Commander mode (always near). false: Frontline at `pos`.
func _fresh(hp: int, commander_mode: bool = true, mithril: int = 5, pos: Vector3 = Vector3(40, 0, 0)) -> void:
	_denied.clear()
	_denied_lists.clear()
	_states.clear()
	_cooldowns.clear()
	_granted.clear()
	_repaired.clear()
	_repair.reset()
	_fortress.health.hp = hp
	_rs.mithril = mithril
	_commander.is_commander_mode = commander_mode
	_commander.global_position = pos
	EventBus.commander_mode_changed.emit(&"COMMANDER" if commander_mode else &"FRONTLINE")


func test_start_state() -> void:
	print("\n[GROUP 1] A run starts at 3/3 with no cooldown")
	_fresh(500)
	assert_true(_repair.charges == 3, "3 charges")
	assert_true(is_equal_approx(_repair.get_cooldown_left(), 0.0), "no cooldown")
	assert_true(_states.size() == 1 and _states[0] == [3, 0.0, 0.2], "state signal (3, 0, 0.2) sent on reset")
	assert_true(GameConfig.emg_repair_charges_max == 3 and is_equal_approx(GameConfig.emergency_repair_cooldown, 60.0) and GameConfig.repair_mithril_cost == 1, "constants: 3 charges, 60 s, 1 Mithril")


func test_three_conditions() -> void:
	print("\n[GROUP 2] Each missing condition refuses, costs nothing and is named (REP-09)")
	_fresh(500, true, 0)
	assert_true(_repair.get_denial_reasons() == [EmergencyRepair.REASON_NO_MITHRIL], "no Mithril: NO_MITHRIL only")
	assert_true(_repair.try_use() == 0 and _denied == [EmergencyRepair.REASON_NO_MITHRIL], "no Mithril: refused")
	assert_true(_fortress.get_hp() == 500 and _repair.charges == 3 and _repair.get_cooldown_left() == 0.0 and _rs.mithril == 0, "no Mithril: nothing spent")

	_fresh(500, false, 5)
	assert_true(_repair.get_denial_reasons() == [EmergencyRepair.REASON_NOT_NEAR], "Frontline far away: NOT_NEAR_FORTRESS only")
	assert_true(_repair.try_use() == 0 and _rs.mithril == 5 and _repair.charges == 3, "far away: nothing spent")

	_fresh(500, true, 5)
	_repair.charges = 0
	assert_true(_repair.get_denial_reasons() == [EmergencyRepair.REASON_NO_CHARGE], "no charge: NO_CHARGE")
	_repair.charges = 2
	_repair._cooldown_left = 10.0
	assert_true(_repair.get_denial_reasons() == [EmergencyRepair.REASON_NO_CHARGE], "cooling down uses NO_CHARGE too")

	_fresh(500, false, 0)
	_repair.charges = 0
	assert_true(_repair.get_denial_reasons() == [EmergencyRepair.REASON_NO_CHARGE, EmergencyRepair.REASON_NO_MITHRIL, EmergencyRepair.REASON_NOT_NEAR], "all three missing: all three reasons, in order")
	assert_true(_repair.try_use() == 0 and _denied == [EmergencyRepair.REASON_NO_CHARGE], "the legacy signal names the first one")
	assert_true(_denied_lists.size() == 1 and _denied_lists[0] == [EmergencyRepair.REASON_NO_CHARGE, EmergencyRepair.REASON_NO_MITHRIL, EmergencyRepair.REASON_NOT_NEAR], "fortress_repair_denied carries all three reasons (EVB-66)")
	assert_true(_fortress.get_hp() == 500 and _rs.mithril == 0 and _repair.get_cooldown_left() == 0.0, "nothing spent")


func test_other_refusals() -> void:
	print("\n[GROUP 3] Pause, a full or a broken Fortress refuse on their own (REP-10)")
	_fresh(1000)
	assert_true(_repair.try_use() == 0 and _denied == [EmergencyRepair.REASON_FORTRESS_FULL], "Full HP: refused, reason FULL")
	assert_true(_denied_lists == [[&"FORTRESS_FULL"]], "Full HP: fortress_repair_denied([FORTRESS_FULL])")
	assert_true(_repair.charges == 3 and _repair.get_cooldown_left() == 0.0 and _rs.mithril == 5, "Full HP: nothing spent")
	assert_true(_states.size() == 1 and _cooldowns.size() == 1, "Full HP: no state or cooldown update beyond the reset")

	_fresh(500, false, 0)
	TimeManager.request_pause(TimeManager.REASON_USER)
	assert_true(_repair.try_use() == 0 and _denied == [EmergencyRepair.REASON_PAUSED], "Paused: refused, reason PAUSED, before the conditions")
	assert_true(_repair.charges == 3 and _fortress.get_hp() == 500, "Paused: nothing spent")
	TimeManager.release_pause(TimeManager.REASON_USER)

	_fresh(500)
	var saved: StringName = GameState.wave_state
	GameState.wave_state = &"BOSS_INTRO"
	assert_true(_repair.get_denial_reasons() == [EmergencyRepair.REASON_BOSS_INTRO], "Boss intro: refused")
	GameState.wave_state = saved

	_fresh(500)
	assert_true(_repair.get_denial_reasons().is_empty(), "COMBAT is fine: no PREP lock any more")


func test_use_and_cooldown() -> void:
	print("\n[GROUP 4] One repair: a charge, 1 Mithril, 20% heal, 60 s cooldown, one step")
	_fresh(500, true, 3)
	var healed: int = _repair.try_use()
	assert_true(healed == 200 and _fortress.get_hp() == 700, "heals exactly 20%% of 1000: 500 -> 700")
	assert_true(_repair.charges == 2 and _rs.mithril == 2, "charges 2/3, Mithril 3 -> 2")
	assert_true(is_equal_approx(_repair.get_cooldown_left(), 60.0), "cooldown 60 s")
	assert_true(_states.back() == [2, 60.0, 0.2], "state signal (2, 60, 0.2)")
	assert_true(_cooldowns.back() == [60.0, 60.0], "skill_cooldown_changed(emg_repair, 60, 60)")
	assert_true(_repaired == [[200, 2]], "fortress_repaired(200, 2) after everything was spent (EVB-65)")

	_denied.clear()
	assert_true(_repair.try_use() == 0 and _denied == [EmergencyRepair.REASON_NO_CHARGE], "second press: refused while cooling down")
	assert_true(_repair.charges == 2 and _rs.mithril == 2 and is_equal_approx(_repair.get_cooldown_left(), 60.0), "refusal keeps the charge, the Mithril and the cooldown")


func test_overheal() -> void:
	print("\n[GROUP 5] Healing more than is missing still costs everything (CMD-13)")
	_fresh(950)
	var healed: int = _repair.try_use()
	assert_true(healed == 50 and _fortress.get_hp() == 1000, "clamped at max HP: 950 -> 1000")
	assert_true(_repair.charges == 2 and _rs.mithril == 4 and is_equal_approx(_repair.get_cooldown_left(), 60.0), "charge, Mithril and cooldown spent")


func test_exhausted() -> void:
	print("\n[GROUP 6] 0/3 refuses even with the cooldown at 0")
	_fresh(100)
	for i in 3:
		_repair._cooldown_left = 0.0
		assert_true(_repair.try_use() > 0, "use %d works" % (i + 1))
	assert_true(_repair.charges == 0 and _rs.mithril == 2, "0/3 and 2 Mithril after three uses")
	_repair._cooldown_left = 0.0
	_fortress.health.hp = 100
	_denied.clear()
	assert_true(_repair.try_use() == 0 and _denied == [EmergencyRepair.REASON_NO_CHARGE], "locked: reason NO_CHARGE")


func test_near_fortress() -> void:
	print("\n[GROUP 7] Near the Fortress: Commander mode always, Frontline inside the ReturnZone")
	_fresh(500, false, 5, ZONE_CENTRE + Vector3(3.0, 0.0, 2.0))
	assert_true(_repair.is_near_fortress() and _repair.try_use() == 200, "Frontline inside the zone repairs")
	_fresh(500, false, 5, ZONE_CENTRE + Vector3(5.5, 0.0, 0.0))
	assert_true(not _repair.is_near_fortress() and _repair.try_use() == 0, "Frontline 5.5 m away is refused")
	_fresh(500, true, 5, ZONE_CENTRE + Vector3(7.5, 0.0, 0.0))
	assert_true(_repair.is_near_fortress() and _repair.try_use() == 200, "Commander mode at the command post repairs")


func test_panel_entry_point() -> void:
	print("\n[GROUP 8] The Fortress panel's entry point is the same repair")
	_fresh(500, true, 1)
	assert_true(_service.get_repair_denial_reasons().is_empty(), "BuildService lists the same reasons: none")
	assert_true(_service.repair_fortress(), "BuildService.repair_fortress repairs")
	assert_true(_fortress.get_hp() == 700 and _repair.charges == 2 and _rs.mithril == 0, "same result as R: 700 HP, 2/3, Mithril spent")
	assert_true(_service.get_repair_denial_reasons() == _repair.get_denial_reasons() and not _service.repair_fortress(), "then both refuse with the same reasons")


func test_panel_tracks_eligibility() -> void:
	print("
[GROUP 8b] The open Fortress panel follows the cooldown and the distance")
	var panel: FortressPanel = PANEL_SCENE.instantiate()
	add_child(panel)
	_fresh(500, true, 5)
	_repair._cooldown_left = 0.5
	panel.show()
	panel.open()
	var button: PanelButton = panel.get_node("%RepairMithril")
	assert_true(button.disabled, "cooling down: the button is grey")
	_repair._cooldown_left = 0.0
	await get_tree().process_frame
	assert_true(_repair.get_denial_reasons().is_empty() and not button.disabled, "cooldown over: the button is usable without another event")
	assert_true(not button.tooltip_text.contains(tr(&"repair.reason.no_charge")), "cooldown over: the tooltip drops the charge line")

	_commander.is_commander_mode = false
	_commander.global_position = Vector3(40, 0, 0)
	await get_tree().process_frame
	assert_true(button.disabled, "walking out of range greys the button")
	_commander.global_position = ZONE_CENTRE
	await get_tree().process_frame
	assert_true(not button.disabled, "walking back in range frees the button")
	panel.free()


func test_boss_refund() -> void:
	print("
[GROUP 9] +1 charge in the frame a boss on the map dies (REP-11)")
	_fresh(500)
	_repair.charges = 0
	_repair._cooldown_left = 42.0
	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	assert_true(_repair.charges == 1 and _granted == [1], "boss death: 1/3 by the end of the frame and charge_granted(1)")
	assert_true(_repair._cooldown_left > 41.0 and _repair._cooldown_left <= 42.0, "the bonus charge leaves the cooldown alone")
	EventBus.wave_cleared.emit(5)
	assert_true(_repair.charges == 1, "the wave clear gives nothing more")

	_repair.charges = 2
	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	assert_true(_repair.charges == 3, "2/3 becomes 3/3")
	_granted.clear()
	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	assert_true(_repair.charges == 3 and _granted.is_empty(), "3/3 stays 3/3, the spare charge is lost")


## The boss and the Fortress fall in the same frame: no charge, whichever signal arrives first.
func test_no_charge_on_same_frame_loss() -> void:
	print("
[GROUP 9b] No charge when the run is lost in the frame the boss dies")
	for boss_first in [true, false]:
		_fresh(500)
		_repair.charges = 1
		if boss_first:
			EventBus.boss_defeated.emit()
			_fortress.health.hp = 0
			EventBus.fortress_destroyed.emit()
		else:
			_fortress.health.hp = 0
			EventBus.fortress_destroyed.emit()
			EventBus.boss_defeated.emit()
		await get_tree().process_frame
		var order := "boss first" if boss_first else "Fortress first"
		assert_true(_repair.charges == 1 and _granted.is_empty(), "%s: the charge stays at 1, no charge_granted" % order)
	_fresh(500)
	_repair.charges = 1
	EventBus.boss_defeated.emit()
	await get_tree().process_frame
	assert_true(_repair.charges == 2, "a new run grants the boss charge again")


func test_run_reset_and_bonus() -> void:
	print("\n[GROUP 10] New run resets; meta bonus raises only the heal")
	_repair.charges = 0
	_repair._cooldown_left = 20.0
	EventBus.run_started.emit()
	assert_true(_repair.charges == 3 and _repair.get_cooldown_left() == 0.0, "run_started: back to 3/3, cooldown 0")
	_repair.heal_bonus_pct = 0.09
	_fortress.health.hp = 500
	_rs.mithril = 1
	_commander.is_commander_mode = true
	assert_true(is_equal_approx(_repair.get_heal_pct(), 0.29), "bonus 0.09 gives 29%")
	assert_true(_repair.try_use() == 290, "heals 290 of 1000 at 29%")
	assert_true(_repair.charges == 2 and is_equal_approx(_repair.get_cooldown_left(), 60.0), "charges and cooldown are unchanged by the bonus")
	_repair.heal_bonus_pct = 0.0


func test_key_press() -> void:
	print("\n[GROUP 11] The R action reaches the node, in both modes")
	_fresh(500)
	var event := InputEventAction.new()
	event.action = &"emergency_repair"
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(_repair.charges == 2 and _fortress.get_hp() == 700, "pressing R in Commander mode repairs")

	_fresh(500, false, 5, ZONE_CENTRE)
	Input.parse_input_event(event)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(_repair.charges == 2 and _fortress.get_hp() == 700, "pressing R in Frontline inside the zone repairs too")

	_fresh(500, false)
	Input.parse_input_event(event)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(_repair.charges == 3 and _denied == [EmergencyRepair.REASON_NOT_NEAR], "pressing R in Frontline far away is refused")


func test_cooldown_time_scale() -> void:
	print("\n[GROUP 12] Cooldown follows game time: x1, x2, x3 and Pause")
	await TimeManager.wait_real(0.3)
	for scale in [1, 2, 3]:
		_fresh(500)
		TimeManager.set_time_scale(scale)
		_repair._cooldown_left = 60.0
		_repair._last_game_time = TimeManager.game_time
		var start: float = TimeManager.game_time
		await TimeManager.wait_real(0.8)
		var game_elapsed: float = TimeManager.game_time - start
		var used: float = 60.0 - _repair.get_cooldown_left()
		assert_true(absf(used - game_elapsed) < 0.2 and used > 0.7 * scale, "x%d: cooldown used %.2f s of game time %.2f s" % [scale, used, game_elapsed])

	TimeManager.set_time_scale(1)
	_fresh(500)
	_repair._cooldown_left = 60.0
	_repair._last_game_time = TimeManager.game_time
	TimeManager.request_pause(TimeManager.REASON_USER)
	await TimeManager.wait_real(0.5)
	assert_true(is_equal_approx(_repair.get_cooldown_left(), 60.0), "Pause freezes the cooldown")
	TimeManager.release_pause(TimeManager.REASON_USER)

	_repair._cooldown_left = 0.5
	_repair._last_game_time = TimeManager.game_time
	await TimeManager.wait_real(0.8)
	assert_true(_repair.get_cooldown_left() == 0.0 and _cooldowns.back()[0] == 0.0, "cooldown ends at 0 and reports it")
	TimeManager.reset()
