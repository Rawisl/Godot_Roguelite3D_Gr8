extends Node

## The beginner run played in the real run scene: every step in order, what holds and what is let
## go, the money it never runs out of, the siege, the waves, the boss weapon, the first fall, the
## menu and the save. The steps are done through the same calls the keys and the HUD make.

const MAIN: PackedScene = preload("res://main.tscn")
const S := preload("res://systems/tutorial/beginner_steps.gd")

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

var passes: int = 0
var fails: int = 0
var _steps: Array[StringName] = []

var _run: BeginnerRun
## Leaves the card about the boss's armour to come up.
var _shows_armor := false
var _wm: WaveManager
var _rs: RunState
var _hero: CharacterBody3D
var _gold: GoldManager


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var real_repo := SaveManager.repository
	GameConfig.online_enabled = false
	GameConfig.hazard_exit_cinematic = false
	# The runner stays while the run scene is opened and closed as the current scene.
	get_tree().set_current_scene(null)
	# Scenes are shortened; the cases about their length put the real numbers back.
	var data := RunLoader.beginner_data()
	var lengths := [data.wave1_glide, data.wave2_glide, data.siege_glide, data.siege_time, data.first_wave_countdown, data.tower_rest, data.swap_back_time, data.second_wave_countdown, data.card_rise_time]
	data.wave1_glide = 0.05
	data.wave2_glide = 0.05
	data.siege_glide = 0.05
	data.siege_time = 0.2
	data.first_wave_countdown = 0.3
	data.tower_rest = 0.05
	data.swap_back_time = 0.1
	data.second_wave_countdown = 0.3
	data.card_rise_time = 0.2

	# Run the same real scene with touch controls using -- --phone.
	var phone := PhoneInput.enabled
	PhoneInput.enabled = "--phone" in OS.get_cmdline_user_args()
	await test_opening_focus()
	await test_order_to_the_repair()
	await test_opening_checkpoint()
	await test_cast_freeze()
	await test_shop()
	await test_dodge_before_its_lesson()
	await test_countdown(lengths[4])
	await test_wave_two()
	if PhoneInput.enabled:
		await test_cards()
		await test_card_rises()
		await test_potions()
		await test_fourth_skill()
		await test_boss_killed_on_the_map()
	else:
		await _test_desktop(lengths[3])
	await test_menu_for_a_new_account()
	await test_lesson_pause()
	await test_chapter_replays()
	PhoneInput.enabled = phone

	data.wave1_glide = lengths[0]
	data.wave2_glide = lengths[1]
	data.siege_glide = lengths[2]
	data.siege_time = lengths[3]
	data.first_wave_countdown = lengths[4]
	data.tower_rest = lengths[5]
	data.swap_back_time = lengths[6]
	data.second_wave_countdown = lengths[7]
	data.card_rise_time = lengths[8]
	SaveManager.set_repository(real_repo)
	SaveManager.load_save()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _test_desktop(siege_time: float) -> void:
	await test_guided_towers()
	await test_drawer_in_chase_view()
	await test_frozen_swing()
	await test_cards()
	await test_wave_one_health()
	await test_wave_one_cleared_before_the_dash()
	await test_speed()
	await test_potions()
	await test_scroll_is_held()
	await test_siege(siege_time)
	await test_sword_before_the_taunt()
	await test_siege_gone_early()
	await test_clock_stands_still()
	await test_real_run_is_left_alone()
	await test_wave_two_cleared_early()
	await test_low_hp_reminder()
	await test_card_rises()
	await test_fourth_skill()
	await test_lessons_left_for_a_later_run()
	await test_boss_in_the_hazard_room()
	await test_boss_killed_on_the_map()
	await test_boss_armor_card()
	await test_lost_on_wave_three()
	await test_camera_after_town()
	await test_wave_six_is_real()
	await test_first_fall()
	await test_first_fall_in_the_hazard_room()
	await test_one_lesson_at_a_time()
	test_every_step_has_text()
	await test_every_click_step_has_a_place()
	await test_build_focus_persists()
	await test_hint_card()
	await test_run_ends_during_the_siege()


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


#region Playing the run
func _open(beginner := true, keep_cards := false, profile: SaveRepository = null, keep_camera_tip := false) -> void:
	_steps.clear()
	TimeManager.reset()
	SaveManager.set_repository(profile if profile != null else MemorySaveRepository.new())
	SaveManager.load_save()
	# Its card pauses the fight until the player closes it.
	if profile == null:
		SaveManager.mark_guide_page_seen(HazardIntro.SEEN_KEY)
	if not _shows_armor:
		SaveManager.mark_guide_page_seen(BossArmorIntro.SEEN_KEY)
	if not beginner:
		SaveManager.mark_beginner_done()
	GameState.current = GameState.AppState.RUN
	RunLoader.hand_over(RunLoader.build_player_config())
	get_tree().change_scene_to_packed(MAIN)
	await _until(func() -> bool: return get_tree().get_first_node_in_group(&"commander") != null)
	await _frames(5)
	var gameplay := get_tree().current_scene.get_node(^"Gameplay")
	_run = gameplay.get_node(^"BeginnerRun")
	_wm = gameplay.get_node(^"WaveManager")
	_rs = gameplay.get_node(^"RunState")
	_gold = gameplay.get_node(^"GoldManager")
	_hero = get_tree().get_first_node_in_group(&"commander")
	_steps.append(_run.step)
	_run.step_changed.connect(func(step: StringName) -> void: _steps.append(step))
	if keep_cards:
		return
	# Its card pauses the fight too.
	var action := get_tree().current_scene.find_child("FirstAction", true, false) as FirstAction
	if action.visible:
		action.close()
	action.visibility_changed.connect(func() -> void:
		if action.visible and not (keep_camera_tip and _run.step == S.FREE and action._seen.has(S.VIEW)):
			action.close.call_deferred())


func _close() -> void:
	get_tree().unload_current_scene()
	TimeManager.reset()
	TimeManager.set_arena_scale(1.0)
	await _frames(3)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _until(done: Callable, seconds := 12.0) -> bool:
	var stop := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not done.call():
		if Time.get_ticks_msec() > stop:
			return false
		await get_tree().process_frame
	return true


func _gate() -> void:
	var area := TownArea.find(get_tree())
	var inside: bool = _hero.town_state.in_town
	_hero.global_position = (area.inside_gate if inside else area.outside_gate).global_position
	_hero.town_state._landing_left = 0.0
	EventBus.town_gate_requested.emit()


func _send_action(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)


## Puts an enemy next to the commander, at the end of its wind-up.
func _bring_striker() -> void:
	var unit: Enemy = _enemies()[0]
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.global_position = _hero.global_position + Vector3(1.0, 0.0, 0.0)
	unit.set_target(_hero)
	unit.change_state(Enums.EnemyState.ATTACK)
	unit._aiming_swing = false
	unit.rotation.y = -PI / 2.0
	unit.attack_windup_timer = unit._get_attack_windup() - 0.05


func _spawn_wave() -> void:
	var point := _wm.get_wave_zone(_wm.current_wave).global_position
	while not _wm.spawn_queue.is_empty() and _wm.wave_state != Enums.WaveState.BOSS_INTRO:
		_wm._spawn_enemy_at(point)


func _enemies() -> Array:
	return get_tree().get_nodes_in_group(&"enemy").filter(func(unit: Node) -> bool: return unit is Enemy and not unit.is_dead)


func _kill_all() -> void:
	for unit: Enemy in _enemies():
		unit.spawn_grace = false
		unit.health.take_damage(DamageInfo.true_damage(999999))


func _press(command: StringName) -> void:
	_hero._cmd_input.register_press(command)


## Use real pointer events. A mobile tap is translated by PhoneControls itself.
func _opening_press(action: StringName) -> void:
	if PhoneInput.enabled:
		var controls := _pointer().get_parent().get_node(^"PhoneControls") as Control
		var rect: Rect2 = controls.call(&"attack_rect" if action == &"attack" else &"dash_rect")
		var point := controls.get_canvas_transform() * rect.get_center()
		_touch(true, point)
		_touch(false, point)
	elif action == &"attack":
		var point := get_viewport().get_camera_3d().unproject_position(_hero.global_position + Vector3.UP)
		for down: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = point
			event.pressed = down
			get_viewport().push_input(event, true)
	else:
		for down: bool in [true, false]:
			var key := InputEventKey.new()
			key.physical_keycode = KEY_SPACE
			key.pressed = down
			get_viewport().push_input(key, true)


## Does what the step asks for, as a player would.
func _play(step: StringName) -> void:
	var bag: TownSupplies = _hero.town_supplies
	match step:
		S.VIEW, S.VIEW_BACK:
			_view_key(true)
			_view_key(false)
		S.MOVE:
			_hero.global_position += Vector3(0.0, 0.0, _run.data.move_distance + 0.5)
			_run._moved_at = TimeManager.pausable_real_time - _run.data.move_time
		S.BUILD_ARROW, S.BUILD_CANNON:
			_run.stage.builds().build(_run.guided_slot().slot_id, S.BUILDS[step])
		S.LEAVE_TOWN, S.ENTER_TOWN, S.DEFEND_OUT, S.LEAVE_AGAIN, S.LOOT_TOWN:
			_gate()
		S.FIRST_ATTACK:
			if _run.stage.is_fight_frozen():
				_opening_press(&"attack")
		S.WAIT_ENEMY:
			_spawn_wave()
			_bring_striker()
		S.DASH:
			_opening_press(&"dodge")
		S.ATTACK:
			_spawn_wave()
			_kill_all()
		S.CARD_SKILL, S.CARD_TOWER, S.CARD_PASSIVE:
			var rewards := _run.stage.rewards()
			var card: Dictionary = rewards.get_current_offer()[0]
			for other in rewards.get_current_offer():
				if other.id == rewards.guided_allow():
					card = other
			EventBus.reward_pick_requested.emit(card.id, card.kind, card.next_level)
		S.CHARACTER:
			_run.notice_character_read()
		S.BUY_POTIONS, S.BUY_SCROLL, S.FULL_REPAIR:
			for item in TownSupplies.ITEMS:
				if _run.needs(item) > 0:
					bag.buy(item)
		S.DRINK:
			bag.use_potion()
		S.TAUNT:
			_hero.global_position = _run.stage.living_siege()[0].global_position + Vector3(1.0, 0.0, 0.0)
			_press(&"battle_cry")
		S.CAST:
			_press(&"skill_1")
		S.COUNTDOWN2:
			if not TimeManager.is_paused:
				(_pointer().start_button as Button).pressed.emit()
		S.CLEAR_SIEGE:
			_kill_all()
		S.GO_REPAIR:
			_hero.global_position = _run.stage.repair_spot()
		S.REPAIR:
			(get_tree().get_first_node_in_group(EmergencyRepair.GROUP) as EmergencyRepair).try_use()
		S.READ_SCROLL:
			if not bag.is_casting():
				bag.start_cast()
		S.WHEEL_SWAP, S.TAP_SWAP:
			_rs.equip_weapon(_run.get_boss_weapon())


## Plays until this step begins, or one after it: a skill may kill the whole siege at once. False when
## a step never ends.
func _play_to(goal: StringName, read_prompts := false) -> bool:
	while S.is_before(_run.step, goal):
		var at := _run.step
		if at == S.OFF:
			return false
		var stop := Time.get_ticks_msec() + 12000
		while _run.step == at:
			if not read_prompts or not _run.prompt_pending():
				_play(at)
			await _frames(3)
			if Time.get_ticks_msec() > stop:
				printerr("    stuck at %s" % at)
				return false
	return true
#endregion


func test_opening_focus() -> void:
	print("\n[CASE] test_opening_focus")
	await _open(true, true)
	var guide := get_tree().current_scene.find_child("FirstAction", true, false) as FirstAction
	var pointer := _pointer()
	assert_true(not guide.visible and not TimeManager.is_paused, "Movement starts without a modal")
	for build: StringName in [S.BUILD_ARROW, S.BUILD_CANNON]:
		await _play_to(build)
		var lit := await _until(func() -> bool: return pointer._has_target and pointer._strength == 1.0, 4.0)
		assert_true(lit and not guide.visible and not TimeManager.is_paused, "%s uses direct focus without a popup" % build)
		assert_true(pointer._shader.get_shader_parameter(&"highlight_only") == false, "The area around the slot is dark")
	await _play_to(S.FIRST_ATTACK)
	await _wait_unpaused(0.6)
	var at := _hero.global_position
	var timer := _wm.wave_timer
	assert_true(_run.stage.is_fight_frozen() and _wm.clock_held and not _hero.town_state.in_town, "Attack waits outside the gate with the clock held")
	assert_true(not TimeManager.is_paused and not guide.visible and pointer._has_target and pointer._strength == 1.0, "Attack uses the live spotlight without a modal")
	assert_true(pointer._lit.any(func(shape: Dictionary) -> bool: return shape.box.has_point(pointer._hero_on_canvas())), "Attack focus covers the commander")
	if PhoneInput.enabled:
		var controls := pointer.get_parent().get_node(^"PhoneControls")
		var button: Rect2 = controls.call(&"attack_rect")
		assert_true(pointer._lit.any(func(shape: Dictionary) -> bool: return shape.box.has_point(pointer.get_global_transform().affine_inverse() * button.get_center())), "Attack focus also covers the phone button")
		_touch(true, get_viewport().get_visible_rect().get_center())
		_touch(false, get_viewport().get_visible_rect().get_center())
	_opening_press(&"dodge")
	EventBus.next_wave_requested.emit()
	await _wait_unpaused(0.4)
	assert_true(_run.step == S.FIRST_ATTACK and _run.stage.is_fight_frozen() and _wm.wave_timer == timer and _hero.global_position == at, "Unrelated input cannot bypass the frozen attack")
	_opening_press(&"attack")
	assert_true(await _until(func() -> bool: return _hero.is_attacking, 1.0), "One click or tap starts a real swing")
	assert_true(await _until(func() -> bool: return _run.step == S.COUNTDOWN, 1.0) and not _run.stage.is_fight_frozen(), "The first swing releases the freeze")
	assert_true(not guide.visible and guide._seen.is_empty(), "No modal between movement and the first swing")
	await _close()


