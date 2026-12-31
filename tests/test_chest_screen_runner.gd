extends Node
## Acceptance runner for the chest screen: the open buttons, the save before the first card, the batches,
## the skip to the end. Prints PASS/FAIL then quits.

var passes: int = 0
var fails: int = 0
var _repo: MemorySaveRepository


class MemorySaveRepository extends SaveRepository:
	var stored: Dictionary = {}
	var writes: int = 0
	func has_data() -> bool: return not stored.is_empty()
	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return stored.duplicate(true)
	func save_data(envelope: Dictionary) -> Error:
		stored = envelope.duplicate(true)
		writes += 1
		last_error = OK
		return OK


func _ready() -> void:
	print("\n=======================================================")
	print("                  CHEST SCREEN TEST                    ")
	print("=======================================================")
	var real_repo := SaveManager.repository
	var real_data := SaveManager.data.duplicate(true)
	var real_can_write := SaveManager.can_write
	var real_loaded_from := SaveManager.loaded_from
	var real_load_failure := SaveManager.load_failure
	await test_buttons_and_save_first()
	await test_panels()
	await test_stage_and_portal()
	await test_in_the_menu_room()
	await test_batches()
	await test_open_again()
	await test_collection_upgrade()
	await test_upgrade_screen()
	await test_upgrade_screen_on_phones()
	test_removed_card_has_no_dot()
	await test_upgrade_row()
	await test_pool_moves()
	await test_close_asks_to_save()
	await test_auto_pick()
	await test_shelf_filters_and_slide()
	await test_detail_numbers()
	SaveManager.can_write = true
	SaveManager.set_repository(real_repo)
	SaveManager.load_save()
	SaveManager.data = real_data
	SaveManager.can_write = real_can_write
	SaveManager.loaded_from = real_loaded_from
	SaveManager.load_failure = real_load_failure
	print("=======================================================")
	print("CHEST SCREEN TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================")
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _begin() -> void:
	_repo = MemorySaveRepository.new()
	SaveManager.set_repository(_repo)
	SaveManager.load_save()
	SaveManager.can_write = true


func _new_screen() -> ChestScreen:
	var screen: ChestScreen = (load("res://ui/screens/chest_screen.tscn") as PackedScene).instantiate()
	add_child(screen)
	await get_tree().process_frame
	return screen


## Turns the wheel over a point of the window, as a player does.
func _wheel(at: Vector2, button: MouseButton, turns: int) -> void:
	for i in turns:
		for down: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = button
			event.pressed = down
			event.position = at
			event.global_position = at
			get_viewport().push_input(event, true)


## Where the middle of a tile of the flat list is seen on the board.
func _on_board(screen: ChestScreen, tile: Control) -> Vector2:
	var at := tile.get_global_rect().get_center() / Vector2(screen._list._face.size_2d_override)
	var seen := screen._list._to_list.inverse() * Vector3(at.x, at.y, 1.0)
	return Vector2(seen.x, seen.y) / seen.z


## Waits until the chest has finished falling (or going), so the buttons answer again.
func _wait_idle(screen: ChestScreen) -> void:
	for i in 60:
		if not screen._busy:
			return
		await get_tree().create_timer(0.1).timeout


func test_buttons_and_save_first() -> void:
	print("\n[GROUP 1] The open buttons follow the chests held; the result is saved before the cards")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.add_chests(meta, &"ash", 9)
	var screen := await _new_screen()
	assert_true(screen.selected == &"ash", "the chest that is held is the chosen one")
	assert_true(screen._busy and not screen.open_one.disabled, "it can be opened while it still falls")
	await _wait_idle(screen)
	assert_true(screen._chest_shown and not screen.open_one.disabled and screen.open_ten.disabled and not screen.open_all.disabled, "with 9 chests one and all open, ten does not")
	assert_true(screen.open_all.text.contains("9"), "the last button says how many all is")
	assert_true(screen._stage.is_name_shown(), "the name shows over the chest that has fallen")
	screen.select_chest(&"cave")
	assert_true(screen.selected == &"cave" and screen.open_one.disabled and screen.open_all.disabled and screen._empty.visible, "no cave chest, no open, and a line says where they come from")
	assert_true(not screen._stage.is_name_shown(), "the name goes when another type is chosen")
	await _wait_idle(screen)
	assert_true(screen._chest_shown and screen._stage._pivot.visible and screen.open_one.disabled,
			"the chest of a type that is not held falls too, and the open button stays off")
	screen.select_chest(&"ash")
	await _wait_idle(screen)
	assert_true(screen._chest_shown and not screen.open_one.disabled and not screen._empty.visible, "the chest of the other type goes and a new one falls")
	var writes_before := _repo.writes
	screen.open_all.pressed.emit()
	assert_true(screen.phase == &"reveal" and screen._results.size() == 9, "all opens the 9")
	assert_true(not screen._stage.is_name_shown(), "no name over a chest that opens")
	assert_true(_repo.writes == writes_before + 1, "saved once, before the first card turns")
	assert_true(SkillCollection.chest_count(meta, &"ash") == 0, "the chests are gone")
	var on_disk: Dictionary = _repo.stored["data"]["meta"]
	assert_true(int(on_disk["chests"]["ash"]) == 0, "the stored copy already shows them gone")
	screen.skip()
	assert_true(screen.step == ChestScreen.Step.SHOWN and screen._cards.all(func(card: ChestResultCard) -> bool: return card.face_up), "skip shows every card face up at once")
	assert_true(screen._bottom.visible and not screen._again.visible, "with no chest left there is only the way back")
	screen.finish()
	assert_true(screen.phase == &"pick" and screen.open_one.disabled, "and the panels are there at once, with no chests")
	await _wait_idle(screen)
	assert_true(screen._chest_shown and screen._stage._pivot.visible and screen.open_one.disabled,
			"after the last chest one falls again, and the open button stays off")
	screen.open_chests(&"ash", 1)
	assert_true(screen.phase == &"pick", "opening with no chest held does nothing")
	screen.queue_free()
	await get_tree().process_frame
	_begin()
	screen = await _new_screen()
	await _wait_idle(screen)
	assert_true(screen.selected == ChestScreen.CHEST_IDS[0] and screen._chest_shown and screen._stage._pivot.visible
			and screen.open_one.disabled, "an account with no chest at all still sees the first one fall")
	screen.queue_free()
	await get_tree().process_frame


