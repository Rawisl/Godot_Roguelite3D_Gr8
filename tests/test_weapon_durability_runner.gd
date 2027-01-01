extends Node

## Runner for weapon durability and changing weapon during a battle:
## - which kills wear the weapon, breaking, repair, the change cooldown
## - the boss drop against a run lost in the same frame and against the wave summary
## - the weapon swap key, the weapon panel under its pause, the Hazard Trial and the PREP heal

const HUD := preload("res://ui/hud/hud.tscn")

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0

var _commander: CharacterBody3D
var _equipped: Array[StringName] = []
var _wheel: Array = []
var _denied: Array = []
var _cleared: Array[int] = []


class MemorySaveRepository extends SaveRepository:
	var stored: Dictionary = {}
	func has_data() -> bool: return not stored.is_empty()
	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return stored.duplicate(true)
	func save_data(envelope: Dictionary) -> Error:
		stored = envelope.duplicate(true)
		last_error = OK
		return OK


func _ready() -> void:
	# The runner keeps going while a case holds a pause; the game nodes it adds stay pausable.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var real_repo := SaveManager.repository
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	EventBus.weapon_equipped.connect(func(id: StringName) -> void: _equipped.append(id))
	EventBus.weapon_wheel_requested.connect(func(open: bool, commit: bool) -> void: _wheel.append([open, commit]))
	EventBus.weapon_swap_denied.connect(func(reason: StringName, left: float) -> void: _denied.append([reason, left]))
	EventBus.wave_cleared.connect(func(wave: int) -> void: _cleared.append(wave))

	_commander = (load("res://entities/commander/commander.tscn") as PackedScene).instantiate()
	_commander.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_commander)
	_commander.set_physics_process(false)
	await get_tree().process_frame

	await test_kill_sources()
	await test_indirect_commander_kills()
	test_break_and_next_weapon()
	test_break_mid_attack()
	test_repair()
	test_cooldown_clock()
	test_swap_cooldown_item()
	await test_boss_drop()
	await test_boss_drop_lost_run()
	test_hazard()
	test_prep_heal()
	await test_swap_key()
	await test_panel_under_pause()

	_commander.free()
	TimeManager.reset()
	SaveManager.set_repository(real_repo)
	SaveManager.load_save()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


## A fresh run holding the given weapons, in COMBAT with the first of them in hand.
func _new_run(weapons: Array[StringName] = []) -> RunState:
	var rs := RunState.new()
	rs.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(rs)
	rs.run_seed = 12345
	for id in weapons:
		rs.grant_weapon(id)
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	if not weapons.is_empty():
		rs.equip_weapon(weapons[0])
		rs.weapon_swap_cd = 0.0
	_commander._apply_weapon(rs.equipped_weapon)
	_equipped.clear()
	_wheel.clear()
	_denied.clear()
	_cleared.clear()
	return rs


func _enemy(scene: String = "grunt", x: float = 1.2, hp: int = 1) -> Enemy:
	var enemy := (load("res://entities/enemy/%s.tscn" % scene) as PackedScene).instantiate() as Enemy
	enemy.process_mode = Node.PROCESS_MODE_PAUSABLE
	enemy.position = Vector3(x, 0.0, 0.0)
	add_child(enemy)
	enemy.set_physics_process(false)
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.health.max_hp = maxi(hp, enemy.health.max_hp)
	enemy.health.hp = hp
	return enemy


## A Bulwark one hit from death.
func _boss() -> Enemy:
	var boss := _enemy("bulwark")
	boss.set(&"current_phase", Enums.BossPhase.EXPOSED)
	boss.set(&"current_armor_hp", 0)
	boss.set(&"current_core_hp", 1)
	return boss


func _hit(target: Enemy, source: Node) -> void:
	target.take_damage(DamageInfo.new(500, Enums.DamageType.PHYSICAL, source))


func _kill(source: Node) -> void:
	var enemy := _enemy()
	_hit(enemy, source)
	enemy.free()


