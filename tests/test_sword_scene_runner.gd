extends Node
## Run headless: godot --headless res://tests/test_sword_scene_runner.tscn
## A sword on the ground of a real run, and the smithy: the sword a boss leaves is flung out and sticks in the ground, the
## commander that comes near pulls it out in a scene that holds the game and can be skipped,
## one of a boss that fell nobody knows where lands beside it, with less motion it is handed over at once. Fire, lightning and the demon's are walked up to and drawn calmly, the
## ice is a fight. The smithy is shut until the campaign is won and news of it comes once; a
## sword that breaks says so without stopping anything, and an arrow leads to the smithy until it was opened.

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


var _passed := 0
var _failed := 0
var _main: Node
var _rs: RunState
var _hero: CharacterBody3D
var _alerts: Array[StringName] = []
var _gained: Array[StringName] = []
var _drawn: Array[StringName] = []
var _landed: Array[Vector3] = []


func _ready() -> void:
	GameConfig.online_enabled = false
	var real_repo := SaveManager.repository
	EventBus.alert_requested.connect(func(_tier: int, key: StringName, _params: Dictionary) -> void: _alerts.append(key))
	EventBus.weapon_gained.connect(func(id: StringName) -> void: _gained.append(id))
	EventBus.sword_drawn.connect(func(id: StringName) -> void: _drawn.append(id))
	EventBus.sword_landed.connect(func(_id: StringName, at: Vector3) -> void: _landed.append(at))
	get_tree().set_current_scene(null)
	_new_save()
	_test_news()
	await _start(GameModeData.CAMPAIGN)
	await _test_shut_smithy()
	await _test_boss_sword()
	await _test_win_comes_first()
	await _test_sky_sword()
	await _test_ways_to_pull()
	await _test_less_motion()
	await _stop()
	SaveManager.mark_campaign_done()
	await _start(GameModeData.ENDLESS)
	await _test_broken_sword()
	await _stop()
	SaveManager.set_repository(real_repo)
	SaveManager.load_save()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _new_save() -> void:
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	var flags: Dictionary = SaveManager.get_section(SaveManager.FLAGS)
	flags["beginner_done"] = true
	flags["tutorial_done"] = true
	# Its lesson takes a first sword out of the hand for a while.
	BeginnerRun.mark_learned(BeginnerSteps.LESSON_WEAPON)


func _start(mode: StringName) -> void:
	RunLoader.mode_id = mode
	RunLoader.hand_over(RunLoader.build_player_config())
	get_tree().change_scene_to_file(RunLoader.RUN_SCENE)
	await _wait(1.0)
	_main = get_tree().current_scene
	ScreenManager.close_all_dialogs()
	_rs = get_tree().get_first_node_in_group(&"run_state") as RunState
	_hero = get_tree().get_first_node_in_group(&"commander") as CharacterBody3D
	await _until(func() -> bool: return _rs._run_started, 10.0)
	_alerts.clear()


func _stop() -> void:
	RunLoader.mode_id = GameModeData.CAMPAIGN
	get_tree().unload_current_scene()
	await _wait(0.2)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


## Waits until what() is true, no longer than so many seconds.
func _until(what: Callable, most: float) -> bool:
	var end := Time.get_ticks_msec() + most * 1000.0
	while not what.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().process_frame
	return true


func _drops() -> SwordDropManager:
	return get_tree().get_first_node_in_group(&"sword_drops") as SwordDropManager


func _walk_to(sword: PlantedSword) -> void:
	_hero.global_position = sword.global_position + Vector3(1.4, 0.05, 0.0)


func _test_news() -> void:
	print("\n[news of the smithy]")
	assert_true(not RunLoader.smithy_open() and not SaveManager.has_smithy_news(), "A new account: shut, and no news")
	SaveManager.mark_campaign_done()
	assert_true(RunLoader.smithy_open() and SaveManager.has_smithy_news(), "The campaign won: open, with news for the menu")
	SaveManager.mark_smithy_news_read()
	SaveManager.mark_campaign_done()
	assert_true(not SaveManager.has_smithy_news(), "Told once, not again with the next win")
	_new_save()
	SaveManager.get_section(SaveManager.PROFILE)["max_wave_cleared"] = GameConfig.victory_wave
	assert_true(RunLoader.smithy_open() and not SaveManager.has_smithy_news(), "An older account that won has it open")
	_new_save()


