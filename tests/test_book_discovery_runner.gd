extends Node

## Automated test runner for BookDiscovery, on a save of its own under user:// so the real one
## stays untouched. Press F6 or run headless.
## - an elite spawn finds the elite units page; a null or a non-Enemy spawn is ignored
## - an elite in a tutorial run (the combat lesson) does not
## - the Necromancer's intro finds its boss page
## - the counts skip keys of pages the index no longer has (the old how-to-play group)
## - with the reveal cheat on, reading a page does not touch the save

const ROOT := "user://test_book_discovery"
const ELITE := "encyclopedia.quai_tinh_anh/encyclopedia.quai_tinh_anh"
const NECROMANCER := "hud.offscreen.boss/enemy.necromancer"

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	print("\n=======================================================")
	print("              AUTOMATED BOOK DISCOVERY TEST            ")
	print("=======================================================")
	var online := GameConfig.online_enabled
	GameConfig.online_enabled = false
	# Let GameState's deferred session restore run before the save is swapped.
	await get_tree().process_frame
	await get_tree().process_frame
	var repository := SaveManager.repository
	var follows: bool = SaveManager._follows_accounts
	SaveManager.set_repository(LocalSaveRepository.new(ROOT.path_join("guest.json")))
	SaveManager.load_save()

	test_elite_spawn_finds_the_page()
	test_tutorial_elite_is_not_a_discovery()
	test_necromancer_intro_finds_its_page()
	test_counts_skip_removed_pages()
	test_reveal_cheat_keeps_the_save()

	BookDiscovery.reveal_all = false
	await get_tree().process_frame
	SaveManager.set_repository(repository, follows)
	SaveManager.load_save()
	GameConfig.online_enabled = online
	_remove_tree(ROOT)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _discoveries() -> Dictionary:
	var profile := SaveManager.get_section(SaveManager.PROFILE)
	if not profile.has("book_discoveries"):
		profile["book_discoveries"] = {}
	return profile["book_discoveries"]


func _enemy(elite: bool) -> Enemy:
	var unit := Enemy.new()
	unit.data = load("res://data/enemies/grunt.tres")
	unit.is_elite = elite
	return unit


func test_elite_spawn_finds_the_page() -> void:
	_discoveries().clear()
	EventBus.enemy_spawned.emit(null)
	var plain := Node.new()
	plain.set("is_elite", true)
	EventBus.enemy_spawned.emit(plain)
	plain.free()
	_check(not _discoveries().has(ELITE), "elite_spawn: a null or non-Enemy spawn finds nothing")
	var unit := _enemy(false)
	EventBus.enemy_spawned.emit(unit)
	_check(not _discoveries().has(ELITE), "elite_spawn: a plain unit does not find the elite page")
	_check(_discoveries().has("encyclopedia.quan_dich/enemy.grunt"), "elite_spawn: a plain unit finds its own page")
	unit.is_elite = true
	EventBus.enemy_spawned.emit(unit)
	_check(_discoveries().get(ELITE) == false, "elite_spawn: an elite finds the elite page, unread")
	unit.free()


func test_tutorial_elite_is_not_a_discovery() -> void:
	_discoveries().clear()
	var run_state := RunState.new()
	run_state.is_tutorial = true
	run_state.add_to_group(&"run_state")
	add_child(run_state)
	var unit := _enemy(true)
	EventBus.enemy_spawned.emit(unit)
	_check(not _discoveries().has(ELITE), "tutorial_elite: the combat lesson's elites find nothing")
	unit.free()
	run_state.free()


func test_necromancer_intro_finds_its_page() -> void:
	_discoveries().clear()
	EventBus.boss_intro_started.emit(&"necromancer", GameConfig.victory_wave + 1)
	_check(_discoveries().get(NECROMANCER) == false, "necromancer_intro: the boss page is found, unread")


func test_counts_skip_removed_pages() -> void:
	_discoveries().clear()
	var base := BookDiscovery.discovered_count()
	_discoveries()["encyclopedia.huong_dan_choi/encyclopedia.bang_phim"] = false
	_discoveries()["encyclopedia.huong_dan_choi/encyclopedia.huong_dan_choi"] = false
	_check(BookDiscovery.discovered_count() == base, "counts: old how-to-play keys are not discovered pages")
	_check(BookDiscovery.unread_count() == 0, "counts: old how-to-play keys are not unread pages")
	_discoveries()[NECROMANCER] = false
	_check(BookDiscovery.discovered_count() == base + 1 and BookDiscovery.unread_count() == 1,
		"counts: a page the index has still counts")


func test_reveal_cheat_keeps_the_save() -> void:
	_discoveries().clear()
	_discoveries()[NECROMANCER] = false
	BookDiscovery.reveal_all = true
	BookDiscovery.mark_read("hud.offscreen.boss", "enemy.necromancer")
	_check(_discoveries()[NECROMANCER] == false, "reveal_cheat: reading under the cheat leaves the page unread")
	BookDiscovery.reveal_all = false
	BookDiscovery.mark_read("hud.offscreen.boss", "enemy.necromancer")
	_check(_discoveries()[NECROMANCER] == true, "reveal_cheat: without it the page is marked read")


func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_tree(path.path_join(sub))
	for file in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(path)


func _check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL: ", what)
