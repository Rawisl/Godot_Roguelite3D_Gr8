extends Node
## Acceptance runner for the chest screen: the open buttons, the save before the first card, the batches,
## the skip to the summary. Prints PASS/FAIL then quits.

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
	await test_batches()
	await test_last_tap_opens_summary()
	await test_collection_upgrade()
	await test_pool_moves()
	await test_close_asks_to_save()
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


func test_buttons_and_save_first() -> void:
	print("\n[GROUP 1] Buttons follow the chests held; the result is saved before the cards")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.add_chests(meta, &"ash", 9)
	var screen := await _new_screen()
	assert_true(not screen.button_for(&"ash", 1).disabled, "x1 open with 9 chests")
	assert_true(screen.button_for(&"ash", 10).disabled and not screen.button_for(&"ash", ChestScreen.OPEN_ALL).disabled, "x10 locked, Open all ready with 9 chests")
	assert_true(screen.button_for(&"dusk", 1).disabled, "no dusk chest, no button")
	var writes_before := _repo.writes
	screen.open_chests(&"ash", 9)
	assert_true(screen.phase == &"reveal", "the cards come after the open")
	assert_true(_repo.writes == writes_before + 1, "saved once, before the first card turns")
	assert_true(SkillCollection.chest_count(meta, &"ash") == 0, "the chests are gone")
	var on_disk: Dictionary = _repo.stored["data"]["meta"]
	assert_true(int(on_disk["chests"]["ash"]) == 0, "the stored copy already shows them gone")
	screen.skip()
	assert_true(screen.phase == &"summary", "skip goes to the summary")
	screen.go_back()
	assert_true(screen.phase == &"pick" and screen.button_for(&"ash", 1).disabled, "back from the summary shows the pick page with no chests")
	screen.open_chests(&"ash", 1)
	assert_true(screen.phase == &"pick", "opening with no chest held does nothing")
	screen.queue_free()
	await get_tree().process_frame


func test_batches() -> void:
	print("\n[GROUP 2] Cards are gathered, shown a tier at a time, four on a screen, with a tap and a hold")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.add_chests(meta, &"dusk", 100)
	var screen := await _new_screen()
	screen.button_for(&"dusk", ChestScreen.OPEN_ALL).pressed.emit()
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
	var pages: Array[Dictionary] = screen._pages
	var pages_ok := true
	var first_seen: Dictionary = {}
	var tier_order_ok := true
	var previous := -1
	for page in pages:
		pages_ok = pages_ok and page["cards"].size() >= 1 and page["cards"].size() <= 4
		var tier := int(page["tier"])
		tier_order_ok = tier_order_ok and tier >= previous
		previous = tier
		pages_ok = pages_ok and bool(page["first"]) == not first_seen.has(tier)
		first_seen[tier] = true
	assert_true(pages_ok and tier_order_ok, "at most four cards a screen, one tier at a time, the first screen of a tier marked")
	var top := int(pages.back()["tier"])
	var finals_ok := true
	for page in pages:
		finals_ok = finals_ok and bool(page["final"]) == (int(page["tier"]) == top)
	assert_true(finals_ok, "the highest tier that came is the one that bursts")
	assert_true(screen.step == ChestScreen.Step.CHEST and screen._cards.size() == pages[0]["cards"].size(), "the first screen starts with the chest and its cards face down")
	assert_true(not screen._cards[0].face_up, "cards start face down")
	screen.tap()
	await get_tree().process_frame
	assert_true(screen.step == ChestScreen.Step.FLIPPING, "a tap ends the chest move and the cards start turning")
	screen.tap()
	var all_up := true
	for card in screen._cards:
		all_up = all_up and card.face_up and is_equal_approx(card.scale.x, 1.0)
	assert_true(all_up and screen.step == ChestScreen.Step.SHOWN, "a tap while they turn shows all of them face up at once")
	var index_before := screen._page_index
	screen.tap()
	assert_true(screen._page_index == index_before + 1 or screen.phase == &"summary", "a tap on shown cards goes to the next screen")
	if screen.phase == &"reveal" and bool(pages[screen._page_index]["first"]):
		assert_true(screen._stage.is_running() and screen.step == ChestScreen.Step.CHEST, "a new tier starts with the chest of the tier before shutting")
		screen.tap()
		for i in 6:
			await get_tree().process_frame
		assert_true(screen.step != ChestScreen.Step.CHEST, "a tap ends the shutting and the chest opens for the new tier")
	var extra_page := -1
	for i in pages.size():
		if not bool(pages[i]["first"]):
			extra_page = i
			break
	if extra_page >= 0:
		screen._show_page(extra_page)
		var chest_moved := false
		for i in 40:
			await get_tree().process_frame
			chest_moved = chest_moved or screen._stage.is_running()
			if screen.step != ChestScreen.Step.CHEST:
				break
		assert_true(screen.step == ChestScreen.Step.FLIPPING and not chest_moved, "a further screen of the same tier plays no chest move")
		screen.tap()
	screen._on_reveal_input(_mouse(true))
	screen._held = screen.hold_time
	screen._process(0.01)
	screen._on_reveal_input(_mouse(false))
	assert_true(screen.phase == &"summary", "a held press goes to the summary")
	assert_true(screen._summary_list.get_child_count() > 0, "the summary lists what came")
	screen.queue_free()
	await get_tree().process_frame


