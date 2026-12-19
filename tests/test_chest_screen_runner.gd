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
	await test_collection_upgrade()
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
	assert_true(screen.button_for(&"ash", 10).disabled and screen.button_for(&"ash", 100).disabled, "x10 and x100 locked with 9 chests")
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
	print("\n[GROUP 2] A hundred chests come in batches of ten")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.add_chests(meta, &"dusk", 100)
	var screen := await _new_screen()
	screen.button_for(&"dusk", 100).pressed.emit()
	assert_true(screen.phase == &"reveal", "x100 reveals")
	await get_tree().process_frame
	assert_true(screen._grid.get_child_count() == 10, "the first batch has ten cards")
	for i in 9:
		screen._on_next_pressed()
		await get_tree().process_frame
	assert_true(screen.phase == &"reveal" and screen._grid.get_child_count() == 10, "the tenth batch is the last")
	screen._on_next_pressed()
	assert_true(screen.phase == &"summary", "after the last batch comes the summary")
	assert_true(screen._summary_list.get_child_count() > 0, "the summary lists what came")
	screen.queue_free()
	await get_tree().process_frame


func test_collection_upgrade() -> void:
	print("\n[GROUP 3] The collection screen spends shards on a level")
	_begin()
	var meta := SaveManager.get_section(SaveManager.META)
	SkillCollection.add_shards(meta, &"sword_wave:C", 3)
	var screen: SkillCollectionScreen = (load("res://ui/screens/skill_collection_screen.tscn") as PackedScene).instantiate()
	add_child(screen)
	await get_tree().process_frame
	var view := screen.card_view(&"sword_wave:C")
	assert_true(view != null and not view.upgrade_button.disabled, "enough shards for level 1")
	var writes_before := _repo.writes
	view.upgrade_button.pressed.emit()
	assert_true(SkillCollection.get_level(meta, &"sword_wave:C") == 1 and SkillCollection.get_shards(meta, &"sword_wave:C") == 1, "upgraded, one shard left")
	assert_true(_repo.writes == writes_before + 1, "the upgrade is saved")
	assert_true(view.upgrade_button.disabled, "1 shard is short of 4")
	assert_true(screen.card_view(&"phantom_echo:S").upgrade_button.disabled, "a locked card cannot upgrade")
	assert_true(screen.card_view(&"whirlwind:C").upgrade_button.disabled, "an owned card with no shards cannot upgrade")
	assert_true(screen._views.size() == 29, "29 cards on the screen")
	var pool_view := screen.card_view(&"phantom_echo:S")
	SkillCollection.unlock(meta, &"phantom_echo:S")
	screen.refresh()
	assert_true(pool_view.pool_button.visible and not pool_view.pool_button.disabled, "an owned card has an enabled pool button while the pool has room")
	assert_true(not screen.card_view(&"whirlwind:C").pool_button.disabled, "with 21 cards in the pool a card may leave")
	pool_view.pool_button.pressed.emit()
	assert_true(not SkillCollection.in_pool(meta, &"phantom_echo:S") and SkillCollection.get_pool(meta).size() == 20, "the button takes the card out of the pool")
	assert_true(screen.card_view(&"whirlwind:C").pool_button.disabled, "at 20 no card can leave")
	assert_true(screen._pool_label.text.contains("20"), "the counter follows the pool")
	screen.queue_free()
	await get_tree().process_frame