func _test_shut_smithy() -> void:
	print("\n[the shut smithy]")
	var area := TownArea.find(get_tree())
	var town: TownState = _hero.get(&"town_state")
	town.enter(area.entry_point.global_position)
	await _wait(0.3)
	_hero.global_position = area.smithy_point.global_position
	var prompt := get_tree().root.find_child("TownStallPrompt", true, false) as Control
	await _until(func() -> bool: return prompt._text.visible, 5.0)
	assert_true(prompt._text.visible and prompt._text.text == tr(&"hud.smithy.locked_sign").c_unescape(), "The ground before it says when it opens")
	assert_true(not prompt.can_interact(), "There is nothing to press")
	prompt._open(TownArea.STALL_SMITHY)
	await get_tree().process_frame
	assert_true(not TownStallPanel.is_any_open(get_tree()), "It does not open")
	_hero.global_position = area.shop_point.global_position
	assert_true(await _until(prompt.can_interact, 5.0), "The shop does")
	town.leave()
	await _wait(0.3)


func _test_boss_sword() -> void:
	print("\n[the sword of a boss]")
	_gained.clear()
	var from := _hero.global_position + Vector3(4.0, 0.0, 3.0)
	(_rs.get_tree().get_first_node_in_group(&"wave_manager") as WaveManager).boss_fell_at = from
	_rs._drop_sword(GameConfig.victory_wave + 2 * GameConfig.boss_wave_interval)
	var drops := _drops()
	assert_true(drops.swords().size() == 1 and drops.is_busy() and _gained.is_empty(), "It flies out of the boss; the run does not own it yet")
	assert_true(await _until(func() -> bool: return not _landed.is_empty(), 8.0), "It sticks in the ground")
	assert_true(not drops.swords().is_empty() and drops.swords()[0].is_planted() and &"alert.sword_landed" in _alerts, "And an alert says so")
	assert_true(await _until(func() -> bool: return not drops.is_busy(), 3.0) and is_equal_approx(Engine.time_scale, 1.0), "Then the game runs at its speed again")
	await _wait(0.4)
	assert_true(not drops.is_drawing(), "It waits for whoever comes")
	_walk_to(drops.swords()[0])
	assert_true(await _until(drops.is_drawing, 3.0), "Near it the commander pulls it out")
	assert_true(await _until(func() -> bool: return TimeManager.has_pause_reason(TimeManager.REASON_SWORD_DRAW), 3.0), "The game holds for the scene")
	assert_true(await _until(func() -> bool: return not drops.is_drawing(), 14.0), "The scene ends")
	await get_tree().process_frame
	assert_true(_gained.size() == 1 and _drawn == _gained and _rs.equipped_weapon == _gained[0], "The sword is in the run and in hand")
	assert_true(not TimeManager.has_pause_reason(TimeManager.REASON_SWORD_DRAW) and drops.swords().is_empty() and _hero.visible, "And the game goes on")
	assert_true(_rs.get_max_durability(_gained[0]) == 0, "In the campaign it never wears")


