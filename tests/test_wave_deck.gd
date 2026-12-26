extends Node
## The wave deck on its own: cards drawn from the wave preview when the wave starts, counts that
## go down as units of that wave die, merging across waves, curse cards that leave with their
## wave, cleared waves taking their leftover counts, the boss weapon note, clicks passing through
## the drawn cards, the hover list limit, the small draw grid under the deck, skipping the draw, a new run,
## the drawn cards built one a frame (none after a skip) and the warm-up draw.

const DECK := preload("res://ui/hud/parts/wave_deck.tscn")
const GRUNT := preload("res://data/enemies/grunt.tres")
const ARCHER := preload("res://data/enemies/archer.tres")

var passes := 0
var fails := 0
var deck: WaveDeck
var _units: Array[Enemy] = []


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	deck = DECK.instantiate() as WaveDeck
	deck.position = Vector2(652, 86)
	layer.add_child(deck)
	await get_tree().process_frame
	await _test_hidden_while_empty()
	_test_draw_and_counts()
	_test_merge_and_curse()
	_test_hazard_units()
	_test_boss_first()
	_test_list_limit()
	_test_cleared_wave()
	_test_boss_note()
	await _test_clicks_pass_through()
	await _test_draw_grid()
	await _test_skip()
	await _test_one_card_a_frame()
	await _test_warm_up()
	_test_unknown_wave_and_reset()
	for unit in _units:
		unit.free()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _test_hidden_while_empty() -> void:
	_check(not deck.is_shown(), "an empty deck is hidden")
	_start(1, {&"grunt": 1})
	_check(not deck.is_shown(), "a draw into an empty deck keeps it hidden until the dots land")
	deck.skip_draw()
	for i in 120:
		if not deck.is_drawing():
			break
		await get_tree().process_frame
	_check(deck.is_shown(), "the deck shows once the dots land")
	_kill(_spawn(GRUNT, 1))
	_check(not deck.is_shown() and deck.held_count() == 0, "the deck hides again when its last card leaves")
	deck.reset()


func _test_draw_and_counts() -> void:
	_start(1, {&"grunt": 3, &"archer": 2})
	_check(deck.type_ids() == [&"grunt", &"archer"] and deck.held_count() == 2,
			"a wave start draws one card per enemy type of its preview")
	_check(deck.count_of(&"grunt") == 3 and deck.count_of(&"archer") == 2,
			"each card counts the units of its type still to come")
	_check(deck.is_drawing(), "the drawn cards show under the deck")
	var grunts := [_spawn(GRUNT, 1), _spawn(GRUNT, 1), _spawn(GRUNT, 1)]
	_spawn(ARCHER, 1)
	_check(deck.count_of(&"grunt") == 3, "spawning does not change the count: waiting units count too")
	_kill(grunts[0])
	_check(deck.count_of(&"grunt") == 2, "a unit dying takes one off its card")
	grunts[0].tree_exiting.emit()
	_check(deck.count_of(&"grunt") == 2, "the same unit is never counted down twice")
	_kill(grunts[1])
	_kill(grunts[2])
	_check(not deck.type_ids().has(&"grunt") and deck.held_count() == 1, "a card at 0 leaves the deck")


func _test_merge_and_curse() -> void:
	_start(2, {&"archer": 4}, false, &"swift")
	_check(deck.count_of(&"archer") == 6 and deck.type_ids() == [&"archer"],
			"a later wave with the same type adds to its card instead of a new one")
	_check(deck.curse_waves() == [2] and deck.held_count() == 2, "the curse card of a wave joins the deck")
	_start(3, {&"archer": 1}, false, &"swift")
	_check(deck.curse_waves() == [2, 3], "curse cards of two waves never merge")
	var wave_two: Array[Enemy] = []
	for i in 4:
		wave_two.append(_spawn(ARCHER, 2))
	for unit in wave_two:
		_kill(unit)
	_check(deck.curse_waves() == [3], "a curse card leaves when the last unit of its wave is gone")
	_check(deck.count_of(&"archer") == 3, "the merged card keeps the units of the other waves")


func _test_hazard_units() -> void:
	var before := deck.count_of(&"archer")
	var room := _spawn(ARCHER, 3, true)
	_kill(room)
	_check(deck.count_of(&"archer") == before, "Hazard Trial room units never touch the deck")


func _test_boss_first() -> void:
	_start(5, {&"bulwark": 1, &"grunt": 2}, true)
	_check(deck.type_ids()[0] == &"bulwark", "the boss card comes first")
	_check(deck.list_rows()[0][1] == "×1", "the hover list shows the boss count")