func test_kill_sources() -> void:
	print("\n[CASE] what wears the weapon")
	var rs := _new_run([&"frost"])
	assert_true(rs.get_max_durability(&"frost") == 40 and rs.get_durability(&"frost") == 40, "a new weapon has 40 durability")
	assert_true(rs.get_max_durability(RunState.BASE_WEAPON) == 0, "the base sword has none")
	_kill(_commander)
	assert_true(rs.get_durability(&"frost") == 39, "a commander kill wears exactly 1")
	var tower := Node.new()
	add_child(tower)
	_kill(tower)
	assert_true(rs.get_durability(&"frost") == 39, "a tower kill wears nothing")
	tower.free()
	EventBus.state_changed.emit(&"HAZARD_TRIAL", GameState.wave_state)
	_kill(_commander)
	assert_true(rs.get_durability(&"frost") == 39, "no wear in the Hazard Trial")
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	rs.equip_weapon(RunState.BASE_WEAPON)
	_kill(_commander)
	assert_true(not rs.weapon_durability.has(RunState.BASE_WEAPON) and rs.get_durability(&"frost") == 39, "the base sword never wears")
	rs.free()


func test_break_mid_attack() -> void:
	print("
[CASE] the weapon breaks on a kill in the middle of a swing")
	var rs := _new_run([&"frost"])
	var model: Node = _commander._weapon_model
	var had_model := model != null
	rs.weapon_durability[&"frost"] = 1
	_commander._start_attack(1)
	print("DBG model ", model, " now ", _commander._weapon_model, " eq ", rs.equipped_weapon, " dur ", rs.get_durability(&"frost"))
	_kill(_commander)
	print("DBG after ", is_instance_valid(model), " ", _commander._weapon_model, " eq ", rs.equipped_weapon, " dur ", rs.get_durability(&"frost"))
	assert_true(had_model and not is_instance_valid(model) and _commander._weapon_model == null, "the frost model is gone")
	assert_true(rs.equipped_weapon == RunState.BASE_WEAPON, "the base sword is in hand")
	rs.free()


func test_indirect_commander_kills() -> void:
	print("\n[CASE] Burn, skills and the chain bolt")
	var rs := _new_run([&"burn", &"frost"])
	var burning := _enemy()
	burning.apply_burn(500.0, 5.0, Enums.DamageType.PHYSICAL, _commander)
	rs.equip_weapon(&"frost")
	burning._tick_status(1.0)
	assert_true(burning.is_dead and rs.get_durability(&"frost") == 39 and rs.get_durability(&"burn") == 40,
			"a Burn kill after a change wears the weapon now in hand")
	burning.free()

	var target := _enemy("grunt", 3.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var runner: SkillRunner = _commander.skill_runner
	var slot := runner.set_skill_level(&"firebomb", 1)
	_commander.aim_point = target.global_position
	runner.activate(slot)
	var zone := get_node_or_null("FirebombZone") as FirebombZone
	if zone != null:
		zone.tick(1.0)
		zone.free()
	assert_true(target.is_dead and rs.get_durability(&"frost") == 39, "a Firebomb tick kill does not wear the weapon")
	target.free()
	runner.reset()

	for id: StringName in [&"whirlwind", &"sword_wave"]:
		var cut := _enemy("grunt", 1.0)
		cut.take_damage(DamageInfo.skill_hit(5000.0, 1.0, Enums.DamageType.PHYSICAL, _commander, Vector3.FORWARD))
		assert_true(cut.is_dead and rs.get_durability(&"frost") == 39, "nor does a kill by %s" % id)
		cut.free()
	var scorched := _enemy()
	scorched.apply_burn(500.0, 5.0, Enums.DamageType.MAGIC, _commander, 1.0, true)
	scorched._tick_status(1.0)
	assert_true(scorched.is_dead and rs.get_durability(&"frost") == 39, "nor one by the fire a skill left on it")
	scorched.free()
	_kill(_commander)
	assert_true(rs.get_durability(&"frost") == 38, "The next one by the sword does")
	rs.free()

	rs = _new_run([&"burn"])
	var late := _enemy()
	late.apply_burn(500.0, 5.0, Enums.DamageType.PHYSICAL, _commander)
	rs.equip_weapon(RunState.BASE_WEAPON)
	late._tick_status(1.0)
	assert_true(late.is_dead and rs.get_durability(&"burn") == 40, "a Burn kill with the base sword in hand wears nothing")
	late.free()
	rs.free()

	rs = _new_run([&"chain_lightning"])
	var struck := _enemy("grunt", 0.0, 500)
	var chained := _enemy("grunt", 1.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_commander.on_weapon_hit(struck, DamageInfo.outgoing(10.0, 1.0, Enums.DamageType.PHYSICAL, _commander))
	assert_true(chained.is_dead and rs.get_durability(&"chain_lightning") == 39, "a chain bolt kill wears the weapon")
	struck.free()
	chained.free()
	rs.free()


func test_break_and_next_weapon() -> void:
	print("\n[CASE] a broken weapon")
	var rs := _new_run([&"frost", &"swift"])
	rs.weapon_durability[&"frost"] = 1
	_kill(_commander)
	assert_true(rs.is_weapon_broken(&"frost") and rs.equipped_weapon == RunState.BASE_WEAPON, "at 0 the base sword is back at once")
	assert_true(_equipped == [RunState.BASE_WEAPON] and rs.weapon_swap_cd == 0.0, "weapon_equipped is sent, no cooldown")
	assert_true(rs.owned_weapons.has(&"frost"), "the broken weapon stays owned")
	assert_true(rs.equip_block_reason(&"frost") == RunState.BLOCK_BROKEN and not rs.equip_weapon(&"frost"), "it cannot be taken back")
	assert_true(rs.next_usable_weapon() == &"swift", "the next weapon skips the broken one")
	assert_true(rs.equip_weapon(&"swift") and rs.weapon_swap_cd == GameConfig.weapon_swap_cooldown, "a change by the player starts the cooldown")
	assert_true(rs.equip_block_reason(RunState.BASE_WEAPON) == RunState.BLOCK_COOLDOWN, "the next change waits")
	var cooldown := rs.weapon_swap_cd
	assert_true(not rs.equip_weapon(&"swift") and rs.weapon_swap_cd == cooldown, "picking the weapon in hand does nothing")
	rs.free()

	rs = _new_run()
	assert_true(rs.next_usable_weapon() == &"", "with one weapon there is no next one")
	rs.free()


func test_repair() -> void:
	print("\n[CASE] repair")
	var rs := _new_run([&"frost"])
	rs.weapon_durability[&"frost"] = 0
	assert_true(rs.repair_block_reason(&"frost") == RunState.BLOCK_NO_MITHRIL and not rs.repair_weapon(&"frost"), "no Mithril, no repair")
	rs.mithril = 1
	var seen: Array = []
	var listener := func(_total: int, _delta: int) -> void:
		seen.append([rs.mithril, rs.get_durability(&"frost"), rs.repair_weapon(&"frost")])
	EventBus.mithril_changed.connect(listener)
	assert_true(rs.repair_weapon(&"frost"), "1 Mithril repairs")
	EventBus.mithril_changed.disconnect(listener)
	assert_true(seen == [[0, 10, false]], "a listener sees the paid wallet with the new durability, and cannot repair twice")
	assert_true(not rs.repair_weapon(&"frost") and rs.mithril == 0 and rs.get_durability(&"frost") == 10, "a second repair with 1 Mithril is refused")
	rs.mithril = 3
	rs.weapon_durability[&"frost"] = 35
	assert_true(rs.repair_weapon(&"frost") and rs.get_durability(&"frost") == 40 and rs.mithril == 2, "repair stops at the max")
	assert_true(rs.repair_block_reason(&"frost") == RunState.BLOCK_FULL and not rs.repair_weapon(&"frost") and rs.mithril == 2, "a full weapon takes no Mithril")
	assert_true(rs.repair_block_reason(RunState.BASE_WEAPON) == RunState.BLOCK_NO_DURABILITY, "the base sword needs none")
	rs.weapon_durability[&"frost"] = 5
	EventBus.state_changed.emit(&"HAZARD_TRIAL", GameState.wave_state)
	assert_true(rs.repair_block_reason(&"frost") == RunState.BLOCK_HAZARD and not rs.repair_weapon(&"frost"), "no repair in the Hazard Trial")
	rs.free()


func test_cooldown_clock() -> void:
	print("\n[CASE] the cooldown runs on game time")
	var rs := _new_run([&"frost"])
	rs.weapon_swap_cd = 30.0
	rs._process(5.0)
	assert_true(rs.weapon_swap_cd == 25.0, "it counts down in battle")
	EventBus.state_changed.emit(&"BOSS_INTRO", GameState.wave_state)
	rs._process(5.0)
	assert_true(rs.weapon_swap_cd == 25.0, "it stands still in the boss intro")
	EventBus.state_changed.emit(&"BOSS_COMBAT", GameState.wave_state)
	TimeManager.request_pause(TimeManager.REASON_USER)
	rs._process(5.0)
	TimeManager.release_pause(TimeManager.REASON_USER)
	assert_true(rs.weapon_swap_cd == 25.0, "it stands still in Pause")
	rs.free()


## The meta item shortens the wait between two changes, and the HUD is told the shorter one.
func test_swap_cooldown_item() -> void:
	print("\n[CASE] the swap cooldown item")
	var rs := _new_run()
	rs.init_from_config(RunConfig.create_default(1, MetaUpgrades.get_run_modifiers({"SWAP_COOLDOWN": 3})))
	rs.grant_weapon(&"swift")
	var totals: Array[float] = []
	var on_cooldown := func(id: StringName, _left: float, total: float) -> void:
		if id == RunState.SWAP_COOLDOWN_ID:
			totals.append(total)
	EventBus.skill_cooldown_changed.connect(on_cooldown)
	assert_true(rs.equip_weapon(&"swift") and rs.weapon_swap_cd == 15.0, "level 3 makes a change wait 15 seconds")
	rs.clear_weapon_swap_cooldown()
	assert_true(totals.size() == 2 and totals[0] == 15.0 and totals[1] == 15.0, "the HUD reads the 15 second cooldown (%s)" % str(totals))
	EventBus.skill_cooldown_changed.disconnect(on_cooldown)
	rs.free()


## The wave manager of a boss wave with the given number of enemies left, the boss included.
func _boss_wave(alive: int) -> WaveManager:
	var wm := WaveManager.new()
	wm.enable_victory_screen = false
	add_child(wm)
	wm.fixed_bosses = {5: &"gatebreaker", GameConfig.victory_wave: &"night_blade"}
	wm.current_wave = 5
	wm.waves_cleared = 4
	wm.wave_state = Enums.WaveState.BOSS_COMBAT
	wm.spawn_queue.clear()
	wm.enemies_alive = alive
	EventBus.state_changed.emit(&"BOSS_COMBAT", GameState.wave_state)
	_cleared.clear()
	return wm


func test_boss_drop() -> void:
	print("\n[CASE] the boss drop")
	var rs := _new_run([&"frost"])
	rs.mode = rs.mode.duplicate()
	rs.mode.sure_boss_sword = false
	rs.mode.first_sword_boss = 1
	var wm := _boss_wave(1)
	var expected := WeaponDrop.pick(rs.run_seed, 5, rs.owned_weapons, GameConfig.boss_drop_weapons)
	var boss := _boss()
	_equipped.clear()
	_hit(boss, _commander)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(rs.get_durability(&"frost") == 39, "the killing blow on the boss wears the old weapon")
	assert_true(rs.dropped_weapons == [expected] and rs.equipped_weapon == &"frost", "the new weapon is on the ground")
	rs.take_dropped_weapon(expected)
	assert_true(rs.equipped_weapon == &"frost" and rs.get_durability(expected) == 40 and rs.weapon_swap_cd == 0.0,
			"the new weapon is in the pack, full, and the old one stays in hand")
	rs.reset_weapon_change()
	rs.owned_weapons.erase(expected)
	rs.dropped_weapons.append(expected)
	rs.take_dropped_weapon(expected)
	assert_true(rs.equipped_weapon == expected and rs.weapon_swap_cd == 0.0, "with the plain sword in hand it is taken up, without a cooldown")
	assert_true(_cleared == [5], "the boss as last unit: the wave is cleared")
	boss.free()
	wm.free()
	rs.free()

	rs = _new_run([&"frost"])
	rs.mode = rs.mode.duplicate()
	rs.mode.sure_boss_sword = false
	rs.mode.first_sword_boss = 1
	wm = _boss_wave(2)
	boss = _boss()
	var escort := _enemy()
	escort.spawn_wave = 5
	wm.register_wave_unit(escort)
	_hit(boss, _commander)
	await get_tree().process_frame
	assert_true(rs.dropped_weapons.size() == 1 and escort.is_dead and _cleared == [5], "with an escort left the weapon falls and the clear comes at once, and no second weapon")
	escort.free()
	boss.free()
	wm.free()
	rs.free()


func test_boss_drop_lost_run() -> void:
	print("\n[CASE] the run is lost in the frame the boss dies")
	for lost in [&"fortress_destroyed"]:
		var rs := _new_run([&"frost"])
		var boss := _boss()
		_equipped.clear()
		_hit(boss, _commander)
		EventBus.emit_signal(lost)
		await get_tree().process_frame
		await get_tree().process_frame
		assert_true(rs.owned_weapons.size() == 2 and rs.equipped_weapon == &"frost", "%s in the same frame: no weapon" % lost)
		boss.free()
		rs.free()


func test_hazard() -> void:
	print("\n[CASE] a change made in the Hazard Trial stays")
	var rs := _new_run([&"swift"])
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	EventBus.hazard_trial_entered.emit(1, [&"grunt"])
	EventBus.state_changed.emit(&"HAZARD_TRIAL", GameState.wave_state)
	assert_true(rs.equip_weapon(RunState.BASE_WEAPON), "the weapon can be changed in the room")
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	assert_true(rs.equipped_weapon == RunState.BASE_WEAPON and rs.weapon_swap_cd > 0.0, "the base sword and the cooldown come out of the room")
	assert_true(is_equal_approx(_commander.get_stat(&"sword_range", 2.2), 2.2), "with its range")
	assert_true(is_equal_approx(_commander.get_stat(&"attack_interval", 0.45), _commander.stats.attack_interval), "and its attack interval, not Swift's")
	assert_true(_commander._weapon_model == null, "and its model")
	rs.free()


func _hp() -> float:
	return _commander.health.get_precise_hp()


func test_prep_heal() -> void:
	print("\n[CASE] only prep_started heals in PREP")
	var rs := _new_run()
	var health: HealthComponent = _commander.health
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	health.restore_state(50.0, 100, 0.0)
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	assert_true(_hp() == 50.0, "PREP straight after COMBAT without prep_started: no heal")
	for state in [&"", &"HAZARD_TRIAL"]:
		EventBus.state_changed.emit(state, GameState.wave_state)
		EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	assert_true(_hp() == 50.0, "the opening countdown and the way back from the Hazard Trial: no heal")
	EventBus.prep_started.emit(5, 0, 30.0)
	assert_true(_hp() == 60.0, "prep_started heals 10% once")
	health.restore_state(50.0, 100, 0.0)
	EventBus.hazard_trial_entered.emit(1, [&"grunt"])
	EventBus.state_changed.emit(&"HAZARD_TRIAL", GameState.wave_state)
	health.restore_state(20.0, 100, 0.0)
	EventBus.prep_started.emit(6, 0, 30.0)
	assert_true(_hp() == 30.0, "the fight in the room uses the real HP, so the PREP heal counts there too")
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)
	assert_true(_hp() == 30.0, "and it is the HP the commander comes out with")
	rs.free()


func _key(pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = WeaponSwap.ACTION
	event.pressed = pressed
	_commander.weapon_swap._unhandled_input(event)


func _hold_past_the_threshold() -> void:
	TimeManager.pausable_real_time += GameConfig.weapon_wheel_hold + 0.05
	await get_tree().process_frame
	await get_tree().process_frame


func test_swap_key() -> void:
	print("\n[CASE] the weapon swap key")
	var rs := _new_run([&"frost", &"swift"])
	_key(true)
	_key(false)
	assert_true(rs.equipped_weapon == &"swift" and _wheel.is_empty(), "a tap takes the next weapon")
	_key(true)
	_key(false)
	assert_true(rs.equipped_weapon == &"swift" and _denied.size() == 1 and _denied[0][0] == RunState.BLOCK_COOLDOWN and _denied[0][1] > 0.0,
			"a tap during the cooldown is denied with the time left")

	rs.weapon_swap_cd = 0.0
	_key(true)
	await _hold_past_the_threshold()
	assert_true(_wheel == [[true, false]], "holding opens the wheel")
	_key(false)
	assert_true(_wheel == [[true, false], [false, true]] and rs.equipped_weapon == &"swift", "releasing commits, the wheel does the pick")

	for cause in ["pause", "focus loss", "boss intro"]:
		_wheel.clear()
		_key(true)
		await _hold_past_the_threshold()
		match cause:
			"pause":
				TimeManager.request_pause(TimeManager.REASON_USER)
				TimeManager.release_pause(TimeManager.REASON_USER)
			"focus loss":
				_commander.weapon_swap.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			"boss intro":
				EventBus.state_changed.emit(&"BOSS_INTRO", GameState.wave_state)
				EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
		_key(false)
		assert_true(_wheel == [[true, false], [false, false]] and rs.equipped_weapon == &"swift", "%s closes the wheel without a change" % cause)

	var listeners := EventBus.weapon_wheel_requested.get_connections()
	for connection in listeners:
		EventBus.weapon_wheel_requested.disconnect(connection["callable"])
	_key(true)
	await _hold_past_the_threshold()
	_key(false)
	assert_true(rs.equipped_weapon == &"swift", "a held press never swaps by itself, even with no wheel listening")
	for connection in listeners:
		EventBus.weapon_wheel_requested.connect(connection["callable"])
	rs.free()

	rs = _new_run()
	_wheel.clear()
	_key(true)
	await _hold_past_the_threshold()
	_key(false)
	assert_true(_wheel.is_empty(), "with the base sword alone holding opens no wheel")
	_key(true)
	_key(false)
	assert_true(rs.equipped_weapon == RunState.BASE_WEAPON and rs.weapon_swap_cd == 0.0 and _equipped.is_empty(),
			"with one weapon a tap does nothing")
	rs.free()


func test_panel_under_pause() -> void:
	print("\n[CASE] the real weapon panel under its own pause")
	var rs := _new_run([&"frost", &"swift"])
	var hud := HUD.instantiate()
	hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(hud)
	await get_tree().process_frame
	var host := hud.find_child("PanelHost", true, false) as PanelHost
	var panel := hud.find_child("WeaponPanel", true, false) as WeaponPanel
	var slot := hud.find_child("WeaponSlot", true, false) as WeaponSlot
	var rows := panel.get_node("%Rows").get_children()
	rs.mithril = 2
	rs.weapon_durability[&"swift"] = 0
	rs.weapon_durability[&"frost"] = 10
	slot.pressed.emit()
	assert_true(panel.visible and TimeManager.has_pause_reason(TimeManager.REASON_WEAPON_PICK), "the panel opens in COMBAT and pauses")
	var swift_row: WeaponRow
	var base_row := rows[0] as WeaponRow
	for i in panel.weapons.size():
		if panel.weapons[i].id == &"swift":
			swift_row = rows[i]
	assert_true(swift_row.disabled and (swift_row.get_node("%TagLabel") as Label).text == tr(&"panel.weapon.broken_tag"), "a broken weapon is locked and tagged")
	base_row.pressed.emit()
	assert_true(rs.equipped_weapon == RunState.BASE_WEAPON, "a row equips under the panel pause")
	var durability := swift_row.get_node("%DurabilityLabel") as Label
	assert_true((base_row.get_node("%DurabilityLabel/Endless") as TextureRect).visible and durability.text == "0/40", "the rows show durability")
	assert_true(swift_row.find_child("RepairButton", true, false) == null, "the panel has no repair button: the smithy repairs")
	assert_true(rs.repair_weapon(&"swift") and rs.mithril == 1, "a repair works under the panel pause")
	panel.refresh()
	assert_true(durability.text == "10/40", "the row follows the repair")
	var sweep := (hud.find_child("WeaponSwapCell", true, false) as WeaponSwapCell).get_node("%Sweep") as CooldownSweep
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(rs.weapon_swap_cd > 0.0 and sweep.visible, "the weapon swap cell shows the change cooldown")
	rs.weapon_swap_cd = 0.0
	TimeManager.request_pause(TimeManager.REASON_USER)
	assert_true(not rs.equip_weapon(&"frost") and not rs.repair_weapon(&"frost") and rs.mithril == 1, "with the user pause both are refused")
	rs.mithril = 0
	assert_true(rs.repair_block_reason(&"frost") == RunState.BLOCK_PAUSED, "no repair with the user pause")
	TimeManager.release_pause(TimeManager.REASON_USER)
	host.close_all()
	assert_true(not get_tree().paused, "closing the panel resumes")
	hud.free()
	rs.free()
