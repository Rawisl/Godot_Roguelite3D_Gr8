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
	await test_featured_set()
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
	var ten := CONFIG.cards_for(10)
	var twenty := CONFIG.cards_for(20)
	assert_true(ten.size() == 6 and twenty.size() == 8, "6 cards at wave 10, 8 at wave 20")
	assert_true((ten + twenty).all(func(card: StringName) -> bool: return card in all), "every card is a card of the game")
	assert_true(ten.all(func(card: StringName) -> bool: return SkillCard.tier_of(card) == A), "wave 10 only has A cards")
	var high := twenty.filter(func(card: StringName) -> bool: return SkillCard.tier_of(card) == S)
	assert_true(high.size() == 3 and twenty.size() - high.size() == 5, "wave 20 has 3 S cards and the 5 strongest A cards")
	var every_a := all.filter(func(card: StringName) -> bool: return SkillCard.tier_of(card) == A)
	assert_true(every_a.all(func(card: StringName) -> bool: return (card in ten) != (card in twenty)), "every A card is on exactly one of the two")
	var best: Array[StringName] = [&"star_chart:S", &"blade_rain:S", &"celestial_rupture:S", &"eclipse:S", &"phantom_echo:S"]
	assert_true(best.all(func(card: StringName) -> bool: return card in all and not card in twenty), "the 5 strongest S cards are on none")
	assert_true(CONFIG.cards_for(5).is_empty() and CONFIG.cards_for(15).is_empty() and CONFIG.cards_for(30).is_empty(), "the other boss waves have no wheel")
	assert_true(CONFIG.shards == 1, "the won card pays 1 shard")


func test_draw() -> void:
	print("\n[GROUP 2] The draw")
	var cards := CONFIG.cards_for(20)
	assert_true(BossWheel.draw(cards, 77, 20) == BossWheel.draw(cards, 77, 20), "the same run and wave give the same card")
	var counts: Dictionary[StringName, int] = {}
	for run_seed in 8000:
		var card := BossWheel.draw(cards, run_seed, 20)
		counts[card] = counts.get(card, 0) + 1
	var even := counts.size() == 8
	for card in counts:
		even = even and absi(counts[card] - 1000) < 130
	assert_true(even, "over 8000 runs each of the 8 cards comes about 1000 times")
	var none: Array[StringName] = []
	assert_true(BossWheel.draw(none, 1, 10) == &"", "an empty wheel gives nothing")


func test_award() -> void:
	print("\n[GROUP 3] What the won card pays")
	var meta := {}
	var result := BossWheel.award(meta, &"spirit_line:A", 1)
	assert_true(result["is_new"] and SkillCollection.is_owned(meta, &"spirit_line:A") and SkillCollection.get_shards(meta, &"spirit_line:A") == 1, "a new card is unlocked with 1 shard")
	assert_true(result["joined_deck"] and SkillCollection.in_pool(meta, &"spirit_line:A") and SkillCollection.get_pool(meta).size() == 21, "with room in the deck it joins it")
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
		var cards := CONFIG.cards_for(10 if turn % 2 == 0 else 20)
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