func test_order_to_the_repair() -> void:
	print("\n[CASE] test_order_to_the_repair")
	await _open()
	var hint := get_tree().current_scene.find_child("BeginnerHint", true, false) as BeginnerHint
	assert_true(hint._key_box.visible != PhoneInput.enabled, "Only keyboard players see shortcut chips")
	if PhoneInput.enabled:
		for step: StringName in [S.DASH, S.TAUNT, S.CAST, S.WHEEL_SWAP, S.TAP_SWAP, S.REPAIR]:
			var body := BeginnerHint.where_text(step, _run)
			assert_true(not body.contains("{") and not body.contains("phím") and not body.contains("chuột") and not body.begins_with("practice."), "Touch instructions for %s" % step)
	assert_true(_run.step == S.MOVE and _hero.town_state.in_town, "It opens inside the quarter with the first step")
	await _until(func() -> bool: return false, 1.0)
	assert_true(_hero.health.hp == 30, "The commander has 30 of 100 HP from the very start")
	assert_true(not _pointer().reward_pick.get(&"opened"), "The skill cards do not open over it")
	var clocks := get_tree().current_scene.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node.has_method(&"show_time"))
	assert_true(not _pointer().stall_prompt.visible, "Nothing leads to the market yet")
	assert_true(clocks.size() == 1 and clocks[0]._shown == 0, "No countdown shows while it is held")
	assert_true(await _play_to(S.FREE, true), "Every step can be done")
	var guide := get_tree().current_scene.find_child("FirstAction", true, false) as FirstAction
	for key: StringName in [S.CAST, S.FULL_REPAIR, S.LEAVE_AGAIN]:
		assert_true(not SaveManager.has_seen_guide_page("intro_%s" % key), "No separate opening flag: %s" % key)
	assert_true(not guide._seen.has(S.VIEW) and S.VIEW not in _steps and S.VIEW_BACK not in _steps, "No camera lesson during the first two waves")
	var expected: Array[StringName] = []
	for step in _steps:
		# Movement through the first dodge uses direct guidance instead of modals.
		if S.is_before(step, S.ATTACK) or step in [S.ATTACK, S.CLEAR_SIEGE]:
			continue
		if BeginnerHint.KEYS.has(step):
			expected.append(step)
	assert_true(S.DASH not in guide._seen and S.ATTACK not in guide._seen and S.CLEAR_SIEGE not in guide._seen, "No popup covers the frozen dodge or interrupts combat after casting")
	assert_true(guide._seen.keys() == expected, "Only the real actions in the opening: %s" % [guide._seen.keys()])
	for step: StringName in [S.WALL_DAMAGE, S.PARTIAL_DAMAGE, S.VISIT_SMITHY, S.SMITHY_DONE, S.WEAPON_ARRIVAL, S.REPAIR_RESULT, S.DRINK_PAUSE, S.SECOND_DRINK, S.LURE, S.LURE_WAIT, S.LURE_CLEAR, S.SUPPLY_FLIGHT, S.SUPPLY_REST, S.VIEW_BACK, S.CLOSE_CARDS]:
		assert_true(step not in _steps, "Replay step %s stays out of the run" % step)
	assert_true(_steps == S.ORDER.slice(0, S.ORDER.find(S.FREE) + 1), "They came in order, each once: %s" % [_steps])
	assert_true(_hero.health.min_hp == 0 and _hero.health.max_hit == 0 and _run.stage.fortress().health.min_hp == 0, "On their own, the commander and the Fortress can be lost")
	assert_true(get_tree().current_scene.find_children("*", "HandPointer", true, false).all(func(hand: HandPointer) -> bool: return not hand.visible), "No hand points at anything")
	await _close()


func test_opening_checkpoint() -> void:
	print("\n[CASE] test_opening_checkpoint")
	var profile := MemorySaveRepository.new()
	await _open(true, false, profile)
	assert_true(not RunLoader.beginner_done(), "Fresh profile begins without a checkpoint")
	await _play_to(S.LEAVE_AGAIN)
	assert_true(_hero.town_state.in_town and not RunLoader.beginner_done(), "Closing the last card alone does not finish the opening")
	assert_true(not SaveManager.has_seen_guide_page(HazardIntro.SEEN_KEY), "Opening does not trigger Hazard")
	SaveManager.mark_guide_page_seen(HazardIntro.SEEN_KEY)
	# Simulate the individual flags written by an older build before the player quit.
	for key: StringName in [S.MOVE, S.CAST, S.FULL_REPAIR, S.LEAVE_AGAIN, S.REVIVE_PICK]:
		SaveManager.mark_guide_page_seen("intro_%s" % key)
	await _frames(2)
	SaveManager._flush_on_quit()
	await _close()
	await _open(true, false, profile)
	var guide := get_tree().current_scene.find_child("FirstAction", true, false) as FirstAction
	assert_true(_run.step == S.MOVE and not guide._seen.has(S.MOVE), "An interrupted opening starts again with movement")
	assert_true(RunLoader.practice_lock(&"combat").is_empty(), "The skills credit survives leaving before the final gate")
	assert_true(guide._known(S.REVIVE_PICK) and SaveManager.has_seen_guide_page(HazardIntro.SEEN_KEY), "Separate condition flags survive a retry")
	await _play_to(S.LEAVE_AGAIN, true)
	assert_true(guide._seen.has(S.CAST) and guide._seen.has(S.FULL_REPAIR) and guide._seen.has(S.LEAVE_AGAIN), "The full opening replays despite old page flags")
	assert_true(not RunLoader.beginner_done(), "The final gate is still required on retry")
	_gate()
	await _frames(4)
	assert_true(_run.step == S.FREE and BeginnerRun.is_learned(S.LESSON_BASICS), "The final gate exit saves the whole opening")
	await _close()
	await _open(true, false, profile)
	assert_true(not _rs.is_beginner and not _run.is_active() and _rs.has_late_lessons, "Next run skips the opening and watches for conditional lessons")
	assert_true(not BeginnerRun.is_learned(S.LESSON_WEAPON) and not BeginnerRun.is_learned(S.LESSON_SWAP), "Weapon and fourth skill are still available")
	assert_true(RunLoader.practice_lock(&"combat").is_empty(), "Finishing the real opening unlocks combat without replaying skills")
	await _close()


func test_guided_towers() -> void:
	print("\n[CASE] test_guided_towers")
	await _open()
	await _play_to(S.BUILD_ARROW)
	var builds := _run.stage.builds()
	var camera := get_viewport().get_camera_3d()
	var slots := get_tree().get_nodes_in_group(&"slot")
	slots.sort_custom(func(a: Node3D, b: Node3D) -> bool: return camera.unproject_position(a.global_position).y < camera.unproject_position(b.global_position).y)
	assert_true(_run.guided_slot() == slots[1], "The first tower goes on the second slot from the top")
	assert_true(not builds.build(slots[2].slot_id, &"arrow") and not builds.build(slots[1].slot_id, &"cannon"), "Another slot or another tower is refused")
	var picker := get_tree().get_first_node_in_group(&"selection_controller") as SelectionController
	await _until(func() -> bool: return false, 1.2)
	var at := camera.unproject_position(slots[1].global_position)
	assert_true(picker._pick_at(at) == slots[1] and not _pointer()._has_point(at), "A click on the lit slot reaches it")
	assert_true(slots[1].marker.visible and not slots[2].marker.visible and not slots[0].marker.visible, "Only that slot glows")
	picker._select_slot(slots[1])
	await _until(func() -> bool: return false, 1.0)
	var panel := _pointer().build_panel as BuildPanel
	assert_true(panel.is_visible_in_tree() and _pointer()._lit[0].box.has_point(panel.get_option(&"arrow").get_global_rect().get_center()), "Its panel lights the arrow tower")
	assert_true(_pointer()._has_point(panel.get_option(&"cannon").get_global_rect().get_center()), "The cannon takes no click")
	assert_true(builds.build(slots[1].slot_id, &"arrow"), "An arrow tower goes there")
	_gate()
	await _frames(3)
	assert_true(_run.step == S.BUILD_CANNON and _run.guided_slot() == slots[2], "Then the third slot")
	assert_true(_hero.town_state.in_town and _wm.wave_state == Enums.WaveState.PREP, "The gate stays shut until then")
	assert_true(not builds.build(slots[2].slot_id, &"arrow") and builds.build(slots[2].slot_id, &"cannon"), "It takes a cannon")
	await _frames(3)
	assert_true(_run.step == S.LEAVE_TOWN and builds.guided_build.is_empty(), "Both stand, the way out is next")
	await _close()


func _view_key(down: bool, echo := false) -> void:
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	var key := InputEventKey.new()
	key.physical_keycode = rig.view_toggle_key
	key.pressed = down
	key.echo = echo
	get_viewport().push_input(key, true)


func test_countdown(duration: float) -> void:
	print("\n[CASE] test_countdown")
	assert_true(is_equal_approx(duration, 3.0), "Only the guided first wave has a three-second countdown")
	RunLoader.beginner_data().first_wave_countdown = duration
	await _open(true, true)
	SaveManager.mark_guide_page_seen("intro_view")
	var hint := get_tree().current_scene.find_child("BeginnerHint", true, false) as BeginnerHint
	var guide := get_tree().current_scene.find_child("FirstAction", true, false) as FirstAction
	assert_true(not hint._where.is_visible_in_tree() and not hint._dots.is_visible_in_tree() and not guide.visible and not TimeManager.is_paused, "Movement starts with a compact objective only")
	if not PhoneInput.enabled:
		var wide := hint._key_rings[0].size.y
		await _wait_unpaused(0.7)
		assert_true(wide > 1.8 * hint._key_rings[0].size.y, "Shortcut border contracts onto the key")
	await _play_to(S.COUNTDOWN)
	assert_true(not guide.visible and not hint._key_box.visible, "No camera shortcut at the gate")
	assert_true(not guide._seen.has(S.VIEW) and not guide._seen.has(S.COUNTDOWN), "No camera card during the first countdown")
	var left := _wm.wave_timer
	assert_true(_wm.wave_state == Enums.WaveState.PREP and left > 2.8 and left <= 3.0, "Three seconds start with the attack")
	await _wait_unpaused(1.0)
	assert_true(absf(_wm.wave_timer - 2.0) < 0.2, "One second later the countdown has two seconds left")
	_play(S.VIEW)
	await _frames(3)
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	assert_true(not rig.is_third_person_chosen() and not guide.visible and _run.step == S.COUNTDOWN, "T cannot enable chase before wave 1")
	if not PhoneInput.enabled:
		# Simulate entering the cut with an existing camera choice, independently of the key lock.
		rig._third_person_chosen = true
		rig._sync_corridor_chase()
		assert_true(rig.is_third_person(), "Pre-existing chase active before the spawn preview")
	assert_true(await _until(func() -> bool: return _wm.wave_state == Enums.WaveState.COMBAT, 7.0), "Then wave 1 starts by itself")
	await _frames(2)
	assert_true(_run.step == S.WATCH_WAVE1, "And the view goes to it")
	assert_true(not rig.is_third_person_chosen() and not rig.is_third_person(), "Wave preview forces top-down")
	_play(S.VIEW)
	await _frames(2)
	assert_true(not rig.is_third_person_chosen(), "Cannot interrupt the wave preview with T")
	await _close()
	RunLoader.beginner_data().first_wave_countdown = 0.3


func test_drawer_in_chase_view() -> void:
	print("\n[CASE] test_drawer_in_chase_view")
	await _open(false, true)
	var drawer := _pointer().reward_pick as RewardTray
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	drawer._toggle(true)
	await _frames(3)
	_play(S.VIEW)
	await _frames(3)
	assert_true(drawer.opened and rig.is_third_person() and not rig.is_cursor_captured(), "Changing view with skills open leaves the cursor free")
	drawer.tab.pressed.emit()
	await _frames(3)
	assert_true(not drawer.opened and rig.is_third_person() and rig.is_cursor_captured(), "Closing the skills drawer recaptures the cursor")
	drawer.tab.pressed.emit()
	await _frames(3)
	assert_true(drawer.opened and not rig.is_cursor_captured(), "Reopening the drawer in chase view frees the cursor")
	await _close()


func test_frozen_swing() -> void:
	print("\n[CASE] test_frozen_swing")
	await _open()
	await _play_to(S.WAIT_ENEMY)
	_spawn_wave()
	_bring_striker()
	await _until(func() -> bool: return _run.step == S.DASH, 3.0)
	var striker := _run.get_striker()
	assert_true(_run.stage.is_fight_frozen() and striker != null, "The fight freezes as a swing is about to land")
	var hp: int = _hero.health.hp
	var at: Vector3 = striker.global_position
	var windup := striker.attack_windup_timer
	await _until(func() -> bool: return false, 1.0)
	assert_true(_hero.health.hp == hp and striker.global_position == at and striker.attack_windup_timer == windup, "Nothing moves and nothing hits until the dodge")
	assert_true(_pointer()._has_target, "The commander and the swing are lit")
	_send_action(&"dodge")
	await _until(func() -> bool: return _run.step == S.ATTACK, 2.0)
	assert_true(not _run.stage.is_fight_frozen() and _run._dashed, "The dodge key lets it go on with a dodge")
	await _until(func() -> bool: return false, 0.25)
	assert_true(_hero.health.hp == hp, "And the swing misses")
	await _close()


## Early presses cannot consume the dodge needed for the frozen swing.
func test_dodge_before_its_lesson() -> void:
	print("\n[CASE] test_dodge_before_its_lesson")
	await _open()
	assert_true(not _run.allows(&"dodge"), "No dodge in town before the lesson")
	await _play_to(S.WAIT_ENEMY)
	_send_action(&"dodge")
	_press(&"dodge")
	await _frames(4)
	assert_true(not _hero.is_dodging and _hero._dodge_cooldown_timer == 0.0 and not _run.allows(&"dodge"), "Early dodge input is ignored")
	_spawn_wave()
	_bring_striker()
	await _until(func() -> bool: return _run.stage.is_fight_frozen(), 3.0)
	await _frames(5)
	assert_true(_run.step == S.DASH and _run.stage.is_fight_frozen(), "The lesson still stops the swing and waits")
	var pointer := _pointer()
	var guide := get_tree().current_scene.find_child("FirstAction", true, false) as FirstAction
	_opening_press(&"attack")
	await _wait_unpaused(0.4)
	assert_true(_run.stage.is_fight_frozen() and pointer._has_target and not guide.visible and not TimeManager.is_paused, "The melee attack cannot dismiss the dodge spotlight")
	if PhoneInput.enabled:
		var dash: Rect2 = pointer.get_parent().get_node(^"PhoneControls").call(&"dash_rect")
		assert_true(pointer._lit.any(func(shape: Dictionary) -> bool: return shape.box.has_point(pointer.get_global_transform().affine_inverse() * dash.get_center())), "Dodge focus includes the phone button")
	_opening_press(&"dodge")
	await _until(func() -> bool: return _run.step == S.ATTACK, 2.0)
	assert_true(_run.step == S.ATTACK and not _run.stage.is_fight_frozen(), "The dodge lets the fight go on")
	await _close()