## The last boss flings a sword out as the screen of the win comes up: that screen is neither walked away from nor cut
## short by the scene of the sword.
func _test_win_comes_first() -> void:
	print("\n[the win comes first]")
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	var screen := get_tree().root.find_child("VictoryScreen", true, false) as VictoryScreen
	var controls := get_tree().get_first_node_in_group(&"phone_controls")
	var drops := _drops()
	# One the run has already, so the cases after this one find it as it was.
	var sword := _put_sword(_rs.equipped_weapon, _hero.global_position + Vector3(4.0, 0.0, 3.0))
	sword.throw(sword.global_position + Vector3.UP * 2.0, sword.global_position)
	drops._swords.append(sword)
	await _until(func() -> bool: return not drops.is_busy(), 10.0)
	await _wait(0.6)
	Input.action_press(&"move_up")
	EventBus.hidden_victory_shown.emit(GameState.run_snapshot())
	waves.hidden_wave = WaveManager.HiddenWave.FAKE_VICTORY
	await _wait(0.3)
	assert_true(screen.visible and _hero._cmd_input.get_move_vector() == Vector2.ZERO, "Under the screen of the win the held key walks nowhere")
	var press := InputEventAction.new()
	press.action = &"attack"
	press.pressed = true
	_hero._cmd_input._unhandled_input(press)
	await _wait(0.1)
	assert_true(not _hero.is_attacking, "And the attack key does nothing")
	if controls != null:
		assert_true(controls._is_won, "Nor do the buttons of the phone")
	_walk_to(sword)
	await _wait(0.8)
	assert_true(not drops.is_drawing() and screen.visible and not TimeManager.is_paused, "The sword beside the commander stays in the ground")
	waves.hidden_wave = WaveManager.HiddenWave.DONE
	screen.close()
	assert_true(await _until(drops.is_drawing, 3.0), "The screen closed, it is pulled out")
	assert_true(await _until(func() -> bool: return not drops.is_drawing(), 14.0), "And the game goes on")
	Input.action_release(&"move_up")
	Input.action_press(&"move_up")
	press.action = &"move_up"
	_hero._cmd_input._unhandled_input(press)
	assert_true(_hero._cmd_input.get_move_vector().y < 0.0, "A key pressed again walks")
	Input.action_release(&"move_up")
	waves.hidden_wave = WaveManager.HiddenWave.NONE


## The sword of the nth endless boss, with the place it fell unknown.
func _drop_from_sky(nth: int) -> void:
	(get_tree().get_first_node_in_group(&"wave_manager") as WaveManager).boss_fell_at = Vector3.INF
	_rs._drop_sword(GameConfig.victory_wave + nth * GameConfig.boss_wave_interval)


func _test_sky_sword() -> void:
	print("\n[a sword from the sky]")
	_landed.clear()
	_gained.clear()
	_drop_from_sky(3)
	assert_true(await _until(func() -> bool: return not _landed.is_empty(), 8.0), "It lands")
	var off := _landed[0] - _hero.global_position
	assert_true(Vector2(off.x, off.z).length() < 7.0, "Beside the commander (%.1f m)" % Vector2(off.x, off.z).length())
	await _wait(1.5)
	_walk_to(_drops().swords()[0])
	await _until(_drops().is_drawing, 3.0)
	await _wait(0.9)
	var kept := _rs.equipped_weapon
	assert_true(kept != RunState.BASE_WEAPON and not _in_hand().visible, "The sword won before is put away for it")
	var skip := InputEventAction.new()
	skip.action = &"pause"
	skip.pressed = true
	Input.parse_input_event(skip)
	assert_true(await _until(func() -> bool: return not _drops().is_drawing(), 2.0), "Esc skips the scene")
	await get_tree().process_frame
	assert_true(_gained.size() == 1 and _gained[0] in _rs.owned_weapons, "The run has the sword all the same")
	assert_true(_rs.equipped_weapon == kept and _in_hand().visible, "And the one won before is back in hand")
	assert_true(not TimeManager.is_paused, "And Esc did not open the pause menu")


func _test_ways_to_pull() -> void:
	print("\n[how each sword is pulled out]")
	var ways: Dictionary[StringName, StringName] = {&"burn": &"Draw_burn", &"chain_lightning": &"Draw_chain_lightning",
			&"rampage": &"Draw_rampage", &"frost": &"Sword_Draw", &"swift": &"Twin_Draw"}
	for id in ways:
		var sword := _put_sword(id, _hero.global_position)
		assert_true(sword.clip_name == ways[id], "%s has its own way out of the ground (%s)" % [id, sword.clip_name])
		assert_true((sword.walk_speed() > 0.0) == String(ways[id]).begins_with("Draw_"), "The commander %s" % (
				"walks up to it" if sword.walk_speed() > 0.0 else "is at it at once"))
		sword.free()
	var stood := _hero.global_position
	# A sword it does not have yet: which one it fights with is up to the draw of the first one.
	var other: StringName = &"burn" if _rs.equipped_weapon != &"burn" else &"rampage"
	var planted := _put_sword(other, stood + Vector3(1.8, 0.0, 0.0))
	var scene := (load("res://systems/reward/sword_draw_scene.tscn") as PackedScene).instantiate() as SwordDrawScene
	add_child(scene)
	var held: Array[bool] = [false]
	var before := _in_hand()
	var mount := before.get_parent()
	var models := mount.get_child_count()
	scene.gripped.connect(func() -> void: held[0] = true)
	scene.play(_hero, planted)
	await _wait(0.5)
	var gone := _hero.global_position.distance_to(stood)
	assert_true(not held[0] and gone > 0.05 and gone < planted.walk_speed() * 0.7, "It goes there step by step (%.2f m in half a second)" % gone)
	assert_true(await _until(func() -> bool: return held[0], 4.0), "And takes hold")
	var off := _hero.global_position - planted.stand_point(Vector3.RIGHT)
	assert_true(Vector2(off.x, off.z).length() < 0.05, "Where the clip has the sword in its hand")
	assert_true(mount.get_child_count() == models + 1 and not before.visible, "It holds up the new sword, not the one it fights with")
	scene.stop()
	assert_true(not TimeManager.is_paused, "The game goes on after it")
	assert_true(mount.get_child_count() == models and _in_hand() == before and before.visible, "With the sword it fights with in hand again")
	scene.free()
	planted.free()