func test_featured_set() -> void:
	print("\n[GROUP 5] The set that comes with the card")
	var made := await _service_world()
	var gold: GoldManager = made[2]
	var service: RewardService = made[3]
	gold.gold = 5000
	service.feature_card(&"spirit_line:A")
	var card := _on_table(service, &"spirit_line")
	assert_true(service.get_current_offer().size() == 3 and not card.is_empty() and card["tier"] == A and card["is_new"], "the new skill is one of the three cards, at its tier")
	assert_true(card["price"] == service.config.card_price(A) and card["price"] > 0, "it costs what an A card costs")
	assert_true(service.state.rerolls_used == 0 and service.state.picks_used == 0, "it is no reroll and no pick")
	service.refresh_offer()
	assert_true(not _on_table(service, &"spirit_line").is_empty(), "it stays when the set is drawn again")
	service.reroll()
	service.state.rerolls_used += 1
	assert_true(service._featured == &"", "a paid reroll lets it go")
	service.feature_card(&"spirit_line:A")
	assert_true(service.pick(&"spirit_line") and service.state.active.has(&"spirit_line") and service.state.get_tier(&"spirit_line") == A, "it can be bought at once")
	assert_true(service._featured == &"", "and it is off the table after that")
	service.feature_card(&"spirit_line:A")
	card = _on_table(service, &"spirit_line")
	assert_true(not card.is_empty() and card["next_level"] == 2, "held already: its next level is offered")
	service.state.levels[&"spirit_line"] = GameConfig.skill_max_level
	service.feature_card(&"spirit_line:A")
	assert_true(not service.can_feature(&"spirit_line:A") and _on_table(service, &"spirit_line").is_empty() and service.get_current_offer().size() == 3, "at its top level: a plain new set")
	service.grant(service.find_card_data(&"gravity_well"), 1, 2, A)
	service.feature_card(&"gravity_well:S")
	card = _on_table(service, &"gravity_well")
	assert_true(card.get("rank_up", false) and card["tier"] == S, "the high card of a held low one comes as a rank up")
	service.grant(service.find_card_data(&"gravity_well"), 1, 2, S)
	assert_true(not service.can_feature(&"gravity_well:A"), "the low card of a held high one cannot be bought")
	var before := service.get_current_offer().map(func(c: Dictionary) -> StringName: return c["id"])
	var changed := false
	for i in 4:
		service.feature_card(&"gravity_well:A")
		changed = changed or service.get_current_offer().map(func(c: Dictionary) -> StringName: return c["id"]) != before
	assert_true(changed, "the set is still renewed then")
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
	EventBus.boss_reward_paid.emit(5)
	assert_true(not wheel.is_waiting(), "the boss of wave 5 has no wheel")
	run_state.is_tutorial = true
	EventBus.boss_reward_paid.emit(10)
	assert_true(not wheel.is_waiting(), "the tutorial run has none")
	run_state.is_tutorial = false
	run_state.is_training = true
	EventBus.boss_reward_paid.emit(10)
	assert_true(not wheel.is_waiting(), "the training room has none")
	run_state.is_training = false
	commander.is_dead = true
	EventBus.boss_reward_paid.emit(10)
	assert_true(wheel.is_waiting() and not wheel.is_open(), "the fall of the boss is seen first")
	await get_tree().create_timer(0.4).timeout
	assert_true(_opened.is_empty() and wheel.is_waiting(), "it waits while the commander is down")
	var writes := _repo.writes
	commander.is_dead = false
	await get_tree().create_timer(0.15).timeout
	assert_true(_opened.size() == 1 and wheel.is_open() and get_tree().paused and TimeManager.has_pause_reason(TimeManager.REASON_BOSS_WHEEL), "then the game freezes and the wheel opens")
	var card: StringName = _opened[0]["card"] if not _opened.is_empty() else &""
	var meta := SaveManager.get_section(SaveManager.META)
	assert_true(card in CONFIG.cards_for(10) and SkillCollection.is_owned(meta, card) and SkillCollection.get_shards(meta, card) == 1, "the card is on the account before the wheel turns")
	assert_true(_repo.writes == writes + 1, "and written to the save")
	EventBus.boss_wheel_closed.emit()
	assert_true(not get_tree().paused and not wheel.is_open(), "the game goes on when the wheel is closed")
	assert_true(rewards.state.pool.has(card) and not _on_table(rewards, SkillCard.skill_of(card)).is_empty(), "the card is in the pool of the run and on the table")
	var table := rewards.get_current_offer()
	EventBus.boss_wheel_closed.emit()
	assert_true(rewards.get_current_offer() == table, "a second close changes nothing")
	EventBus.boss_reward_paid.emit(20)
	# GameState would answer the end of a run with the run end screen.
	EventBus.run_ended.disconnect(GameState._on_run_ended)
	EventBus.run_ended.emit(&"ABANDONED", {"tutorial": true})
	EventBus.run_ended.connect(GameState._on_run_ended)
	await get_tree().create_timer(0.3).timeout
	assert_true(_opened.size() == 1 and not wheel.is_waiting(), "a run that ended first gets no wheel")
	wheel.open(20)
	assert_true(get_tree().paused, "wave 20 opens one too")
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


func test_screen() -> void:
	print("\n[GROUP 7] The screen")
	var screen := SCREEN.instantiate() as BossWheelScreen
	add_child(screen)
	var closes := [0]
	EventBus.boss_wheel_closed.connect(func() -> void: closes[0] += 1)
	var cards := CONFIG.cards_for(20)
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
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", real)
	screen.free()