func test_cards() -> void:
	print("\n[CASE] test_cards")
	await _open()
	await _play_to(S.CARD_SKILL)
	var rewards := _run.stage.rewards()
	assert_true(rewards.get_current_offer().all(func(card: Dictionary) -> bool: return card.kind == &"ACTIVE"), "Three active skills are offered")
	EventBus.reward_reroll_requested.emit()
	await _frames(2)
	assert_true(_run.step == S.CARD_SKILL and _gold.gold >= 100, "After the reroll a card can still be paid")
	await _play_to(S.CARD_TOWER)
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	var drawer := _pointer().reward_pick as RewardTray
	await _wait_unpaused(1.2)
	if not drawer.opened:
		_click_practice(drawer.tab)
		await _wait_unpaused(0.5)
	for i in 5:
		_play(S.VIEW)
		await _frames(1)
	assert_true(drawer.opened and not rig.is_third_person_chosen() and not rig.is_cursor_captured(), "Repeated T cannot capture the cursor while choosing a tower upgrade")
	var tower: Tower = _run.stage.guided_slots()[0].tower
	assert_true(tower.level == 1, "The arrow tower is at level 1")
	if not PhoneInput.enabled:
		rig._third_person_chosen = true
		rig._sync_corridor_chase()
		await _frames(2)
		assert_true(rig.is_third_person() and not rig.is_cursor_captured(), "A stale chase view still leaves the drawer clickable")
	var index := rewards.get_current_offer().find_custom(func(card: Dictionary) -> bool: return card.id == &"tower_upgrade_arrow")
	_click_practice(drawer.get_cards()[index])
	await _frames(4)
	assert_true(_run.step == S.WATCH_TOWER and not drawer.opened, "Clicking the upgrade closes the tray and starts the shot")
	_play(S.VIEW)
	await _wait_unpaused(BeginnerStage.GLIDE_OUT + 0.1)
	assert_true(not rig.is_third_person() and rig._spot.is_finite() and rig.position.is_equal_approx(rig._spot), "T cannot interrupt the glide to the tower")
	await _play_to(S.CARD_PASSIVE)
	assert_true(tower.level == 2, "The card raised it once the view was on it")
	await _play_to(S.CHARACTER)
	assert_true(_rs.skill_state.passive.has(&"armored"), "The passive skill is held")
	var panel := _pointer().character_panel
	panel.show()
	await _until(func() -> bool: return false, 0.8)
	assert_true(_run.step == S.CHARACTER, "Reading the panel takes a moment")
	panel.hide()
	await _frames(3)
	assert_true(_run.step == S.ENTER_TOWN, "Shut again, the step is done")
	await _close()


func test_wave_one_health() -> void:
	print("\n[CASE] test_wave_one_health")
	await _open()
	await _play_to(S.WATCH_WAVE1)
	assert_true(_hero.health.hp == 30, "The commander starts wave 1 at 30 of 100 HP")
	assert_true(not _run.allows(&"move_up") and not _run.allows(&"attack"), "It stands still while the view is away")
	assert_true(_wm.spawn_queue.size() + _enemies().size() == 15, "Fifteen skeletons come")
	await _play_to(S.ATTACK)
	for i in 50:
		_hero.health.take_damage(DamageInfo.new(25, Enums.DamageType.PHYSICAL))
	assert_true(_hero.health.hp == 20, "Fifty hits leave it at 20")
	await _close()


func test_wave_one_cleared_before_the_dash() -> void:
	print("\n[CASE] test_wave_one_cleared_before_the_dash")
	await _open()
	await _play_to(S.WAIT_ENEMY)
	_spawn_wave()
	_kill_all()
	await _frames(5)
	assert_true(_run.step == S.DASH, "The dash is still asked for")
	await _play_to(S.CARD_SKILL)
	assert_true(_run.step == S.CARD_SKILL, "One dash goes on to the cards")
	await _close()


## Leaves one unit of wave 1 this far from the commander.
func _leave_one(distance: float) -> void:
	_spawn_wave()
	var foes := _enemies()
	foes[0].global_position = _hero.global_position + Vector3(distance, 0.0, 0.0)
	for unit: Enemy in foes.slice(1):
		unit.health.take_damage(DamageInfo.true_damage(999999))


func test_speed() -> void:
	print("\n[CASE] test_speed")
	await _open()
	await _play_to(S.ATTACK)
	TimeManager.set_time_scale(2)
	await _frames(2)
	assert_true(TimeManager.get_time_scale() == 1, "The speed stays at x1 before its lesson")
	_leave_one(20.0)
	await _frames(3)
	assert_true(_run.step == S.SPEED_UP and not _run.stage.is_fight_frozen() and _run.allows(&"attack") and not _run.holds_clicks(), "The rest far away, the speed button is pointed at and the fight goes on")
	assert_true(BeginnerRun.holds_drawer(get_tree()), "The cards stay shut")
	var button := _pointer().speed_buttons.get(&"_cycle") as Button
	button.pressed.emit()
	await _frames(3)
	assert_true(_run.step == S.SPEED_UP and TimeManager.get_time_scale() == 2, "x2 is not enough")
	button.pressed.emit()
	await _frames(3)
	assert_true(_run.step == S.SPEED_WAIT and TimeManager.get_time_scale() == 3 and not _run.stage.is_fight_frozen(), "At x3 the fight goes on")
	_enemies()[0].global_position = _hero.global_position + Vector3(4.5, 0.0, 0.0)
	await _frames(3)
	assert_true(_run.step == S.SPEED_DOWN and _run.stage.is_fight_frozen(), "With an enemy within 5 m it stops again")
	button.pressed.emit()
	await _frames(3)
	assert_true(_run.step == S.ATTACK and TimeManager.get_time_scale() == 1 and not _run.stage.is_fight_frozen(), "Back at x1 the fight goes on")
	_kill_all()
	assert_true(await _play_to(S.CARD_SKILL), "And wave 1 ends as before")
	await _close()


func test_shop() -> void:
	print("\n[CASE] test_shop")
	await _open()
	await _play_to(S.BUY_POTIONS)
	await _frames(5)
	var pointer := _pointer()
	assert_true(_run.guides_to_shop() and pointer._guide_arrow.fill == pointer.guide_color, "Blue route to the potion shop")
	assert_true(not pointer.stall_prompt._arrow._on, "The gold market arrow does not overlap the blue one")
	await _open_practice_stall(TownArea.STALL_SHOP)
	assert_true(not pointer._guide_arrow._on and pointer._buys.size() == 1, "The blue arrow moves to the potion after opening the stall")
	_gold.gold = 0
	await _frames(2)
	var bag: TownSupplies = _hero.town_supplies
	assert_true(_gold.gold == 270, "Two potions and a scroll are paid for, whatever was left")
	assert_true(_run.needs(TownSupplies.POTION) == 2 and _run.needs(TownSupplies.SCROLL) == 0, "Only the two potions are asked for")
	bag.buy(TownSupplies.POTION)
	bag.buy(TownSupplies.POTION)
	await _frames(2)
	assert_true(_run.step == S.BUY_SCROLL and _run.needs(TownSupplies.SCROLL) == 1 and _gold.gold == 150, "Then the scroll, paid for too")
	bag.buy(TownSupplies.SCROLL)
	await _frames(2)
	assert_true(_run.step == S.DRINK and not _run.guides_to_shop(), "The scroll ends the shop guidance")
	await _close()


func test_potions() -> void:
	print("\n[CASE] test_potions")
	await _open()
	await _play_to(S.CARD_SKILL)
	# Wave 1 may bring a level, and with it more max HP.
	var low := func() -> int: return ceili(_hero.health.max_hp * 0.3)
	assert_true(_hero.health.hp <= low.call(), "The cleared wave heals nothing this once")
	await _play_to(S.ENTER_TOWN)
	_hero.health.heal(1000)
	await _play_to(S.DRINK)
	assert_true(_hero.health.hp == low.call(), "Whatever healed the commander is gone before the potions")
	assert_true(_pointer()._buys.size() == 1, "The blue arrow points to the first potion")
	_hero.town_supplies.use_potion()
	await _frames(2)
	assert_true(_pointer()._buys.size() == 1, "The arrow stays for the second potion")
	assert_true(_run.step == S.DRINK and _hero.health.hp < _hero.health.max_hp, "One potion is not the end of it")
	_hero.town_supplies.use_potion()
	assert_true(_hero.health.hp == _hero.health.max_hp, "Two potions fill it")
	await _frames(3)
	assert_true(_run.step == S.WATCH_SIEGE, "Then the siege comes")
	await _close()
	await _open()
	await _play_to(S.DRINK)
	_hero.town_supplies.use_potion()
	_hero.health.heal(1000)
	await _frames(3)
	assert_true(_run.step != S.DRINK, "Full HP after the first potion does not block the step")
	await _close()


func test_scroll_is_held() -> void:
	print("\n[CASE] test_scroll_is_held")
	await _open()
	var held := true
	await _play_to(S.DRINK)
	while _run.step != S.READ_SCROLL:
		held = held and not _run.allows(&"use_scroll")
		if not await _play_to(S.next(_run.step)):
			break
	assert_true(held and _run.step == S.READ_SCROLL, "The scroll cannot be read before its lesson")
	assert_true(_run.allows(&"use_scroll") and _hero.town_supplies.scrolls == 1, "Then it can, and it is still there")
	await _close()


func test_siege(siege_time: float) -> void:
	print("\n[CASE] test_siege")
	_open_length(siege_time)
	await _open()
	await _play_to(S.WATCH_SIEGE)
	var wall := _run.stage.fortress()
	var before := wall.get_hp()
	var started := TimeManager.pausable_real_time
	var gold_before := _gold.gold
	assert_true(_run.stage.living_siege().size() == 5, "Five skeletons come")
	await _until(func() -> bool: return _run.step != S.WATCH_SIEGE)
	var took := TimeManager.pausable_real_time - started
	assert_true(before > wall.get_hp() and wall.get_hp() == roundi(wall.get_max_hp() * 0.1), "The Fortress falls to 10% of its HP")
	assert_true(took >= 3.0 and took < 6.0, "In about 3 seconds (%.1f with the views)" % took)
	var left := wall.get_hp()
	await _play_to(S.TAUNT)
	await _until(func() -> bool: return false, 3.0)
	assert_true(wall.get_hp() == left, "Then it loses nothing more")
	assert_true(_run.stage.living_siege().all(func(unit: Enemy) -> bool: return unit.current_state == Enums.EnemyState.ATTACK), "They stand at the wall and swing at it")
	assert_true(_run.stage.living_siege().size() == 5, "No tower takes one down")
	for unit in _run.stage.living_siege():
		unit.take_damage(DamageInfo.new(9999, Enums.DamageType.PHYSICAL, _hero))
	assert_true(_run.stage.living_siege().size() == 5, "None dies before the taunt and the skill are learned")
	assert_true(_run.stage.living_siege().all(func(unit: Enemy) -> bool: return unit.current_target == wall), "They keep to the Fortress")
	await _play_to(S.REPAIR)
	assert_true(not _run.stage.marks._outlined.is_empty(), "The gate model is highlighted for repair")
	assert_true(_gold.gold == gold_before and _wm.waves_cleared == 1, "They pay nothing and are no wave")
	await _play_to(S.COUNTDOWN2)
	await _wait_unpaused(1.2)
	var prep_time := _wm.wave_timer
	_wm._tick_clock(15.0)
	assert_true(_wm.wave_timer == prep_time and _run.step == S.COUNTDOWN2 and _pointer()._has_target, "Wave two waits for the highlighted button after repairing")
	assert_true(wall.get_hp() == roundi(wall.get_max_hp() * 0.3), "The emergency repair brings it to 30%")
	await _close()
	_open_length(0.2)


func _open_length(seconds: float) -> void:
	RunLoader.beginner_data().siege_time = seconds


func test_sword_before_the_taunt() -> void:
	print("\n[CASE] test_sword_before_the_taunt")
	await _open()
	await _play_to(S.TAUNT)
	var siege := _run.stage.living_siege()
	_hero.global_position = siege[0].global_position + Vector3(2.0, 0.0, 0.0)
	assert_true(_run.allows(&"attack"), "The sword may be used")
	var hp := siege[0].health.hp
	siege[0].take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL, _hero))
	assert_true(siege[0].health.hp == hp - 1, "A cut takes 1 HP")
	for unit in siege:
		for i in 3:
			unit.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL, _hero))
	await _frames(3)
	assert_true(siege.filter(func(unit: Enemy) -> bool: return unit.current_target == _hero).size() == 2, "Two of the five turn on the commander")
	assert_true(siege.filter(func(unit: Enemy) -> bool: return unit.current_target == _run.stage.fortress()).size() == 3, "The others go on at the Fortress")
	assert_true(_run.step == S.TAUNT, "The taunt is still asked for")
	var before: int = _hero.health.hp
	assert_true(await _until(func() -> bool: return _hero.health.hp < before, 8.0) and _hero.health.hp == before - 1, "They hit for 1 HP")
	_hero.health.hp = 22
	for i in 5:
		_hero.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL, siege[0]))
	assert_true(_hero.health.hp == _hero.health.min_hp and _hero.health.hp == ceili(_hero.health.max_hp * 0.2) or _hero.health.hp >= 20, "Never under a fifth")
	await _play_to(S.CAST)
	var target: Enemy = _run.stage.living_siege()[0]
	hp = target.health.hp
	target.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL, _hero))
	assert_true(_run.step == S.CAST and not _run.allows(&"attack") and target.health.hp == hp - 1, "Sword input is locked while waiting for a skill")
	target.take_damage(DamageInfo.skill_hit(150.0, 1.0, Enums.DamageType.PHYSICAL, _hero, Vector3.FORWARD))
	assert_true(target.health.hp < hp - 2, "The skill hits in full")
	assert_true(await _play_to(S.COUNTDOWN2) and _hero.health.max_hit == 0, "The lesson goes on to the end")
	await _close()


