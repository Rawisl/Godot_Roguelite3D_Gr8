extends Node
## Acceptance runner for the quick buy: when the cards of the set rise out of the shut drawer (only between two waves),
## the moment they take no click, how long they stand, that the game keeps its speed, buying one, and what takes them away.
## Prints PASS/FAIL then quits.

const TRAY_SCENE: PackedScene = preload("res://ui/screens/reward_pick.tscn")
const POOL: RewardPool = preload("res://data/config/reward_pool.tres")
## Pays for any card of a set, an A skill too.
const PLENTY := 1500

var passes: int = 0
var fails: int = 0
var _world: Node
var _tray: RewardTray
var _gold: GoldManager
var _service: RewardService
var _risen: RisenCards
var _picked: Array[StringName] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("\n================ QUICK BUY ================")
	EventBus.reward_picked.connect(func(id: StringName, _kind: StringName, _level: int) -> void: _picked.append(id))
	test_speed_holds()
	await test_when_they_rise()
	await test_only_in_breaks()
	await test_gap()
	await test_tab_shake()
	await test_times()
	await test_buying()
	await test_swap()
	await test_swap_without_moves()
	await test_what_takes_them_away()
	await test_third_person_cursor()
	print("QUICK BUY TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _open() -> void:
	TimeManager.reset()
	_picked.clear()
	EventBus.state_changed.emit(&"PREP", &"COMBAT")
	_world = Node.new()
	add_child(_world)
	var run_state := RunState.new()
	_world.add_child(run_state)
	run_state.init_from_config(RunConfig.create_default(11))
	_gold = GoldManager.new()
	_world.add_child(_gold)
	_service = RewardService.new()
	_service.pool = POOL
	_world.add_child(_service)
	_tray = TRAY_SCENE.instantiate()
	_world.add_child(_tray)
	_risen = _tray._risen
	await _frames(2)
	_service.state.reset()
	_service.state.pool = SkillCollection.CONFIG.starter_cards.duplicate()
	_gold.gold = 0
	EventBus.gold_changed.emit(0)
	_service.refresh_offer()
	_tray.collapse()
	await _frames(2)


func _close() -> void:
	if is_instance_valid(_world):
		_world.free()
	TimeManager.reset()
	await _frames(1)


## Takes the risen cards away, with the rest until the next ones may come over.
func _clear_and_rest() -> void:
	_risen.clear()
	await _frames(1)
	_tray._rest_left = 0.0


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _set_gold(value: int) -> void:
	_gold.gold = value
	EventBus.gold_changed.emit(value)


func _dearest() -> int:
	return _service.get_current_offer().map(func(card: Dictionary) -> int: return card["price"]).max()


## Puts the clock of the risen cards at a moment; the next frame goes on from there.
func _at(moment: float) -> void:
	_risen.show_at(moment)
	await _frames(1)


func _click(place: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = place
		event.global_position = place
		get_viewport().push_input(event, true)


func test_speed_holds() -> void:
	print("\n[GROUP 1] Holding the game speed")
	TimeManager.reset()
	TimeManager.set_time_scale(3)
	TimeManager.hold_speed(&"A", 0.3)
	assert_true(is_equal_approx(Engine.time_scale, 0.3) and TimeManager.get_time_scale() == 3, "x3 goes down to 0.3, the chosen speed is kept")
	TimeManager.hold_speed(&"B", 0.5)
	TimeManager.release_speed(&"A")
	assert_true(is_equal_approx(Engine.time_scale, 0.5), "the slowest hold left counts")
	TimeManager.release_speed(&"B")
	assert_true(is_equal_approx(Engine.time_scale, 3.0), "with none left the game is back at x3")
	TimeManager.hold_speed(&"A", 0.3)
	TimeManager.reset()
	assert_true(is_equal_approx(Engine.time_scale, 1.0), "leaving a run drops every hold")


## A new set with the dear A card of this skill first.
func _put_on_table(skill: StringName) -> void:
	var cards := _service.refresh_offer().filter(func(card: Dictionary) -> bool: return card["id"] != skill)
	cards.push_front(RewardOfferGenerator.make_card(_service.state, _service.find_card_data(skill), RewardConfig.Tier.A, _service.config))
	_service._offer.assign(cards.slice(0, 3))
	EventBus.reward_offered.emit(_service._offer, 0)


func test_when_they_rise() -> void:
	print("\n[GROUP 2] When they rise")
	await _open()
	_put_on_table(&"spirit_line")
	await _frames(1)
	assert_true(_dearest() == _service.config.card_price(RewardConfig.Tier.A, SkillData.Kind.ACTIVE), "a set with a dear card")
	_set_gold(_dearest() - 1)
	await _frames(2)
	assert_true(not _risen.is_out(), "gold for two of the three cards brings nothing up")
	_set_gold(_dearest())
	await _frames(2)
	assert_true(_risen.is_out() and _tray.risen_rects().size() == 3, "gold for any of the three brings all three up")
	await _clear_and_rest()
	_set_gold(0)
	_set_gold(PLENTY)
	await _frames(2)
	assert_true(not _risen.is_out(), "only once in a break for the same set")
	_put_on_table(&"star_shower")
	await _frames(2)
	assert_true(not _risen.is_out(), "a new set the gold covers already is not news")
	_set_gold(0)
	_set_gold(PLENTY)
	await _frames(2)
	assert_true(_risen.is_out(), "a new set has its own turn")
	await _clear_and_rest()
	_service.refresh_offer()
	_set_gold(0)
	TimeManager.request_pause(TimeManager.REASON_USER)
	_set_gold(PLENTY)
	await _frames(2)
	assert_true(not _risen.is_out(), "nothing rises while the game is paused")
	TimeManager.release_pause(TimeManager.REASON_USER)
	await _frames(2)
	assert_true(_risen.is_out(), "it comes right after")
	await _clear_and_rest()
	_service.refresh_offer()
	_set_gold(0)
	_tray.expand()
	_set_gold(PLENTY)
	_tray.collapse()
	await _frames(3)
	assert_true(not _risen.is_out(), "seen in the open drawer, they do not rise again in this break")
	_service.refresh_offer()
	_tray.expand()
	_tray.collapse()
	_set_gold(0)
	_set_gold(PLENTY)
	await _frames(2)
	assert_true(_risen.is_out(), "a look into the drawer before that does not use up their turn")
	await _close()


func test_only_in_breaks() -> void:
	print("\n[GROUP 2a] Never in a fight")
	await _open()
	for fight: StringName in [&"COMBAT", &"BOSS_INTRO", &"BOSS_COMBAT", &"HAZARD_TRIAL"]:
		EventBus.state_changed.emit(fight, &"PREP")
		_set_gold(0)
		_set_gold(PLENTY)
		await _frames(3)
		assert_true(not _risen.is_out() and _tray.all_available, "%s: nothing rises, the mark on the tab tells" % fight)
	EventBus.state_changed.emit(&"PREP", &"COMBAT")
	await _frames(2)
	assert_true(_risen.is_out(), "the break brings them up")
	EventBus.state_changed.emit(&"COMBAT", &"PREP")
	await _frames(2)
	assert_true(_risen.is_out() and _picked.is_empty(), "a wave that starts leaves them up")
	await _at(_risen.stand_from() + 4.9)
	assert_true(_risen.can_choose(), "they can be bought from in it")
	TimeManager.request_pause(TimeManager.REASON_BOSS_INTRO)
	await _at(_risen.stand_from() + 5.0)
	assert_true(not _risen.is_out(), "and go when their time is over, also while a boss comes in")
	TimeManager.release_pause(TimeManager.REASON_BOSS_INTRO)
	await _clear_and_rest()
	EventBus.state_changed.emit(&"PREP", &"COMBAT")
	await _frames(3)
	assert_true(_risen.is_out(), "left alone, they rise again in the next break")
	await _clear_and_rest()
	assert_true(_tray.rises_per_set == 3, "three times in all")
	await _next_break()
	assert_true(_risen.is_out(), "the third time")
	await _clear_and_rest()
	await _next_break()
	_set_gold(0)
	_set_gold(PLENTY)
	await _frames(3)
	assert_true(not _risen.is_out(), "then the same set stays down, whatever the gold does")
	EventBus.state_changed.emit(&"COMBAT", &"PREP")
	_service.refresh_offer()
	await _frames(1)
	EventBus.state_changed.emit(&"PREP", &"COMBAT")
	await _frames(2)
	assert_true(_risen.is_out(), "a set the gold covered as it came in has its turn in the next break")
	await _clear_and_rest()
	var wheel := BossWheelService.new()
	_world.add_child(wheel)
	wheel.set_process(false)
	wheel._wave = 5
	_service.refresh_offer()
	_set_gold(0)
	_set_gold(PLENTY)
	await _frames(3)
	assert_true(not _risen.is_out(), "the skill wheel of a boss comes first")
	wheel._wave = 0
	await _frames(2)
	assert_true(_risen.is_out(), "then the cards")
	await _clear_and_rest()
	var arrows := ReminderArrows.new()
	_world.add_child(arrows)
	arrows._reminders = PlayReminders.new(RunLoader.beginner_data())
	arrows._reminders._showing = PlayReminders.CALL
	arrows.set_process(false)
	await _next_break()
	assert_true(not _risen.is_out(), "a reminder that shows comes first")
	arrows._reminders._showing = &""
	await _frames(2)
	assert_true(_risen.is_out() and RewardTray.shows_cards(get_tree()), "then the cards")
	var reminders := arrows._reminders
	reminders.new_break()
	reminders._call_waited = INF
	reminders.update({PlayReminders.CALL: true}, {}, true, RewardTray.shows_cards(get_tree()))
	assert_true(reminders.showing() == &"", "no reminder starts over them")
	await _clear_and_rest()
	reminders.update({PlayReminders.CALL: true}, {}, true, RewardTray.shows_cards(get_tree()))
	assert_true(reminders.showing() == PlayReminders.CALL, "it comes once they are gone")
	reminders._showing = &""
	var run := BeginnerRun.new()
	run.stage = BeginnerStage.new()
	run.add_child(run.stage)
	run.run_state = get_tree().get_first_node_in_group(&"run_state") as RunState
	run.add_to_group(BeginnerRun.GROUP)
	run.step = BeginnerSteps.WHEEL_SWAP
	_world.add_child(run)
	run.set_process(false)
	await _next_break()
	assert_true(not _risen.is_out(), "nor do they rise in a lesson")
	run.step = BeginnerSteps.FREE
	await _frames(2)
	assert_true(_risen.is_out(), "they do once it is over, and the wait cost them none of their three times")
	await _close()


func _next_break() -> void:
	EventBus.state_changed.emit(&"COMBAT", &"PREP")
	await _frames(1)
	EventBus.state_changed.emit(&"PREP", &"COMBAT")
	await _frames(3)


func test_gap() -> void:
	print("\n[GROUP 2b] The rest between two risings")
	await _open()
	assert_true(_tray.rise_gap == 5.0, "five seconds")
	_set_gold(PLENTY)
	await _frames(2)
	assert_true(_risen.is_out(), "the first of a run come at once")
	_risen.sink()
	await get_tree().create_timer(0.4, true, false, true).timeout
	_service.refresh_offer()
	_set_gold(0)
	_set_gold(PLENTY)
	await _frames(3)
	assert_true(not _risen.is_out() and _tray._rest_left > 4.0 and _tray._rest_left < 5.0, "the next set waits (%.1f s left)" % _tray._rest_left)
	TimeManager.request_pause(TimeManager.REASON_USER)
	var left := _tray._rest_left
	await get_tree().create_timer(0.2, true, false, true).timeout
	assert_true(_tray._rest_left == left, "the pause menu stops the wait")
	TimeManager.release_pause(TimeManager.REASON_USER)
	TimeManager.set_time_scale(3)
	await _frames(1)
	left = _tray._rest_left
	var from := Time.get_ticks_usec()
	await get_tree().create_timer(0.6, true, false, true).timeout
	var gone := (Time.get_ticks_usec() - from) / 1000000.0
	assert_true(absf(left - _tray._rest_left - gone) < 0.15, "x3 does not shorten it (%.2f of %.2f s)" % [left - _tray._rest_left, gone])
	_tray._rest_left = 0.15
	await get_tree().create_timer(0.3, true, false, true).timeout
	assert_true(_risen.is_out(), "then it rises, the gold still covering it")
	_risen.clear()
	await _frames(1)
	_service.refresh_offer()
	_set_gold(0)
	_set_gold(PLENTY)
	await _frames(2)
	_set_gold(10)
	_tray._rest_left = 0.0
	await _frames(3)
	assert_true(not _risen.is_out(), "gold spent before its end: it stays down")
	await _close()


func test_tab_shake() -> void:
	print("\n[GROUP 2c] The tab shakes")
	await _open()
	assert_true(_tray.nag_after == 8.0 and _tray.hop_period == 4.0, "after eight seconds, then every four")
	_tray.rises_per_set = 0
	_put_on_table(&"spirit_line")
	await _frames(1)
	_set_gold(_dearest() - 1)
	await _frames(1)
	_tray._shut_since -= 60.0
	await _frames(2)
	assert_true(_tray.available and _tray._nag_from == INF, "not while the gold covers only some of the cards")
	_set_gold(PLENTY)
	await _frames(2)
	assert_true(_tray._nag_from == INF, "the wait starts when it covers all of them")
	_tray._shut_since -= _tray.nag_after - 0.3
	await _frames(1)
	assert_true(_tray._nag_from == INF, "not before its end")
	_tray._shut_since -= 0.3
	await _frames(1)
	assert_true(_tray._nag_from != INF, "then it shakes")
	_tray.expand()
	_tray.collapse()
	await _frames(2)
	assert_true(_tray._nag_from == INF, "a look into the drawer starts the wait anew")
	_set_gold(_dearest() - 1)
	_tray.nag_now()
	await _frames(2)
	assert_true(_tray._nag_from != INF, "a lesson has it shake at once, for one card too")
	await _close()


func test_times() -> void:
	print("\n[GROUP 3] Coming up, locked, standing")
	await _open()
	TimeManager.set_time_scale(2)
	_set_gold(PLENTY)
	await _frames(2)
	assert_true(is_equal_approx(Engine.time_scale, 2.0), "the game goes on at the speed the player chose as they come up")
	assert_true(_risen.stand_from() < 1.0, "they stand after %.2f s (it was 1.8 s)" % _risen.stand_from())
	var turned: Array[float] = []
	var dark := 0
	for i in 200:
		_risen.show_at(i * 0.01)
		var box := _risen._outs[0].box as Control
		turned.append(box.scale.x)
		dark += int(minf(box.modulate.r, minf(box.modulate.g, box.modulate.b)) < 1.0)
	var flips := 0
	for i in turned.size() - 1:
		flips += int(signf(turned[i]) != signf(turned[i + 1]))
	assert_true(flips == 4, "each spins twice on the way (%d edges)" % flips)
	assert_true(dark == 0, "and is never darker than it is")
	assert_true(_risen._outs.all(func(out: Dictionary) -> bool: return not (out.card as RewardCard).described)
			and _tray.get_cards().all(func(card: RewardCard) -> bool: return card.described), "they do not say what the skill does; the cards of the drawer do")
	await _at(_risen.stand_from() + 0.3)
	var buttons := _risen.find_children("*", "RewardCard", true, false)
	assert_true(_risen.is_standing() and not _risen.can_choose() and buttons.all(func(card: Control) -> bool: return card.mouse_filter == Control.MOUSE_FILTER_IGNORE), "for the first half second they take no click")
	_click(_tray.risen_rects()[0].get_center())
	await _frames(2)
	assert_true(_picked.is_empty() and _gold.gold == PLENTY and _risen.is_out(), "a click in it buys nothing")
	_click(Vector2(40, 40))
	await _frames(1)
	assert_true(_risen.is_out(), "one beside them does not send them back yet")
	assert_true(_tray.is_quick_buying(), "the cursor is free while they stand")
	await _at(_risen.stand_from() + 0.51)
	assert_true(_risen.can_choose(), "then they can be clicked")
	TimeManager.request_pause(TimeManager.REASON_USER)
	var before := _risen.moment
	await _frames(4)
	assert_true(_risen.moment == before, "the pause menu stops their time")
	TimeManager.release_pause(TimeManager.REASON_USER)
	await _at(_risen.stand_from() + 4.9)
	assert_true(_risen.is_out(), "they still stand just before 5 s")
	await _at(_risen.stand_from() + 5.0)
	assert_true(not _risen.is_out() and is_equal_approx(Engine.time_scale, 2.0), "after 5 s they leave, the game still at x2")
	await get_tree().create_timer(0.4, true, false, true).timeout
	assert_true(_risen.get_child_count() == 0 and _tray.risen_rects().is_empty(), "and they are gone")
	await _open_again(true)
	assert_true(_risen.is_standing(), "with reduced motion they are there at once")
	await _close()


func _open_again(still: bool) -> void:
	await _close()
	await _open()
	_tray.reduced_motion = still
	_set_gold(PLENTY)
	await _frames(2)


func test_buying() -> void:
	print("\n[GROUP 4] Buying")
	await _open_again(false)
	await _at(_risen.stand_from() + 0.7)
	var card: Dictionary = _service.get_current_offer()[1]
	_click(_tray.risen_rects()[1].get_center())
	await _frames(1)
	assert_true(_picked == [card["id"]] and _gold.gold == PLENTY - int(card["price"]), "a click on the middle card buys that one")
	assert_true(is_equal_approx(Engine.time_scale, 1.0) and not _risen.is_out(), "the others sink")
	await get_tree().create_timer(0.8, true, false, true).timeout
	assert_true(_tray._picking < 0 and _risen.get_child_count() == 0 and _tray.get_cards().all(func(shown: RewardCard) -> bool: return not shown.is_picked()), "the new set waits in the drawer")
	await _open_again(false)
	await _at(_risen.stand_from() + 0.3)
	_press_key(KEY_1)
	await _frames(1)
	assert_true(_picked.is_empty(), "Ctrl+1 is locked too for the first half second")
	await _at(_risen.stand_from() + 0.7)
	card = _service.get_current_offer()[0]
	_press_key(KEY_1)
	await _frames(1)
	assert_true(_picked == [card["id"]], "then it buys the first card")
	await _open_again(false)
	await _at(_risen.stand_from() + 0.7)
	_set_gold(10)
	_click(_tray.risen_rects()[0].get_center())
	await _frames(1)
	assert_true(_picked.is_empty(), "gold spent elsewhere meanwhile: nothing can be bought on credit")
	await _close()


func _press_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.ctrl_pressed = true
	event.pressed = true
	get_viewport().push_input(event)


func _until_waiting() -> void:
	for i in 300:
		if _tray._swap._swap.is_waiting():
			return
		await _frames(1)


func _until_closed() -> void:
	for i in 300:
		if not _tray._swap.is_asking():
			break
		await _frames(1)
	await _frames(3)


func test_swap() -> void:
	print("\n[GROUP 5] A card that needs a slot")
	await _open()
	var held: Array[StringName] = [&"torrent", &"whirlwind", &"firebomb"]
	for i in held.size():
		_service.state.active[i] = held[i]
		_service.state.levels[held[i]] = 1
	# The skill runner tells the drawer what is held; there is none here.
	EventBus.skill_slots_changed.emit(_service.state.active, _service.state.passive, _service.state.levels)
	_put_on_table(&"spirit_line")
	await _frames(1)
	var card: Dictionary = _service.get_current_offer()[0]
	_set_gold(PLENTY)
	await _frames(2)
	await _at(_risen.stand_from() + 0.7)
	_click(_tray.risen_rects()[0].get_center())
	await _frames(2)
	assert_true(card.get("needs_slot", false) and _tray._swap_index == 0 and _tray.get_swap_choices().size() == _service.state.active.size(), "the held skills are shown to give one up")
	var before := _risen.moment
	await _until_waiting()
	assert_true(_risen.moment == before and not TimeManager.is_paused, "the cards wait until one is chosen, the game goes on")
	assert_true(is_equal_approx(Engine.time_scale, 0.75), "a little slower")
	TimeManager.set_time_scale(2)
	assert_true(is_equal_approx(Engine.time_scale, 0.75), "at any speed the player chose")
	TimeManager.set_time_scale(1)
	_tray._swap.choose(-1)
	await _until_closed()
	assert_true(is_equal_approx(Engine.time_scale, 1.0), "and back at its speed after it")
	assert_true(_risen.moment > before and _risen.can_choose() and _picked.is_empty(), "dropping the choice leaves the cards up")
	_click(_tray.risen_rects()[0].get_center())
	await _frames(2)
	_set_gold(0)
	await _frames(2)
	assert_true(_tray._swap_index < 0 and _picked.is_empty(), "gold spent elsewhere drops the choice")
	_set_gold(PLENTY)
	await _frames(2)
	_click(_tray.risen_rects()[0].get_center())
	await _frames(2)
	await _until_waiting()
	_tray._swap.choose(1)
	assert_true(_picked.is_empty(), "the card is taken once the skill has turned over")
	await _until_closed()
	assert_true(_picked == [&"spirit_line"] and is_equal_approx(Engine.time_scale, 1.0), "choosing a slot buys the card")
	await _close()


func test_swap_without_moves() -> void:
	print("\n[GROUP 5a] The same with reduced motion, out of the open drawer")
	await _open()
	_tray.reduced_motion = true
	var held: Array[StringName] = [&"torrent", &"whirlwind", &"firebomb"]
	for i in held.size():
		_service.state.active[i] = held[i]
		_service.state.levels[held[i]] = 1
	EventBus.skill_slots_changed.emit(_service.state.active, _service.state.passive, _service.state.levels)
	_put_on_table(&"spirit_line")
	_set_gold(PLENTY)
	_tray.expand()
	await _frames(1)
	_tray._open_swap(0)
	assert_true(_tray._swap._swap.is_waiting() and _tray._swap._sizes == [1.0, 1.0, 1.0], "the skills are there at once, each at its own size")
	await _frames(3)
	assert_true(_tray.get_swap_choices().all(func(choice: BossWheelChoice) -> bool: return is_equal_approx(choice._body.scale.x, 1.0)), "and stay so")
	_tray.collapse()
	assert_true(not _tray._swap.is_asking() and not _tray.opened and _picked.is_empty() and is_equal_approx(Engine.time_scale, 1.0), "whoever shuts the drawer drops the choice too, with nothing paid")
	_tray.expand()
	_tray._open_swap(0)
	_tray._swap.choose(1)
	await _until_closed()
	assert_true(_picked == [&"spirit_line"], "a slot can be chosen")
	await _close()


func test_what_takes_them_away() -> void:
	print("\n[GROUP 6] What takes them away")
	await _open_again(false)
	_tray.expand()
	await _frames(1)
	assert_true(not _risen.is_out() and is_equal_approx(Engine.time_scale, 1.0), "opening the drawer")
	await _open_again(false)
	EventBus.commander_died.emit()
	await _frames(1)
	assert_true(not _risen.is_out() and is_equal_approx(Engine.time_scale, 1.0), "the fall of the commander")
	await _open_again(false)
	_service.refresh_offer()
	await _frames(1)
	assert_true(not _risen.is_out() and is_equal_approx(Engine.time_scale, 1.0), "a new set")
	await _open_again(false)
	await _at(_risen.stand_from() + 0.7)
	_click(_tray.risen_rects()[0].position + Vector2(-12, 30))
	await _frames(1)
	assert_true(not _risen.is_out() and is_equal_approx(Engine.time_scale, 1.0) and _picked.is_empty() and _gold.gold == PLENTY, "a click beside them, once they can be clicked")
	await _open_again(false)
	await _at(_risen.stand_from() + 0.7)
	var touch := InputEventScreenTouch.new()
	touch.index = 1
	touch.pressed = true
	touch.position = Vector2(200, 700)
	get_viewport().push_input(touch, true)
	await _frames(1)
	assert_true(not _risen.is_out(), "a second finger on the stick does it too")
	await _open_again(false)
	_world.free()
	assert_true(is_equal_approx(Engine.time_scale, 1.0), "leaving the run")
	await _open()
	_set_gold(PLENTY)
	_tray._risen.clear()
	_tray.show_payable()
	await _frames(1)
	assert_true(_risen.is_guided() and is_equal_approx(Engine.time_scale, 1.0) and _tray.risen_rects().size() == 3, "in a lesson they show themselves at full speed")
	await _at(_risen.stand_from() + 0.7)
	assert_true(not _risen.can_choose() and not _tray.is_quick_buying(), "and cannot be clicked")
	await _close()


func test_third_person_cursor() -> void:
	print("\n[GROUP 7] The cursor of the third-person view")
	await _open()
	var bounds := CameraBounds.new()
	_world.add_child(bounds)
	var rig := CameraRig.new()
	rig.bounds = bounds
	rig.add_child(Camera3D.new())
	_world.add_child(rig)
	rig._chase_on = true
	assert_true(rig._wants_captured_cursor(), "with the drawer shut the view holds the cursor")
	_set_gold(PLENTY)
	await _frames(2)
	assert_true(_risen.is_out() and rig._wants_captured_cursor(), "it still does while the cards come up")
	await _at(_risen.stand_from() + 0.1)
	assert_true(not rig._wants_captured_cursor(), "the cards standing free it")
	_risen.sink()
	assert_true(rig._wants_captured_cursor(), "once they leave the view takes it back")
	rig._chase_on = false
	await _close()