func test_last_tap_opens_summary() -> void:
	print("\n[GROUP 2B] One chest: a tap goes through the screen to the summary")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.add_chests(meta, &"ash", 1)
	var screen := await _new_screen()
	screen.open_chests(&"ash", 1)
	assert_true(screen._pages.size() == 1 and screen._pages[0]["final"] and screen._pages[0]["cards"].size() == 1, "one card, one screen, on the top tier")
	screen.tap()
	await get_tree().process_frame
	screen.tap()
	screen.tap()
	assert_true(screen.phase == &"reveal" and screen._stage.is_running(), "after the last screen the chest shuts and dissolves first")
	screen.tap()
	await get_tree().process_frame
	assert_true(screen.phase == &"summary", "a tap ends the dissolving and the summary opens")
	screen._on_reveal_input(_mouse(true))
	assert_true(not screen._pressing, "a press outside the reveal is ignored")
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


func test_pool_moves() -> void:
	print("\n[GROUP 4] The deck is a draft: cards move freely up to 24, Apply checks 20 to 24 and saves")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	var screen := await _open_screen()
	assert_true(screen._deck_views.size() == 20 and screen._deck_grid.get_child_count() == 24, "20 cards in a deck of 24 places")
	assert_true(screen._shelf_views.size() == 9, "the other 9 cards are on the shelf")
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
	SkillCollection.unlock(meta, &"fox_fire:C")
	screen.reload()
	assert_true(screen._deck_views.size() == 22, "unlocked cards fill places of the deck")
	screen._on_deck_pressed(&"fox_fire:C")
	assert_true(screen.apply(), "Apply saves 21 cards")
	assert_true(SkillCollection.get_pool(meta).size() == 21 and not SkillCollection.in_pool(meta, &"fox_fire:C") and _repo.writes == writes_before + 1, "the pool is the draft, saved once")
	assert_true(not screen.is_changed() and screen._apply_button.disabled, "nothing left to apply")
	SkillCollection.unlock(meta, &"wind_step:C")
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


func test_close_asks_to_save() -> void:
	print("\n[GROUP 4B] Closing with edits asks to save; the answer Save runs the Apply check")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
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
	screen._on_deck_pressed(&"sword_wave:C")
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
	screen._tier_filters[RewardConfig.Tier.S].button_pressed = false
	var has_s := false
	for card_id in screen._shelf_views:
		has_s = has_s or SkillCard.tier_of(card_id) == RewardConfig.Tier.S
	assert_true(not has_s and screen._shelf_views.size() < all, "a tier switched off leaves the shelf")
	screen._tier_filters[RewardConfig.Tier.S].button_pressed = true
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
	for i in 12:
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