func test_panels() -> void:
	print("\n[GROUP 1B] The panels: the odds of the chosen chest, the chests held, the cards grey until owned, hidden while opening")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.add_chests(meta, &"ash", 9)
	SkillCollection.add_chests(meta, &"cave", 3)
	var screen := await _new_screen()
	await _wait_idle(screen)
	assert_true(_odds(screen) == _wanted_odds(&"ash"), "the odds list S first and read from the chest (%s)" % ", ".join(_odds(screen)))
	assert_true(_left(screen, &"ash").contains("9") and _left(screen, &"cave").contains("3"), "each tab says how many are held")
	assert_true(screen._tabs[&"ash"].button_pressed and not screen._tabs[&"cave"].button_pressed, "the tab of the chosen chest is lit")
	screen.select_chest(&"cave")
	assert_true(_odds(screen) == _wanted_odds(&"cave"), "the odds change with the chest")
	assert_true(screen._tabs[&"cave"].button_pressed and not screen._tabs[&"ash"].button_pressed, "the light moves with the choice")
	screen._tabs[&"cave"].set_pressed_no_signal(false)
	screen.select_chest(&"cave")
	assert_true(screen._tabs[&"cave"].button_pressed, "pressing the chosen tab again leaves it chosen")
	await _wait_idle(screen)
	var cards := ChestData.load_chest(&"cave").cards_from(SkillCard.all_cards(SkillRunner.SKILLS, SkillRunner.REWARD_CONFIG))
	assert_true(screen._tiles.get_child_count() == cards.size(), "every card of the chest is listed, no other (%d)" % cards.size())
	var grey_ok := true
	var owned_first := true
	var seen_unowned := false
	for tile: ChestCardTile in screen._tiles.get_children():
		var owned := SkillCollection.is_owned(meta, tile.card_id)
		grey_ok = grey_ok and (tile.modulate == Color.WHITE) == owned
		if not owned:
			seen_unowned = true
		elif seen_unowned:
			owned_first = false
	assert_true(grey_ok and owned_first, "cards not owned are grey and come after the owned ones")
	var have := cards.filter(func(card: StringName) -> bool: return SkillCollection.is_owned(meta, card)).size()
	assert_true(screen._owned.text.contains("%d/%d" % [have, cards.size()]), "the count of owned cards shows (%s)" % screen._owned.text)
	assert_true(screen._hud.visible, "the panels show while choosing")
	var first := screen._tiles.get_child(0) as ChestCardTile
	var shown := first.card_id
	first.card_id = &"as_it_was"
	screen._refresh_pick()
	assert_true(first.card_id == &"as_it_was", "the list is left alone while the owned cards are the same")
	SkillCollection.add_shards(meta, shown, 9999)
	screen._refresh_pick()
	assert_true(screen._tiles.get_child(0) == first and first.card_id == shown and screen._tiles.get_child_count() == cards.size(),
			"once they change it is filled again, in the same tiles")
	assert_true(first._count.has_theme_constant_override(&"outline_size") and first._bar.has_theme_stylebox_override(&"fill"), "a card with enough shards has the orange bar")
	SkillCollection.add_shards(meta, shown, -9999)
	screen._refresh_pick()
	assert_true(not first._bar.has_theme_stylebox_override(&"fill") and first._count.get_theme_color(&"font_color") == Color.WHITE, "and gives it back without them")
	screen.select_chest(&"inferno")
	var inferno := ChestData.load_chest(&"inferno")
	var own := inferno.cards_from(SkillCard.all_cards(SkillRunner.SKILLS, SkillRunner.REWARD_CONFIG))
	assert_true(screen._tiles.get_children().all(func(tile: ChestCardTile) -> bool: return tile.card_id in own), "the list follows the chosen chest")
	assert_true(screen._empty.visible and screen._empty.text.contains(tr(inferno.mode_key)), "with none held, a line says which map drops it")
	await _wait_idle(screen)
	screen.select_chest(&"cave")
	await _wait_idle(screen)
	screen.open_chests(&"cave", 1)
	assert_true(screen._spare_cards.size() == 1, "a card is built while the chest shakes")
	assert_true(not screen._hud.visible, "the panels are gone while the cards show")
	screen.go_back()
	assert_true(screen.phase == &"reveal" and screen.step == ChestScreen.Step.SHOWN, "back shows the cards first")
	screen.go_back()
	assert_true(screen._hud.visible and screen.phase == &"pick" and screen._chest_shown, "then the panels, the next chest already there")
	screen.queue_free()
	await get_tree().process_frame


func _odds(screen: ChestScreen) -> Array[String]:
	var odds: Array[String] = []
	for chip in screen._odds.get_children():
		odds.append((chip.get_node(^"Share") as Label).text)
	return odds


func _wanted_odds(chest_id: StringName) -> Array[String]:
	var weights := ChestData.load_chest(chest_id).tier_weights
	var total := 0.0
	for weight in weights:
		total += weight
	var want: Array[String] = []
	for tier in range(weights.size() - 1, -1, -1):
		want.append("%s%%" % String.num(weights[tier] / total * 100.0, 1).trim_suffix(".0"))
	return want


func _left(screen: ChestScreen, chest_id: StringName) -> String:
	return screen._tabs[chest_id].get_left_text()


func test_stage_and_portal() -> void:
	print("\n[GROUP 1C] The chest falls, goes away and the portal opens and shuts")
	var stage := ChestStage.new()
	add_child(stage)
	await get_tree().process_frame
	stage.setup(ChestData.load_chest(&"ash"))
	var touched := [false]
	stage.landed.connect(func() -> void: touched[0] = true)
	stage.drop_in()
	assert_true(stage.is_running() and not touched[0], "the chest is falling")
	stage.skip()
	assert_true(touched[0] and not stage.is_running(), "ending the fall puts the chest on the floor")
	stage.dismiss()
	assert_true(stage.is_running(), "the chest is going away")
	stage.skip()
	assert_true(not stage.is_running(), "and is gone")
	stage.queue_free()
	var portal := ChestPortal.new()
	add_child(portal)
	assert_true(not portal.visible, "the portal starts shut")
	portal.open()
	await portal.opened
	assert_true(portal.visible and is_equal_approx(portal.amount, 1.0), "the portal opens wide")
	portal.close()
	await portal.closed
	assert_true(not portal.visible and is_zero_approx(portal.amount), "and shuts")
	portal.queue_free()
	await get_tree().process_frame