func test_cast_freeze() -> void:
	print("\n[CASE] test_cast_freeze")
	await _open()
	await _play_to(S.TAUNT)
	_play(S.TAUNT)
	await _until(func() -> bool: return _run.stage.is_siege_taunted())
	var zone: BattleCryZone = _hero._battle_cry_zone
	await _frames(2)
	assert_true(not _pointer().visible and _pointer()._strength == 0.0, "Battlecry releases the highlight as soon as it pulls")
	await _wait_unpaused(1.6)
	assert_true(zone.is_taunting() and _run.step == S.TAUNT, "No skill prompt while the circle is pulling enemies")
	await _until(func() -> bool: return _run.step == S.CAST)
	assert_true(is_instance_valid(zone) and not zone.is_taunting() and not zone.visible and zone.elapsed < zone.zone_time + 0.1, "Prompt at the end of the two-second circle, without a frozen ring")
	await _frames(5)
	var unit := _run.stage.living_siege()[0]
	var at := unit.global_position
	var hero_at: Vector3 = _hero.global_position
	var cry := _pointer().get_parent().get_node(^"BattleCryCell")
	var cd_text: String = cry.get_node(^"%CooldownLabel").text
	_press(&"skill_3")
	await _wait_unpaused(2.5)
	assert_true(not cd_text.is_empty() and cd_text == cry.get_node(^"%CooldownLabel").text and cd_text == SkillRound.format_seconds(_hero._battle_cry_cd_timer), "Battlecry display stays on the frozen cooldown")
	assert_true(_run.step == S.CAST and _run.stage.is_fight_frozen() and unit.global_position == at and _hero.global_position == hero_at, "Empty slot leaves the fight frozen after closing the prompt")
	assert_true(not RunLoader.practice_lock(&"combat").is_empty(), "An empty skill slot cannot unlock combat")
	var marker := get_tree().get_first_node_in_group(&"skill_aim_marker") as SkillAimMarker
	assert_true(_pointer()._shader.get_shader_parameter(&"highlight_only") == true, "The slot outline leaves the targeting area bright")
	if PhoneInput.enabled:
		var controls := get_tree().current_scene.find_child("PhoneControls", true, false)
		var cell := (controls.get(&"_skills") as Control).get_child(0) as Control
		var point := cell.get_global_transform_with_canvas() * (cell.size * 0.5)
		_touch(true, point)
		await _frames(3)
		assert_true(controls.get(&"_aim_slot") == 0 and marker.visible and _run.stage.is_fight_frozen(), "Touch can preview the skill before release")
		_touch(false, point)
	else:
		var key := InputEventAction.new()
		key.action = &"skill_1"
		key.pressed = true
		Input.parse_input_event(key)
		await _frames(4)
		assert_true(marker.visible and _run.stage.is_fight_frozen(), "Holding a skill previews the target while the fight remains frozen")
		key.pressed = false
		Input.parse_input_event(key)
	await _frames(5)
	assert_true(not marker.visible and _pointer()._shader.get_shader_parameter(&"highlight_only") == false, "Release restores the next step's normal focus")
	assert_true(_run._cast and _run.step != S.CAST and not _run.stage.is_fight_frozen(), "A valid skill resumes combat")
	assert_true(RunLoader.practice_lock(&"combat").is_empty() and not RunLoader.beginner_done(), "Skill use unlocks combat without finishing the opening")
	assert_true(await _play_to(S.REPAIR), "The siege can still be finished")
	await _close()


## Units can go without being killed (stuck, out of the map): the lessons about them go with them.
func test_siege_gone_early() -> void:
	print("\n[CASE] test_siege_gone_early")
	for at: StringName in [S.TAUNT, S.CAST]:
		await _open()
		await _play_to(at)
		for unit in _run.stage.living_siege():
			unit.free()
		# A guard of its own: the frame itself must come to an end.
		assert_true(_run._next_step() != S.TAUNT, "%s: without the siege the steps do not turn in a circle" % at)
		if _run._next_step() != S.TAUNT:
			await _wait_unpaused(2.2)
			assert_true(_run.step == S.REPAIR, "%s: the repair is next" % at)
		await _close()


func test_clock_stands_still() -> void:
	print("\n[CASE] test_clock_stands_still")
	await _open()
	var moved: Array[StringName] = []
	while _run.step != S.COUNTDOWN:
		var wave := _wm.current_wave
		var cleared := _wm.waves_cleared
		_wm._tick_clock(300.0)
		EventBus.next_wave_requested.emit()
		if _wm.current_wave != wave or _wm.waves_cleared != cleared:
			moved.append(_run.step)
		if not await _play_to(S.next(_run.step)):
			break
	await _play_to(S.CARD_SKILL)
	while S.is_before(_run.step, S.REPAIR):
		_wm._tick_clock(300.0)
		EventBus.next_wave_requested.emit()
		if _wm.current_wave != 1:
			moved.append(_run.step)
		if not await _play_to(S.next(_run.step)):
			break
	assert_true(moved.is_empty() and _run.step == S.REPAIR, "No lesson before wave 2 can be overtaken by a wave %s" % [moved])
	await _close()


func test_real_run_is_left_alone() -> void:
	print("\n[CASE] test_real_run_is_left_alone")
	await _open(false)
	assert_true(not _rs.is_beginner and not _run.is_active(), "An account past it gets no guide")
	assert_true(not _hero.town_state.in_town and not _wm.clock_held and _wm.guided_last_wave == 0, "The run opens as it always did")
	assert_true(_wm.wave_script == load("res://data/waves/wave_script.tres"), "With the real waves")
	await _close()


#region Waves 2 to 5
## Ends the wave that runs and goes to the fight of `wave`.
func _fight_to(wave: int) -> void:
	await _play_to(S.FREE)
	while _wm.current_wave < wave or _wm.wave_state == Enums.WaveState.PREP:
		if _wm.wave_state == Enums.WaveState.PREP or _wm.current_wave < wave and _enemies().is_empty():
			_wm._tick_clock(_wm.wave_timer)
		_spawn_wave()
		if _wm.current_wave >= wave:
			return
		_kill_all()
		await _frames(4)


func _boss() -> BossEnemy:
	return _wm._boss_instance as BossEnemy


func _start_boss_fight() -> void:
	await _fight_to(5)
	await _until(func() -> bool: return _wm.wave_state == Enums.WaveState.BOSS_COMBAT, 20.0)
	for unit: Enemy in _enemies():
		if not unit.is_boss():
			unit.health.take_damage(DamageInfo.true_damage(999999))
	_boss().spawn_grace = false
	_boss().is_in_spawn_zone = false


func _check_weapon_lesson(how: String) -> void:
	await _until(func() -> bool: return _run.step == S.WHEEL_SWAP, 8.0)
	var id: StringName = _rs.boss_weapon_by_wave.get(5, &"")
	assert_true(_run.step == S.WHEEL_SWAP and id != &"" and _rs.equipped_weapon == RunState.BASE_WEAPON, "%s: the boss leaves a weapon, and it stays in the pack" % how)
	assert_true(_rs.get_durability(id) == 20 and _rs.get_max_durability(id) == 40, "%s: it comes at 20 of 40" % how)
	assert_true(RunLoader.beginner_done(), "%s: the account is done before the weapon is mended" % how)
	_wm._tick_clock(300.0)
	assert_true(_wm.current_wave == 5, "%s: wave 6 waits for the smithy" % how)
	var swap := _hero.get_node(^"WeaponSwap") as WeaponSwap
	swap.press()
	swap.release()
	assert_true(_rs.equipped_weapon == RunState.BASE_WEAPON, "%s: a tap does nothing while the wheel is taught" % how)
	await _play_to(S.TAP_SWAP)
	assert_true(_rs.equipped_weapon == RunState.BASE_WEAPON and _rs.weapon_swap_cd == 0.0, "%s: the base sword is back for the second way" % how)
	swap.press()
	swap.release()
	assert_true(_rs.equipped_weapon == id, "%s: a tap changes the weapon" % how)
	await _play_to(S.LOOT_TOWN)
	assert_true(_rs.equipped_weapon == id, "%s: and this time it stays in hand" % how)
	await _play_to(S.SMITHY)
	var smithy := _pointer().smithy_panel as TownStallPanel
	var hint := get_tree().current_scene.find_child("BeginnerHint", true, false) as Control
	# The window shuts by itself away from the smithy.
	_hero.global_position = TownArea.find(get_tree()).smithy_point.global_position
	await _frames(3)
	EventBus.town_stall_requested.emit(TownArea.STALL_SMITHY)
	await _frames(20)
	assert_true(smithy.visible and smithy.window_rect().position.x >= hint.get_global_rect().end.x, "%s: the smithy's window leaves the hint card clear" % how)
	smithy.hide()
	_rs.spend_mithril(_rs.mithril)
	await _frames(2)
	assert_true(_rs.mithril >= _rs.repair_full_cost(id), "%s: there is Mithril enough to mend it" % how)
	while _rs.get_durability(id) < 40 and _rs.repair_weapon(id):
		pass
	await _frames(2)
	assert_true(_run.step == S.CALL_WAVE and is_equal_approx(snappedf(_wm.wave_timer, 1.0), 45.0), "%s: mended, 45 free seconds are left" % how)
	await _wait_unpaused(1.0)
	assert_true(_pointer()._buys.size() == 1 and (_pointer().start_button as Button).visible and not _run.holds_clicks(), "%s: an arrow points at the button that calls the next wave" % how)
	assert_true(await _until(func() -> bool: return not _run.is_active(), 4.0) and _wm.current_wave == 5 and _wm.wave_timer > 40.0, "%s: for three seconds, pressed or not" % how)


func test_wave_two() -> void:
	print("\n[CASE] test_wave_two")
	await _open(true, false, null, true)
	var guide := get_tree().current_scene.find_child("FirstAction", true, false) as FirstAction
	await _play_to(S.WATCH_WAVE2)
	_play(S.VIEW)
	assert_true(not get_tree().get_first_node_in_group(&"camera_rig").is_third_person_chosen(), "T cannot interrupt the wave 2 preview")
	assert_true(_wm.generate_wave_composition(2).size() == roundi(8.0 * _wm.get_count_mult(2)), "Wave 2 has the units of a real run")
	_spawn_wave()
	var walked: Vector3 = _enemies()[0].global_position
	_hero.global_position += Vector3(6.0, 0.0, 4.0)
	await _until(func() -> bool: return _run.step == S.WALK_TO_GATE, 5.0)
	var foes := _enemies().map(func(unit: Node3D) -> Vector3: return unit.global_position)
	assert_true(_enemies()[0].global_position.distance_to(walked) > 0.5, "The enemies walk while the view is on them")
	assert_true(await _until(func() -> bool: return _run.step == S.READ_SCROLL, 8.0), "Then the commander walks to the gate by itself")
	var gate := TownArea.find(get_tree()).outside_gate.global_position
	assert_true(Vector2(_hero.global_position.x - gate.x, _hero.global_position.z - gate.z).length() < 3.0, "It stands before the gate")
	_gate()
	await _frames(3)
	assert_true(not _hero.town_state.in_town, "The gate is shut while enemies are out")
	_hero.global_position += Vector3(30.0, 0.0, 0.0)
	await _until(func() -> bool: return false, 0.2)
	assert_true((_hero.global_position - gate).x <= 12.1 and _run.allows(&"move_up"), "It walks freely, but no further than 12 m from the gate")
	var hp_before := _run.stage.fortress().get_hp()
	assert_true(await _play_to(S.FULL_REPAIR) and _hero.town_state.in_town, "The scroll brings the commander back in")
	assert_true(S.WALL_DAMAGE not in _steps and _run.stage.fortress().get_hp() == hp_before, "No extra siege or damage after returning")
	assert_true(_gold.gold >= 800, "800 gold are handed over")
	await _wait_unpaused(1.2)
	await _open_practice_stall(TownArea.STALL_SHOP)
	var shop := _pointer().shop_panel as TownStallPanel
	shop.get_button(TownSupplies.FULL_REPAIR, &"Buy").pressed.emit()
	await _wait_unpaused(1.2)
	assert_true(shop.visible and _run.step == S.FULL_HP and _run.stage.fortress().is_full(), "The real shop stays open after restoring the wall")
	assert_true(not _pointer().visible and not _run.holds_clicks() and _run.allows(&"interact"), "Shop remains usable without an HP overlay")
	shop.get_node(^"%Close").pressed.emit()
	await _wait_unpaused(0.6)
	assert_true(not shop.visible and not _pointer()._has_target, "No instant highlight after closing the shop")
	await _wait_unpaused(0.6)
	assert_true(_pointer()._has_target and _run.step == S.FULL_HP, "Delayed HP focus after closing the shop")
	assert_true(await _play_to(S.LEAVE_AGAIN) and _run.stage.fortress().is_full(), "The full repair fills the Fortress")
	assert_true(_hero.town_supplies.block_reason(TownSupplies.FULL_REPAIR) == TownSupplies.BLOCK_USED, "It works once a wave")
	assert_true(_enemies().map(func(unit: Node3D) -> Vector3: return unit.global_position) == foes, "Nothing outside has moved meanwhile")
	var timer := _wm.wave_timer
	assert_true(await _play_to(S.FREE) and not _hero.town_state.in_town, "And the commander gets out again")
	await _until(func() -> bool: return false, 0.5)
	assert_true(not _wm.clock_held and _wm.wave_timer < timer and _enemies()[0].global_position != foes[0], "The wave and its clock go on")
	await _check_wave_three_view(guide)
	await _close()


func _check_wave_three_view(guide: FirstAction) -> void:
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	_view_key(true)
	assert_true(not rig.is_third_person_chosen() and not guide._seen.has(S.VIEW), "Camera stays locked through the rest of wave 2")
	await _fight_to(3)
	await _frames(5)
	assert_true(guide.visible != PhoneInput.enabled and guide._seen.has(S.VIEW) != PhoneInput.enabled and _run.step == S.FREE, "Wave 3 offers the optional desktop camera tip")
	_play(S.VIEW)
	assert_true(not rig.is_third_person_chosen(), "No toggle underneath the camera prompt")
	_view_key(true)
	guide.close()
	_view_key(true, true)
	_view_key(false)
	assert_true(not rig.is_third_person_chosen(), "A held key cannot leak into wave 3")
	var drawer := _pointer().reward_pick as RewardTray
	if not drawer.opened:
		_click_practice(drawer.tab)
	await _wait_unpaused(0.5)
	_play(S.VIEW)
	await _frames(6)
	assert_true(drawer.opened and not rig.is_cursor_captured() and rig.is_third_person() != PhoneInput.enabled, "Switching with the tray open leaves its controls available")
	# A later upgrade is a regular purchase. It must not play the guided shot again.
	var tower := _run._slots[0].tower
	var level := tower.level
	_gold.add(1500, true, false)
	_offer([&"tower_upgrade_arrow", &"firebomb", &"sword_wave"])
	await _frames(4)
	_click_practice(drawer.get_cards()[0])
	await _wait_unpaused(0.6)
	assert_true(tower.level == level + 1 and _run.step == S.FREE and not rig._spot.is_finite(), "Wave 3 upgrade works without another forced camera shot")
	_click_practice(drawer.tab)
	await _frames(5)
	assert_true(not drawer.opened and rig.is_cursor_captured() != PhoneInput.enabled, "Closing the tray restores desktop mouse look")
	_play(S.VIEW_BACK)
	await _frames(3)
	assert_true(not rig.is_third_person() and not rig.is_cursor_captured(), "Returning overhead frees the mouse")
	for i in 5:
		_play(S.VIEW)
		await _frames(1)
	await _wait_unpaused(5.2)
	var hint := get_tree().current_scene.find_child("BeginnerHint", true, false) as BeginnerHint
	assert_true(not hint.visible and not guide.visible and rig.is_third_person() != PhoneInput.enabled, "Repeating T keeps the last choice without replaying the tip")


