extends Node
## The wave deck on its own: cards drawn from the wave preview when the wave starts, counts that
## go down as units of that wave die, merging across waves, curse cards that leave with their
## wave, the hover list limit, skipping the draw and a new run.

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
	await _test_skip()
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
	_check(deck.is_drawing(), "the drawn cards show in the middle of the screen")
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
