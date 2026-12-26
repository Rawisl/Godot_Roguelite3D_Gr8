extends Node
## Acceptance runner for the skill wheel after a boss: which cards are on it, the draw, what the won card
## pays, the strip, the reward set that comes with the card, and the whole way from the boss to the drawer.
## Prints PASS/FAIL then quits.

const CONFIG: BossWheelConfig = preload("res://data/config/boss_wheel_config.tres")
const POOL: RewardPool = preload("res://data/config/reward_pool.tres")
const SCREEN := preload("res://ui/hud/parts/boss_wheel.tscn")
const A := RewardConfig.Tier.A
const S := RewardConfig.Tier.S


class MemorySaveRepository extends SaveRepository:
	var stored: Dictionary = {}
	var writes := 0
	func has_data() -> bool: return not stored.is_empty()
	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return stored.duplicate(true)
	func save_data(envelope: Dictionary) -> Error:
		stored = envelope.duplicate(true)
		writes += 1
		last_error = OK
		return OK


class FakeCommander extends Node:
	var is_dead := false
	func _ready() -> void: add_to_group(&"commander")


var passes: int = 0
var fails: int = 0
var _repo := MemorySaveRepository.new()
var _opened: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var real_repo := SaveManager.repository
	SaveManager.set_repository(_repo)
	SaveManager.load_save()
	print("\n================ BOSS SKILL WHEEL ================")
	test_config()
	test_draw()
	test_award()
	test_strip()
	await test_take_won()
	await test_service()
	await test_screen()
	SaveManager.set_repository(real_repo)
	SaveManager.load_save()
	print("BOSS WHEEL TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func test_config() -> void:
	print("\n[GROUP 1] The cards on the wheels")
	var all := SkillCard.all_cards(POOL.skills, preload("res://data/config/reward_config.tres"))
	var first := CONFIG.cards_for(1)
	var second := CONFIG.cards_for(2)
	assert_true(first.size() == 6 and second.size() == 8, "6 cards for the first boss, 8 for the second")
	assert_true((first + second).all(func(card: StringName) -> bool: return card in all), "every card is a card of the game")
	assert_true(first.all(func(card: StringName) -> bool: return SkillCard.tier_of(card) == A), "the first wheel only has A cards")
	var high := second.filter(func(card: StringName) -> bool: return SkillCard.tier_of(card) == S)
	assert_true(high.size() == 3 and second.size() - high.size() == 5, "the second has 3 S cards and the 5 strongest A cards")
	var every_a := all.filter(func(card: StringName) -> bool: return SkillCard.tier_of(card) == A)
	assert_true(every_a.all(func(card: StringName) -> bool: return (card in first) != (card in second)), "every A card is on exactly one of the two")
	var best: Array[StringName] = [&"star_chart:S", &"blade_rain:S", &"celestial_rupture:S", &"eclipse:S", &"phantom_echo:S"]
	assert_true(best.all(func(card: StringName) -> bool: return card in all and not card in second), "the 5 strongest S cards are on none")
	assert_true(CONFIG.cards_for(0).is_empty() and not CONFIG.is_mixed(0) and not CONFIG.is_mixed(1) and not CONFIG.is_mixed(2), "no boss, no wheel")
	for boss in [3, 4, 9]:
		var mixed := CONFIG.cards_for(boss)
		assert_true(CONFIG.is_mixed(boss) and mixed.size() == 14 and (first + second).all(func(card: StringName) -> bool: return card in mixed), "boss %d has the mixed wheel: every A card and the S cards of the second one" % boss)
	assert_true(CONFIG.shards == 1, "the won card pays 1 shard")


func test_draw() -> void:
	print("\n[GROUP 2] The draw")
	var cards := CONFIG.cards_for(2)
	assert_true(BossWheel.draw(cards, 77, 2) == BossWheel.draw(cards, 77, 2), "the same run and boss give the same card")
	var counts: Dictionary[StringName, int] = {}
	for run_seed in 8000:
		var card := BossWheel.draw(cards, run_seed, 2)
		counts[card] = counts.get(card, 0) + 1
	var even := counts.size() == 8
	for card in counts:
		even = even and absi(counts[card] - 1000) < 130
	assert_true(even, "over 8000 runs each of the 8 cards comes about 1000 times")
	var mixed := CONFIG.cards_for(3)
	counts.clear()
	for run_seed in 10000:
		var card := BossWheel.draw(mixed, run_seed, 3, CONFIG.s_chance(3))
		counts[card] = counts.get(card, 0) + 1
	var high := 0
	even = counts.size() == mixed.size()
	for card in counts:
		var is_s := SkillCard.tier_of(card) == S
		high += counts[card] if is_s else 0
		even = even and absi(counts[card] - (1000 if is_s else 636)) < 130
	assert_true(absi(high - 3000) < 150, "the mixed wheel stops on an S card 30%% of the time (%.1f%%)" % (high / 100.0))
	assert_true(even, "each S card as often as the others, and each A card as often as the others")
	assert_true(CONFIG.s_chance(1) < 0.0 and CONFIG.s_chance(2) < 0.0 and BossWheel.draw(mixed, 5, 3, 0.3) == BossWheel.draw(mixed, 5, 3, 0.3), "the first two wheels know no such share, and the same run and boss give the same card")
	var none: Array[StringName] = []
	assert_true(BossWheel.draw(none, 1, 1) == &"", "an empty wheel gives nothing")


func test_award() -> void:
	print("\n[GROUP 3] What the won card pays")
	var meta := {}
	var result := BossWheel.award(meta, &"spirit_line:A", 1)
	assert_true(result["is_new"] and SkillCollection.is_owned(meta, &"spirit_line:A") and SkillCollection.get_shards(meta, &"spirit_line:A") == 1, "a new card is unlocked with 1 shard")
	assert_true(result["joined_deck"] and SkillCollection.in_pool(meta, &"spirit_line:A") and SkillCollection.get_pool(meta).size() == SkillCollection.CONFIG.starter_cards.size() + 1, "with room in the deck it joins it")
	result = BossWheel.award(meta, &"spirit_line:A", 1)
	assert_true(not result["is_new"] and not result["joined_deck"] and result["in_deck"] and result["shards_total"] == 2, "the second time it only gets the shard")
	for card: StringName in [&"arcane_lance:A", &"star_shower:A", &"spirit_shield:A"]:
		BossWheel.award(meta, card, 1)
	assert_true(SkillCollection.get_pool(meta).size() == 24, "the deck is full")
	result = BossWheel.award(meta, &"soul_lantern:S", 1)
	assert_true(result["is_new"] and SkillCollection.is_owned(meta, &"soul_lantern:S") and not result["in_deck"] and SkillCollection.get_pool(meta).size() == 24, "with a full deck the card is owned but stays out of it")
	SkillCollection.remove_from_pool(meta, &"arcane_lance:A")
	result = BossWheel.award(meta, &"soul_lantern:S", 1)
	assert_true(not result["is_new"] and result["joined_deck"], "an owned card out of the deck joins it once there is room")


func test_strip() -> void:
	print("\n[GROUP 4] The strip")
	var ok := true
	var counts: Dictionary[StringName, int] = {}
	for turn in 200:
		var cards := CONFIG.cards_for(1 if turn % 2 == 0 else 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = turn
		var won := cards[turn % cards.size()]
		var strip := BossWheelScreen.make_strip(cards, won, 48, 55, rng)
		ok = ok and strip.size() == 55 and strip[48] == won
		for i in range(1, strip.size()):
			ok = ok and strip[i] != strip[i - 1] and strip[i] in cards
		if turn % 2 == 0:
			for card in strip:
				counts[card] = counts.get(card, 0) + 1
	assert_true(ok, "the won card lies where the wheel stops and no card comes twice in a row")
	var low: int = counts.values().min()
	var high: int = counts.values().max()
	assert_true(counts.size() == 6 and high < low * 1.15, "every card of the wheel is seen about as often")


func _service_world() -> Array:
	TimeManager.reset()
	var world := Node.new()
	add_child(world)
	var run_state := RunState.new()
	world.add_child(run_state)
	run_state.init_from_config(RunConfig.create_default(11))
	var gold := GoldManager.new()
	world.add_child(gold)
	var service := RewardService.new()
	service.pool = POOL
	world.add_child(service)
	await get_tree().process_frame
	service.state.reset()
	service.state.pool = SkillCollection.CONFIG.starter_cards.duplicate()
	service.refresh_offer()
	return [world, run_state, gold, service]


func _on_table(service: RewardService, skill: StringName) -> Dictionary:
	for card in service.get_current_offer():
		if card["id"] == skill:
			return card
	return {}


func test_take_won() -> void:
	print("\n[GROUP 5] The won skill in the run")
	var made := await _service_world()
	var gold: GoldManager = made[2]
	var service: RewardService = made[3]
	gold.gold = 5000
	service._offer = service._offer.filter(func(card: Dictionary) -> bool: return card["id"] != &"spirit_line")
	var table := service.get_current_offer()
	assert_true(service.open_slot_for(&"spirit_line:A") == 0, "with nothing held it goes into the first slot")
	service.take_won(&"spirit_line:A", 0)
	assert_true(service.state.active[0] == &"spirit_line" and service.state.get_tier(&"spirit_line") == A and service.state.get_level(&"spirit_line") == 1, "it sits there, at its tier")
	assert_true(gold.gold == 5000 and service.state.picks_used == 0 and service.state.rerolls_used == 0, "free, and it is no pick and no reroll")
	assert_true(service.get_current_offer() == table, "the cards on the table stay")
	assert_true(service.open_slot_for(&"spirit_line:A") == -1, "the same card again has nowhere to go")
	service.take_won(&"gravity_well:A", 1)
	assert_true(service.open_slot_for(&"gravity_well:S") == 1 and service.open_slot_for(&"nine_tails:S") == 2, "a held skill at a lower tier gives its own slot, another skill the free one")
	service.take_won(&"gravity_well:S", 1)
	assert_true(service.state.active.count(&"gravity_well") == 1 and service.state.get_tier(&"gravity_well") == S, "the higher tier takes the place of the lower")
	assert_true(service.open_slot_for(&"gravity_well:A") == -1, "never the other way round")
	service.take_won(&"nine_tails:S", 2)
	assert_true(service.open_slot_for(&"star_shower:A") == -1, "three held: no slot is open")
	var data := service.find_card_data(&"star_shower")
	service._offer.assign([RewardOfferGenerator.make_card(service.state, data, A, service.config)])
	service.take_won(&"star_shower:A", 0)
	assert_true(service.state.active == [&"star_shower", &"gravity_well", &"nine_tails"] and service.state.get_level(&"spirit_line") == 0, "it takes the slot of the skill given up")
	assert_true(service.get_current_offer().size() == 3 and _on_table(service, &"star_shower").is_empty(), "a table that offered it is drawn again without it")
	made[0].free()


func _on_opened(_cards: Array[StringName], result: Dictionary) -> void:
	_opened.append(result)


func test_service() -> void:
	print("\n[GROUP 6] From the boss to the run")
	SaveManager.data[String(SaveManager.META)] = {}
	var made := await _service_world()
	var world: Node = made[0]
	var run_state: RunState = made[1]
	var rewards: RewardService = made[3]
	var commander := FakeCommander.new()
	world.add_child(commander)
	var wheel := BossWheelService.new()
	wheel.delay = 0.15
	world.add_child(wheel)
	EventBus.boss_wheel_opened.connect(_on_opened)
	run_state.run_bosses_defeated = 1
	run_state.is_tutorial = true
	EventBus.boss_reward_paid.emit(10)
	assert_true(not wheel.is_waiting(), "the tutorial run has none")
	run_state.is_tutorial = false
	run_state.is_training = true
	EventBus.boss_reward_paid.emit(10)
	assert_true(not wheel.is_waiting(), "the training room has none")
	run_state.is_training = false
	commander.is_dead = true
	# Whatever its wave: a map may send its first boss early.
	EventBus.boss_reward_paid.emit(4)
	assert_true(wheel.is_waiting() and not wheel.is_open(), "the fall of the boss is seen first")
	await get_tree().create_timer(0.4).timeout
	assert_true(_opened.is_empty() and wheel.is_waiting(), "it waits while the commander is down")
	var writes := _repo.writes
	commander.is_dead = false
	await get_tree().create_timer(0.15).timeout
	assert_true(_opened.size() == 1 and wheel.is_open() and get_tree().paused and TimeManager.has_pause_reason(TimeManager.REASON_BOSS_WHEEL), "then the game freezes and the wheel opens")
	var card: StringName = _opened[0]["card"] if not _opened.is_empty() else &""
	var meta := SaveManager.get_section(SaveManager.META)
	assert_true(card in CONFIG.cards_for(1) and SkillCollection.is_owned(meta, card) and SkillCollection.get_shards(meta, card) == 1, "the card is on the account before the wheel turns")
	assert_true(_repo.writes == writes + 1, "and written to the save")
	assert_true(_opened[0]["slot"] == 0 and _opened[0]["held"].is_empty(), "the HUD is told of the free slot")
	EventBus.boss_wheel_closed.emit(0)
	assert_true(not get_tree().paused and not wheel.is_open(), "the game goes on when the wheel is closed")
	assert_true(rewards.state.pool.has(card) and rewards.state.active[0] == SkillCard.skill_of(card), "the skill is in its slot and its card in the pool of the run")
	var held := rewards.state.active.duplicate()
	EventBus.boss_wheel_closed.emit(1)
	assert_true(rewards.state.active == held, "a second close changes nothing")
	wheel.open(1)
	assert_true(_opened[1]["slot"] == -1 and _opened[1]["held"].is_empty() and _opened[1]["has_skill"], "a skill held already asks nothing")
	EventBus.boss_wheel_closed.emit(-1)
	for i in 3:
		rewards.take_won([&"arcane_lance:A", &"star_shower:A", &"triple_dash:A"][i], i)
	held = rewards.state.active.duplicate()
	var table := rewards.get_current_offer()
	wheel.open(2)
	card = _opened[2]["card"]
	var full := not SkillCard.skill_of(card) in held
	assert_true(full and _opened[2]["slot"] == -1 and _opened[2]["held"] == [&"arcane_lance:A", &"star_shower:A", &"triple_dash:A"], "with every slot taken it is told what is held (%s)" % card)
	rewards.state.pool.erase(card)
	EventBus.boss_wheel_closed.emit(-1)
	assert_true(rewards.state.active == held and rewards.get_current_offer() == table and rewards.state.pool.has(card) and not get_tree().paused, "none given up: slots and table stay, the card still joins the run")
	wheel.open(2)
	EventBus.boss_wheel_closed.emit(1)
	assert_true(rewards.state.active == [&"arcane_lance", SkillCard.skill_of(card), &"triple_dash"], "one given up: the skill has its slot")
	for boss in [3, 4]:
		run_state.run_bosses_defeated = boss
		EventBus.boss_reward_paid.emit(GameConfig.victory_wave)
		assert_true(not wheel.is_waiting(), "neither the last boss nor the hidden one behind it has a wheel")
	for boss in [2, 3, 6]:
		wheel._drop_waiting()
		run_state.run_bosses_defeated = boss
		EventBus.boss_reward_paid.emit(9)
		assert_true(wheel.is_waiting(), "boss %d before it has one" % boss)
	# GameState would answer the end of a run with the run end screen.
	EventBus.run_ended.disconnect(GameState._on_run_ended)
	EventBus.run_ended.emit(&"ABANDONED", {"tutorial": true})
	EventBus.run_ended.connect(GameState._on_run_ended)
	await get_tree().create_timer(0.3).timeout
	assert_true(_opened.size() == 4 and not wheel.is_waiting(), "a run that ended first gets no wheel")
	wheel.open(2)
	assert_true(get_tree().paused, "the second boss's wheel opens too")
	EventBus.boss_wheel_opened.disconnect(_on_opened)
	world.free()
	assert_true(not get_tree().paused, "leaving the run in the middle leaves nothing frozen")
	TimeManager.reset()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)


func _click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	get_viewport().push_input(move, true)
	for down in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = down
		button.position = point
		button.global_position = point
		get_viewport().push_input(button, true)
	await get_tree().process_frame


## Every slot taken: the wheel goes, then the icons of the HUD come to the middle and wait to be pressed.
func _check_swap(screen: BossWheelScreen, row: Control, slots: Array) -> void:
	var held: Array[StringName] = [&"arcane_lance:A", &"star_shower:A", &"triple_dash:A"]
	var result := BossWheel.award({}, &"nine_tails:S", 1).merged({"slot": -1, "held": held, "has_skill": false})
	var swap := screen._swap
	for give: int in [-1, 2, -2]:
		var before := slots.size()
		EventBus.boss_wheel_opened.emit(CONFIG.cards_for(2), result)
		screen.set_process(false)
		screen.show_at(screen._done_from() + 0.01)
		assert_true(screen.is_done() and not swap.visible and screen._go_on.text == "wheel.go_on" and not screen._slot_note.visible, "the won card is seen first, nothing is asked beside it")
		screen.leave()
		_run(screen, screen.leave_time + 0.01)
		assert_true(swap.visible and not screen._wheel.visible and row.modulate.a == 0.0 and slots.size() == before, "the wheel is gone, the icons have left the HUD")
		var choices := swap.choices()
		var cell := row.get_child(1) as Control
		assert_true(choices[1]._icon.get_global_rect().get_center().distance_to(cell.get_global_rect().get_center()) < 2.0 and is_equal_approx(choices[1]._icon.get_global_rect().size.x, cell.get_global_rect().size.x), "they start from their slots")
		swap.choose(0)
		assert_true(not swap.is_waiting() and swap._ending < 0.0, "nothing can be pressed on the way")
		_run(screen, swap._up_from() + 0.25)
		assert_true(swap.is_waiting() and swap._title.modulate.a == 1.0 and swap._close.text == "dialog.close", "the question stands over them, the button to close under them")
		assert_true(range(3).all(func(i: int) -> bool: return choices[i].visible and choices[i].skill_name == tr(screen._skills[SkillCard.skill_of(held[i])].name_key)), "they are the held skills")
		var low := INF
		var high := -INF
		var turned: float = BossWheelSwap.RING.get_shader_parameter(&"turned")
		for i in 40:
			_run(screen, choices[0].bob_time / 40.0)
			low = minf(low, choices[0]._lit.position.y)
			high = maxf(high, choices[0]._lit.position.y)
		assert_true(high - low > choices[0].bob_height * 1.8 and choices[0]._ring.modulate.a == 1.0 and BossWheelSwap.RING.get_shader_parameter(&"turned") != turned, "they go up and down in a border that moves")
		if give == -2:
			_press(&"pause")
			await _frames(1)
		elif give == -1:
			swap._close.pressed.emit()
		else:
			await _click(choices[give].get_global_rect().get_center())
			choices[0].pressed.emit()
			_run(screen, swap.turn_time + 0.01)
			assert_true(choices[give].skill_name == tr(screen._skills[&"nine_tails"].name_key) and choices[0].skill_name != choices[give].skill_name, "the one pressed turns over into the won skill")
		assert_true(slots.size() == before, "then they go back")
		_run(screen, swap.back_time + 0.05)
		assert_true(not screen.is_open() and row.modulate.a == 1.0 and slots.size() == before + 1 and slots[-1] == maxi(give, -1), "closed, slot %d" % maxi(give, -1))


## The clock of the screen, run by hand in small steps.
func _run(screen: BossWheelScreen, seconds: float) -> void:
	while seconds > 0.0 and screen.is_open():
		screen._process(minf(seconds, 0.04))
		seconds -= 0.04


## A slot is open: the won card turns into the round icon and flies there.
func _check_fly(screen: BossWheelScreen, row: Control, slots: Array) -> void:
	EventBus.boss_wheel_opened.emit(CONFIG.cards_for(2), BossWheel.award({}, &"nine_tails:S", 1).merged({"slot": 1, "has_skill": false}))
	screen.set_process(false)
	screen.show_at(screen._done_from() + 0.01)
	assert_true(not screen.is_swap() and screen._slot_note.text == "wheel.free_slot" and screen._go_on.text == "wheel.go_on", "with a slot open nothing is asked")
	screen.leave()
	var orb := screen._orb
	assert_true(orb.visible and orb._icon.get_global_rect().get_center().distance_to(screen._won.icon_rect().get_center()) < 2.0, "the icon starts where it is on the card")
	_run(screen, screen.round_time * 0.6)
	assert_true(orb._shell.visible and orb._shell.size.y < screen._won.get_global_rect().size.y and not screen._swap.visible, "the card draws together")
	screen._show_leaving(screen.round_time)
	assert_true(not orb._shell.visible and is_equal_approx(orb._icon.get_global_rect().size.x, orb.round_size), "into the round icon")
	var cell := (row.get_child(1) as Control).get_global_rect()
	screen._show_leaving(screen.round_time + screen.fly_time)
	assert_true(orb._icon.get_global_rect().get_center().distance_to(cell.get_center()) < 1.0 and is_equal_approx(orb._icon.get_global_rect().size.x, cell.size.x), "that lands on the slot, as large as it")
	_run(screen, screen.round_time + screen.fly_time)
	assert_true(not screen.is_open() and slots[-1] == 1, "it goes into that slot")


func test_screen() -> void:
	print("\n[GROUP 7] The screen")
	var screen := SCREEN.instantiate() as BossWheelScreen
	var bar := (load("res://ui/hud/parts/skill_round_bar.tscn") as PackedScene).instantiate() as Control
	add_child(bar)
	bar.position = Vector2(38, 800)
	var row := bar.get_node(^"ActiveRow") as Control
	screen.active_slots = row
	add_child(screen)
	var closes := [0]
	var slots := []
	EventBus.boss_wheel_closed.connect(func(slot: int) -> void:
		closes[0] += 1
		slots.append(slot))
	var cards := CONFIG.cards_for(2)
	var result := BossWheel.award({}, &"nine_tails:S", 1)
	assert_true(not screen.is_open(), "hidden until a wheel opens")
	EventBus.boss_wheel_opened.emit(cards, result)
	screen.set_process(false)
	assert_true(screen.is_open() and not screen.is_done(), "it opens and turns")
	var steady := true
	var last := -1.0
	var fast := 0.0
	var slow := 0.0
	var t := 0.0
	while t <= screen._settle_from():
		screen.show_at(t)
		var at := screen.strip_position()
		steady = steady and at >= last
		if t > 1.0 and fast == 0.0:
			fast = at - last
		if t > screen._settle_from() - 1.0 and slow == 0.0:
			slow = at - last
		last = at
		t += 1.0 / 60.0
	assert_true(steady and fast > slow * 20.0 and slow > 0.0, "it only runs forward, and ever slower")
	assert_true(roundi(last) == screen._won_index and screen._strip[screen._won_index] == &"nine_tails:S", "it stops on the won card")
	screen.leave()
	assert_true(closes[0] == 0 and not screen.is_done(), "it cannot be closed before the card is up")
	screen.skip()
	screen.show_at(screen._reveal_from() + screen.reveal_time + 0.01)
	assert_true(screen.is_done() and is_equal_approx(screen.strip_position(), screen._won_index), "the card is up, right in the middle")
	assert_true((screen.get_node("%GoOn") as Button).visible and not (screen.get_node("%Skip") as Button).visible, "the button to go on takes the place of the one to skip")
	screen.set_process(true)
	screen.leave()
	await get_tree().create_timer(screen.leave_time + 0.3).timeout
	assert_true(closes[0] == 1 and not screen.is_open(), "it closes once and is gone")
	assert_true(slots == [-1], "nowhere to go: no slot")
	await _check_swap(screen, row, slots)
	_check_fly(screen, row, slots)
	closes[0] = 1

	EventBus.boss_wheel_opened.emit(cards, result)
	await _frames(3)
	var before := screen.moment
	TimeManager.request_pause(TimeManager.REASON_USER)
	await _frames(3)
	assert_true(screen.moment == before, "it stands while the pause menu is open")
	TimeManager.release_pause(TimeManager.REASON_USER)
	_press(&"ui_accept")
	await _frames(2)
	assert_true(screen.moment < screen._settle_from() and screen.moment > before, "Enter does not cut the turn short")
	_press(&"pause")
	await _frames(2)
	assert_true(screen.moment >= screen._reveal_from() and not TimeManager.is_paused, "Esc goes straight to the card and opens no pause menu")
	_press(&"ui_accept")
	await _frames(2)
	assert_true(screen._leaving < 0.0, "a key pressed as the card comes up does not close it")
	screen.show_at(screen._reveal_from() + screen.reveal_time + screen.key_guard + 0.05)
	_press(&"ui_accept")
	await get_tree().create_timer(screen.leave_time + 0.3).timeout
	assert_true(closes[0] == 2 and not screen.is_open(), "Enter goes on once the card was seen")

	var real: Variant = GameState.get_setting(&"reduced_motion", false)
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", true)
	EventBus.boss_wheel_opened.emit(cards, result)
	await _frames(2)
	assert_true(screen.moment >= screen._reveal_from() and screen._tongue.rotation == 0.0, "with reduced motion nothing turns, the card is just shown")
	screen.set_process(false)
	screen.leave()
	_run(screen, screen.leave_time + 0.01)
	var held: Array[StringName] = [&"arcane_lance:A", &"star_shower:A", &"triple_dash:A"]
	EventBus.boss_wheel_opened.emit(cards, result.merged({"slot": -1, "held": held}))
	screen.set_process(false)
	_run(screen, screen.reveal_time + 0.05)
	screen.leave()
	_run(screen, screen.leave_time + 0.1)
	var choice := screen._swap.choices()[0]
	assert_true(screen._swap.is_waiting() and choice._lit.position.y == 0.0 and choice._body.scale.x == 1.0, "and the icons stand in the middle at once, still")
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", real)
	screen.free()
	bar.free()