func test_wave_two_cleared_early() -> void:
	print("\n[CASE] test_wave_two_cleared_early")
	for at: StringName in S.WAVE2:
		await _open()
		await _play_to(at)
		_spawn_wave()
		_kill_all()
		await _frames(5)
		assert_true(_run.step == S.FREE, "%s: the cleared wave ends its lessons" % at)
		assert_true(not _wm.clock_held and _wm.wave_timer > 0.0, "%s: the clock to wave 3 runs" % at)
		if _hero.town_state.in_town:
			_gate()
			assert_true(not _hero.town_state.in_town, "%s: the way out is open" % at)
		await _close()


func test_boss_in_the_hazard_room() -> void:
	print("\n[CASE] test_boss_in_the_hazard_room")
	await _open()
	await _start_boss_fight()
	var trial := _wm.hazard_trial
	_hero.global_position = _boss().global_position + Vector3(GameConfig.hazard_trigger_range - 1.0, 0.0, 0.0)
	assert_true(await _until(func() -> bool: return trial.is_active(), 5.0) and trial.hits_on_boss == 0, "Coming near the boss is enough to fall into the room")
	await _until(func() -> bool: return trial.get_room_boss() != null and not trial.is_in_intro(), 8.0)
	trial.get_room_boss()._on_died()
	await _until(func() -> bool: return not trial.is_active(), 8.0)
	await _check_weapon_lesson("Hazard room")
	await _close()


func test_boss_killed_on_the_map() -> void:
	print("\n[CASE] test_boss_killed_on_the_map")
	await _open()
	await _start_boss_fight()
	_boss()._on_died()
	await _check_weapon_lesson("Map")
	await _close()


func test_boss_armor_card() -> void:
	print("\n[CASE] test_boss_armor_card")
	_shows_armor = true
	await _open()
	await _start_boss_fight()
	var card := get_tree().current_scene.find_child("BossArmorIntro", true, false) as BossArmorIntro
	await _until(func() -> bool: return false, 2.6)
	assert_true(not card.visible, "The wave 5 boss has no armour: nothing to explain yet")
	await _close()
	var bare := GameConfig.armorless_boss_waves
	GameConfig.armorless_boss_waves = []
	await _open()
	_shows_armor = false
	await _start_boss_fight()
	GameConfig.armorless_boss_waves = bare
	card = get_tree().current_scene.find_child("BossArmorIntro", true, false) as BossArmorIntro
	await _wait_unpaused(1.5)
	assert_true(not card.visible, "The fight goes on for two seconds first")
	assert_true(await _until(func() -> bool: return card.visible, 4.0) and TimeManager.is_paused, "Then the card stops the fight")
	assert_true(card._countdown.visible, "The armour explanation also shows the four-second timer")
	var resisted: Enums.DamageType = (_boss().data as BossData).resisted_types[0]
	assert_true(card._sign.damage_type == resisted and card._full_sign.damage_type != resisted, "It names what this boss resists")
	var actives := _active_ids(99).size()
	assert_true(card._resisted_skills.get_child_count() > 0 and card._full_skills.get_child_count() > 0 \
			and card._resisted_skills.get_child_count() + card._full_skills.get_child_count() == actives, "With every active skill under its type")
	card.close()
	assert_true(not TimeManager.is_paused and SaveManager.has_seen_guide_page(BossArmorIntro.SEEN_KEY), "Closed, the fight goes on, and it comes once per account")
	await _close()


func test_lost_on_wave_three() -> void:
	print("\n[CASE] test_lost_on_wave_three")
	await _open()
	await _fight_to(3)
	var summary := _rs.build_summary(&"FORTRESS_DESTROYED", _rs.get_run_result())
	SaveManager.record_run_end(summary)
	assert_true(RunLoader.beginner_done() and not RunLoader.build_player_config().beginner, "Losing after the final exit does not restart the opening")
	assert_true(int(SaveManager.get_section(SaveManager.PROFILE)["best_by_start"]["1"]) == 2, "The two cleared waves are a record")
	await _close()


func test_camera_after_town() -> void:
	print("\n[CASE] test_camera_after_town")
	await _open()
	await _play_to(S.FREE)
	_run.stage.put_in_town()
	await _fight_to(3)
	await _frames(6)
	var guide := get_tree().current_scene.find_child("FirstAction", true, false) as FirstAction
	assert_true(_hero.town_state.in_town and not guide._seen.has(S.VIEW), "No T prompt inside town where changing view is unavailable")
	_kill_all()
	await _until(func() -> bool: return _wm.wave_state == Enums.WaveState.PREP)
	_gate()
	await _frames(6)
	_play(S.VIEW)
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	assert_true(_wm.current_wave == 3 and guide._seen.has(S.VIEW) and rig.is_third_person(), "Leaving town after the third wave still offers and enables chase")
	await _close()


## Units, numbers and clock of wave 6, to hold against a normal run of the same seed.
func _wave_six() -> Array:
	return [_wm.generate_wave_composition(6, 4242).map(func(unit: Dictionary) -> Array: return [unit.id, unit.delay]),
			_wm.get_wave_mults(6), _wm.boss_hp_scale(10), _wm._clock, _wm.wave_timer, _wm.uses_wave_cycle()]


func test_wave_six_is_real() -> void:
	print("\n[CASE] test_wave_six_is_real")
	await _open()
	_run._stop()
	_wm.set_physics_process(false)
	_wm.waves_cleared = 5
	_wm.current_wave = 6
	_wm.start_combat()
	var guided := _wave_six()
	await _close()
	await _open(false)
	_wm.set_physics_process(false)
	_wm.waves_cleared = 5
	_wm.current_wave = 6
	_wm.start_combat()
	assert_true(guided == _wave_six(), "Wave 6 of the beginner run is wave 6 of any run")
	await _close()
#endregion


#region Lessons in the fight
## The drawer shows these cards at prices the gold covers.
func _offer(ids: Array[StringName]) -> void:
	var rewards := _run.stage.rewards()
	rewards._offer.clear()
	for id in ids:
		rewards._offer.append(RewardOfferGenerator.make_card(rewards.state, rewards.find_card_data(id), 0, rewards.config))
	EventBus.reward_offered.emit(rewards._offer, 0)