func _test_list_limit() -> void:
	deck.reset()
	var types := [&"grunt", &"archer", &"sniper", &"rider", &"assassin", &"knight", &"brute"]
	for i in types.size():
		_start(10 + i, {types[i]: 1})
	for wave in [20, 21, 22]:
		_start(wave, {&"undead": 1}, false, &"armored")
	_check(deck.held_count() == 11, "the deck holds every card")
	var rows := deck.list_rows()
	var wave_tags := rows.filter(func(row: Array) -> bool: return row[1].begins_with(tr("hud.wave")))
	_check(rows.size() == 8, "the hover list shows at most 8 cards")
	_check(wave_tags.size() == 0 and deck.type_ids().size() == 8,
			"with too many cards the oldest curse cards drop out of the list first")


func _test_cleared_wave() -> void:
	deck.reset()
	_start(40, {&"grunt": 5}, false, &"armored")
	_start(41, {&"grunt": 2})
	var spawned := _spawn(GRUNT, 40)
	_kill(spawned)
	_check(deck.count_of(&"grunt") == 6, "a merged card counts both waves")
	EventBus.wave_cleared.emit(40)
	_check(deck.count_of(&"grunt") == 2 and deck.curse_waves().is_empty(),
			"a cleared wave takes the units it never spawned off the cards, with its curse card")
	_kill(_spawn(GRUNT, 40))
	_check(deck.count_of(&"grunt") == 2, "a unit of a cleared wave no longer counts down another wave")


func _test_boss_note() -> void:
	_check(deck._boss_note(&"bulwark", 9) == deck._traits(&"bulwark"), "the first boss does not promise a weapon")
	var run := RunState.new()
	add_child(run)
	run.mode = GameModeData.load_mode(GameModeData.CAMPAIGN)
	var schedule := BossLooks.run_schedule()
	var sure := BossSchedule.last_sure_wave(schedule, run.mode)
	for wave in schedule:
		var leaves := wave == sure or wave == GameConfig.victory_wave
		_check(deck._boss_note(&"bulwark", wave) == (tr("wave_card.boss_drop") if leaves else deck._traits(&"bulwark")),
				"campaign: the boss of wave %d %s" % [wave, "tells of its weapon" if leaves else "promises none"])
	for mode: StringName in [GameModeData.ENDLESS, GameModeData.CAVE]:
		run.mode = GameModeData.load_mode(mode)
		run.run_bosses_defeated = 0
		_check(deck._boss_note(&"bulwark", 9) == deck._traits(&"bulwark"), "%s: nor the first one of its run" % mode)
		for beaten in [1, 2, 5]:
			run.run_bosses_defeated = beaten
			_check(deck._boss_note(&"bulwark", 9) == tr("wave_card.boss_drop"), "%s: after %d the next one tells of it" % [mode, beaten])
			_check(deck._boss_note(&"bulwark", GameConfig.victory_wave) == deck._traits(&"bulwark"), "%s: but not when it is the last" % mode)
	var owned: int = deck._owned_weapons
	deck._owned_weapons = deck.weapons.size()
	_check(deck._boss_note(&"bulwark", 9) == deck._traits(&"bulwark"), "with every weapon in the run no boss does")
	deck._owned_weapons = owned
	run.free()


func _test_clicks_pass_through() -> void:
	deck.reset()
	_start(50, {&"grunt": 1, &"archer": 1})
	await _frames(3)
	var cards := deck.find_children("*", "FlipCard", true, false)
	_check(not cards.is_empty() and cards.all(func(card: Control) -> bool:
			return card.mouse_filter == Control.MOUSE_FILTER_IGNORE),
			"clicks go through the drawn cards to the battle")
	# Earlier draws are freed at the end of the frame; only the draw on screen counts.
	var buttons := deck.find_children("*", "Button", true, false).filter(func(button: Node) -> bool:
		return not button.is_queued_for_deletion() and not button.get_parent().is_queued_for_deletion())
	_check(buttons.is_empty(), "the draw has no button")


