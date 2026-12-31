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
## False to leave what is handed over waiting for its click.
var sends_gifts := true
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
	var lengths := [data.wave1_glide, data.wave2_glide, data.siege_glide, data.siege_time, data.first_wave_countdown, data.tower_rest, data.swap_back_time, data.card_rise_time]
	data.wave1_glide = 0.05
	data.wave2_glide = 0.05
	data.siege_glide = 0.05
	data.siege_time = 0.2
	data.first_wave_countdown = 0.3
	data.tower_rest = 0.05
	data.swap_back_time = 0.1
	data.card_rise_time = 0.2

	# Run the same real scene with touch controls using -- --phone.
	var phone := PhoneInput.enabled
	PhoneInput.enabled = "--phone" in OS.get_cmdline_user_args()
	await test_opening_focus()
	await test_opening_order()
	await test_opening_checkpoint()
	await test_battle_cry_on_the_move()
	await test_dash_on_the_move()
	await test_dash_learned_before()
	await test_countdown(lengths[4])
	await test_wave_two()
	if PhoneInput.enabled:
		await test_cards()
		await test_card_rises()
		await test_potions()
		await test_fourth_skill()
		await test_boss_killed_on_the_map()
	else:
		await _test_desktop()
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
	data.card_rise_time = lengths[7]
	SaveManager.set_repository(real_repo)
	SaveManager.load_save()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _test_desktop() -> void:
	await test_guided_towers()
	await test_drawer_in_chase_view()
	await test_cards()
	await test_wave_one_health()
	await test_wave_one_cleared_before_the_dash()
	await test_reminders()
	await test_reminder_in_break()
	await test_reminder_in_third_person()
	await test_potions()
	await test_mithril()
	await test_smithy_hand()
	await test_clock_stands_still()
	await test_real_run_is_left_alone()
	await test_wave_two_cleared_early()
	await test_low_hp_reminder()
	await test_card_rises()
	await test_fourth_skill()
	await test_weapon_lesson_in_a_fight()
	await test_weapon_lesson_left_alone()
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
	await test_run_ends_during_wave_two()


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