func _active_ids(count: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	for data in _run.stage.rewards().get_catalog():
		if data.kind == SkillData.Kind.ACTIVE and ids.size() < count:
			ids.append(data.id)
	return ids


func _fill_slots(ids: Array[StringName]) -> void:
	for i in 3:
		_run.stage.rewards().grant(_run.stage.rewards().find_card_data(ids[i]), i)


func test_low_hp_reminder() -> void:
	print("\n[CASE] test_low_hp_reminder")
	var told: Array[StringName] = []
	var listen := func(_tier: int, key: StringName, params: Dictionary) -> void:
		if key == &"alert.low_hp":
			told.append(params["sub_key"])
	EventBus.alert_requested.connect(listen)
	await _open()
	await _play_to(S.ATTACK)
	_hero.health.take_damage(50)
	for i in 10:
		_hero.health.take_damage(50)
	assert_true(told.is_empty(), "Silent in wave 1, where the guide leads")
	await _close()
	await _open(false)
	_wm.start_combat()
	_hero.town_supplies.potions = 1
	_hero.health.take_damage(DamageInfo.true_damage(80))
	assert_true(told == [&"alert.low_hp_drink"], "Coming down to low HP reminds of the potion")
	_hero.health.heal(80)
	_hero.health.take_damage(DamageInfo.true_damage(80))
	assert_true(told.size() == 1, "Once a wave")
	_hero.health.heal(80)
	EventBus.wave_started.emit(2, false)
	_hero.town_supplies.potions = 0
	_hero.health.take_damage(DamageInfo.true_damage(80))
	assert_true(told.size() == 2 and told[1] == &"alert.low_hp_empty", "Again in the next one; with none left it says where to buy")
	EventBus.alert_requested.disconnect(listen)
	await _close()


func test_card_rises() -> void:
	print("\n[CASE] test_card_rises")
	await _open()
	await _play_to(S.CARD_RISE)
	var tray := _pointer().reward_pick as RewardTray
	assert_true(not tray.opened and BeginnerRun.holds_drawer(get_tree()), "The first hand spins before the drawer can open")
	assert_true(tray.reduced_motion or tray.risen_rects().size() == 3, "All three real offers rise")
	assert_true(_pointer()._has_target, "The spinning cards are highlighted")
	await _play_to(S.CARD_SKILL)
	assert_true(not BeginnerRun.holds_drawer(get_tree()), "The drawer unlocks after the spin")
	await _play_to(S.FREE)
	_spawn_wave()
	_gold.add(5000, true, false)
	await _frames(5)
	assert_true(_steps.count(S.CARD_RISE) == 1 and _run.step == S.FREE, "New gold never pauses combat for the same lesson")
	await _close()


## The fourth active card still triggers the lesson, with a direct slot choice.
func _check_fourth_skill(how: String) -> void:
	var ids := _active_ids(6)
	_fill_slots(ids)
	_gold.add(5000, true, false)
	_offer([ids[3], ids[4], ids[5]])
	await _frames(3)
	var tray := _pointer().reward_pick as RewardTray
	var before := _run.step
	var gold := _gold.gold
	tray._open_swap(0)
	assert_true(_run.step == S.SWAP_PICK and _run.stage.is_fight_frozen(), "%s: the fourth skill stops the fight" % how)
	await _frames(2)
	var guide := get_tree().current_scene.find_child("FirstAction", true, false) as FirstAction
	assert_true(guide.get_node(^"%Title").text == tr("practice.swap.title") and _gold.gold == gold, "The practice instructions appear before spending gold")
	assert_true(not (tray.get_swap_choices()[1] as Button).disabled, "%s: choose a replacement directly" % how)
	tray._on_swap_slot(1)
	await _frames(2)
	assert_true(_run.stage.rewards().state.active[1] == ids[3] and _run.step == before and not _run.stage.is_fight_frozen(), "%s: the new skill takes its place and the fight goes on" % how)
	_offer([ids[4], ids[5], ids[1]])
	await _until(func() -> bool: return tray._picking < 0)
	tray._open_swap(0)
	assert_true(_run.step == before, "%s: the next time is a normal one" % how)
	tray._close_swap()


func test_fourth_skill() -> void:
	print("\n[CASE] test_fourth_skill")
	await _open()
	await _play_to(S.FREE)
	await _frames(3)
	await _check_fourth_skill("Wave 2")
	await _close()


func test_lessons_left_for_a_later_run() -> void:
	print("\n[CASE] test_lessons_left_for_a_later_run")
	await _open(false)
	assert_true(not _run.is_active() and not BeginnerRun.holds_drawer(get_tree()), "A later run opens without a guide")
	await _check_fourth_skill("Later run")
	assert_true(not _rs.equips_boss_drop, "The first boss weapon will stay in the pack")
	_rs.grant_weapon(&"frost")
	await _frames(3)
	assert_true(_run.step == S.WHEEL_SWAP and _rs.get_durability(&"frost") == 20 and _wm.clock_held, "It opens its lesson before the next wave")
	assert_true(await _play_to(S.SMITHY), "Which goes on to the smithy")
	_run.stage.ensure_mithril(50)
	while _rs.get_durability(&"frost") < 40 and _rs.repair_weapon(&"frost"):
		pass
	await _frames(3)
	assert_true(await _until(func() -> bool: return not _run.is_active(), 5.0) and not _wm.clock_held and _rs.equips_boss_drop, "Mended, the run is a normal one again")
	_gate()
	_wm.start_combat()
	_fall()
	assert_true(await _until(func() -> bool: return _run.overlay == S.REVIVE_PICK, 6.0), "The first fall of the account is explained")
	EventBus.revive_buff_pick_requested.emit(CommanderRevive.BUFF_NORMAL)
	await _until(func() -> bool: return not _hero.revive_state.counting, 6.0)
	await _close()


#endregion


#region The first fall
func _fall() -> void:
	_hero.take_damage(DamageInfo.true_damage(999999))


func _check_first_fall(how: String) -> void:
	var revive: CommanderRevive = _hero.revive_state
	assert_true(await _until(func() -> bool: return _run.overlay == S.REVIVE_PICK, 6.0), "%s: the buffs are explained" % how)
	# The notice can pause the tree between the guide and the revive component's ticks.
	# Measure from the first live tick, comparing the two clocks over the same frames.
	var initial := revive.countdown_left
	await _until(func() -> bool: return revive.countdown_left < initial)
	var left := revive.countdown_left
	var started := TimeManager.pausable_real_time
	await _wait_unpaused(0.5)
	var elapsed := TimeManager.pausable_real_time - started
	assert_true(initial > 5.5 and revive.counting and elapsed >= 0.49 and is_equal_approx(left - revive.countdown_left, elapsed), "%s: six seconds to pick, counted in real time" % how)
	assert_true(is_equal_approx(Engine.time_scale, 0.5), "%s: over a fight at half speed" % how)
	EventBus.revive_buff_pick_requested.emit(CommanderRevive.BUFF_NORMAL)
	assert_true(await _until(func() -> bool: return not revive.counting, 6.0), "%s: it ends with the picked buff" % how)
	assert_true(is_equal_approx(Engine.time_scale, 1.0), "%s: which then goes on as before" % how)
	assert_true(_run.overlay == S.REVIVE_BUFF and revive.buff == CommanderRevive.BUFF_NORMAL, "%s: back up, the buff is explained" % how)


func test_first_fall() -> void:
	print("\n[CASE] test_first_fall")
	await _open()
	await _fight_to(3)
	_fall()
	await _check_first_fall("Wave 3")
	assert_true(_run.step == S.FREE, "The run goes on where it was")
	_kill_all()
	await _frames(4)
	_gate()
	await _frames(2)
	assert_true(_run.overlay == S.OFF, "Walking out starts the buff and ends the lesson")
	_fall()
	await _until(func() -> bool: return _hero.revive_state.countdown_left < 1.0, 8.0)
	assert_true(_run.overlay == S.OFF, "The second fall is a normal one")
	await _close()


func test_first_fall_in_the_hazard_room() -> void:
	print("\n[CASE] test_first_fall_in_the_hazard_room")
	await _open()
	await _start_boss_fight()
	var trial := _wm.hazard_trial
	_hero.global_position = _boss().global_position + Vector3(GameConfig.hazard_trigger_range - 1.0, 0.0, 0.0)
	await _until(func() -> bool: return trial.is_active() and not trial.is_in_intro(), 10.0)
	_fall()
	await _check_first_fall("Hazard room")
	assert_true(_boss() != null and not _boss().is_dead, "The boss is still there")
	_boss()._on_died()
	await _check_weapon_lesson("After the fall")
	await _close()
#endregion


#region One at a time
func test_one_lesson_at_a_time() -> void:
	print("\n[CASE] test_one_lesson_at_a_time")
	await _open()
	await _play_to(S.FREE)
	_spawn_wave()
	var ids := _active_ids(6)
	_fill_slots(ids)
	_gold.add(5000, true, false)
	_offer([ids[3], ids[4], ids[5]])
	await _frames(3)
	(_pointer().reward_pick as RewardTray)._open_swap(0)
	await _frames(3)
	_fall()
	await _frames(3)
	assert_true(_hero.health.hp > 0 and _run.step == S.SWAP_PICK, "Nothing hurts the commander while the fight stands still")
	_hero.health.invulnerable = false
	_fall()
	await _frames(3)
	assert_true(_hero.is_dead and _run.step == S.FREE and not _run.stage.is_fight_frozen(), "Should it fall all the same, the lesson about the cards goes")
	assert_true(await _until(func() -> bool: return _run.overlay == S.REVIVE_PICK, 6.0) and _run.step == S.FREE, "Only then the buffs are explained, alone")
	assert_true(await _until(func() -> bool: return not _hero.is_dead, 8.0) and _hero.town_state.in_town, "The commander comes back inside")
	_gold.add(5000, true, false)
	var alone := true
	for i in 30:
		await _frames(1)
		alone = alone and (_run.overlay == S.OFF or _run.step == S.FREE)
	assert_true(alone and _run.overlay == S.REVIVE_BUFF and _run.step == S.FREE, "No other lesson comes over the one about the buff")
	_kill_all()
	await _frames(3)
	_gate()
	await _frames(2)
	assert_true(not _hero.town_state.in_town and _run.overlay == S.OFF, "And the way out is open")
	await _close()
#endregion


#region HUD and menu
func test_every_step_has_text() -> void:
	print("\n[CASE] test_every_step_has_text")
	var missing: Array[String] = []
	for step: StringName in S.ORDER + S.ASIDES + [S.REVIVE_PICK, S.REVIVE_BUFF]:
		if step == S.FREE:
			continue
		for key: String in ["beginner.%s.action" % step, "beginner.%s.where" % step, "phone.beginner.%s" % step]:
			if tr(key) == key:
				missing.append(key)
	assert_true(missing.is_empty(), "Every step has its texts %s" % [missing])


func _pointer() -> BeginnerPointer:
	return get_tree().current_scene.find_child("BeginnerPointer", true, false) as BeginnerPointer


# Match the tutorial clock, including when the test runs with --fixed-fps.
func _wait_unpaused(seconds: float) -> void:
	var until := TimeManager.pausable_real_time + seconds
	await _until(func() -> bool: return TimeManager.pausable_real_time >= until)


func test_every_click_step_has_a_place() -> void:
	print("\n[CASE] test_every_click_step_has_a_place")
	await _open()
	var pointer := _pointer()
	var drawer := pointer.reward_pick
	for step: StringName in [S.BUILD_ARROW, S.BUILD_CANNON, S.CARD_SKILL, S.CARD_TOWER, S.CARD_PASSIVE, S.CHARACTER, S.BUY_POTIONS, S.DRINK]:
		await _play_to(step)
		if _run.prompt_pending():
			assert_true(not pointer._has_target and pointer._strength == 0.0, "%s: no dimming during the gap" % step)
			await _until(func() -> bool: return not _run.prompt_pending() and not TimeManager.is_paused)
			await _frames(3)
		if S.CARD_STEPS.has(step) and not drawer.get(&"opened"):
			await _wait_unpaused(1.0)
			assert_true(pointer._lit[0].box.has_point((drawer.get(&"tab") as Control).get_global_rect().get_center()), "%s: first the drawer's tab is lit" % step)
			(drawer.get(&"tab") as Button).pressed.emit()
		if step == S.BUY_POTIONS:
			_hero.global_position = TownArea.find(get_tree()).shop_point.global_position
			await _frames(3)
			EventBus.town_stall_requested.emit(TownArea.STALL_SHOP)
		await _wait_unpaused(1.2)
		assert_true(pointer._has_target and pointer._strength == 1.0, "%s: its place is lit and the rest dims" % step)
		assert_true(pointer._has_point(Vector2(5.0, 700.0)), "%s: the rest of the screen takes no click" % step)
		if step == S.CARD_SKILL:
			assert_true(pointer._clicks.size() == 4, "card_skill: the three cards and the reroll can be clicked")
		if step == S.BUY_POTIONS:
			assert_true(pointer._buys.size() == 1, "buy_potions: only the potion has an arrow")
	await _close()


func test_build_focus_persists() -> void:
	print("\n[CASE] test_build_focus_persists")
	await _open()
	var pointer := _pointer()
	pointer.frame_pause = 2.0
	await _play_to(S.BUILD_ARROW)
	await _wait_unpaused(0.6)
	assert_true(pointer._strength == 1.0 and pointer._has_target, "The slot lights immediately")
	await _wait_unpaused(pointer.frame_time + 0.3)
	assert_true(pointer._strength == 1.0 and pointer._has_target, "The build focus stays until the player places a tower")
	assert_true(pointer._has_point(Vector2(5.0, 700.0)), "The wrong clicks are still held back")
	var hud := (load("res://ui/hud/hud.tscn") as PackedScene).instantiate()
	assert_true(hud.find_child("BeginnerPointer").frame_pause == 5.0, "The pause is 5 seconds")
	hud.free()
	await _close()


func test_hint_card() -> void:
	print("\n[CASE] test_hint_card")
	await _open()
	var hint := get_tree().current_scene.find_child("BeginnerHint", true, false) as BeginnerHint
	var lesson_hint := get_tree().current_scene.find_child("TutorialHint", true, false) as TutorialHint
	assert_true(hint.visible and not lesson_hint.visible, "Only the beginner card shows")
	assert_true(hint._action.text == tr(&"beginner.move.action"), "It says the first step")
	await _play_to(S.LEAVE_TOWN)
	assert_true(hint._action.text == tr(&"beginner.leave_town.action"), "It follows the steps")
	await _play_to(S.FREE)
	assert_true(not hint.visible, "It goes while the player is on their own")
	assert_true(not hint._skip.visible and lesson_hint._skip.visible, "It cannot be skipped, the lessons still can")
	await _close()


func test_run_ends_during_the_siege() -> void:
	print("\n[CASE] test_run_ends_during_the_siege")
	await _open()
	await _play_to(S.WATCH_SIEGE)
	EventBus.run_ended.emit(&"ABANDONED", {"tutorial": true})
	await _frames(5)
	assert_true(not _run.is_active() and _run.stage.living_siege().is_empty(), "The siege goes with the run")
	# The emitted run end schedules a menu transition. Let it finish before loading a fresh menu.
	await _until(func() -> bool: return GameState.current == GameState.AppState.MAIN_MENU and not ScreenManager.is_fading())
	await _close()


func test_menu_for_a_new_account() -> void:
	print("\n[CASE] test_menu_for_a_new_account")
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	# Do not carry hover or navigation from the previous run into a fresh account.
	RunLoader.open_lessons = false
	GameState.open_shop_in_menu = false
	get_viewport().push_input(InputEventMouseMotion.new(), true)
	GameState.current = GameState.AppState.MAIN_MENU
	get_tree().change_scene_to_file("res://ui/screens/main_menu.tscn")
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.is_node_ready())
	await _frames(5)
	var menu := get_tree().current_scene
	assert_true(not menu._play.disabled and menu._play.has_focus(), "Play is open and first")
	assert_true(menu._play.get_children().all(func(child: Node) -> bool: return not child is HandPointer), "Play has no pointer")
	assert_true(menu._rows.all(func(row: Button) -> bool: return not row.disabled), "Every row can be opened")
	menu._open_lessons()
	await _frames(3)
	var cards: Array = menu._board._cards
	assert_true(cards.size() == 4 and not cards[0].disabled and not cards[1].disabled, "Market and skills open first")
	assert_true(cards[2].disabled and cards[3].disabled and cards[3].get_node("%Title").text == "???", "Combat is locked and Hazard is secret")
	SaveManager.mark_lesson_done(&"skills")
	assert_true(RunLoader.practice_lock(&"combat") == &"" and RunLoader.practice_lock(&"hazard") != &"", "Only combat unlocks")
	SaveManager.mark_guide_page_seen(HazardIntro.SEEN_KEY)
	assert_true(RunLoader.practice_lock(&"hazard") == &"", "The room unlocks its chapter")
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	SaveManager.mark_beginner_done()
	assert_true(not SaveManager.is_lesson_done(&"skills") and RunLoader.practice_lock(&"combat").is_empty(), "Existing saves with a completed opening can enter combat")
	await _close()
#endregion


func _open_practice_stall(stall: StringName) -> void:
	var prompt := _pointer().stall_prompt
	_hero.global_position = TownArea.find(get_tree()).get_stall_point(stall).global_position
	await _until(func() -> bool: return prompt.can_interact(), 2.0)
	await _frames(8)
	var viewport := prompt.get_viewport()
	var key := TownMarkers.interact_key(TownStallPrompt.ACTION)
	if PhoneInput.enabled:
		assert_true(prompt.can_interact() and not prompt._text.text.contains("[%s]" % key), "Touch hint replaces the keyboard prompt")
		var touch := InputEventScreenTouch.new()
		# A practice teleport can leave the camera gliding for a few frames.
		await _wait_unpaused(0.5)
		touch.position = prompt.tap_rect().get_center()
		touch.pressed = true
		viewport.push_input(touch, true)
		touch.pressed = false
		viewport.push_input(touch, true)
	else:
		assert_true(prompt.can_interact() and prompt._text.text.contains("[%s]" % key), "The nearby stall shows the interact key")
		_send_action(TownStallPrompt.ACTION)
	await _frames(3)
	var panel := _pointer().shop_panel if stall == TownArea.STALL_SHOP else _pointer().smithy_panel
	assert_true(panel.visible, "The nearby interaction opens %s" % stall)
	if not panel.visible:
		EventBus.town_stall_requested.emit(stall)