func _test_draw_grid() -> void:
	deck.reset()
	_check(deck.draw_grid_columns(4, 700.0, 1920.0) == 2, "four cards sit two a row")
	_check(deck.draw_grid_columns(5, 700.0, 1920.0) == 3, "five cards sit three then two when there is room")
	_check(deck.draw_grid_columns(5, 860.0, 1920.0) == 2, "five cards sit 2-2-1 when three a row would reach the middle")
	_start(51, {&"grunt": 1, &"archer": 1, &"sniper": 1})
	await _frames(3)
	var cards: Array[Node] = deck.find_children("*", "FlipCard", true, false).filter(func(card: Node) -> bool:
		return not card.is_queued_for_deletion() and not card.get_parent().is_queued_for_deletion())
	_check(cards.size() == 3 and cards.all(func(card: FlipCard) -> bool:
			return card.picture_only and card.card_size == deck.draw_card_size),
			"the drawn cards are small and show only their picture")
	var deck_rect := deck.get_global_rect()
	var spots: Array[Vector2] = []
	for card: FlipCard in cards:
		spots.append(card.global_position + card.margin)
	_check(spots.size() == 3 and spots.all(func(spot: Vector2) -> bool: return spot.y > deck_rect.end.y),
			"the grid hangs under the deck")
	_check(spots.size() == 3 and is_equal_approx(spots[0].x, deck_rect.position.x)
			and spots[1].x > spots[0].x and is_equal_approx(spots[1].y, spots[0].y)
			and is_equal_approx(spots[2].x, spots[0].x) and spots[2].y > spots[0].y,
			"cards fill the grid left to right, then top to bottom")


func _test_skip() -> void:
	deck.reset()
	_start(30, {&"grunt": 2, &"archer": 1}, false, &"swift")
	var finished := []
	deck.draw_finished.connect(func(wave: int) -> void: finished.append(wave), CONNECT_ONE_SHOT)
	deck.skip_draw()
	for i in 120:
		if not finished.is_empty():
			break
		await get_tree().process_frame
	_check(finished == [30] and not deck.is_drawing(), "skipping sends the dots in and ends the draw")
	_check(deck.held_count() == 3, "skipping keeps the cards in the deck")


func _test_unknown_wave_and_reset() -> void:
	var held := deck.held_count()
	EventBus.wave_started.emit(99, false)
	_check(deck.held_count() == held and not deck.is_drawing(), "a wave with no preview draws nothing")
	EventBus.run_started.emit()
	_check(deck.held_count() == 0 and not deck.is_drawing(), "a new run empties the deck")


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _drawn_cards() -> Array[Node]:
	var cards: Array[Node] = []
	for card in deck.find_children("*", "FlipCard", true, false):
		if card.is_queued_for_deletion() or card.get_parent().is_queued_for_deletion():
			continue
		if card.get_parent().name != &"WarmDraw":
			cards.append(card)
	return cards


func _test_one_card_a_frame() -> void:
	deck.reset()
	await _frames(1)
	_start(60, {&"grunt": 1, &"archer": 1, &"sniper": 1})
	_check(_drawn_cards().size() == 1, "the wave start builds only the first drawn card")
	await _frames(1)
	_check(_drawn_cards().size() == 2, "the next card comes a frame later")
	await _frames(2)
	_check(_drawn_cards().size() == 3, "until every card of the wave is drawn")
	deck.reset()
	await _frames(1)
	_start(61, {&"grunt": 1, &"archer": 1, &"sniper": 1})
	deck.skip_draw()
	await _frames(3)
	_check(_drawn_cards().size() <= 1, "a skipped draw builds no more cards")
	deck.reset()
	await _frames(1)


func _test_warm_up() -> void:
	_check(deck.is_in_group(ShaderWarmup.UI_GROUP), "the deck joins the warm-up group")
	deck.warm_up()
	var warm := deck.find_children("WarmDraw", "", true, false)
	var kinds := {}
	if not warm.is_empty():
		for card: FlipCard in warm[0].get_children():
			kinds[card.kind] = true
	_check(kinds.size() == 3, "the warm-up builds one card of each kind")
	_check(not deck.is_drawing(), "the warm-up is not a draw")
	deck.end_warm_up()
	await _frames(1)
	_check(deck.find_children("WarmDraw", "", true, false).is_empty(), "end_warm_up takes the cards away")


func _start(wave: int, composition: Dictionary, is_boss := false, curse := &"") -> void:
	EventBus.wave_preview_ready.emit(wave, composition, is_boss, curse)
	EventBus.wave_started.emit(wave, is_boss)


func _spawn(data: EnemyData, wave: int, in_room := false) -> Enemy:
	var unit := Enemy.new()
	unit.data = data
	unit.spawn_wave = wave
	unit.in_hazard_room = in_room
	_units.append(unit)
	EventBus.enemy_spawned.emit(unit)
	return unit


func _kill(unit: Enemy) -> void:
	unit.state_changed.emit(Enums.EnemyState.DEAD, Enums.EnemyState.ADVANCE)


func _check(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)