## The model of the sword the commander fights with.
func _in_hand() -> Node3D:
	return _hero.get(&"_weapon_model") as Node3D


func _put_sword(id: StringName, at: Vector3) -> PlantedSword:
	var sword := (load("res://systems/reward/planted_sword.tscn") as PackedScene).instantiate() as PlantedSword
	_main.add_child(sword)
	sword.global_position = at
	sword.setup(load("res://data/weapons/%s.tres" % id) as WeaponData, _hero.call(&"fox_size"))
	return sword


func _test_less_motion() -> void:
	print("\n[with less motion]")
	var before: bool = GameState.get_setting(&"reduced_motion", false) == true
	GameState._settings[&"reduced_motion"] = true
	_landed.clear()
	_gained.clear()
	_drop_from_sky(1)
	await _until(func() -> bool: return not _landed.is_empty(), 8.0)
	await _wait(1.5)
	_walk_to(_drops().swords()[0])
	assert_true(await _until(func() -> bool: return _gained.size() == 1, 3.0) and not _drops().is_drawing(), "No scene: the sword is handed over at once")
	GameState._settings[&"reduced_motion"] = before


func _test_broken_sword() -> void:
	print("\n[a broken sword]")
	var lessons := BeginnerRun.find(get_tree())
	_rs.grant_weapon(&"frost")
	_rs.equip_weapon(&"frost")
	assert_true(_rs.get_max_durability(&"frost") > 0 and not (&"alert.weapon_broken" in _alerts), "Outside the campaign it wears")
	_rs.set_weapon_durability(&"frost", 1)
	_rs.equipped_weapon = &"frost"
	_rs.wear_equipped_weapon()
	assert_true(_alerts.count(&"alert.weapon_broken") == 1 and _rs.equipped_weapon == RunState.BASE_WEAPON, "It breaks: an alert says to go home and mend it")
	await _wait(0.5)
	assert_true(not TimeManager.is_paused and is_equal_approx(Engine.time_scale, 1.0) and not lessons.holds_clicks(), "Nothing stops for it")
	await _until(func() -> bool: return not lessons.is_busy(), 6.0)
	assert_true(not lessons.leads_to_smithy(), "Out in the field no arrow pulls the player home")
	var area := TownArea.find(get_tree())
	var town: TownState = _hero.get(&"town_state")
	town.enter(area.entry_point.global_position)
	assert_true(await _until(lessons.leads_to_smithy, 3.0), "In the quarter an arrow leads to the smithy")
	_hero.global_position = area.smithy_point.global_position
	await _wait(0.4)
	var prompt := get_tree().root.find_child("TownStallPrompt", true, false) as Control
	prompt._open(TownArea.STALL_SMITHY)
	assert_true(await _until(func() -> bool: return lessons.hand_left() > 0.0, 8.0), "A hand points at the repair")
	assert_true(not lessons.holds_clicks(), "With every other button free")
	var close := InputEventAction.new()
	close.action = &"pause"
	close.pressed = true
	Input.parse_input_event(close)
	assert_true(await _until(func() -> bool: return not TownStallPanel.is_any_open(get_tree()), 2.0), "The panel can be shut without mending")
	await _wait(0.3)
	assert_true(_rs.is_weapon_broken(&"frost") and not lessons.leads_to_smithy(), "The sword stays broken, and the arrow does not come back")