func _touch(down: bool, point: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = point
	touch.pressed = down
	get_viewport().push_input(touch, true)


func _click_practice(button: Button) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down: bool in [true, false]:
		if PhoneInput.enabled:
			_touch(down, point)
		else:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = point
			click.pressed = down
			get_viewport().push_input(click, true)


func _swap_input(down: bool, point: Vector2) -> void:
	if PhoneInput.enabled:
		_touch(down, point)
	else:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_F
		key.pressed = down
		get_viewport().push_input(key, true)


func _practice_swap(held: bool) -> void:
	var cell := _pointer().weapon_cell as Control
	var point := cell.get_global_transform_with_canvas() * (cell.size * 0.5)
	_swap_input(true, point)
	if held:
		var wheel := get_tree().current_scene.find_child("WeaponWheel", true, false) as WeaponWheel
		await _wait_unpaused(GameConfig.weapon_wheel_hold + 0.1)
		assert_true(wheel.visible and wheel.ids.has(_run.get_boss_weapon()), "Hold opens a populated wheel")
		var target := wheel.sector_center(wheel.ids.find(_run.get_boss_weapon()))
		if PhoneInput.enabled:
			var controls := get_tree().current_scene.find_child("PhoneControls", true, false) as Control
			var drag := InputEventScreenDrag.new()
			var direction := (target - wheel.size * 0.5).normalized()
			point += controls.get_global_transform_with_canvas().basis_xform(direction * 75.0 * float(controls.get(&"_factor")))
			drag.position = point
			assert_true(get_viewport().get_visible_rect().has_point(point), "Wheel selection is in reach on screen")
			get_viewport().push_input(drag, true)
		else:
			wheel.pointer = func() -> Vector2: return target
	else:
		assert_true(_rs.equipped_weapon == RunState.BASE_WEAPON, "Quick swap works on the first press, before release")
	_swap_input(false, point)


func test_lesson_pause() -> void:
	print("\n[CASE] test_lesson_pause")
	await _open()
	GameState.open_pause()
	var pause := GameState._pause_menu
	assert_true(pause._abandon.text == tr("menu.abandon") and pause._quit.visible, "Live opening retains Abandon and Quit")
	GameState.resume()
	await _close()

	RunLoader.lesson = &"skills"
	await _open()
	var before := _run.step
	GameState.open_pause()
	pause = GameState._pause_menu
	await _until(func() -> bool: return pause._swing_time >= pause.SETTLE_TIME)
	assert_true(pause._rows.size() == 4 and not pause._quit.visible and pause._abandon.text == tr("menu.exit_lesson"), "Lesson pause has one exit plank")
	_click_practice(pause._abandon)
	await _frames(2)
	assert_true(ScreenManager.has_dialog(), "Exit opens the lesson prompt")
	if ScreenManager.has_dialog():
		var dialog := ScreenManager._dialog_holder.get_child(-1)
		assert_true(dialog._title.text == tr("dialog.exit_lesson.title") and not dialog.get_node("%Result").visible, "No defeat or prestige in the exit prompt")
		_click_practice(dialog._cancel_button)
		await _frames(2)
		assert_true(not ScreenManager.has_dialog() and TimeManager.is_paused and _run.step == before, "Cancel keeps the lesson paused at the same step")
		_click_practice(pause._abandon)
		await _frames(2)
		_click_practice(ScreenManager._dialog_holder.get_child(-1)._confirm_button)
		await _until(func() -> bool: return GameState.current == GameState.AppState.MAIN_MENU and not ScreenManager.is_fading())
		var menu := get_tree().current_scene
		assert_true(menu != null and is_instance_valid(menu.get("_board")) and RunLoader.lesson.is_empty(), "Confirmed exit returns to the lesson board")
		assert_true(not SaveManager.is_lesson_done(&"skills") and GameState.last_run_end_type == &"TUTORIAL_EXIT" and not TimeManager.is_paused, "Exiting grants no completion and clears pause")
	await _close()


func test_chapter_replays() -> void:
	print("\n[CASE] test_chapter_replays")
	var log_was_opened := UpdateLog.auto_opened_this_launch
	UpdateLog.auto_opened_this_launch = true
	for chapter: StringName in RunLoader.PRACTICE:
		RunLoader.lesson = chapter
		await _open(false, true)
		assert_true(_rs.is_tutorial and _run.practice == chapter, "%s is separate from scored runs" % chapter)
		var guide := get_tree().current_scene.find_child("FirstAction", true, false) as FirstAction
		var camera := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
		var tray := _pointer().reward_pick
		var bag: TownSupplies = _hero.town_supplies
		var seen: Array[StringName] = []
		var smithy_at := INF
		var repaired_at := INF
		var first_drink := INF
		var lure_end := INF
		var skeletons: Array[Enemy] = []
		var supplies_at := INF
		var preview_at := INF
		var wheel_at := INF
		var swapped_at := INF
		var boss_fell_at := INF
		var taunted := false
		var cast_at := INF
		var trial := _wm.hazard_trial
		var started := false
		var armed := false
		var fell := false
		var hazard_intro := get_tree().current_scene.find_child("HazardIntro") as HazardIntro
		var stop := Time.get_ticks_msec() + 65000
		while _run.notice != &"done" and Time.get_ticks_msec() < stop:
			await _frames(3)
			if _run.notice == &"done":
				break
			if guide.visible:
				var title := StringName(guide.get_node(^"%Title").text)
				if not seen.has(title):
					seen.append(title)
					print("  CARD ", title)
				assert_true(not guide.get_node(^"%Kicker").visible or title in [tr("practice.normal"), tr("practice.elite"), tr("practice.boss")], "No guide heading on %s" % title)
				assert_true(not guide._lead.text.contains("  ·  "), "No hotkey footer on %s" % title)
				if _run.step == S.CARD_MORE:
					assert_true(chapter == &"skills" and guide._preview.get_child_count() == 3, "Three preview cards in the skills lesson only")
				if _run.step in [S.VIEW, S.VIEW_BACK, S.DASH]:
					assert_true(guide._emphasis.visible != PhoneInput.enabled, "Only desktop shows the highlighted shortcut")
					if not PhoneInput.enabled:
						var cap := TutorialHint.cap_text(&"view_toggle" if _run.step != S.DASH else &"dodge")
						assert_true(guide._emphasis.get_parsed_text().contains(cap) and not guide._emphasis.get_parsed_text().contains("{key}"), "Keyboard action names the real key")
				if _run.step in [S.VIEW, S.VIEW_BACK]:
					var was_chasing := _run.step == S.VIEW_BACK
					_view_key(true)
					assert_true(guide.visible and camera.is_third_person() == was_chasing, "T cannot skip a practice camera prompt")
					_click_practice(guide._button)
					_view_key(true, true)
					_view_key(false)
					assert_true(not guide.visible and camera.is_third_person() == was_chasing, "Holding T across dismissal needs a fresh press")
					continue
				if _run.notice == &"retry":
					assert_true(trial.is_active() and not guide._countdown.visible and guide._button.text == tr("practice.retry.button"), "Hazard waits for manual retry in the room")
					var skills := _rs.skill_state.active.duplicate()
					_click_practice(guide._button)
					await _frames(3)
					assert_true(trial.is_active() and trial.get_room_boss() != null and trial.get_pillars() != null and _hero.is_in_hazard_room(), "A fresh Hazard fight in the same room")
					assert_true(_hero.health.hp == _hero.health.max_hp and _rs.skill_state.active == skills and not _hero.revive_state.counting, "Retry keeps the chosen skills and restores health without a revive")
					continue
				if _run.notice == &"mithril":
					assert_true(bag.repair_used and S.FULL_HP in _steps and _run.stage.fortress().is_full(), "Explain Mithril before the second HP drop")
					assert_true(guide._emphasis.visible != PhoneInput.enabled and guide._lead.visible == PhoneInput.enabled, "Mithril instruction uses the correct controls")
				if _run.step == S.SWAP_AGAIN:
					assert_true(title == tr("practice.swap.title") and guide._lead.text.contains("\n"), "Replacement instructions have a title and two lines")
				if _run.step in [S.WHEEL_SWAP, S.TAP_SWAP]:
					if _run.step == S.TAP_SWAP:
						var elapsed := TimeManager.pausable_real_time - wheel_at
						assert_true(elapsed >= 1.0 and elapsed < 1.25, "Quick swap appears a second after the wheel closes")
					var prefix := "practice.wheel" if _run.step == S.WHEEL_SWAP else "practice.quick_swap"
					assert_true(title == tr(prefix + ".title"), "Weapon lesson title matches the action")
					if PhoneInput.enabled:
						assert_true(not guide._emphasis.visible and guide._lead.text == tr(prefix + ".phone"), "Touch prompt without keyboard controls")
					else:
						var phrase := tr(prefix + ".key").format({"key": TutorialHint.cap_text(&"weapon_swap")})
						assert_true(guide._emphasis.visible and guide._emphasis.text.contains("[outline_color=black][color=#ff4444]%s[/color]" % phrase), "The full swap instruction is red with a black outline")
				if _run.step == S.WHEEL_SWAP:
					assert_true(S.WEAPON_ARRIVAL in _steps and not (_pointer().weapon_cell as WeaponSwapCell).is_card_shown(), "The weapon has landed before the hold prompt")
				if _run.step == S.TAP_SWAP:
					_click_practice(guide._button)
					assert_true(not guide.visible and not TimeManager.is_paused and _rs.weapon_swap_cd == 0.0, "The swap is ready on the same frame the prompt closes")
					swapped_at = TimeManager.pausable_real_time
					await _practice_swap(false)
					await _frames(2)
					assert_true(not _wm.clock_held and _wm.wave_timer > 4.8 and _wm.wave_timer <= 5.0 and _hero.weapon_swap.only_way == &"", "Five seconds start only after quick swap")
					continue
				if _run.notice == &"stock":
					_click_practice(guide._button)
					assert_true(_run.step == S.SUPPLY_FLIGHT and guide._flight != null and bag.potions == 0 and bag.scrolls == 0, "Both rewards fly before the counts change")
					for i in 2:
						var slot := guide.supplies_bar.get_slot(TownSupplies.POTION if i == 0 else TownSupplies.SCROLL)
						var target := slot.get_global_transform_with_canvas() * (slot.size * 0.5)
						var landing := guide._flight.get_global_transform_with_canvas() * guide._flight_rect(i, 1.0).get_center()
						assert_true(landing.distance_to(target) < 1.0, "Supply %d lands on its actual HUD slot" % i)
					await _wait_unpaused(0.4)
					TimeManager.request_pause(TimeManager.REASON_USER)
					var progress := _run.supply_flight_progress()
					await _frames(4)
					assert_true(is_equal_approx(progress, _run.supply_flight_progress()) and _wm.clock_held, "Pause holds the icons and the wave timer")
					TimeManager.release_pause(TimeManager.REASON_USER)
					await _until(func() -> bool: return _run.step != S.SUPPLY_FLIGHT)
					supplies_at = TimeManager.pausable_real_time
					assert_true(_run.step == S.SUPPLY_REST and bag.potions == 2 and bag.scrolls == 2 and guide._flight == null, "Both supplies arrive together")
					assert_true(not guide.visible and _run.get_boss_weapon().is_empty() and _wm.clock_held, "No sword or next wave on landing")
					continue
				if _run.step == S.FULL_REPAIR:
					var ring := guide._countdown
					assert_true(ring.visible and ring.get_global_rect().position.x > guide._button.get_global_rect().end.x and guide._window().get_global_rect().encloses(ring.get_global_rect()), "The timer fits beside the confirmation button")
					var due := TimeManager.real_time + ring.remaining
					assert_true(await _until(func() -> bool: return not guide.visible, 6.0), "The four-second timer dismisses the card")
					assert_true(absf(TimeManager.real_time - due) < 0.15 and not TimeManager.is_paused, "The timer runs during the guide pause and releases it")
					continue
				if _run.notice == &"new_weapon":
					var elapsed := TimeManager.pausable_real_time - supplies_at
					assert_true(elapsed >= 1.99 and elapsed < 2.2, "Sword follows two seconds after landing")
					assert_true(guide._lead.text.begins_with("“%s”" % tr("weapon.burn.name")), "No duplicate sword prefix")
					assert_true(seen.has(tr("practice.stock.title")) and guide._lead.text.contains(tr("weapon.burn.name")) and _wm.clock_held, "Sword follows supplies with the next wave held")
				var paid := _run.notice in [&"gold", &"afford"]
				guide.close()
				if paid:
					assert_true(tray.get("reduced_motion") or tray.call(&"risen_rects").size() == 3, "All three affordable cards rise")
				continue
			if hazard_intro.visible:
				hazard_intro.home = null
				hazard_intro.close()
				continue
			if TimeManager.is_paused:
				continue
			match _run.step:
				S.WALL_DAMAGE, S.PARTIAL_DAMAGE:
					var damage_step := _run.step
					assert_true(_hero.town_state.in_town and _run.stage.fortress().is_full() and _pointer()._has_target, "Focus the full wall bar before draining it")
					await _until(func() -> bool: return not _run.stage.fortress().is_full())
					assert_true(_pointer()._has_target and _enemies().is_empty() and _run.stage.siege_units.is_empty(), "Only the bar changes, with no enemies or camera cut")
					await _until(func() -> bool: return _run.step != damage_step)
				S.BUY_POTIONS, S.BUY_SCROLL, S.FULL_REPAIR:
					if _run.step == S.FULL_REPAIR:
						var wall := _run.stage.fortress()
						assert_true(S.WALL_DAMAGE in _steps and wall.get_hp() == roundi(wall.get_max_hp() * _run.data.siege_hp_left), "The wall is almost destroyed before the shop opens")
						assert_true(_run.stage.siege_units.is_empty() and _run.stage._shown_walls.is_empty(), "The demonstration ends before shopping")
					if not _pointer().shop_panel.visible:
						EventBus.town_stall_requested.emit(TownArea.STALL_SMITHY)
						assert_true(not _pointer().smithy_panel.visible, "Wrong stall is blocked")
						await _open_practice_stall(TownArea.STALL_SHOP)
						_pointer().shop_panel.call(&"_try_close")
						assert_true(_pointer().shop_panel.visible, "Purchase window stays up")
						var potion := _pointer().shop_panel.call(&"get_row", TownSupplies.POTION) as Control
						assert_true(potion.get_node(^"%Key").visible != PhoneInput.enabled, "Only desktop practice shows keyboard hints in the shop")
					for item in TownSupplies.ITEMS:
						if _run.needs(item) > 0:
							var buy := _pointer().shop_panel.call(&"get_button", item, &"Buy") as Button
							assert_true(buy != null and buy.is_visible_in_tree() and not buy.disabled, "Can buy %s" % item)
							buy.pressed.emit()
				S.VISIT_SMITHY:
					assert_true(_hero.town_state.in_town and S.REPAIR_RESULT in _steps and TimeManager.pausable_real_time - repaired_at >= 2.0, "Smithy follows the completed Mithril repair")
					EventBus.town_stall_requested.emit(TownArea.STALL_SHOP)
					assert_true(not _pointer().shop_panel.visible, "Shop is blocked during repairs")
					await _open_practice_stall(TownArea.STALL_SMITHY)
					assert_true(_pointer().smithy_panel.get_node(^"%Empty").is_visible_in_tree() and not _rs.owned_weapons.has(&"burn"), "The smithy opens empty")
					assert_true(not _pointer().smithy_panel.get_node(^"%EmptyText").is_visible_in_tree() and not _pointer().smithy_panel.get_node(^"%CloseHint").is_visible_in_tree(), "No boss or close instructions during the gift")
					await _until(func() -> bool: return _run.step == S.SMITHY)
				S.SMITHY:
					assert_true(_pointer().smithy_panel.visible and _rs.get_durability(&"burn") == _run.data.weapon_durability, "The worn fire sword appears inside the smithy")
					assert_true(_pointer()._buys.size() == 1 and _pointer()._lit.size() == 2, "One arrow marks full repair and both the button and Mithril are highlighted")
					var repair := _pointer().smithy_panel.call(&"get_button", _run.get_boss_weapon(), &"RepairFull") as Button
					assert_true(repair != null and repair.is_visible_in_tree() and not repair.disabled, "Repair is available at the smithy")
					if repair == null or repair.disabled:
						break
					smithy_at = TimeManager.pausable_real_time
					_click_practice(repair)
					await _frames(2)
					if _run.step != S.SMITHY_DONE:
						assert_true(false, "The highlighted button must receive the click")
						break
				S.SMITHY_DONE:
					assert_true(_pointer()._lit.is_empty() and _pointer()._buys.is_empty(), "The old arrow and highlights clear on repair")
					assert_true(_pointer().smithy_panel.visible and _rs.get_durability(&"burn") == _rs.get_max_durability(&"burn"), "The player sees the restored sword")
					await _until(func() -> bool: return _run.step != S.SMITHY_DONE)
					assert_true(_run.notice == &"done" and TimeManager.pausable_real_time - smithy_at >= 2.0, "Completion waits two seconds after mending the sword")
				S.DRINK, S.SECOND_DRINK:
					var pointer := _pointer()
					assert_true(pointer._buys.size() == 1 and pointer._lit.size() >= 2, "Potion and HP bar lit with an arrow")
					if _run.step == S.DRINK:
						first_drink = TimeManager.pausable_real_time
					else:
						assert_true(TimeManager.pausable_real_time - first_drink >= 1.0, "One second between potion highlights")
					pointer.supplies_bar.get_slot(TownSupplies.POTION).pressed.emit()
					if bag.potions == 1:
						await _frames(4)
						assert_true(_run.step == S.DRINK_PAUSE and not pointer._has_target and pointer._buys.is_empty() and not bag.use_potion(), "No spotlight or early double use during the pause")
				S.FULL_HP:
					assert_true(_run.stage.fortress().is_full() and bag.repair_used and not _pointer().shop_panel.visible, "Purchase instantly restores the wall and closes the shop")
					assert_true(_pointer()._has_target and _pointer()._buys.is_empty(), "Only the restored HP bar is highlighted")
					await _wait_unpaused(1.8)
					assert_true(_run.step == S.FULL_HP, "The HP focus lasts long enough to see the repair")
					await _until(func() -> bool: return _run.step != S.FULL_HP)
				S.REPAIR:
					assert_true(S.PARTIAL_DAMAGE in _steps and _hero.town_state.in_town and not _run.stage.fortress().is_full(), "Use emergency repair in town after the second HP drop")
					var press := _pointer().fortress_repair.get_node(^"%Press") as Button
					assert_true(press.is_visible_in_tree() and not press.disabled and seen.has(tr("practice.mithril.title")), "Mithril explained before repairing")
					var before := _rs.mithril
					repaired_at = TimeManager.pausable_real_time
					if PhoneInput.enabled:
						press.pressed.emit()
					else:
						_send_action(&"emergency_repair")
					await _frames(4)
					assert_true(_rs.mithril == before - GameConfig.repair_mithril_cost and _run.step == S.REPAIR_RESULT, "Emergency repair spends Mithril")
					if _run.step == S.REPAIR:
						break
				S.LEAVE_TOWN:
					var selection := get_tree().get_first_node_in_group(&"selection_controller") as SelectionController
					if not PhoneInput.enabled:
						selection.selected_slot = _run._slots[0].slot_id
					_play(_run.step)
					_play(S.VIEW)
					assert_true(not camera.is_third_person_chosen(), "T at the gate cannot consume the first camera step")
				S.VIEW:
					var hint := get_tree().current_scene.find_child("BeginnerHint", true, false) as BeginnerHint
					assert_true(not PhoneInput.enabled and hint._key_rings[0].visible and not hint._where.visible, "View key highlighted without side description")
					_play(_run.step)
					_play(_run.step)
					assert_true(camera.is_third_person(), "Double T enters chase only once in the same frame")
				S.VIEW_BACK:
					if preview_at == INF:
						preview_at = TimeManager.pausable_real_time
						var hint := get_tree().current_scene.find_child("BeginnerHint", true, false) as BeginnerHint
						assert_true(camera.is_cursor_captured() and not hint.visible, "Chase captures the mouse before asking to return")
						tray.call(&"_toggle", true)
						TimeManager.request_pause(TimeManager.REASON_USER)
						_play(S.VIEW_BACK)
						await _frames(3)
						TimeManager.release_pause(TimeManager.REASON_USER)
						for i in 5:
							_play(S.VIEW_BACK)
							await _frames(1)
						assert_true(_run.step == S.VIEW_BACK and camera.is_third_person() and not tray.get("opened"), "Spam, pause and the drawer cannot interrupt the preview")
					if seen.has(tr("beginner.view_back.action")):
						await _wait_unpaused(3.2)
						assert_true(camera.is_third_person() and _run.step == S.VIEW_BACK, "No timed return from chase view")
						_play(S.VIEW_BACK)
						_play(S.VIEW_BACK)
						assert_true(not camera.is_third_person(), "A second key-down in the return frame cannot re-enter chase")
				S.LURE_APPROACH:
					if preview_at != INF:
						_play(S.VIEW)
						assert_true(not camera.is_third_person() and not camera.is_cursor_captured(), "Battlecry stays top-down and releases the cursor")
						preview_at = INF
					if _pointer()._has_target:
						assert_true(false, "No early Battlecry highlight")
						break
				S.LURE:
					assert_true(_run.stage.lure_struck and _run.stage.fortress().is_full(), "The first strike lands before the lure without hurting the fortress")
					var pointer := _pointer()
					assert_true(pointer._has_target and pointer._is_frame_due(), "Battlecry highlighted")
					await _wait_unpaused(pointer.frame_time + 0.2)
					assert_true(not pointer._is_frame_due(), "Battlecry light pauses")
					await _wait_unpaused(1.0)
					assert_true(pointer._is_frame_due(), "Battlecry light repeats")
					_hero.global_position = _run.stage.living_siege()[0].global_position + Vector3.RIGHT
					_send_action(&"battle_cry")
				S.LURE_WAIT:
					taunted = taunted or _run.stage.is_siege_taunted()
					if lure_end == INF:
						lure_end = TimeManager.pausable_real_time + _hero._battle_cry_active_timer
						skeletons = _run.stage.living_siege()
				S.LURE_CLEAR:
					assert_true(skeletons.size() == 3 and skeletons.all(func(unit: Enemy) -> bool: return unit.is_dead), "All three lured skeletons enter their death state")
					assert_true(_enemies().is_empty() and not _pointer()._has_target and not _wm.wait_for_early_call, "No highlight or early call during the break")
					await _until(func() -> bool: return _run.step != S.LURE_CLEAR)
				S.WHEEL_SWAP:
					assert_true(_wm.clock_held and _rs.equipped_weapon == RunState.BASE_WEAPON and _rs.weapon_swap_cd == 0.0, "Waiting for the taught swap without a cooldown")
					await _practice_swap(true)
					wheel_at = TimeManager.pausable_real_time
					assert_true(_rs.equipped_weapon == _run.get_boss_weapon(), "Wheel selects the new sword")
					await _frames(2)
				S.COUNTDOWN:
					var button := _pointer().start_button as Button
					assert_true(taunted and S.LURE_CLEAR in _steps and absf(TimeManager.pausable_real_time - lure_end - 2.0) < 0.3, "Early call follows the end of Battlecry by two seconds")
					assert_true(button.visible and not button.disabled and _pointer()._has_target, "Call-wave button is highlighted and usable")
					var seconds := _wm.wave_timer
					_wm._tick_clock(20.0)
					assert_true(_wm.wave_timer == seconds, "Practice clock waits for the early call")
					button.pressed.emit()
					await _frames(2)
					assert_true(_wm.wave_state == Enums.WaveState.COMBAT, "The early start actually begins wave one")
				S.CARD_MORE, S.CLOSE_CARDS:
					var rewards := _run.stage.rewards()
					tray.get("tab").pressed.emit()
					await _frames(12)
					assert_true(tray.get("opened"), "Skills drawer opens")
					if chapter == &"combat":
						assert_true(_wm.clock_held and _gold.gold >= 10000, "The first clear pays the budget and waits")
						assert_true(not _pointer()._has_target, "No focus on the close tab")
					else:
						assert_true(_pointer()._has_target, "Affordable skill highlighted")
					rewards.pick(rewards.get_current_offer().filter(_run.wants_card)[0].id)
					if chapter == &"combat":
						await _frames(8)
						var another := rewards.get_current_offer().filter(_run.wants_card)
						assert_true(not another.is_empty() and rewards.pick(another[0].id), "The player can buy multiple skills")
						await _frames(6)
						assert_true(_wm.wave_state == Enums.WaveState.PREP and tray.get("opened"), "No second wave until the drawer closes")
						tray.get("tab").pressed.emit()
				S.CARD_TOWER, S.CARD_PASSIVE:
					if not tray.get("opened"):
						tray.get("tab").pressed.emit()
					await _frames(12)
					var rewards := _run.stage.rewards()
					var required := rewards.guided_allow()
					assert_true(tray.get("opened") and _pointer()._has_target, "Guided drawer for %s" % required)
					if _run.step == S.CARD_TOWER and not PhoneInput.enabled:
						_play(S.VIEW)
						assert_true(not camera.is_third_person_chosen(), "The tower lesson keeps the drawer overhead")
						camera._third_person_chosen = true
						camera._sync_corridor_chase()
					assert_true(rewards.pick(required), "Buy %s in the skills replay" % required)
					if required == &"tower_upgrade_arrow":
						await _frames(4)
						_play(S.VIEW)
						assert_true(_run.step == S.WATCH_TOWER and not camera.is_third_person() and camera._spot.is_finite(), "The practice shot reaches the tower even after a stale chase")
				S.CHARACTER:
					var panel := _pointer().character_panel
					assert_true(not tray.get("opened") and _run.allows(&"character_status"), "The passive card leads to the character panel")
					if PhoneInput.enabled:
						var controls := get_tree().current_scene.find_child("PhoneControls", true, false)
						var plate := controls.get_node("../StatusPlate") as Control
						var avatar := plate.get_global_transform_with_canvas() * (Vector2.ONE * plate.size.y * 0.45)
						_touch(true, avatar)
						_touch(false, avatar)
					else:
						_send_action(&"character_status")
					await _frames(4)
					assert_true(panel.visible, "Avatar or V opens the character panel")
					if not panel.visible:
						panel.show()
					await _wait_unpaused(0.8)
					assert_true(_run.step == S.CHARACTER, "Cast waits for the player to close the panel")
					panel.hide()
				S.CAST:
					if cast_at == INF:
						assert_true(S.CHARACTER in _steps, "Check skills before using them")
						cast_at = TimeManager.pausable_real_time
						if PhoneInput.enabled:
							var controls := get_tree().current_scene.find_child("PhoneControls", true, false)
							controls.set("_aim_slot", 0)
							controls.call(&"_start_aim")
							var spot: Variant = controls.call(&"_aim_spot")
							assert_true(spot != null, "Tapping a skill works even without a target in practice")
							if spot != null:
								_hero.cast_phone_skill(0, spot)
							controls.call(&"_end_aim")
						else:
							_play(S.CAST)
				S.SWAP_AGAIN:
					assert_true(TimeManager.pausable_real_time - cast_at >= 2.0, "Waits after casting")
					tray.call(&"_open_swap", 0)
				S.SWAP_PICK:
					tray.call(&"_on_swap_slot", 1)
				S.WAIT_ENEMY:
					_spawn_wave()
					if not _enemies().is_empty():
						_bring_striker()
				S.ATTACK:
					if not fell:
						if _hero.is_dodging:
							continue
						_fall()
						if not _hero.is_dead:
							continue
						fell = true
						assert_true(_run.stage.fortress().is_full(), "Death does not cost the fortress HP")
						await _until(func() -> bool: return not _hero.is_dead)
						assert_true(_hero.town_state.in_town and not _hero.is_dead, "The commander revives in town")
						_gate()
						assert_true(not _hero.town_state.in_town, "The commander can return to combat")
					_spawn_wave()
					_kill_all()
				S.OFF:
					if chapter == &"hazard":
						if not started:
							tray.call(&"_toggle", true)
							assert_true(tray.get("opened"), "Hazard lets the player open the skill drawer")
							tray.get("tab").pressed.emit()
							await _frames(3)
							assert_true(_run.preparing_hazard and _boss() == null, "Closing without a skill does not start Hazard")
							tray.get("tab").pressed.emit()
							await _frames(10)
							var rewards := _run.stage.rewards()
							assert_true(rewards.get_reroll_price() == 0 and rewards.reroll() and rewards.get_current_offer().all(func(c: Dictionary) -> bool: return c.price == 0), "Hazard cards and rerolls are free")
							tray.call(&"_on_chosen", rewards.get_current_offer()[0], 0)
							await _frames(24)
							assert_true(_run.preparing_hazard and tray.get("opened") and _boss() == null, "The player can keep picking skills until they close the drawer")
							tray.get("tab").pressed.emit()
							await _frames(3)
							assert_true(not _run.preparing_hazard and not tray.get("opened"), "Closing after a skill starts the encounter without a start button")
							assert_true(_wm.wave_state == Enums.WaveState.BOSS_INTRO and _boss() != null and _boss().global_position.distance_to(_hero.global_position) <= GameConfig.hazard_trigger_range, "Hazard starts with the boss near the player")
							assert_true(await _until(func() -> bool: return trial.is_active(), 8.0), "The boss automatically pulls the player into Hazard")
							started = true
						elif trial.is_active() and not trial.is_in_intro() and not armed:
							if not fell:
								fell = true
								_fall()
							else:
								armed = true
								trial.get_room_boss()._on_died()
					elif chapter == &"combat" and _wm.wave_state == Enums.WaveState.COMBAT and _wm.current_wave == 2:
						_spawn_wave()
						if not armed:
							assert_true(_enemies().size() == 3 and _enemies().all(func(e: Enemy) -> bool: return e.is_elite), "Wave two has three elites")
							armed = true
						elif not _enemies().is_empty():
							_kill_all()
					elif chapter == &"combat" and _wm.wave_state == Enums.WaveState.BOSS_COMBAT and _boss() != null:
						assert_true(_boss().data.id == &"bulwark" and _boss().current_core_hp == _boss().max_core_hp, "The third wave is a full-health Bulwark")
						assert_true(_boss().armorless and _boss().max_armor_hp == 0 and _boss().health.hp == _boss().current_core_hp, "No armor in combat practice")
						var bar := get_tree().current_scene.find_child("BossBar", true, false)
						assert_true(is_equal_approx(bar._core.ratio, 1.0) and bar._armor.value == 0 and not bar._layer_tag.visible, "Boss HUD shows a full bar and no armor")
						assert_true(bag.potions == 2 and bag.scrolls == 2, "The second clear gives the supplies")
						boss_fell_at = TimeManager.pausable_real_time
						_boss()._on_died()
				_:
					_play(_run.step)
		assert_true(_run.notice == &"done" and guide.visible, "Completion: %s (step %s, wave %s)" % [chapter, _run.step, _wm.current_wave])
		if chapter == &"skills":
			assert_true(_steps.has(S.WATCH_TOWER) and _run.stage.guided_slots()[0].tower.level == 2, "Practice shows the upgraded arrow tower")
			assert_true(_rs.skill_state.passive.has(&"armored"), "The passive skill is granted")
			assert_true(_steps.count(S.SWAP_PICK) == 1 and SaveManager.is_lesson_done(&"skills"), "Replacing once unlocks combat")
		if chapter == &"trade":
			assert_true(S.WATCH_SIEGE not in _steps and _steps.count(S.WALL_DAMAGE) == 1 and _steps.count(S.PARTIAL_DAMAGE) == 1, "Trade uses only the two HP demonstrations")
			assert_true(not SaveManager.has_seen_guide_page("intro_buy_potions"), "Practice leaves the first-run card unread")
		if chapter == &"hazard":
			assert_true(seen.has(tr("practice.retry.title")) and armed, "Defeat, retry and win without leaving Hazard")
		if chapter == &"combat":
			assert_true(_steps.has(S.VIEW_BACK) != PhoneInput.enabled and _steps.has(S.LURE_WAIT), "Only PC changes view before Battlecry")
			assert_true(_steps.has(S.WHEEL_SWAP) and _steps.has(S.TAP_SWAP) and S.WHEEL_DONE in _steps and swapped_at != INF, "Both swap methods before Bulwark")
			var delay := TimeManager.pausable_real_time - boss_fell_at
			assert_true(delay >= 2.0 and delay < 2.25, "Two seconds after Bulwark falls before completion")
			assert_true(not seen.has(tr("practice.card_more.action")), "No second buy-skill popup in combat")
			assert_true(_steps.slice(0, 2) == [S.BUILD_ARROW, S.BUILD_CANNON] and _steps.has(S.LEAVE_TOWN), "Wall towers before combat")
			assert_true(seen.has(tr("beginner.attack.action")) and seen.find(tr("beginner.attack.action")) < seen.find(tr("beginner.dash.action")), "Clear the wave is shown before dodge")
			for category in ["normal", "elite", "boss"]:
				assert_true(seen.has(tr("practice." + category)), "Encounter: %s" % category)
		if _run.notice == &"done" and guide.visible:
			assert_true(not guide._countdown.visible, "Return to menu stays manual")
			guide._button.pressed.emit()
			await _until(func() -> bool: return not ScreenManager.is_fading() and get_tree().current_scene != null and get_tree().current_scene.scene_file_path == "res://ui/screens/main_menu.tscn")
			assert_true(GameState.current == GameState.AppState.MAIN_MENU and not RunLoader.open_lessons and get_tree().current_scene.scene_file_path == "res://ui/screens/main_menu.tscn", "Return to the main menu from %s" % chapter)
		await _close()
	UpdateLog.auto_opened_this_launch = log_was_opened
	RunLoader.lesson = &""