func test_in_the_menu_room() -> void:
	print("\n[GROUP 1D] From the main menu the camera goes to the chest spot, and comes back on close")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.add_chests(meta, &"ash", 2)
	var menu: Node = (load("res://ui/screens/main_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	for i in 10:
		await get_tree().process_frame
	var room: MenuRoom = menu._room
	var start_view := room.view_camera().global_transform
	menu._open_chests()
	await menu._room.get_tree().create_timer(1.3).timeout
	var screen: ChestScreen = menu._chest_screen
	assert_true(screen != null and screen.room == room, "the chest screen opens over the room")
	var look := (room.view_camera().global_transform.basis * Vector3.FORWARD).normalized()
	var to_spot := (room.chest_anchor().global_position - room.view_camera().global_position).normalized()
	assert_true(look.dot(to_spot) > 0.8, "the camera looks at the chest spot")
	if screen._portal.amount < 1.0:
		await screen._portal.opened
	assert_true(not screen._stage.is_name_shown(), "no name while the portal is open")
	await screen._portal.closed
	assert_true(screen._stage.is_name_shown(), "the name shows once the portal has shut")
	await _wait_idle(screen)
	assert_true(screen._post.is_standing() and absf(screen._post.global_position.y) < 0.001, "the signpost stands in the floor of the room")
	assert_true(screen._list.corners.size() == 4 and screen.get_global_rect().encloses(screen._list.bounds()), "the list of cards lies on its board, all of it on the screen")
	var scroll := screen._list._scroll
	var middle := (screen._list.corners[0] + screen._list.corners[1] + screen._list.corners[2] + screen._list.corners[3]) * 0.25
	assert_true(scroll.get_global_rect().has_point(screen._list.to_list(middle)), "the middle of the board is in the list")
	assert_true(screen._list._get_tooltip(_on_board(screen, screen._tiles.get_child(1))) == (screen._tiles.get_child(1) as Control).tooltip_text, "pointing at a card on the slanted board names that card")
	assert_true(not screen._list._has_point(screen._list.corners[0] - Vector2(20.0, 20.0)), "beside the board nothing is caught")
	# The cards of one map fit on the board: more tiles make it scroll.
	for i in 40:
		screen._tiles.add_child(ChestCardTile.new())
	await get_tree().process_frame
	await get_tree().process_frame
	_wheel(middle, MOUSE_BUTTON_WHEEL_DOWN, 4)
	await get_tree().process_frame
	assert_true(scroll.scroll_vertical > 0, "the wheel over the board scrolls its list")
	_wheel(middle, MOUSE_BUTTON_WHEEL_UP, 30)
	await get_tree().process_frame
	assert_true(scroll.scroll_vertical == 0, "and back to the top")
	var pick_origin := room._chest_base.origin
	screen.open_one.pressed.emit()
	await get_tree().create_timer(1.2).timeout
	var front := Vector3(sin(deg_to_rad(screen._stage.world_yaw)), 0.0, cos(deg_to_rad(screen._stage.world_yaw)))
	var from_chest := (room.view_camera().global_position - room.chest_anchor().global_position)
	from_chest.y = 0.0
	assert_true(from_chest.normalized().dot(front) > 0.99, "while a chest opens the camera comes round to face it straight on")
	assert_true(not screen._post.visible and screen._list.corners.is_empty(), "with the signpost out of its way")
	screen.skip()
	screen.finish()
	await get_tree().create_timer(1.2).timeout
	assert_true(room._chest_base.origin.distance_to(pick_origin) < 0.05, "and goes back to the first view when the cards are done")
	assert_true(screen._post.is_standing() and screen._list.corners.size() == 4, "where the signpost is back in the floor")
	await _wait_idle(screen)
	assert_true(screen._chest_shown and screen._stage._pivot.visible, "the next chest stands on the spot")
	room.shake(1.0)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(room.view_camera().global_transform != room._chest_base, "a beat of the chest shakes the camera")
	await get_tree().create_timer(0.6).timeout
	assert_true(room.view_camera().global_transform.is_equal_approx(room._chest_base), "and the camera comes to rest")
	# As when no chest stands on the spot: only the signpost is left to go.
	screen._stage.vanish()
	await screen._stage.finished
	screen._chest_shown = false
	screen.close()
	await get_tree().create_timer(0.12).timeout
	assert_true(is_instance_valid(screen) and screen._post.visible and not screen._post.is_standing(), "closed with no chest there, the signpost is still pulled up first")
	await menu._room.get_tree().create_timer(2.0).timeout
	assert_true(menu._chest_screen == null and not menu._leaving_menu, "the menu is back")
	assert_true(room.view_camera().global_transform.origin.distance_to(start_view.origin) < 0.05, "the camera is where it stood")
	menu.queue_free()
	await get_tree().process_frame


func test_batches() -> void:
	print("\n[GROUP 2] Cards are gathered and all show in one list, one opening of the chest, and a tap never waits")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	# With this seed nearly all of its cards come, more than the screen holds.
	SkillCollection.add_chests(meta, &"dark_point", 100)
	var screen := await _new_screen()
	screen._rng.seed = 5
	# The window without a display is a square, where no list would be too long.
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	screen.size = Vector2(1920.0, 1080.0)
	screen.open_all.pressed.emit()
	assert_true(screen.phase == &"reveal" and screen._results.size() == 100, "Open all opens every chest that is held")
	var merged := ChestOpener.merge(screen._results)
	var total := 0
	var seen: Dictionary = {}
	var last_tier := -1
	var sorted_ok := true
	for entry in merged:
		total += int(entry["count"])
		sorted_ok = sorted_ok and not seen.has(entry["card"]) and int(entry["tier"]) >= last_tier
		seen[entry["card"]] = true
		last_tier = int(entry["tier"])
	assert_true(total == 100 and sorted_ok and merged.size() < 100, "the same card is gathered into one entry, low tiers first (%d entries)" % merged.size())
	var tiers := screen._entries.map(func(entry: Dictionary) -> int: return int(entry["tier"]))
	var falling := tiers.duplicate()
	falling.sort()
	falling.reverse()
	assert_true(screen._entries.size() == merged.size() and merged.size() > 10 and tiers == falling and screen._best_tier == last_tier, "in the list the best tier stands on top")
	assert_true(screen.step == ChestScreen.Step.CHEST and screen._stage.is_running() and screen._skip.visible and not screen._sum.visible, "it starts with the chest, and can be skipped")
	screen._on_reveal_input(_mouse(true))
	assert_true(screen.step == ChestScreen.Step.CHEST or screen._stage.is_running() == false, "a tap ends the move of the chest")
	await get_tree().process_frame
	assert_true(screen.step == ChestScreen.Step.FLIPPING and screen._cards.size() == merged.size(), "and all the cards are there")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var turning := screen._cards_in_sight()
	assert_true(turning.size() > 1 and turning == screen._cards.slice(0, turning.size()), "from the top down, left to right")
	assert_true(not screen._cards[0].face_up and screen._cards.back().face_up, "those in sight start turning, those below are up already")
	screen._on_reveal_input(_mouse(true))
	assert_true(screen.step == ChestScreen.Step.SHOWN and screen._cards.all(func(card: ChestResultCard) -> bool: return card.face_up and is_equal_approx(card.scale.x, 1.0)), "a tap while they turn shows all of them face up at once")
	assert_true(screen._sum.visible and screen._bottom.visible and not screen._skip.visible, "the buttons are there at once, no further screen to go to")
	var bar := screen._cards_area.get_v_scroll_bar()
	assert_true(bar.max_value > bar.page + 100.0, "the list scrolls")
	_wheel(screen._cards_area.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN, 3)
	await get_tree().process_frame
	assert_true(screen._cards_area.scroll_vertical > 0 and screen.phase == &"reveal", "with the wheel over the cards too")
	screen._cards_area.scroll_vertical = int(bar.max_value)
	await get_tree().process_frame
	assert_true(screen._cards_area.get_global_rect().encloses(screen._cards.back().get_global_rect()), "down to the last card")
	screen.tap()
	assert_true(screen.phase == &"reveal", "a stray tap there does not close the cards")
	screen.finish()
	assert_true(screen.phase == &"pick" and screen._cards.is_empty(), "the button does")
	await _wait_idle(screen)
	assert_true(not screen._stage.is_running() and screen._stage.flash == 0.0, "and no light is left once the next chest has fallen")
	screen.queue_free()
	await get_tree().process_frame


func test_open_again() -> void:
	print("\n[GROUP 2B] More chests are opened straight from the cards")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.add_chests(meta, &"ash", 13)
	var screen := await _new_screen()
	screen.open_ten.pressed.emit()
	screen.skip()
	assert_true(screen._again.visible and screen._again.text.contains("3"), "after ten of 13 the button says the 3 that are left")
	screen._again.pressed.emit()
	assert_true(screen.phase == &"reveal" and screen.step == ChestScreen.Step.CHEST and screen._results.size() == 3, "it opens them with no way back to the panels first")
	assert_true(screen._stage.play_speed > screen.open_speed, "the chest is quicker the second time")
	assert_true(not screen._at_once, "and the cards turn again")
	screen.skip()
	assert_true(not screen._again.visible and screen._bottom.visible, "none left, only the way back")
	screen.queue_free()
	await get_tree().process_frame


func _mouse(pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	return event


func _open_screen() -> SkillCollectionScreen:
	var screen: SkillCollectionScreen = (load("res://ui/screens/skill_collection_screen.tscn") as PackedScene).instantiate()
	add_child(screen)
	await get_tree().process_frame
	return screen


func test_collection_upgrade() -> void:
	print("\n[GROUP 3] The detail panel spends shards on a level")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.add_shards(meta, &"sword_wave:C", 3)
	var screen := await _open_screen()
	assert_true(screen.deck_card(&"sword_wave:C") != null and screen.shelf_card(&"sword_wave:C") == null, "a pool card shows in the deck only")
	screen._open_detail(&"sword_wave:C")
	var panel: SkillDetailPanel = screen._detail
	assert_true(panel != null and panel.upgrade_button.visible and not panel.upgrade_button.disabled, "enough shards for level 1")
	var writes_before := _repo.writes
	panel.upgrade_button.pressed.emit()
	assert_true(SkillCollection.get_level(meta, &"sword_wave:C") == 1 and SkillCollection.get_shards(meta, &"sword_wave:C") == 1, "upgraded, one shard left")
	assert_true(_repo.writes == writes_before + 1, "the upgrade is saved")
	assert_true(panel.upgrade_button.disabled and panel.card_id == &"sword_wave:C", "1 shard is short of 4, and the panel stays on the card")
	panel.close()
	await get_tree().process_frame
	screen._open_detail(&"whirlwind:C")
	assert_true(screen._detail.upgrade_button.disabled, "an owned card with no shards cannot upgrade")
	screen._detail.close()
	await get_tree().process_frame
	screen._open_detail(&"phantom_echo:S")
	assert_true(not screen._detail.upgrade_button.visible, "a card not owned has no upgrade button")
	screen._detail.close()
	screen.queue_free()
	await get_tree().process_frame


## Five cards a row, the ones to upgrade first; a press opens the skill, and its Upgrade button spends the shards.
func test_upgrade_screen() -> void:
	print("\n[GROUP 3B] The upgrade screen shows the skill, then spends shards")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.add_shards(meta, &"sword_wave:C", 3)
	SkillCollection.add_shards(meta, &"gravity_well:S", 62)
	for i in SkillCollection.CONFIG.max_level():
		SkillCollection.level_up(meta, &"gravity_well:S")
	var screen: SkillUpgradeScreen = (load("res://ui/screens/skill_upgrade_screen.tscn") as PackedScene).instantiate()
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	var shown := screen._grid.get_children()
	assert_true(shown.size() == SkillCollection.owned_cards(meta).size() and screen.card(&"phantom_echo:S") == null, "every card of the account, and no other (%d)" % shown.size())
	assert_true((shown[4] as Control).position.y == (shown[0] as Control).position.y and (shown[5] as Control).position.y > (shown[0] as Control).position.y, "five cards stand in a row")
	assert_true((shown[0] as Control).size.y > (shown[0] as Control).size.x, "a card is taller than it is wide")
	var view := screen.card(&"sword_wave:C")
	var top := screen.card(&"gravity_well:S")
	assert_true(shown[0] == view and shown[-1] == top, "the card to upgrade stands first, the one at the top level last")
	assert_true(view._badge.letter() == "C" and view._count.text.begins_with("3/2") and view._arrow.visible, "its tier, its shards and the arrow show")
	assert_true(not top._arrow.visible and top._count.text == tr(&"collection.max"), "the top level says so")
	var writes_before := _repo.writes
	view.pressed.emit()
	var panel := screen._detail
	await get_tree().process_frame
	assert_true(not panel.upgrade_button.disabled and panel._shards.text == "3 / 2", "a press opens the skill, with its shards")
	var button_rect := panel.upgrade_button.get_global_rect()
	var count_rect := panel._shards.get_global_rect()
	assert_true(button_rect.end.y <= count_rect.position.y and is_equal_approx(button_rect.end.x, count_rect.end.x), "the Upgrade button stands right above the count")
	assert_true(panel._text.get_child_count() >= 4 and panel._clip_holder.get_child_count() > 0, "over what the skill does, its numbers and its clip")
	panel.close_button.pressed.emit()
	await get_tree().process_frame
	assert_true(SkillCollection.get_level(meta, &"sword_wave:C") == 0 and _repo.writes == writes_before, "Close spends nothing")
	assert_true(not is_instance_valid(screen._detail) and view.has_focus(), "and leads back to the card")
	view.pressed.emit()
	screen._detail.upgrade_button.pressed.emit()
	await get_tree().process_frame
	assert_true(SkillCollection.get_level(meta, &"sword_wave:C") == 1 and SkillCollection.get_shards(meta, &"sword_wave:C") == 1, "Upgrade spends the shards on one level")
	assert_true(_repo.writes == writes_before + 1 and view._count.text.begins_with("1/4") and not view._arrow.visible, "it is saved, and the card shows it")
	assert_true(screen._grid.get_child(0) == view and is_instance_valid(screen._detail), "the card stays where it was, and the panel stays open")
	assert_true(screen._detail._shards.text == "1 / 4" and screen._detail.upgrade_button.disabled, "it shows the new count: 1 shard is short of 4, Upgrade is off")
	SkillCollection.add_shards(meta, &"sword_wave:C", 11)
	screen._detail.show_card(&"sword_wave:C", meta, screen._skill(&"sword_wave:C"))
	screen._detail.upgrade_button.pressed.emit()
	screen._detail.upgrade_button.pressed.emit()
	assert_true(SkillCollection.get_level(meta, &"sword_wave:C") == 3 and screen._detail._shards.text == "0 / 16", "with more shards it goes up level after level")
	var outside := InputEventMouseButton.new()
	outside.button_index = MOUSE_BUTTON_LEFT
	outside.pressed = true
	outside.position = Vector2(20.0, 300.0)
	outside.global_position = outside.position
	get_viewport().push_input(outside, true)
	await get_tree().process_frame
	assert_true(not is_instance_valid(screen._detail), "a press outside the panel closes it")
	top.pressed.emit()
	assert_true(screen._detail._shards.text == tr(&"collection.max") and screen._detail.upgrade_button.disabled, "at the top level it says so")
	screen.queue_free()
	await get_tree().process_frame


## The cards are larger on a phone: a 16:9 one has no room for five, a longer one does.
func test_upgrade_screen_on_phones() -> void:
	print("\n[GROUP 3B2] The upgrade cards fit the width of the phone")
	_begin()
	var phone_before := PhoneInput.enabled
	PhoneInput.enabled = true
	var phone := Control.new()
	phone.size = Vector2(1920.0, 1080.0)
	add_child(phone)
	var screen: SkillUpgradeScreen = (load("res://ui/screens/skill_upgrade_screen.tscn") as PackedScene).instantiate()
	phone.add_child(screen)
	for shape: Array in [[1920.0, 4], [2160.0, 4], [2340.0, 5], [1920.0, 4]]:
		phone.size.x = shape[0]
		for i in 3:
			await get_tree().process_frame
		var first := (screen._grid.get_child(0) as Control).get_global_rect()
		var last := (screen._grid.get_child(screen._grid.columns - 1) as Control).get_global_rect()
		assert_true(screen._grid.columns == shape[1] and first.position.x >= 0.0 and last.end.x <= phone.size.x,
			"%d wide: %d a row, from %d to %d" % [phone.size.x, screen._grid.columns, first.position.x, last.end.x])
	phone.queue_free()
	PhoneInput.enabled = phone_before
	await get_tree().process_frame


## A save can hold a card of a skill that is no longer in the game.
func test_removed_card_has_no_dot() -> void:
	print("\n[GROUP 3B3] A removed card does not light the red dot")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.unlock(meta, &"moon_stride:B")
	SkillCollection.add_shards(meta, &"moon_stride:B", 50)
	assert_true(SkillCollection.can_level_up(meta, &"moon_stride:B") and not SkillUpgradeScreen.shown_cards(meta).has(&"moon_stride:B"), "the save holds a removed card with enough shards")
	assert_true(not SkillUpgradeScreen.has_upgrade(meta), "there is nothing to upgrade, so no dot")
	SkillCollection.add_shards(meta, &"sword_wave:C", 2)
	assert_true(SkillUpgradeScreen.has_upgrade(meta), "a card of the game with enough shards lights it")


## The deck opens from the first page. The Cards row turns to a page with the chests and the upgrades, with a red dot while a
## chest waits or a card can go up;
## leaderboard and credits are icons in the top right corner.
func test_upgrade_row() -> void:
	print("\n[GROUP 3C] The menu leads to the upgrade screen")
	_begin()
	UpdateLog.auto_opened_this_launch = true
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.add_shards(meta, &"sword_wave:C", 2)
	var menu: Node = (load("res://ui/screens/main_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	for i in 10:
		await get_tree().process_frame
	assert_true(menu._cards_row.badge and menu._upgrade_row.badge and not menu._chests_row.badge, "both rows on the way have a dot while a card can be upgraded")
	var deck_row: Button = menu._collection_row
	assert_true(deck_row.is_visible_in_tree() and menu._meta_shop.position.y < deck_row.position.y and deck_row.position.y < menu._cards_row.position.y, "the deck has a row of its own on the first page, between the shop and Cards")
	assert_true(menu._meta_shop.get_node(menu._meta_shop.focus_neighbor_bottom) == deck_row and deck_row.get_node(deck_row.focus_neighbor_bottom) == menu._cards_row and menu._cards_row.get_node(menu._cards_row.focus_neighbor_top) == deck_row, "and the arrow keys reach it")
	deck_row.pressed.emit()
	await get_tree().process_frame
	assert_true(menu._collection_screen != null and not menu.go_back(), "it opens the deck, which takes Esc")
	menu._collection_screen.close()
	await get_tree().process_frame
	assert_true(menu._collection_screen == null and menu._menu_page.visible and deck_row.has_focus(), "closed: back on the first page, on its row")
	var inside: Array[Button] = [menu._chests_row, menu._upgrade_row]
	assert_true(inside.all(func(row: Button) -> bool: return not row.is_visible_in_tree()), "chests and upgrades are not on the first page")
	menu._cards_row.pressed.emit()
	assert_true(inside.all(func(row: Button) -> bool: return row.is_visible_in_tree()) and not menu._cards_row.is_visible_in_tree() and menu._chests_row.has_focus(), "Cards turns to the page that has them")
	assert_true(inside[0].position.y < inside[1].position.y and not deck_row.is_visible_in_tree(), "chests first, then upgrades, and no deck")
	menu._upgrade_row.pressed.emit()
	await get_tree().process_frame
	var screen: SkillUpgradeScreen = menu._upgrade_screen
	assert_true(screen != null and screen.card(&"sword_wave:C") != null, "it opens the upgrade screen")
	menu._open_collection()
	assert_true(menu._collection_screen == null, "nothing else opens over it")
	assert_true(not menu.go_back() and menu._card_page.visible, "Esc is left to the screen on top")
	SkillCollection.level_up(meta, &"sword_wave:C")
	screen.close()
	await get_tree().process_frame
	assert_true(menu._upgrade_screen == null and not menu._upgrade_row.badge and not menu._cards_row.badge and menu._upgrade_row.has_focus(), "closed: no dot any more, and the row has the focus")
	SkillCollection.add_chests(meta, &"ash", 1)
	menu._refresh_card_dots()
	assert_true(menu._cards_row.badge and menu._chests_row.badge and not menu._upgrade_row.badge, "a chest that waits has the dot too")
	assert_true(menu.go_back() and menu._menu_page.visible and not menu._card_page.visible and menu._cards_row.has_focus(), "Esc on the page goes back to the menu")
	var corner: Array[Button] = [menu.get_node("%Leaderboard"), menu.get_node("%Credits"), menu.get_node("%Encyclopedia"), menu.get_node("%UpdateLog")]
	var in_line := true
	for i in range(1, corner.size()):
		in_line = in_line and corner[i - 1].get_global_rect().end.x < corner[i].global_position.x and corner[i - 1].global_position.y == corner[i].global_position.y
	assert_true(in_line and corner[0].icon != null and corner[1].icon != null and corner[1].tooltip_text == tr(&"menu.credits"), "leaderboard, credits, book and news stand in one line, named by their tooltips")
	menu.queue_free()
	await get_tree().process_frame


## A saved deck of the least size, with only the least of rank C: the starter cards without two of rank C.
func _save_smallest_deck(meta: Dictionary) -> void:
	var deck: Array[StringName] = SkillCollection.CONFIG.starter_cards.duplicate()
	deck.erase(&"fox_fire:C")
	deck.erase(&"wind_step:C")
	SkillCollection.set_pool(meta, deck)


func test_pool_moves() -> void:
	print("\n[GROUP 4] The deck is a draft: cards move freely up to 24, Apply checks 20 to 24 and saves")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	_save_smallest_deck(meta)
	var screen := await _open_screen()
	assert_true(screen._deck_views.size() == 20 and screen._deck_grid.get_child_count() == 24, "20 cards in a deck of 24 places")
	assert_true(screen._shelf_views.size() == 22, "the other 22 cards are on the shelf")
	assert_true(not screen.is_changed() and screen._apply_button.disabled, "nothing changed, nothing to apply")
	var writes_before := _repo.writes
	screen._on_deck_pressed(&"whirlwind:C")
	assert_true(screen.shelf_card(&"whirlwind:C") != null and screen.deck_card(&"whirlwind:C") == null, "a card leaves the deck for the shelf, even under 20")
	assert_true(SkillCollection.in_pool(meta, &"whirlwind:C") and _repo.writes == writes_before, "the save is not touched by the move")
	assert_true(screen.is_changed() and not screen._apply_button.disabled, "the change enables Apply")
	assert_true(not screen.apply() and screen._message_label.text.contains("20") and _repo.writes == writes_before, "Apply refuses 19 cards and says the range")
	screen._rail.dragged = true
	screen._on_shelf_pressed(&"whirlwind:C")
	assert_true(screen.shelf_card(&"whirlwind:C") != null, "a click that ended a drag moves nothing")
	screen._rail.dragged = false
	screen._on_shelf_pressed(&"whirlwind:C")
	assert_true(screen.deck_card(&"whirlwind:C") != null and not screen.is_changed(), "back on the deck: nothing is changed again")
	SkillCollection.unlock(meta, &"phantom_echo:S")
	SkillCollection.add_to_pool(meta, &"fox_fire:C")
	screen.reload()
	assert_true(screen._deck_views.size() == 22, "unlocked cards fill places of the deck")
	screen._on_deck_pressed(&"fox_fire:C")
	assert_true(screen.apply(), "Apply saves 21 cards")
	assert_true(SkillCollection.get_pool(meta).size() == 21 and not SkillCollection.in_pool(meta, &"fox_fire:C") and _repo.writes == writes_before + 1, "the pool is the draft, saved once")
	assert_true(not screen.is_changed() and screen._apply_button.disabled, "nothing left to apply")
	assert_true(screen._tier_chips[RewardConfig.Tier.C].text == "C 5/5" and screen._tier_chips[RewardConfig.Tier.S].text == "S 3/2"
			and not screen.tier_chip_short(RewardConfig.Tier.C), "a chip a tier shows its cards over the least")
	assert_true(screen._tier_chips[RewardConfig.Tier.C].tooltip_text.contains("5"), "the chip tells the least on hover")
	screen._on_deck_pressed(&"whirlwind:C")
	assert_true(screen._tier_chips[RewardConfig.Tier.C].text == "C 4/5" and screen.tier_chip_short(RewardConfig.Tier.C)
			and not screen.tier_chip_short(RewardConfig.Tier.B), "only the tier under its least turns red")
	assert_true(not screen.apply() and screen._message_label.text.contains("5") and screen._message_label.text.contains("C")
			and _repo.writes == writes_before + 1, "Apply refuses 20 cards with 4 of C and names the tier")
	screen._on_shelf_pressed(&"whirlwind:C")
	assert_true(not screen.is_changed() and not screen.tier_chip_short(RewardConfig.Tier.C), "back to the saved deck")
	SkillCollection.unlock(meta, &"torrent:B")
	SkillCollection.unlock(meta, &"mirror_fox:B")
	screen.reload()
	var count := screen._draft.size()
	for id in [&"fox_fire:C", &"mirror_fox:B", &"arcane_lance:A"]:
		if screen._draft.size() < 24 and SkillCollection.is_owned(meta, id) and not screen._draft.has(id):
			screen._on_shelf_pressed(id)
	assert_true(screen._draft.size() == 24, "the draft fills to 24 (from %d)" % count)
	var owned_left: StringName = &""
	for id in screen._shelf_views:
		if SkillCollection.is_owned(meta, id):
			owned_left = id
			break
	assert_true(owned_left != &"", "an owned card is still on the shelf")
	screen._on_shelf_pressed(owned_left)
	assert_true(screen._draft.size() == 24 and screen._message_label.text.contains("24"), "a full deck turns the card down and says so")
	screen._on_shelf_pressed(&"arcane_lance:A")
	assert_true(not screen._draft.has(&"arcane_lance:A"), "a card not owned does not move")
	assert_true(screen._count_label.text == "24/24", "the counter is only the numbers")
	screen.queue_free()
	await get_tree().process_frame


func test_auto_pick() -> void:
	print("
[GROUP 4A] Auto pick fills the draft by the deck rules; Apply saves it")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	for id in [&"phantom_echo:S", &"arcane_lance:A", &"spirit_shield:A", &"fox_fire:C", &"wind_step:C", &"torrent:B", &"mirror_fox:B"]:
		SkillCollection.unlock(meta, id)
	SkillCollection.set_pool(meta, SkillCollection.CONFIG.starter_cards)
	var screen := await _open_screen()
	assert_true(screen._auto_button.get_index() == screen._apply_button.get_index() - 1, "Auto pick sits left of Apply")
	var writes_before := _repo.writes
	screen._auto_button.pressed.emit()
	assert_true(screen._draft == SkillCollection.auto_pool(meta) and screen._deck_views.size() == 24, "the draft is the picked deck of 24")
	assert_true(SkillCollection.get_pool(meta) == SkillCollection.CONFIG.starter_cards and _repo.writes == writes_before and screen.is_changed(), "nothing is saved before Apply")
	assert_true(screen._message_label.text == tr(&"pool.msg.auto") and not screen._apply_button.disabled, "a line says to apply, and Apply is on")
	assert_true(screen.apply() and SkillCollection.get_pool(meta) == SkillCollection.auto_pool(meta), "Apply saves the picked deck")
	screen._auto_button.pressed.emit()
	assert_true(screen._apply_button.disabled and screen._message_label.text.contains(str(SkillCollection.owned_cards(meta).size()))
			and screen._message_label.text != tr(&"pool.msg.auto"), "the same deck again: nothing to apply, and the line says so")
	screen.queue_free()
	await get_tree().process_frame


func test_close_asks_to_save() -> void:
	print("\n[GROUP 4B] Closing with edits asks to save; the answer Save runs the Apply check")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	_save_smallest_deck(meta)
	var screen := await _open_screen()
	var closed_count: Array[int] = [0]
	screen.closed.connect(func() -> void: closed_count[0] += 1)
	screen.request_close()
	assert_true(closed_count[0] == 1, "no edits: closes at once")
	screen = await _open_screen()
	screen.closed.connect(func() -> void: closed_count[0] += 1)
	screen._on_deck_pressed(&"whirlwind:C")
	screen.request_close()
	assert_true(ScreenManager.has_dialog() and closed_count[0] == 1, "edits: a question opens and the screen stays")
	var dialog: Node = ScreenManager._dialog_holder.get_child(0)
	dialog.emit_signal(&"confirmed")
	assert_true(closed_count[0] == 1 and is_instance_valid(screen) and screen.is_changed(), "Save of a deck of 19 is refused: the screen stays open")
	dialog.free()
	await get_tree().process_frame
	screen._on_shelf_pressed(&"whirlwind:C")
	screen._on_deck_pressed(&"whirlwind:B")
	screen._on_shelf_pressed(&"whirlwind:B")
	screen.request_close()
	assert_true(not screen.is_changed(), "back to the saved deck: closes at once")
	await get_tree().process_frame
	screen = await _open_screen()
	screen.closed.connect(func() -> void: closed_count[0] += 1)
	SkillCollection.unlock(meta, &"torrent:B")
	screen.reload()
	screen._on_deck_pressed(&"torrent:B")
	screen._on_shelf_pressed(&"torrent:B")
	screen._on_deck_pressed(&"fox_fire:C") if screen.deck_card(&"fox_fire:C") != null else null
	screen._on_deck_pressed(&"whirlwind:C")
	screen._on_shelf_pressed(&"whirlwind:C")
	screen._on_deck_pressed(&"whirlwind:B")
	screen.request_close()
	dialog = ScreenManager._dialog_holder.get_child(0)
	var writes_before := _repo.writes
	dialog.emit_signal(&"confirmed")
	assert_true(SkillCollection.get_pool(meta).size() == screen._draft.size() and _repo.writes == writes_before + 1, "Save with a valid deck stores it")
	dialog.free()
	await get_tree().process_frame
	screen = await _open_screen()
	screen._on_deck_pressed(&"sword_wave:B")
	screen.request_close()
	dialog = ScreenManager._dialog_holder.get_child(0)
	var pool_before := SkillCollection.get_pool(meta).size()
	dialog.emit_signal(&"cancelled")
	assert_true(SkillCollection.get_pool(meta).size() == pool_before, "Do not save: the deck stays as it was")
	dialog.free()
	await get_tree().process_frame


func test_shelf_filters_and_slide() -> void:
	print("\n[GROUP 5] The shelf filters by tier and owned, and slides with an easing and a boost")
	_begin()
	var screen := await _open_screen()
	var all := screen._shelf_views.size()
	var last_tier := -1
	var tiers_rise := true
	for card_id in screen._shelf_row.get_children().map(func(view: PoolCard) -> StringName: return view.card_id):
		tiers_rise = tiers_rise and SkillCard.tier_of(card_id) >= last_tier
		last_tier = SkillCard.tier_of(card_id)
	assert_true(tiers_rise, "the shelf goes C, B, A, S")
	screen._owned_only.button_pressed = true
	var owned_only_ok := true
	for card_id in screen._shelf_views:
		owned_only_ok = owned_only_ok and SkillCollection.is_owned(SaveManager.get_section(SaveManager.META), card_id)
	assert_true(owned_only_ok and screen._shelf_views.size() < all, "owned only hides the cards not owned")
	screen._owned_only.button_pressed = false
	assert_true(screen._shelf_views.size() == all, "and shows them again")
	screen._tier_filters[RewardConfig.Tier.S].button_pressed = true
	var only_s := true
	for card_id in screen._shelf_views:
		only_s = only_s and SkillCard.tier_of(card_id) == RewardConfig.Tier.S
	assert_true(only_s and screen._shelf_views.size() < all, "a tier switched on shows that tier alone")
	for tier in screen._tier_filters:
		screen._tier_filters[tier].button_pressed = true
	assert_true(screen._shelf_views.size() == all, "every tier on shows all of them")
	for tier in screen._tier_filters:
		screen._tier_filters[tier].button_pressed = false
	assert_true(screen._shelf_views.size() == all, "and so does none on")
	await get_tree().process_frame
	var rail := screen._rail
	rail._process(0.016)
	assert_true(rail.max_offset() > 100.0, "the shelf is wider than the rail (%.0f px)" % rail.max_offset())
	rail.reset()
	var goal := _turn_run(rail, 4)
	assert_true(rail._run == 3 and goal > rail.wheel_step * 3.0, "four quick turns count as a run and go further than three plain steps (%.0f)" % goal)
	for i in 90:
		rail._process(0.016)
	assert_true(rail.offset > 0.0 and rail.offset <= rail.max_offset() + 0.5, "the slide settles inside the shelf")
	var before := rail.offset
	rail._turn(1.0)
	rail._process(0.016)
	assert_true(rail.offset > before and rail.offset - before < rail.wheel_step * 0.5, "a turn eases in, it does not jump a whole step at once")
	rail.reset()
	for i in 60:
		rail._turn(1.0)
	for i in 240:
		rail._process(0.016)
	assert_true(is_equal_approx(rail.offset, rail.max_offset()), "past the end it springs back to the end")
	rail.offset = -90.0
	for i in 120:
		rail._process(0.016)
	assert_true(is_equal_approx(rail.offset, 0.0), "and past the start back to the start")
	screen.queue_free()
	await get_tree().process_frame


## Turns the wheel n times in a row and returns how far the goal went.
func _turn_run(rail: SlideRail, count: int) -> float:
	for i in count:
		rail._turn(1.0)
	return rail._goal


func test_detail_numbers() -> void:
	print("\n[GROUP 6] The detail panel shows the numbers of the card and the next level")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.add_shards(meta, &"whirlwind:C", 6)
	SkillCollection.level_up(meta, &"whirlwind:C")
	SkillCollection.level_up(meta, &"whirlwind:C")
	var screen := await _open_screen()
	screen._open_detail(&"whirlwind:C")
	var panel: SkillDetailPanel = screen._detail
	var rows: Array[String] = []
	for child in panel._text.get_children():
		if child is RichTextLabel:
			rows.append((child as RichTextLabel).text)
	assert_true(rows.size() >= 2, "rows of numbers are listed (%d)" % rows.size())
	var joined := " ".join(rows)
	assert_true(joined.contains("%") and joined.contains(" m"), "damage in percent and areas in metres")
	assert_true(joined.contains("›"), "an owned card shows the number of the next level")
	assert_true(panel._with_unit(&"radius", 3.5) == "3.5 m" and panel._with_unit(&"damage", 120.0) == "120%" and panel._with_unit(&"stun", 0.5) == "0.5 s", "units: metres, percent, seconds")
	var config := SkillCollection.CONFIG
	var data := load("res://data/skills/whirlwind.tres") as SkillData
	var base := panel._shown_value(&"radius", data, 0, 0, false)
	var grown := panel._shown_value(&"radius", config.boost(data, 2), 0, 2, false)
	assert_true(is_equal_approx(grown, base * config.area_mult(2)), "an area carries the meta level")
	var hit := panel._shown_value(&"damage", data, 0, 2, false)
	assert_true(is_equal_approx(hit, data.get_tier_value(&"damage", 1, false) * config.damage_mult(0, 2)), "damage carries the tier step")
	var has_clip := panel._clip_holder.get_child_count() > 0
	assert_true(has_clip, "the clip place is filled")
	assert_true(panel._level.text.contains("II"), "the level reads in roman numerals")
	panel.close()
	await get_tree().process_frame
	screen._open_detail(&"phantom_echo:S")
	var locked_rows := ""
	for child in screen._detail._text.get_children():
		if child is RichTextLabel:
			locked_rows += (child as RichTextLabel).text
	assert_true(not locked_rows.contains("›"), "a card not owned shows no next level")
	screen._detail.close()
	screen.queue_free()
	await get_tree().process_frame
