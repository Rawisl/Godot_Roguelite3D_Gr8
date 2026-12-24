extends "res://tests/boss_lab.gd"
## Runner for the boss lab: every move of every boss is listed by name and can be played, one is repeated and nothing
## else, and the boss waits or fights by itself as told.


func run() -> void:
	SaveManager.can_write = false
	DarknessRule.find(get_tree()).light_map()
	_build_panel()
	assert_true(picker.play_button.disabled, "no move can be picked without a boss")
	TimeManager.set_slow(4.0)
	for index in _boss_option.item_count:
		_boss_option.select(index)
		await _check_moves(_boss_option.get_item_metadata(index))
	await _check_choice()


func _check_moves(id: StringName) -> void:
	var unnamed: Array[StringName] = []
	var unplayed: Array[StringName] = []
	await _call()
	var moves := boss.boss().moves
	assert_true(picker.move_option.item_count == moves.size(), "%s: its %d moves are listed" % [id, moves.size()])
	for m in moves:
		var key := "debug.move.%s.%s" % [id, m.id]
		if tr(key) == key:
			unnamed.append(m.id)
		if boss.stage > m.last_stage:
			await _call()
		if not picker.play(m.id) or not await _wait_for(func() -> bool: return boss.move == m, 1500):
			unplayed.append(m.id)
		await frames(5)
	assert_true(unnamed.is_empty(), "%s: every move has a name %s" % [id, unnamed])
	assert_true(unplayed.is_empty(), "%s: every move can be played %s" % [id, unplayed])


func _check_choice() -> void:
	_boss_option.select(DarkPointGame.BOSSES.keys().find(&"abyss_duelist"))
	await _call()
	var from := commander.global_position
	Input.action_press(&"move_right")
	await frames(30)
	Input.action_release(&"move_right")
	assert_true(flat(commander.global_position, from) > 0.5, "the commander can be moved")
	var seen: Array[StringName] = []
	boss.move_started.connect(func(id: StringName) -> void: seen.append(id))
	await frames(240)
	assert_true(seen.is_empty(), "left alone it waits")
	picker.repeat_check.button_pressed = true
	picker.play(&"final_duel")
	await _wait_for(func() -> bool: return seen.size() >= 2, 4000)
	assert_true(seen.size() >= 2 and seen.all(func(id: StringName) -> bool: return id == &"final_duel"), "a move is repeated and nothing else is played %s" % [seen])
	assert_true(not picker.play(&"no_such_move"), "a move it does not have is refused")
	picker.repeat_check.button_pressed = false
	boss.stop_attack_sequence()
	seen.clear()
	picker.is_free = true
	await _wait_for(func() -> bool: return not seen.is_empty(), 2000)
	assert_true(not seen.is_empty(), "set free it chooses by itself")
	kill_boss()
	assert_true(boss.is_dead, "the last button kills it")
	clean()
	await frames(3)
	assert_true(picker.play_button.disabled, "the list closes when the boss is gone")


func _call() -> void:
	call_boss()
	await frames(6)


func _wait_for(done: Callable, most_frames: int) -> bool:
	for i in most_frames:
		if done.call():
			return true
		await get_tree().physics_frame
	return false