#region Playing the run
func _open(beginner := true, keep_cards := false, profile: SaveRepository = null) -> void:
	_steps.clear()
	TimeManager.reset()
	SaveManager.set_repository(profile if profile != null else MemorySaveRepository.new())
	SaveManager.load_save()
	# Its card pauses the fight until the player closes it.
	if profile == null:
		SaveManager.mark_guide_page_seen(HazardIntro.SEEN_KEY)
	if not _shows_armor:
		for key: String in BossArmorIntro.SEEN_KEYS.values():
			SaveManager.mark_guide_page_seen(key)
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
	# What is handed over waits for a click: it is sent on at once, as by a player who has read it.
	_run.gift_changed.connect(func(gift: StringName) -> void:
		if gift != &"" and sends_gifts:
			_run.let_gift_go.call_deferred())
	if keep_cards:
		return
	# Its card pauses the fight too.
	var action := get_tree().current_scene.find_child("FirstAction", true, false) as FirstAction
	if action.visible:
		action.close()
	action.visibility_changed.connect(func() -> void:
		if action.visible:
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


## Out along the trail on the ground, to where it ends past the gate.
func _walk_out() -> void:
	var gate := TownArea.find(get_tree()).gate
	_hero.global_position = gate.global_position + gate.global_basis.x.normalized() * (_run.data.leave_distance + 0.5)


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
		unit.revives_used = unit.data.revive_count if unit.data != null else 0
		unit.health.take_damage(DamageInfo.true_damage(999999))


func _press(command: StringName) -> void:
	_hero._cmd_input.register_press(command)


func _press_key(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
	Input.flush_buffered_events()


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
			_hero.global_position = _run.walk_goal()
		S.BUILD_ARROW, S.BUILD_CANNON:
			_run.stage.builds().build(_run.guided_slot().slot_id, S.BUILDS[step])
		S.LEAVE_TOWN when not _hero.town_state.in_town:
			_walk_out()
		S.LEAVE_TOWN, S.ENTER_TOWN, S.DEFEND_OUT, S.LEAVE_AGAIN, S.LOOT_TOWN:
			_gate()
		S.FIRST_ATTACK:
			if _run.stage.is_fight_frozen():
				_opening_press(&"attack")
		S.COUNTDOWN:
			# A later run waits as long as any run does: the guide starts the wave instead of waiting.
			if _wm.wave_timer > 5.0:
				_wm.start_guided_wave()
		S.WAIT_ENEMY:
			_spawn_wave()
			_bring_striker()
		S.WAIT_DASH:
			_spawn_wave()
			_bring_second_group(2.0)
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
			for item in TownSupplies.items():
				if _run.needs(item) > 0:
					bag.buy(item)
		S.DRINK:
			bag.use_potion()
		S.TAUNT:
			# The beginner run has no siege: the Battlecry goes off at wave 2 (see _play_to).
			if not _run.stage.living_siege().is_empty():
				_hero.global_position = _run.stage.living_siege()[0].global_position + Vector3(1.0, 0.0, 0.0)
				_press(&"battle_cry")
		S.WAIT_CRY:
			_spawn_wave()
			_bring_near(2.0)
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


## Puts the first enemy this far from the commander.
func _bring_near(distance: float) -> void:
	var units := _enemies()
	if not units.is_empty():
		(units[0] as Enemy).global_position = _hero.global_position + Vector3(distance, 0.0, 0.0)


## Puts the first unit of the second group of wave 1 this far from the commander.
func _bring_second_group(distance: float) -> void:
	for unit: Enemy in _run._later_groups:
		if not unit.is_dead:
			unit.global_position = _hero.global_position + Vector3(distance, 0.0, 0.0)
			return


## The Battlecry handed over in the beginner run is cast while the fight stands still: only the key
## or the button itself goes through.
func _press_cry() -> void:
	if PhoneInput.enabled:
		var cell := get_tree().current_scene.find_child("BattleCryCell", true, false) as Control
		var point := cell.get_global_transform_with_canvas() * (cell.size * 0.5)
		_touch(true, point)
		await _frames(2)
		_touch(false, point)
		await _frames(2)
		return
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_Q
		key.physical_keycode = KEY_Q
		key.pressed = down
		get_viewport().push_input(key, true)
		await _frames(2)


## The emergency repair, from its key or the lit HUD button.
func _press_repair() -> void:
	if PhoneInput.enabled:
		var button := _pointer().fortress_repair as Control
		var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
		_touch(true, point)
		await _frames(2)
		_touch(false, point)
		await _frames(2)
		return
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_R
		key.physical_keycode = KEY_R
		key.pressed = down
		get_viewport().push_input(key, true)
		await _frames(2)


## Does the step that runs once, as _play does, with the presses the beginner run needs.
func _play_step(at: StringName, read_prompts: bool) -> void:
	if at == S.TAUNT and _run.practice.is_empty():
		# Handed over as the fight goes on: it lands by itself.
		return
	if at in S.HAND_STEPS:
		# The hand goes by itself.
		return
	if not read_prompts or not _run.prompt_pending():
		_play(at)


## The cards of the beginner run come with some gold: plays on, with that gold, until this
## card step begins or the lesson is past it.
func _play_to_cards(goal: StringName, read_prompts := false) -> bool:
	if _run.step not in S.CARD_LESSON and not await _play_to(S.COUNTDOWN, read_prompts):
		return false
	var price: int = _run.data.cards_at_gold
	var stop := Time.get_ticks_msec() + 20000
	while _run.step != goal:
		var at := _run.step
		if at in S.CARD_LESSON and S.CARD_LESSON.find(at) > S.CARD_LESSON.find(goal):
			return true
		if at == S.OFF or Time.get_ticks_msec() > stop:
			printerr("    stuck at %s on the way to %s" % [at, goal])
			return false
		if at not in S.CARD_LESSON and _gold.gold < price:
			_gold.add(price - _gold.gold, true, false)
		await _play_step(at, read_prompts)
		await _frames(3)
	return true


## Plays until this step begins, or one after it: a skill may kill the whole siege at once. A lesson
## that comes up on the way is answered too. False when a step never ends.
func _play_to(goal: StringName, read_prompts := false) -> bool:
	if _run.practice.is_empty() and goal in S.CARD_LESSON:
		return await _play_to_cards(goal, read_prompts)
	while S.is_before(_run.step, goal) or _run.step in S.ASIDES \
			or (_run.practice.is_empty() and _run.step in S.CARD_LESSON):
		var at := _run.step
		if at == S.OFF:
			return false
		var stop := Time.get_ticks_msec() + 12000
		while _run.step == at:
			await _play_step(at, read_prompts)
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
		assert_true(pointer._shader.get_shader_parameter(&"highlight_only") != true, "The area around the slot is dark")
	await _play_to(S.FIRST_ATTACK)
	await _wait_unpaused(0.3)
	var mouse := get_tree().current_scene.find_child("BeginnerMouseHint", true, false) as BeginnerMouseHint
	assert_true(not _run.stage.is_fight_frozen() and not _hero.town_state.in_town, "The attack step stops nothing, outside the gate")
	if PhoneInput.enabled:
		assert_true(not TimeManager.is_paused and not guide.visible and not mouse.visible and await _until(func() -> bool: return pointer._has_target, 1.0), "A phone lights the commander and the attack button, with no mouse and no modal")
	else:
		assert_true(not TimeManager.is_paused and not guide.visible and not pointer._has_target, "Nothing is lit and no modal shows")
		assert_true(mouse.visible, "The mouse shows beside the commander")
	assert_true(not _run.stage.is_fight_frozen() and _run.allows(&"attack") and _run.allows(&"move_up"), "The keys stay free, nothing stops")
	_opening_press(&"attack")
	assert_true(await _until(func() -> bool: return _hero.is_attacking, 1.0), "One click or tap starts a real swing")
	assert_true(await _until(func() -> bool: return _run.step == S.WAIT_DASH, _run.data.attack_hint + 1.0), "The step ends by itself after the mouse showed")
	assert_true(await _until(func() -> bool: return not mouse.visible and not pointer._has_target, 1.0), "And the hint goes")
	assert_true(not guide.visible and guide._seen.is_empty(), "No modal between movement and the first swing")
	await _close()


func test_opening_order() -> void:
	print("\n[CASE] test_opening_order")
	await _open()
	if PhoneInput.enabled:
		for step: StringName in [S.DASH, S.TAUNT, S.WHEEL_SWAP]:
			var body := BeginnerHint.where_text(step, _run)
			assert_true(not body.contains("{") and not body.contains("phím") and not body.contains("chuột") and not body.begins_with("practice."), "Touch instructions for %s" % step)
	assert_true(_run.step == S.MOVE and _hero.town_state.in_town, "It opens inside the quarter with the first step")
	await _until(func() -> bool: return false, 1.0)
	assert_true(_pointer()._guide_arrow.visible and _hero.global_position.distance_to(_run.walk_goal()) > _run.data.move_near + 3.0, "An arrow leads to the Fortress, some way off")
	_run._has_moved = true
	_hero.global_position += (_hero.global_position - _run.walk_goal()).normalized() * 2.0
	await _until(func() -> bool: return false, 3.5)
	assert_true(_run.step == S.MOVE, "Walking about, away from it, does not end the lesson")
	assert_true(_hero.health.hp == _hero.health.max_hp, "The commander starts with full HP")
	assert_true(not _pointer().reward_pick.get(&"opened"), "The skill cards do not open over it")
	var clocks := get_tree().current_scene.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node.has_method(&"show_time"))
	assert_true(_pointer().stall_prompt.visible and _run.allows(TownStallPrompt.ACTION), "The stalls are open from the start")
	assert_true(clocks.size() == 1 and clocks[0]._shown == 0, "No countdown shows while it is held")
	var hint := get_tree().current_scene.find_child("BeginnerHint", true, false) as BeginnerHint
	# A lambda captures a copy of a bool: the array is shared.
	var hint_shown: Array[bool] = [false]
	_run.step_changed.connect(func(_step: StringName) -> void: hint_shown[0] = hint_shown[0] or hint.visible)
	assert_true(await _play_to(S.CARD_PASSIVE, true), "The gold for a card brings the cards lesson")
	assert_true(await _play_to(S.FREE, true), "Every step can be done")
	var guide := get_tree().current_scene.find_child("FirstAction", true, false) as FirstAction
	assert_true(not hint_shown[0] and not hint.visible, "The beginner run teaches without the hint card")
	assert_true(guide._seen.is_empty(), "No popup over the opening")
	assert_true(S.VIEW not in _steps and S.VIEW_BACK not in _steps, "No camera lesson during the first two waves")
	for step: StringName in [S.CHARACTER, S.ENTER_TOWN, S.BUY_POTIONS, S.DRINK, S.WATCH_SIEGE, S.REPAIR, S.WALK_TO_GATE, S.READ_SCROLL, S.FULL_REPAIR, S.LEAVE_AGAIN, S.WALL_DAMAGE, S.PARTIAL_DAMAGE, S.VISIT_SMITHY, S.SMITHY_DONE, S.WEAPON_ARRIVAL, S.REPAIR_RESULT, S.DRINK_PAUSE, S.SECOND_DRINK, S.LURE, S.LURE_WAIT, S.LURE_CLEAR, S.SUPPLY_FLIGHT, S.SUPPLY_REST, S.CLOSE_CARDS]:
		assert_true(step not in _steps, "Practice step %s stays out of the run" % step)
	var main_steps: Array[StringName] = []
	for step: StringName in _steps:
		# A lesson in the fight goes back to the step it stopped, which is the same step again.
		if step not in S.ASIDES and step not in S.CARD_LESSON and (main_steps.is_empty() or main_steps[-1] != step):
			main_steps.append(step)
	assert_true(main_steps == S.ORDER.slice(0, S.ORDER.find(S.FREE) + 1), "They came in order, each once: %s" % [_steps])
	assert_true(_steps.count(S.CARD_RISE) == 1 and BeginnerRun.cards_learned(), "The cards lesson came once")
	assert_true(RunLoader.beginner_done() and BeginnerRun.is_learned(S.LESSON_BASICS), "The Battlecry, with the cards learned, finishes the opening")
	assert_true(_hero.health.min_hp == 0 and _hero.health.max_hit == 0 and _run.stage.fortress().health.min_hp == 0, "On their own, the commander and the Fortress can be lost")
	assert_true(get_tree().current_scene.find_children("*", "HandPointer", true, false).all(func(hand: HandPointer) -> bool: return not hand.visible), "No hand points at anything")
	await _close()


func test_opening_checkpoint() -> void:
	print("\n[CASE] test_opening_checkpoint")
	var profile := MemorySaveRepository.new()
	await _open(true, false, profile)
	assert_true(not RunLoader.beginner_done(), "Fresh profile begins without a checkpoint")
	await _play_to(S.TAUNT)
	assert_true(not RunLoader.beginner_done(), "Wave 2 alone does not finish the opening")
	assert_true(not SaveManager.has_seen_guide_page(HazardIntro.SEEN_KEY), "Opening does not trigger Hazard")
	SaveManager.mark_guide_page_seen(HazardIntro.SEEN_KEY)
	await _frames(2)
	SaveManager._flush_on_quit()
	await _close()
	await _open(true, false, profile)
	assert_true(_run.step == S.LEAVE_TOWN and _run.is_quiet() and _hero.town_state.in_town, "An interrupted opening starts again in the quarter, past the steps it learned")
	assert_true(SaveManager.has_seen_guide_page(HazardIntro.SEEN_KEY), "Separate flags survive a retry")
	assert_true(await _play_to(S.COUNTDOWN, true), "The learned steps only keep the run going")
	assert_true(not _wm.clock_held and _wm.wave_timer > GameConfig.opening_countdown - 5.0 and not _run.stage.town().gate_held,
			"Past the first swing before, the wait before wave 1 runs as in any run, with the gate open")
	assert_true(await _play_to(S.FREE, true), "And the rest of the opening goes on")
	assert_true(BeginnerRun.cards_learned() and not _steps.has(S.CARD_RISE), "The cards learned before do not come again")
	assert_true(not _steps.has(&"cast"), "No skill lesson after the Battlecry")
	assert_true(BeginnerRun.is_learned(S.LESSON_BASICS) and RunLoader.practice_lock(&"combat").is_empty(), "The Battlecry and the cards save the whole opening and unlock combat")
	await _close()
	await _open(true, false, profile)
	assert_true(not _rs.is_beginner and not _run.is_active() and _rs.has_late_lessons, "Next run skips the opening and watches for conditional lessons")
	assert_true(not BeginnerRun.is_learned(S.LESSON_WEAPON) and not BeginnerRun.is_learned(S.LESSON_SWAP), "Weapon and fourth skill are still available")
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
	assert_true(not _pointer().stall_prompt.visible and not _pointer().shop_panel.visible, "The build lesson shuts the stalls")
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
	assert_true(not _run.leads_to_gate() and _run.stage.marks.get_child_count() == 0, "At the gate no arrow is needed, nothing lies on the ground")
	_run.stage.put_in_town()
	await _frames(3)
	assert_true(_run.leads_to_gate(), "Further in, the arrow leads to the gate")
	_walk_out()
	await _frames(3)
	assert_true(not _run.leads_to_gate(), "Once through the gate the arrow is done")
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
	var guide := get_tree().current_scene.find_child("FirstAction", true, false) as FirstAction
	var toast := get_tree().current_scene.find_child("BeginnerViewToast", true, false) as Control
	assert_true(not guide.visible and not TimeManager.is_paused, "Movement starts without a popup")
	await _play_to(S.COUNTDOWN)
	assert_true(not guide.visible and not toast.visible, "No camera note at the gate")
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


func test_dash_on_the_move() -> void:
	print("\n[CASE] test_dash_on_the_move")
	await _open()
	assert_true(not _run.allows(&"dodge"), "No dodge in town before it is handed over")
	await _play_to(S.WAIT_ENEMY)
	_send_action(&"dodge")
	_press(&"dodge")
	await _frames(4)
	assert_true(not _hero.is_dodging and not _run.allows(&"dodge"), "Early dodge input is ignored")
	_spawn_wave()
	_bring_near(_run.data.attack_near + 3.0)
	await _frames(5)
	assert_true(_run.step == S.WAIT_ENEMY, "Out of reach the attack waits")
	_bring_near(_run.data.attack_near - 1.0)
	assert_true(await _until(func() -> bool: return _run.step == S.FIRST_ATTACK, 2.0), "An enemy near brings the attack")
	var from := TimeManager.pausable_real_time
	assert_true(_run.allows(&"attack") and not _run.allows(&"dodge") and not _run.stage.is_fight_frozen(), "It can be hit at once, the dash not there yet")
	assert_true(await _until(func() -> bool: return _run.step == S.WAIT_DASH, _run.data.attack_hint + 1.0), "The hint goes by itself")
	var waited := TimeManager.pausable_real_time - from
	assert_true(waited >= 3.0 and waited <= 4.2, "3 to 4 seconds later: %.1f s" % waited)
	assert_true(_run._later_groups.size() == 10 and _wm.spawn_group == 3, "Wave 1 comes in three groups of five")
	assert_true(_run.allows(&"attack") and _run.allows(&"move_up") and not _run.allows(&"dodge") and not _run.holds_clicks(), "The first group is fought without the dash")
	_bring_second_group(_run.data.attack_near + 3.0)
	await _frames(5)
	assert_true(_run.step == S.WAIT_DASH, "The dash waits for the second group")
	_bring_second_group(_run.data.attack_near - 1.0)
	assert_true(await _until(func() -> bool: return _run.step == S.DASH, 2.0) and _wm.current_wave == 1 and _wm.wave_state == Enums.WaveState.COMBAT, "The second group near brings the dash")
	assert_true(_run.gift == S.GIFT_DASH and not _run.stage.is_fight_frozen(), "It is handed over as the fight goes on")
	assert_true(_run.allows(&"attack") and _run.allows(&"move_up") and not _run.allows(&"dodge") and not _run.holds_clicks(), "Only the dash waits for it to land")
	await _frames(3)
	assert_true(not _pointer()._has_target, "Nothing is lit")
	assert_true(await _until(func() -> bool: return _run.step == S.ATTACK, 4.0), "Landed, the wave goes on with no dash lesson")
	assert_true(_run.allows(&"dodge") and not _run.stage.is_fight_frozen(), "The dash is free to use")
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
	assert_true(_run.stage.is_fight_frozen() and not TimeManager.is_paused and not _run.allows(&"move_up"), "The fight waits however long the player takes to buy")
	await _play_to(S.CARD_PASSIVE)
	assert_true(_steps.find(S.CARD_PASSIVE) < _steps.find(S.CARD_TOWER) or not _steps.has(S.CARD_TOWER), "The passive card comes before the tower's")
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
	await _play_to(S.COUNTDOWN2)
	assert_true(tower.level == 2, "The card raised it once the view was on it")
	assert_true(_rs.skill_state.passive.has(&"aftershock"), "The passive skill is held")
	assert_true(_run.step == S.COUNTDOWN2 and not _hero.town_state.in_town, "Then wave 2 is called from outside the gate")
	await _close()


func test_wave_one_health() -> void:
	print("\n[CASE] test_wave_one_health")
	await _open()
	await _play_to(S.WATCH_WAVE1)
	assert_true(_hero.health.hp == _hero.health.max_hp, "The commander starts wave 1 with full HP")
	assert_true(not _run.allows(&"move_up") and not _run.allows(&"attack"), "It stands still while the view is away")
	assert_true(_wm.spawn_queue.size() + _enemies().size() == 15, "Fifteen skeletons come")
	await _play_to(S.ATTACK)
	for i in 50:
		_hero.health.take_damage(DamageInfo.new(25, Enums.DamageType.PHYSICAL))
	assert_true(_hero.health.hp == ceili(_hero.health.max_hp * _run.data.hero_floor_hp), "Fifty hits leave it at the floor")
	await _close()


func test_wave_one_cleared_before_the_dash() -> void:
	print("\n[CASE] test_wave_one_cleared_before_the_dash")
	await _open()
	await _play_to(S.WAIT_ENEMY)
	_spawn_wave()
	_kill_all()
	assert_true(await _until(func() -> bool: return _run.step == S.DASH, 3.0), "With nobody left to hit, the dash is still handed over, step=%s" % _run.step)
	assert_true(not BeginnerRun.is_learned(BeginnerRun._once_key(S.FIRST_ATTACK)), "The attack is taught in the next run instead")
	await _play_to(S.COUNTDOWN2)
	assert_true(_run.step == S.COUNTDOWN2, "One dash goes on to the wave 2 countdown")
	await _close()


func test_dash_learned_before() -> void:
	print("\n[CASE] test_dash_learned_before")
	await _open()
	BeginnerRun.mark_learned(BeginnerRun._once_key(S.DASH))
	_run._handed.append(S.GIFT_DASH)
	await _play_to(S.WAIT_DASH)
	assert_true(await _until(func() -> bool: return _run.step == S.ATTACK, 1.0) and _run.gift == &"", "An account that has the dash waits for nothing, step=%s" % _run.step)
	assert_true(_run.allows(&"dodge"), "And can use it all along")
	await _close()


## The arrow under the speed buttons gives the break it shows in more time, once.
func test_reminder_in_break() -> void:
	print("\n[CASE] test_reminder_in_break")
	await _open()
	# The cards lesson would take the arrow away before the break.
	BeginnerRun.mark_learned(S.LESSON_CARDS)
	await _play_to(S.ATTACK)
	var reminders := _arrows().reminders()
	for id: StringName in [PlayReminders.CALL, PlayReminders.WEATHER]:
		reminders.skip_for_run(id)
	reminders.make_due(PlayReminders.SPEED)
	await _wait_unpaused(0.6)
	assert_true(_arrows().showing() == &"", "Due in the fight, it waits")
	await _play_to(S.COUNTDOWN2)
	assert_true(await _until(func() -> bool: return _arrows().showing() == PlayReminders.SPEED, 2.0), "It comes in the break")
	var rest := _run.data.remind_break
	assert_true(_wm.wave_timer > rest - 1.0 and _wm.wave_timer <= rest, "And raises it: %.2f" % _wm.wave_timer)
	await _frames(20)
	assert_true(_wm.wave_timer < rest, "Once only: %.2f" % _wm.wave_timer)
	_wm.wave_timer = 0.1
	assert_true(await _until(func() -> bool: return _wm.wave_state != Enums.WaveState.PREP, 3.0), "The next wave comes")
	assert_true(await _until(func() -> bool: return _arrows().showing() == &"", 1.0) and reminders.is_done(PlayReminders.SPEED), "The arrow goes with the break")
	await _close()


## The third-person view has no arrow: one that is up hides with the switch and is back after it.
func test_reminder_in_third_person() -> void:
	print("\n[CASE] test_reminder_in_third_person")
	if PhoneInput.enabled:
		return
	await _open()
	await _play_to(S.FREE)
	var arrows := _arrows()
	var reminders := arrows.reminders()
	for id: StringName in [PlayReminders.CALL, PlayReminders.WEATHER, PlayReminders.VIEW]:
		reminders.skip_for_run(id)
	await _fight_to(3)
	_kill_all()
	await _until(func() -> bool: return _wm.wave_state == Enums.WaveState.PREP)
	if _hero.town_state.in_town:
		_gate()
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	_play(S.VIEW)
	await _frames(3)
	reminders.end_gap()
	reminders.make_due(PlayReminders.SPEED)
	await _wait_unpaused(0.5)
	assert_true(rig.is_third_person() and arrows.showing() == &"" and not arrows.visible, "Due in the third-person view, it does not come")
	_play(S.VIEW)
	assert_true(await _until(func() -> bool: return arrows.visible and arrows.showing() == PlayReminders.SPEED, 2.0) and not rig.is_third_person(), "It comes once the view is from above")
	await _wait_unpaused(0.3)
	var left := reminders._shown_until - TimeManager.pausable_real_time
	_play(S.VIEW)
	await _wait_unpaused(1.0)
	assert_true(rig.is_third_person() and not arrows.visible and not ReminderArrows.holds_alerts(get_tree()), "The switch hides it, and the alerts no longer wait for it")
	_play(S.VIEW)
	await _frames(3)
	var now_left := reminders._shown_until - TimeManager.pausable_real_time
	assert_true(arrows.visible and arrows.showing() == PlayReminders.SPEED and absf(left - now_left) < 0.2, "Switched back it is there again, with the time it had left (%.2f, %.2f)" % [left, now_left])
	_play(S.VIEW)
	await _frames(3)
	_wm.wave_timer = 0.1
	assert_true(await _until(func() -> bool: return _wm.wave_state != Enums.WaveState.PREP and arrows.showing() == &"", 4.0) and not reminders.is_done(PlayReminders.SPEED), "The break ends while it is hidden: it still counts as not reminded")
	_play(S.VIEW)
	await _frames(3)
	assert_true(not arrows.visible, "Nothing comes in the fight")
	_kill_all()
	await _frames(4)
	if _wm.wave_state != Enums.WaveState.PREP:
		# Not every wave has a break after it.
		_wm._enter_prep(_wm.current_wave, 0)
	assert_true(await _until(func() -> bool: return arrows.visible and arrows.showing() == PlayReminders.SPEED, 3.0), "The next break brings it")
	await _close()


## Leaves one unit of wave 1 this far from the commander.
func _leave_one(distance: float) -> void:
	_spawn_wave()
	var foes := _enemies()
	foes[0].global_position = _hero.global_position + Vector3(distance, 0.0, 0.0)
	for unit: Enemy in foes.slice(1):
		unit.health.take_damage(DamageInfo.true_damage(999999))


## The speed buttons and the weather are reminded by an arrow once in every run, the early call in every break until
## the account has called five waves early. None stops the fight.
func test_reminders() -> void:
	print("\n[CASE] test_reminders")
	await _open()
	await _play_to(S.ATTACK)
	assert_true(S.ATTACK in _steps and not _run.stage.is_fight_frozen(), "Wave 1 has no speed lesson")
	var reminders := _arrows().reminders()
	assert_true(reminders != null and reminders.showing() == &"", "The reminders watch in the beginner run, nothing shows yet")
	var data := _run.data
	# Fed by hand from here on.
	_arrows().set_process(false)
	reminders.new_break()
	reminders.make_due(PlayReminders.CALL)
	reminders.make_due(PlayReminders.SPEED, 1.0)
	reminders.end_gap()
	reminders.update({PlayReminders.SPEED: true, PlayReminders.CALL: true}, {}, true)
	assert_true(reminders.showing() == PlayReminders.SPEED, "What is reminded once goes before the call")
	reminders.update({PlayReminders.SPEED: true, PlayReminders.CALL: true}, {PlayReminders.SPEED: true}, true)
	assert_true(reminders.showing() == &"" and BeginnerRun.is_learned(PlayReminders.LEARNED[PlayReminders.SPEED]), "Used, its arrow goes, never to come back for the account")
	reminders.make_due(PlayReminders.CALL)
	reminders.update({PlayReminders.CALL: true}, {}, true)
	assert_true(reminders.showing() == &"", "A break that had another arrow has none for the call")
	reminders.new_break()
	reminders.make_due(PlayReminders.CALL)
	reminders.update({PlayReminders.CALL: true}, {}, true)
	assert_true(reminders.showing() == PlayReminders.CALL, "The next one has, whatever the gap between the others")
	reminders.end_showing()
	reminders.update({PlayReminders.CALL: true}, {}, true)
	reminders.update({PlayReminders.CALL: true}, {}, true)
	assert_true(reminders.showing() == &"" and not reminders.is_done(PlayReminders.CALL), "Unused, it goes after its time, and stays away for this break")
	reminders.new_break()
	reminders.make_due(PlayReminders.CALL)
	reminders.update({PlayReminders.CALL: true}, {}, true)
	assert_true(reminders.showing() == &"", "The break after its turn is left free")
	reminders.new_break()
	reminders.make_due(PlayReminders.CALL)
	reminders.update({PlayReminders.CALL: true}, {}, true)
	reminders.give_way()
	reminders.update({PlayReminders.CALL: true}, {}, true)
	assert_true(reminders.showing() == &"", "A lesson takes its arrow down for the rest of the break")
	reminders.new_break()
	reminders.note_break_left(0.4)
	reminders.update({PlayReminders.CALL: true}, {}, true)
	assert_true(reminders.showing() == &"", "The next break starts without it")
	await _wait_unpaused(0.3)
	reminders.update({PlayReminders.CALL: true}, {}, false)
	assert_true(reminders.showing() == &"", "Time in which something else has the player does not count")
	await _wait_unpaused(0.3)
	reminders.update({PlayReminders.CALL: true}, {}, true)
	assert_true(reminders.showing() == PlayReminders.CALL, "Its turn was not used up: half of a short break later it is there again")
	reminders.update({PlayReminders.CALL: true}, {PlayReminders.CALL: true}, true)
	assert_true(reminders.showing() == &"" and reminders.calls() == 1 and not reminders.is_done(PlayReminders.CALL), "One call takes it down but is not a habit yet")
	var next_run := PlayReminders.new(data)
	assert_true(next_run.calls() == 1 and not next_run.is_done(PlayReminders.CALL) and next_run.is_done(PlayReminders.SPEED), "The next run counts on, and never reminds of the used one")
	for i in data.remind_calls - 1:
		assert_true(not next_run.is_done(PlayReminders.CALL), "Reminded after %d calls" % next_run.calls())
		next_run.update({}, {PlayReminders.CALL: true}, true)
	assert_true(data.remind_calls == 5 and next_run.is_done(PlayReminders.CALL) and PlayReminders.new(data).is_done(PlayReminders.CALL), "After five early calls the account is not reminded again")
	await _close()


func _arrows() -> ReminderArrows:
	return get_tree().current_scene.find_child("ReminderArrows", true, false) as ReminderArrows


func test_potions() -> void:
	print("\n[CASE] test_potions")
	await _open()
	await _play_to(S.FREE)
	var bag: TownSupplies = _hero.town_supplies
	var health: HealthComponent = _hero.health
	health.take_damage(DamageInfo.true_damage(ceili(health.max_hp * 0.6)))
	await _wait_unpaused(1.0)
	assert_true(_run.step == S.FREE and not BeginnerRun.is_learned(S.GIFT_POTION), "Low HP alone hands nothing over")
	health.heal(9999)
	var potions := bag.potions
	# Whether anything stood still while the potion was on its way.
	var froze: Array[bool] = [false]
	_run.gift_changed.connect(func(_gift: StringName) -> void: froze[0] = froze[0] or (_run.step == S.GIFT_POTION and _run.stage.is_fight_frozen()))
	await _start_boss_fight()
	assert_true(await _until(func() -> bool: return S.GIFT_POTION in _steps, 3.0), "The first boss, once it has come in, brings the potion")
	assert_true(await _until(func() -> bool: return _run.step == S.FREE, 4.0) and bag.potions == potions + 1, "It lands in the bag and the run goes on")
	assert_true(not froze[0] and not _run.stage.is_fight_frozen() and BeginnerRun.is_learned(S.GIFT_POTION), "The fight never stopped for it, once for the account")
	await _wait_unpaused(1.0)
	assert_true(_steps.count(S.GIFT_POTION) == 1 and bag.potions == potions + 1, "A second time nothing is handed over")
	await _close()


## The Fortress down to its Mithril mark in a wave: the lesson waits for the break after that wave, hands the
## Mithril over and points a hand at the repair for a moment, whether it is used or not.
func test_mithril() -> void:
	print("\n[CASE] test_mithril")
	await _open()
	await _play_to(S.FREE)
	var wall := _run.stage.fortress()
	wall.health.take_damage(DamageInfo.true_damage(ceili(wall.get_max_hp() * (1.0 - _run.data.mithril_at)) + 1))
	await _wait_unpaused(1.0)
	assert_true(_wm.wave_state == Enums.WaveState.COMBAT and _run.step != S.GIFT_MITHRIL, "In the wave the Mithril lesson waits")
	var came := await _until(func() -> bool:
		if _wm.wave_state == Enums.WaveState.COMBAT:
			_spawn_wave()
			_kill_all()
		return _run.step == S.GIFT_MITHRIL, 12.0)
	assert_true(came, "The break after it brings the Mithril lesson")
	assert_true(not _wm.clock_held and not _run.stage.is_fight_frozen() and not _run.holds_clicks(), "Nothing stops for it")
	assert_true(_run.gift != &"" and not (_gift_hud().get_node(^"%Dim") as Control).visible, "The Mithril flies to the bag over a bright screen")
	await _until(func() -> bool: return _run.gift == &"", 4.0)
	_hero.global_position = _run.stage.repair_spot() + (_run.stage.repair_spot() - wall.global_position).normalized() * 12.0
	assert_true(await _until(_hand_shows, 2.0) and _rs.mithril >= GameConfig.repair_mithril_cost, "It lands, and a hand points at the repair wherever the commander is")
	assert_true(_hand_at(_pointer().fortress_repair) and _is_bright(), "At its button, over a screen that stays bright")
	assert_true(S.HELD.all(func(action: StringName) -> bool: return _run.allows(action)) and not _run.holds_clicks(), "Every key and click goes on working")
	var hp := wall.get_hp()
	var from := TimeManager.pausable_real_time
	assert_true(await _until(func() -> bool: return _run.step != S.GIFT_MITHRIL, 8.0) and wall.get_hp() == hp, "It is done with nothing repaired")
	assert_true(TimeManager.pausable_real_time - from <= _run.data.hand_time + 0.1, "After %.1f s at most" % _run.data.hand_time)
	await _frames(10)
	assert_true(not _hand_shows() and BeginnerRun.is_learned(S.GIFT_MITHRIL), "The hand is gone, and it never comes again")
	_hero.global_position = _run.stage.repair_spot()
	await _press_repair()
	assert_true(await _until(func() -> bool: return wall.get_hp() > hp, 3.0), "The repair works later as always")
	await _close()


func _gift_hud() -> BeginnerGift:
	return get_tree().current_scene.find_child("BeginnerGift", true, false) as BeginnerGift


func _hand_shows() -> bool:
	return _pointer()._hand.is_visible_in_tree()


## The fingertip rests on the edge of this button.
func _hand_at(button: Control) -> bool:
	return button.get_global_rect().grow(4.0).has_point(_pointer().get_global_transform() * _pointer()._hand.point_at)


func _is_bright() -> bool:
	return not _pointer()._has_target and _pointer()._strength == 0.0


func test_smithy_hand() -> void:
	print("\n[CASE] test_smithy_hand")
	await _open(false)
	_leave_campaign()
	BeginnerRun.mark_learned(S.LESSON_WEAPON)
	var weapon: StringName = GameConfig.boss_drop_weapons[0]
	_rs.grant_weapon(weapon)
	_rs.set_weapon_durability(weapon, 5)
	_wm.start_prep()
	_run.stage.put_in_town()
	await _frames(3)
	var panel := _pointer().smithy_panel
	EventBus.town_stall_requested.emit(TownArea.STALL_SMITHY)
	assert_true(await _until(func() -> bool: return _run.step == S.GIFT_SMITHY, 5.0), "The smithy opened with a worn weapon brings its Mithril")
	assert_true(not _run.stage.is_fight_frozen() and not _run.holds_clicks() and not (_gift_hud().get_node(^"%Dim") as Control).visible, "Nothing stops for it, the screen stays bright")
	assert_true(await _until(_hand_shows, 5.0) and _rs.mithril >= _rs.repair_full_cost(weapon), "Then a hand points at the full repair")
	assert_true(_hand_at(panel.call(&"get_button", weapon, &"RepairFull")) and _is_bright(), "At its button, over a screen that stays bright")
	assert_true(await _until(func() -> bool: return _run.step != S.GIFT_SMITHY, 8.0), "Once, for a moment")
	assert_true(_rs.get_durability(weapon) == 5 and panel.visible and BeginnerRun.is_learned(S.GIFT_SMITHY), "The weapon need not be mended, the smithy stays open")
	panel.hide()
	EventBus.town_stall_requested.emit(TownArea.STALL_SMITHY)
	await _frames(20)
	assert_true(_run.step != S.GIFT_SMITHY and not _hand_shows(), "Opened again, no hand comes")
	await _close()


func test_battle_cry_on_the_move() -> void:
	print("\n[CASE] test_battle_cry_on_the_move")
	await _open()
	await _play_to(S.TAUNT)
	assert_true(_run.gift == S.GIFT_BATTLE_CRY and not _run.stage.is_fight_frozen(), "Wave 2 within reach, the Battlecry is handed over as the fight goes on")
	assert_true(_run.allows(&"attack") and not _run.allows(&"battle_cry"), "Only the Battlecry waits for it to land")
	assert_true(await _until(func() -> bool: return _run.step == S.FREE, 4.0), "Landed, the opening goes on with no Battlecry or skill lesson")
	assert_true(_run.allows(&"battle_cry") and not _run.stage.is_fight_frozen(), "The Battlecry is free to use")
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
	assert_true(moved.is_empty() and _run.step == S.COUNTDOWN, "No lesson before wave 1 can be overtaken by a wave %s" % [moved])
	await _play_to(S.COUNTDOWN2)
	assert_true(_wm.current_wave == 1 and not _wm.clock_held, "The break before wave 2 runs on its clock")
	_wm._tick_clock(300.0)
	assert_true(_wm.current_wave == 2 and await _until(func() -> bool: return _run.step == S.WATCH_WAVE2, 3.0), "And the run follows when it brings the wave")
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
			# An Undead stands up again: here it stays down.
			unit.revives_used = unit.data.revive_count
			unit.health.take_damage(DamageInfo.true_damage(999999))
	_boss().spawn_grace = false
	_boss().is_in_spawn_zone = false


## Past the campaign: swords wear, and the smithy is open.
func _leave_campaign() -> void:
	SaveManager.mark_campaign_done()
	_rs.mode = GameModeData.load_mode(GameModeData.ENDLESS)


## The campaign's first sword comes from a boss on waves 6 to 10: here the one of wave 5 has one already.
func _put_sword_on_wave_five() -> void:
	_rs.mode = _rs.mode.duplicate()
	_rs.mode.sure_boss_sword = false
	_rs.mode.first_sword_boss = 1


## Wave 5 of the campaign leaves no sword: the guide ends with the wave, and nothing is told about changing weapons.
func _check_no_sword(how: String) -> void:
	assert_true(await _until(func() -> bool: return not _run.is_active(), 10.0) and RunLoader.beginner_done(), "%s: the guide ends with wave 5, for the whole account" % how)
	await _wait_unpaused(1.0)
	assert_true(_rs.boss_weapon_by_wave.is_empty() and _rs.dropped_weapons.is_empty() and not S.WHEEL_SWAP in _steps, "%s: its boss leaves no sword, so no lesson about changing it" % how)
	assert_true(not _wm.clock_held and not _run.stage.is_fight_frozen(), "%s: the run is a normal one" % how)


## The first boss of the run brings the wheel; so early it always stops on a B card. The player lets it stop and goes on: its skill goes into a slot.
func _go_through_wheel(how: String) -> void:
	var wheel := get_tree().get_first_node_in_group(&"boss_wheel_service") as BossWheelService
	var screen := get_tree().current_scene.find_child("BossWheel", true, false) as BossWheelScreen
	assert_true(await _until(func() -> bool: return wheel.is_open(), 6.0) and TimeManager.is_paused and screen.is_open(), "%s: the first boss brings the skill wheel" % how)
	assert_true(SkillCard.tier_of(wheel._result.get("card", &"")) == RewardConfig.Tier.B, "%s: with a B card" % how)
	screen.skip()
	await _until(func() -> bool: return screen.is_done(), 4.0)
	var won := SkillCard.skill_of(wheel._result.get("card", &""))
	screen.leave()
	if screen.is_swap():
		await _until(func() -> bool: return screen._swap.is_waiting(), 4.0)
		screen._swap.choose(0)
	assert_true(await _until(func() -> bool: return not wheel.is_open() and not TimeManager.is_paused, 4.0), "%s: closed, the game goes on" % how)
	assert_true((get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner).state.active.has(won), "%s: with the skill in a slot" % how)


func _check_weapon_lesson(how: String) -> void:
	var drops := get_tree().get_first_node_in_group(&"sword_drops") as SwordDropManager
	assert_true(await _until(func() -> bool: return not drops.swords().is_empty() and drops.swords()[0].is_planted(), 12.0), "%s: the boss leaves a sword in the ground" % how)
	var id: StringName = _rs.boss_weapon_by_wave.get(5, &"")
	assert_true(_rs.equipped_weapon == RunState.BASE_WEAPON and RunLoader.beginner_done(), "%s: the account is done before it is pulled out" % how)
	await _go_through_wheel(how)
	_hero.global_position = drops.swords()[0].global_position + Vector3(1.4, 0.05, 0.0)
	assert_true(await _until(func() -> bool: return _rs.equipped_weapon == id and not drops.is_drawing(), 20.0), "%s: pulled out, it is in hand" % how)
	assert_true(_run.step == S.OFF, "%s: first the player has a moment with it" % how)
	assert_true(await _until(func() -> bool: return _run.step == S.WHEEL_SWAP, 8.0) and _rs.equipped_weapon == RunState.BASE_WEAPON, "%s: then the lesson about changing weapons starts from the old one" % how)
	assert_true(_rs.get_max_durability(id) == 0 and not _rs.is_weapon_broken(id), "%s: in the campaign it never wears" % how)
	assert_true(not _wm.clock_held and not _run.stage.is_fight_frozen(), "%s: the break's clock runs through the weapon lesson" % how)
	var clock := _wm.wave_timer
	var swap := _hero.get_node(^"WeaponSwap") as WeaponSwap
	swap.press()
	swap.release()
	assert_true(_rs.equipped_weapon == RunState.BASE_WEAPON, "%s: a tap does nothing while the wheel is taught" % how)
	_play(S.WHEEL_SWAP)
	assert_true(await _until(func() -> bool: return S.CALL_WAVE in _steps, 6.0) and _rs.equipped_weapon == id, "%s: the new weapon is shown in hand" % how)
	assert_true(_wm.wave_timer < clock, "%s: it gives no extra time" % how)
	assert_true(_pointer()._buys.is_empty() and (_pointer().start_button as Button).visible, "%s: the button that calls the next wave shows, with no arrow" % how)
	assert_true(await _until(func() -> bool: return not _run.is_active(), 5.0) and _wm.current_wave == 5, "%s: the lesson is over before wave 6" % how)
	assert_true(not _wm.clock_held and _rs.equipped_weapon == id, "%s: then the run is a normal one, the weapon still in hand" % how)


func test_wave_two() -> void:
	print("\n[CASE] test_wave_two")
	await _open()
	await _play_to(S.COUNTDOWN2)
	assert_true(_run.is_quiet() and not _wm.wait_for_early_call and not _pointer()._has_target, "The break before wave 2 shows nothing and waits for no call")
	assert_true(_wm.wave_timer > 0.0 and _wm.wave_timer <= GameConfig.cycle_early_warning + 0.01, "It is as short as in a normal run: %.2f (%s)" % [_wm.wave_timer, _arrows().showing()])
	var reminders := _arrows().reminders()
	reminders.skip_for_run(PlayReminders.SPEED)
	reminders.skip_for_run(PlayReminders.WEATHER)
	reminders.end_gap()
	reminders.make_due(PlayReminders.CALL)
	await _frames(6)
	assert_true(_arrows().showing() == &"", "The break after wave 1 had the cards lesson: no arrow for the early call in it")
	reminders.new_break()
	reminders.make_due(PlayReminders.CALL)
	assert_true(await _until(func() -> bool: return _arrows().showing() == PlayReminders.CALL, 2.0), "The next one has it")
	assert_true(_wm.wave_timer > _run.data.remind_break - 1.0 and _wm.wave_timer <= _run.data.remind_break and not _run.stage.is_fight_frozen(), "It raises the break, nothing stops: %.2f" % _wm.wave_timer)
	assert_true(await _until(func() -> bool: return _run.step == S.WATCH_WAVE2, _run.data.remind_break + 3.0), "Its clock runs out and wave 2 comes by itself")
	await _play_to(S.WATCH_WAVE2)
	_play(S.VIEW)
	assert_true(not get_tree().get_first_node_in_group(&"camera_rig").is_third_person_chosen(), "T cannot interrupt the wave 2 preview")
	assert_true(_wm.generate_wave_composition(2).size() > 8 and _wm.wave_script.get_wave(2) == (load("res://data/waves/wave_script.tres") as WaveScript).get_wave(2), "Wave 2 has the units of a real run")
	await _play_to(S.WAIT_CRY)
	assert_true(not _run.allows(&"battle_cry"), "The Battlecry is not there before its lesson")
	_spawn_wave()
	_bring_near(2.0)
	assert_true(await _until(func() -> bool: return _run.step == S.TAUNT, 3.0), "The first enemy within reach brings the Battlecry")
	assert_true(await _play_to(S.FREE) and BeginnerRun.is_learned(S.LESSON_BASICS) == BeginnerRun.cards_learned(), "It ends the opening once the cards are learned")
	assert_true(not _wm.clock_held and not _run.stage.is_fight_frozen(), "The wave and its clock go on")
	await _check_wave_three_view()
	await _close()


## From wave 3 on a computer, a note asks for the third-person view until it is tried once.
func _check_wave_three_view() -> void:
	# It waits its turn among the reminders: the others are used, and the wait is cut.
	for id: StringName in [PlayReminders.SPEED, PlayReminders.CALL, PlayReminders.WEATHER]:
		_arrows().reminders().skip_for_run(id)
	var after := RunLoader.beginner_data().remind_after
	RunLoader.beginner_data().remind_after = 0.0
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	var toast := get_tree().current_scene.find_child("BeginnerViewToast", true, false) as Control
	_view_key(true)
	_view_key(false)
	assert_true(not rig.is_third_person_chosen() and not toast.visible, "Camera stays locked through the rest of wave 2")
	await _fight_to(3)
	if _hero.town_state.in_town:
		_gate()
	_arrows().reminders().end_gap()
	await _wait_unpaused(0.6)
	assert_true(not toast.visible, "The camera note waits for the break")
	_kill_all()
	await _until(func() -> bool: return _wm.wave_state == Enums.WaveState.PREP)
	await _wait_unpaused(0.6)
	if not PhoneInput.enabled:
		# The cards that rise for a quick buy go first.
		await _until(func() -> bool: return toast.visible, 8.0)
	RunLoader.beginner_data().remind_after = after
	assert_true(toast.visible != PhoneInput.enabled and _run.step == S.FREE, "The break after wave 3 shows the camera note on a computer only")
	if PhoneInput.enabled:
		return
	var tray := _pointer().reward_pick as RewardTray
	tray.expand()
	await _frames(2)
	assert_true(tray.opened and not toast.visible, "It is gone at once while the drawer is open")
	await _wait_unpaused(0.4)
	tray.collapse()
	await _wait_unpaused(0.6)
	assert_true(toast.visible and _arrows().showing() == PlayReminders.VIEW, "And back once it is shut")
	_play(S.VIEW)
	await _frames(3)
	assert_true(rig.is_third_person_chosen() and BeginnerRun.is_learned(BeginnerViewToast.LESSON), "Trying the view once is enough")
	await _wait_unpaused(0.5)
	assert_true(not toast.visible, "The note goes for good")
	var drawer := _pointer().reward_pick as RewardTray
	if not drawer.opened:
		_click_practice(drawer.tab)
	await _wait_unpaused(0.5)
	assert_true(drawer.opened and not rig.is_cursor_captured(), "Opening the tray in chase view leaves its controls available")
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
	assert_true(not drawer.opened and rig.is_cursor_captured(), "Closing the tray restores desktop mouse look")
	_play(S.VIEW_BACK)
	await _frames(3)
	assert_true(not rig.is_third_person() and not rig.is_cursor_captured(), "Returning overhead frees the mouse")


## Wave 2 cleared before it came within reach: the Battlecry is handed over all the same.
func test_wave_two_cleared_early() -> void:
	print("\n[CASE] test_wave_two_cleared_early")
	await _open()
	await _play_to(S.WAIT_CRY)
	_spawn_wave()
	_kill_all()
	assert_true(await _until(func() -> bool: return _run.step == S.TAUNT, 4.0), "The cleared wave still brings the Battlecry")
	assert_true(await _play_to(S.FREE), "And the opening ends")
	assert_true(not _wm.clock_held and _wm.wave_timer > 0.0, "The clock to wave 3 runs")
	await _close()


func test_boss_in_the_hazard_room() -> void:
	print("\n[CASE] test_boss_in_the_hazard_room")
	await _open()
	await _start_boss_fight()
	_put_sword_on_wave_five()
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
	_put_sword_on_wave_five()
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
	var bare := GameConfig.armorless_boss_last_wave
	GameConfig.armorless_boss_last_wave = 0
	await _open()
	_shows_armor = false
	await _start_boss_fight()
	GameConfig.armorless_boss_last_wave = bare
	# Left to walk, it reaches the commander who stands here reading, and takes both into the Hazard room.
	_boss().set_physics_process(false)
	card = get_tree().current_scene.find_child("BossArmorIntro", true, false) as BossArmorIntro
	await _wait_unpaused(1.5)
	assert_true(not card.visible, "The fight goes on for two seconds first")
	assert_true(await _until(func() -> bool: return card.visible, 4.0) and TimeManager.is_paused, "Then the card shows and the game freezes")
	assert_true(not card._asking and card._notice.modulate.a < 0.5, "It first lights the armour bar alone")
	assert_true(int(card._shader.get_shader_parameter(&"shape_count")) == 1, "Nothing else is lit, no ring by the boss's name")
	var shown_at := TimeManager.real_time
	var swallowed := true
	while not card._asking and TimeManager.real_time - shown_at < 3.0:
		_press_key(KEY_SPACE)
		swallowed = swallowed and card.visible and TimeManager.has_pause_reason(TimeManager.REASON_BOSS_ARMOR)
		await _frames(1)
	var locked := TimeManager.real_time - shown_at
	assert_true(swallowed and locked > 0.85 and locked < 1.4, "For a second no press closes it (%.2f s)" % locked)
	assert_true(card._asking and card._notice.modulate.a > 0.95, "Then the whole notice is up and asks for any key, button or tap")
	await _until(func() -> bool: return false, 2.0)
	assert_true(card.visible and TimeManager.is_paused, "It waits for the player, the game frozen")
	var resisted: Enums.DamageType = (_boss().data as BossData).resisted_types[0]
	_check_resist_lesson(card, resisted)
	_press_key(KEY_SPACE)
	await _frames(1)
	assert_true(not TimeManager.is_paused and SaveManager.has_seen_guide_page(BossArmorIntro.SEEN_KEYS[resisted]), "A key closes it, the fight goes on, and it comes once per account")
	var other := Enums.DamageType.MAGIC if resisted == Enums.DamageType.PHYSICAL else Enums.DamageType.PHYSICAL
	assert_true(not SaveManager.has_seen_guide_page(BossArmorIntro.SEEN_KEYS[other]) and card._unknown_boss() == null, "A boss of the same kind has nothing new, the other lesson is still to come")
	await _until(func() -> bool: return not card.visible, 2.0)
	var second := _boss().data.duplicate() as BossData
	second.resisted_types = [other]
	_boss().data = second
	card._on_state_changed(&"BOSS_COMBAT")
	assert_true(await _until(func() -> bool: return card.visible, 6.0) and SaveManager.has_seen_guide_page(BossArmorIntro.SEEN_KEYS[other]), "The first boss that resists the other type brings its own lesson")
	await _frames(3)
	_check_resist_lesson(card, other)
	await _close()


## The lesson about bosses that resist a type: names it, and shows the active skills of the other type only.
func _check_resist_lesson(card: BossArmorIntro, resisted: Enums.DamageType) -> void:
	var kind := Enums.damage_type_key(resisted)
	assert_true(card._resisted_sign.damage_type == resisted and card._full_sign.damage_type != resisted \
			and card._title.text.contains(card._type_name(resisted)), "%s: it names what this boss resists" % kind)
	var usable: Array[String] = []
	for data: SkillData in _run.stage.rewards().get_catalog():
		if data.kind == SkillData.Kind.ACTIVE and data.damage_type != resisted:
			usable.append(tr(data.name_key))
	var shown: Array[String] = []
	for cell in card._full_skills.get_children():
		shown.append((cell.get_child(1) as Label).text)
	usable.sort()
	shown.sort()
	assert_true(not shown.is_empty() and shown == usable, "%s: it shows every active skill that loses nothing on it, and no other (%d)" % [kind, shown.size()])
	var screen := card.get_global_rect()
	assert_true(screen.encloses((card.get_node(^"%Notice") as Control).get_global_rect()) and screen.encloses((card.get_node(^"%Frame") as Control).get_global_rect()), "%s: all of it on the screen" % kind)


func test_lost_on_wave_three() -> void:
	print("\n[CASE] test_lost_on_wave_three")
	await _open()
	await _fight_to(3)
	var summary := _rs.build_summary(&"FORTRESS_DESTROYED", _rs.get_run_result())
	SaveManager.record_run_end(summary)
	assert_true(RunLoader.beginner_done() and not RunLoader.build_player_config().beginner, "Losing after the final exit does not restart the opening")
	assert_true(int(SaveManager.get_section(SaveManager.PROFILE)["best_by_mode"]["campaign"]) == 2, "The two cleared waves are a campaign record")
	await _close()


func test_camera_after_town() -> void:
	print("\n[CASE] test_camera_after_town")
	if PhoneInput.enabled:
		return
	await _open()
	await _play_to(S.FREE)
	for id: StringName in [PlayReminders.SPEED, PlayReminders.CALL, PlayReminders.WEATHER]:
		_arrows().reminders().skip_for_run(id)
	var after := RunLoader.beginner_data().remind_after
	RunLoader.beginner_data().remind_after = 0.0
	_run.stage.put_in_town()
	await _fight_to(3)
	await _wait_unpaused(0.6)
	var toast := get_tree().current_scene.find_child("BeginnerViewToast", true, false) as Control
	assert_true(_hero.town_state.in_town and not toast.visible, "No camera note inside town where changing view is unavailable")
	_kill_all()
	await _until(func() -> bool: return _wm.wave_state == Enums.WaveState.PREP)
	_gate()
	_arrows().reminders().end_gap()
	await _wait_unpaused(0.6)
	await _until(func() -> bool: return toast.visible, 8.0)
	RunLoader.beginner_data().remind_after = after
	assert_true(_wm.current_wave == 3 and toast.visible, "Leaving town after the third wave shows the note")
	_play(S.VIEW)
	await _frames(3)
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	assert_true(rig.is_third_person() and BeginnerRun.is_learned(BeginnerViewToast.LESSON), "And chase can be tried")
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
	# The two runs have seeds of their own: neither gets a boss on wave 6.
	_wm.fixed_bosses = {5: &"gatebreaker", GameConfig.victory_wave: &"night_blade"}
	_wm.waves_cleared = 5
	_wm.current_wave = 6
	_wm.start_combat()
	var guided := _wave_six()
	await _close()
	await _open(false)
	_wm.set_physics_process(false)
	_wm.fixed_bosses = {5: &"gatebreaker", GameConfig.victory_wave: &"night_blade"}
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
	assert_true(told == [&"alert.low_hp_drink_phone" if PhoneInput.enabled else &"alert.low_hp_drink"], "Coming down to low HP reminds of the potion")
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
	await _play_to(S.ATTACK)
	_spawn_wave()
	var price: int = _run.data.cards_at_gold
	_gold.try_spend(_gold.gold)
	await _wait_unpaused(0.5)
	assert_true(_run.step != S.CARD_RISE and BeginnerRun.holds_drawer(get_tree()), "Without the gold, no cards lesson and no drawer")
	_gold.add(price, true, false)
	await _wait_unpaused(0.3)
	assert_true(_run.step == S.ATTACK and _wm.wave_state == Enums.WaveState.COMBAT, "With the gold it still waits for the wave to be over")
	_kill_all()
	assert_true(await _until(func() -> bool: return _run.step == S.CARD_RISE, 5.0), "The break after it brings the cards lesson")
	assert_true(_run.stage.is_fight_frozen(), "The fight waits under it")
	var tray := _pointer().reward_pick as RewardTray
	assert_true(not tray.opened and BeginnerRun.holds_drawer(get_tree()), "The first hand rises before the drawer can open")
	assert_true(tray.reduced_motion or tray.risen_rects().size() == 3, "All three real offers rise")
	assert_true(_pointer()._has_target, "The risen cards are highlighted")
	await _play_to(S.CARD_SKILL)
	assert_true(not BeginnerRun.holds_drawer(get_tree()), "The drawer unlocks after them")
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
	assert_true(TimeManager.is_paused and _run.step == before, "%s: the fourth skill freezes the game, over whatever the run is at" % how)
	assert_true(await _until(func() -> bool: return tray._swap._hand.point_at.is_finite(), 3.0), "%s: a hand shows what to press the first time" % how)
	var pointed: Array[int] = []
	await _until(func() -> bool:
		for i in 3:
			if i not in pointed and absf(tray._swap._hand.point_at.x - tray.get_swap_choices()[i].icon_centre().x) < 2.0:
				pointed.append(i)
		return pointed.size() == 3, 4.0)
	assert_true(pointed == [0, 1, 2], "%s: it goes through all three of them, got %s" % [how, pointed])
	assert_true(tray._swap._swap._note.visible and _gold.gold == gold, "The words say so too, before any gold is spent")
	assert_true(tray.get_swap_choices().size() == 3 and not tray.get_swap_choices()[1].disabled, "%s: choose a replacement directly" % how)
	tray._swap.choose(-1)
	assert_true(await _until(func() -> bool: return not TimeManager.is_paused, 3.0) and not BeginnerRun.is_learned(S.LESSON_SWAP) and _gold.gold == gold, "%s: closed without a choice, it is not learned" % how)
	await _swap_in(tray, 0, 1)
	assert_true(_run.stage.rewards().state.active[1] == ids[3] and _run.step == before and not TimeManager.is_paused, "%s: the new skill takes its place and the fight goes on" % how)
	assert_true(BeginnerRun.is_learned(S.LESSON_SWAP), "%s: done once, learned" % how)
	_offer([ids[4], ids[5], ids[1]])
	await _until(func() -> bool: return tray._picking < 0)
	tray._open_swap(0)
	await _until(func() -> bool: return tray._swap._swap.is_waiting())
	await _frames(2)
	assert_true(not tray._swap._swap._note.visible and not tray._swap._hand.point_at.is_finite(), "%s: the next time is a normal one" % how)
	tray._close_swap()
	assert_true(not TimeManager.is_paused, "%s: shut, nothing stays frozen" % how)
	await _check_passive_slot(tray, how)


## Buys the card at index in place of the held skill in slot, as a player would.
func _swap_in(tray: RewardTray, index: int, slot: int) -> void:
	tray._open_swap(index)
	await _until(func() -> bool: return tray._swap._swap.is_waiting(), 3.0)
	tray.get_swap_choices()[slot].pressed.emit()
	await _until(func() -> bool: return not TimeManager.is_paused, 3.0)
	await _frames(2)


## There is one passive slot, shown on the HUD: a free one is flown to, a taken one asks first.
func _check_passive_slot(tray: RewardTray, how: String) -> void:
	var cell := tray.passive_slots.get_child(0) as SkillCell
	var state := _run.stage.rewards().state
	# The cards lesson of the beginner run gave one.
	for id: StringName in state.passive:
		state.levels.erase(id)
	state.passive.fill(&"")
	EventBus.skill_slots_changed.emit(state.active, state.passive, state.levels)
	assert_true(cell.is_visible_in_tree() and cell.skill == null, "%s: the empty passive slot shows on the HUD" % how)
	_offer([&"kill_streak"])
	await _until(func() -> bool: return tray._picking < 0)
	tray._on_chosen(tray._offer[0], 0)
	assert_true(not TimeManager.is_paused and tray._landing == cell, "%s: the first passive flies to it, nothing stops" % how)
	assert_true(await _until(func() -> bool: return tray._picking < 0, 3.0) and cell.skill.id == &"kill_streak" and cell.modulate.a > 0.9, "%s: and shows there" % how)
	_offer([&"aftershock"])
	await _frames(2)
	assert_true(tray._offer[0]["needs_slot"], "%s: another one needs its place" % how)
	tray._open_swap(0)
	assert_true(tray.get_swap_choices().size() == 1 and tray._swap._swap._note.visible, "%s: the held one is shown, with the words that there is one slot" % how)
	tray._close_swap()
	await _swap_in(tray, 0, 0)
	assert_true(state.passive[0] == &"aftershock" and cell.skill.id == &"aftershock", "%s: the new passive takes the place" % how)


func test_fourth_skill() -> void:
	print("\n[CASE] test_fourth_skill")
	await _open()
	await _play_to(S.FREE)
	await _frames(3)
	await _check_fourth_skill("Wave 2")
	await _close()


## A sword pulled out after the break: its lesson comes over the wave, which goes on as ever, and makes room for a fall
## or a boss.
func test_weapon_lesson_in_a_fight() -> void:
	print("\n[CASE] test_weapon_lesson_in_a_fight")
	await _open(false)
	BeginnerRun.mark_learned(S.LESSON_CARDS)
	var reminders := _arrows().reminders()
	for id: StringName in [PlayReminders.SPEED, PlayReminders.WEATHER, PlayReminders.VIEW]:
		reminders.skip_for_run(id)
	_wm.start_combat()
	_spawn_wave()
	_kill_all()
	assert_true(await _until(func() -> bool: return _wm.wave_state == Enums.WaveState.PREP, 6.0), "The first break")
	_wm.wave_timer = 20.0
	reminders.make_due(PlayReminders.CALL)
	assert_true(await _until(func() -> bool: return _arrows().showing() == PlayReminders.CALL, 2.0), "The call has its arrow")
	_run._sword_wave = _wm.current_wave
	assert_true(await _until(func() -> bool: return _arrows().showing() == &"", 1.0) and _run.expects_weapon_lesson(), "A first sword in the ground takes it away")
	_wm.start_combat()
	_spawn_wave()
	assert_true(_wm.wave_state == Enums.WaveState.COMBAT, "The next wave is on")
	_rs.dropped_weapons.append(&"frost")
	_rs.take_dropped_weapon(&"frost")
	var at := TimeManager.pausable_real_time
	assert_true(await _until(func() -> bool: return _run.step == S.WHEEL_SWAP, 4.0) and _wm.wave_state == Enums.WaveState.COMBAT, "The lesson comes in the fight")
	assert_true(TimeManager.pausable_real_time - at >= 1.4, "After a moment with the sword")
	for action: StringName in [&"attack", &"battle_cry", &"dodge", &"skill_1", &"move_up", &"weapon_swap", &"use_potion"]:
		assert_true(_run.allows(action), "It holds nothing back: %s" % action)
	assert_true(not _run.holds_clicks() and not _run.stage.is_fight_frozen() and not TimeManager.is_paused, "The fight goes on")
	await _frames(3)
	assert_true((_pointer().material as ShaderMaterial).get_shader_parameter(&"highlight_only"), "On a screen as bright as ever")
	await _check_nothing_opens()
	_fall()
	assert_true(await _until(func() -> bool: return _run.step == S.OFF, 1.0) and _rs.equipped_weapon == &"frost" and not BeginnerRun.is_learned(S.LESSON_WEAPON), "A fall puts it off, the sword back in hand")
	assert_true(await _until(func() -> bool: return _run.overlay == S.REVIVE_PICK, 6.0), "The first fall is explained as ever")
	EventBus.revive_buff_pick_requested.emit(CommanderRevive.BUFF_NORMAL)
	await _until(func() -> bool: return not _hero.is_dead, 8.0)
	assert_true(await _until(func() -> bool: return _run.step == S.WHEEL_SWAP, 15.0), "Then the lesson is back")
	_wm.wave_state = Enums.WaveState.BOSS_INTRO
	_rs._current_state = &"BOSS_INTRO"
	await _frames(3)
	assert_true(_run.step == S.OFF and _rs.equipped_weapon == &"frost", "It makes room for a boss too, the sword in hand")
	await _wait_unpaused(2.0)
	assert_true(_run.step == S.OFF, "And stays away from it")
	_wm.wave_state = Enums.WaveState.COMBAT
	_rs._current_state = &"COMBAT"
	assert_true(await _until(func() -> bool: return _run.step == S.WHEEL_SWAP, 3.0), "Back once it fell")
	_play(S.WHEEL_SWAP)
	assert_true(await _until(func() -> bool: return BeginnerRun.is_learned(S.LESSON_WEAPON) and not _run.is_active(), 8.0) and _rs.equipped_weapon == &"frost", "Changed once, it is learned")
	await _close()


## While the lesson shows how to change weapons, no panel can be opened over it.
func _check_nothing_opens() -> void:
	var tray := _pointer().reward_pick as RewardTray
	var panels := get_tree().get_first_node_in_group(&"panel_host") as PanelHost
	assert_true(not _run.allows(&"character_status"), "The key of the character panel waits")
	tray.expand()
	panels._toggle_character()
	panels._show_fortress()
	panels._selection._select_slot(_run.stage.guided_slots()[0])
	EventBus.town_stall_requested.emit(TownArea.STALL_SMITHY)
	await _frames(2)
	assert_true(not tray.opened and not panels.is_any_open() and not TownStallPanel.is_any_open(get_tree()), "Neither the cards nor a panel opens over it")


## Left alone, the lesson about changing weapons is over after five seconds and never comes again.
func test_weapon_lesson_left_alone() -> void:
	print("\n[CASE] test_weapon_lesson_left_alone")
	await _open(false)
	BeginnerRun.mark_learned(S.LESSON_CARDS)
	_rs.dropped_weapons.append(&"frost")
	_rs.take_dropped_weapon(&"frost")
	assert_true(await _until(func() -> bool: return _run.step == S.WHEEL_SWAP and not _run.prompt_pending(), 5.0), "The lesson shows")
	var at := TimeManager.pausable_real_time
	await _wait_unpaused(3.0)
	assert_true(_pointer()._strength >= 1.0, "Lit all along")
	var swap := _hero.get_node(^"WeaponSwap") as WeaponSwap
	swap.press()
	await _wait_unpaused(2.6)
	assert_true(_run.step == S.WHEEL_SWAP, "It does not go while the key is held")
	swap.cancel()
	assert_true(await _until(func() -> bool: return _run.step == S.OFF, 1.0) and TimeManager.pausable_real_time - at >= 5.0, "Then its five seconds are over")
	assert_true(_rs.equipped_weapon == &"frost" and BeginnerRun.is_learned(S.LESSON_WEAPON) and swap.only_way == &"", "The sword is back in hand, and the lesson is done for the account")
	assert_true(not _run.expects_weapon_lesson(), "Nothing waits for it any more")
	await _wait_unpaused(2.5)
	assert_true(_run.step == S.OFF, "It does not come again")
	await _close()


func test_lessons_left_for_a_later_run() -> void:
	print("\n[CASE] test_lessons_left_for_a_later_run")
	await _open(false)
	assert_true(not _run.is_active() and not BeginnerRun.holds_drawer(get_tree()), "A later run opens without a guide")
	await _check_fourth_skill("Later run")
	_leave_campaign()
	_rs.dropped_weapons.append(&"frost")
	_rs.take_dropped_weapon(&"frost")
	assert_true(await _until(func() -> bool: return _run.step == S.WHEEL_SWAP, 8.0) and _rs.get_durability(&"frost") == _rs.get_max_durability(&"frost") and not _wm.clock_held, "It opens its lesson before the next wave, the clock running")
	_play(S.WHEEL_SWAP)
	assert_true(await _until(func() -> bool: return S.CALL_WAVE in _steps, 6.0), "Which goes on to calling the wave")
	assert_true(await _until(func() -> bool: return not _run.is_active(), 5.0) and not _wm.clock_held, "Then the run is a normal one again")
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
	# Watched for longer than two turns of a light that would come back.
	var pointer := _pointer()
	var turns := 0
	var was_lit := false
	var until := TimeManager.pausable_real_time + 2.0 * (pointer.frame_time + pointer.frame_pause) + 1.0
	while TimeManager.pausable_real_time < until:
		var lit := pointer._has_target and pointer._strength > 0.5
		if lit and not was_lit:
			turns += 1
		was_lit = lit
		await _frames(1)
	assert_true(turns == 1 and _hero.town_state.in_town, "The buff is lit once, however long the player stays inside (%d)" % turns)
	assert_true(_run.overlay == S.OFF and BeginnerRun.is_learned(S.LESSON_FALL), "And that ends the lesson")
	_kill_all()
	await _frames(4)
	_gate()
	await _frames(2)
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
	await _check_no_sword("After the fall")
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
	var tray := _pointer().reward_pick as RewardTray
	tray._open_swap(0)
	await _frames(3)
	assert_true(_run.step == S.FREE and TimeManager.is_paused, "Everything waits as a skill is replaced")
	tray._close_swap()
	_fall()
	await _frames(3)
	assert_true(_hero.is_dead and _run.step == S.FREE and not _run.stage.is_fight_frozen(), "Then it falls")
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
	for step: StringName in S.ORDER + S.CARD_LESSON + S.ASIDES + [S.REVIVE_PICK, S.REVIVE_BUFF]:
		if step in [S.FREE, S.WAIT_DASH, S.WAIT_CRY] + S.TRIGGERS:
			# Nothing shows in them, or something is only handed over.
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
	for step: StringName in [S.BUILD_ARROW, S.BUILD_CANNON, S.CARD_SKILL, S.CARD_PASSIVE, S.CARD_TOWER]:
		await _play_to(step)
		if _run.prompt_pending():
			assert_true(not pointer._has_target and pointer._strength == 0.0, "%s: no dimming during the gap" % step)
			await _until(func() -> bool: return not _run.prompt_pending() and not TimeManager.is_paused)
			await _frames(3)
		if S.CARD_STEPS.has(step) and not drawer.get(&"opened"):
			await _wait_unpaused(1.0)
			assert_true(pointer._lit[0].box.has_point((drawer.get(&"tab") as Control).get_global_rect().get_center()), "%s: first the drawer's tab is lit" % step)
			(drawer.get(&"tab") as Button).pressed.emit()
		await _wait_unpaused(1.2)
		assert_true(pointer._has_target and pointer._strength == 1.0, "%s: its place is lit and the rest dims" % step)
		assert_true(pointer._has_point(Vector2(5.0, 700.0)), "%s: the rest of the screen takes no click" % step)
		if step == S.CARD_SKILL:
			assert_true(pointer._clicks.size() == 4, "card_skill: the three cards and the reroll can be clicked")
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
	assert_true(hud.find_child("BeginnerPointer").frame_pause == 2.0, "The pause is 2 seconds")
	hud.free()
	await _close()


func test_hint_card() -> void:
	print("\n[CASE] test_hint_card")
	await _open()
	var hint := get_tree().current_scene.find_child("BeginnerHint", true, false) as BeginnerHint
	var lesson_hint := get_tree().current_scene.find_child("TutorialHint", true, false) as TutorialHint
	assert_true(not hint.visible and not lesson_hint.visible, "No hint card: the run teaches with lights, arrows and gifts")
	await _play_to(S.LEAVE_TOWN)
	assert_true(not hint.visible, "Nor later in the opening")
	await _close()


func test_run_ends_during_wave_two() -> void:
	print("\n[CASE] test_run_ends_during_wave_two")
	await _open()
	await _play_to(S.WAIT_CRY)
	EventBus.run_ended.emit(&"ABANDONED", {"tutorial": true})
	await _frames(5)
	assert_true(not _run.is_active() and not _run.stage.is_fight_frozen(), "The lessons go with the run")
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
	assert_true(pause._abandon.text == tr("menu.abandon") and pause._rows.size() == 4, "Live opening has Abandon as the last plank")
	GameState.resume()
	await _close()

	RunLoader.lesson = &"skills"
	await _open()
	var before := _run.step
	GameState.open_pause()
	pause = GameState._pause_menu
	await _until(func() -> bool: return pause._swing_time >= pause.SETTLE_TIME)
	assert_true(pause._rows.size() == 4 and pause._abandon.text == tr("menu.exit_lesson"), "Lesson pause has one exit plank")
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
					assert_true(S.WEAPON_ARRIVAL in _steps, "The weapon has come before the hold prompt")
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
					assert_true(_run.step == S.SUPPLY_FLIGHT and guide._flight != null and bag.potions == 0 and bag.scrolls == 0, "The potions fly before the count changes")
					for i in guide._supply_count():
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
					assert_true(_run.step == S.SUPPLY_REST and bag.potions == 2 and bag.scrolls == 0 and guide._flight == null, "The potions arrive, with no scroll")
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
				# The screen of the swap has the game frozen until a skill is given up.
				var swap := tray.get(&"_swap") as SkillSwapScreen
				if swap.is_asking():
					swap.choose(1)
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
					for item in TownSupplies.items():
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
					await _wait_unpaused(pointer.frame_pause)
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
					assert_true(_run.step == S.CHARACTER, "The swap waits for the player to close the panel")
					panel.hide()
				S.SWAP_AGAIN:
					assert_true(S.CHARACTER in _steps and not _steps.has(&"cast"), "Straight from the skills check to the swap, with no skill to cast")
					if not _run._picked:
						tray.call(&"_open_swap", 0)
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
						assert_true(bag.potions == 2 and bag.scrolls == 0, "The second clear gives the supplies")
						boss_fell_at = TimeManager.pausable_real_time
						_boss()._on_died()
				_:
					_play(_run.step)
		assert_true(_run.notice == &"done" and guide.visible, "Completion: %s (step %s, wave %s)" % [chapter, _run.step, _wm.current_wave])
		if chapter == &"skills":
			assert_true(_steps.has(S.WATCH_TOWER) and _run.stage.guided_slots()[0].tower.level == 2, "Practice shows the upgraded arrow tower")
			assert_true(_rs.skill_state.passive.has(&"aftershock"), "The passive skill is granted")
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
