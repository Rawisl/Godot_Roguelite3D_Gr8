extends Node
## Checks the packs a web build is cut into (addons/web_pck_split): every map has what it needs in its own pack, the
## shared one and the main one, and the main one holds nothing of a single map. Then the way the game fetches them
## (LevelPacks): each once a session, and a broken download told to the player, who may try again.

const PackPlan := preload("res://addons/web_pck_split/pack_plan.gd")
const PackFile := preload("res://addons/web_pck_split/pack_file.gd")
const List := preload("res://systems/run/level_pack_list.gd")
const PRESET := "Web PC"
## Folders only one map draws from: none of their pictures and models may be in the main pack.
const FOLDERS_OF_MAPS: Array[String] = [
	"res://levels/cave/", "res://levels/inferno/", "res://levels/dark_point/", "res://levels/arena/comic/",
	"res://contents/assets/environment/kaykit_cave/", "res://contents/assets/environment/dark_point/",
	"res://contents/assets/characters/inferno_bosses/", "res://contents/assets/characters/inferno_monsters/",
	"res://contents/assets/characters/demons/",
]
const PACK := "user://test_web_packs.pck"
const CLIP := preload("res://ui/screens/encyclopedia_clip.gd")
const BOOK_PAGE := preload("res://ui/screens/encyclopedia_content.gd")

var passes := 0
var fails := 0


## Stands in for the network: a pack comes, or fails, as the test says.
class FakeSource:
	extends RefCounted
	var started: Array[StringName] = []
	var told: Dictionary[StringName, Array] = {}
	var opened: Array[StringName] = []
	var rested: Array[StringName] = []

	func start(pack: StringName, _file: String, _size: int) -> void:
		started.append(pack)
		told[pack] = [LevelPacks.State.COMING, 0, ""]

	func state(pack: StringName) -> Array:
		return told[pack]

	func open(pack: StringName) -> void:
		opened.append(pack)

	func rest(pack: StringName) -> bool:
		rested.append(pack)
		return true


func _ready() -> void:
	print("\n=== WEB PACKS ===")
	_test_plan()
	_test_pack_file()
	_test_whole_build()
	await _test_fetching()
	await _test_opening()
	await _test_resting()
	await _test_run_scene()
	await _test_retry()
	await _test_coop_room()
	await _test_clips()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PACK))
	print("\nSUMMARY: %d PASSED / %d FAILED" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _check(ok: bool, text: String) -> void:
	passes += int(ok)
	fails += int(not ok)
	print("  [%s] %s" % ["PASS" if ok else "FAIL", text])


#region What goes where
func _test_plan() -> void:
	var plan := PackPlan.new(_shipped())
	_check(plan.files.size() > 3000, "the preset ships %d files" % plan.files.size())
	var broken := plan.broken()
	_check(broken.is_empty(), "every file finds what it needs in the packs that come with it %s" % ["\n".join(broken.slice(0, 10))])
	var pack_by_file := {}
	var twice := PackedStringArray()
	for pack in plan.own:
		_check(not plan.own[pack].is_empty(), "%s has %d files" % [pack, plan.own[pack].size()])
		for path in plan.own[pack]:
			if pack_by_file.has(path):
				twice.append(path)
			pack_by_file[path] = pack
	_check(twice.is_empty(), "no file is in two packs %s" % [twice.slice(0, 10)])
	for scene: String in [RunLoader.RUN_SCENE, RunLoader.TUTORIAL_SCENE, RunLoader.TRAINING_SCENE, RunLoader.CAVE_SCENE,
			RunLoader.INFERNO_SCENE, RunLoader.DARK_POINT_SCENE]:
		_check(pack_by_file.get(scene) == RunLoader.map_of(scene), "%s is in the pack of its map" % scene)
	_check(pack_by_file.get("res://levels/coop/coop_game.tscn") == LevelPacks.SHARED, "the co-op rooms come with what the runs share")
	var in_main := PackedStringArray()
	for path in plan.files:
		if not pack_by_file.has(path) and not path in plan.unused and path.get_extension() in PackPlan.HEAVY \
				and FOLDERS_OF_MAPS.any(func(folder: String) -> bool: return path.begins_with(folder)):
			in_main.append("%s <- %s" % [path, " <- ".join(plan.why(path))])
	_check(in_main.is_empty(), "the main pack has no picture, sound or model of a map %s" % ["\n".join(in_main.slice(0, 10))])
	for map in List.MAPS:
		var reached := plan._reach(PackedStringArray(List.MAPS[map]))
		var elsewhere := PackedStringArray()
		for path: String in reached:
			var pack: StringName = pack_by_file.get(path, &"")
			if path in plan.unused or not pack in [&"", LevelPacks.SHARED, map]:
				elsewhere.append("%s (%s)" % [path, pack])
		_check(elsewhere.is_empty(), "%s: nothing it leads to lies with another map %s" % [map, elsewhere.slice(0, 10)])
	_check(plan.main.has("res://entities/commander/commander.tscn") or pack_by_file.get("res://entities/commander/commander.tscn") == LevelPacks.SHARED,
			"the commander comes before any map")
	var films := PackedStringArray()
	for file in ResourceLoader.list_directory("res://data/config/game_modes/"):
		var mode := load("res://data/config/game_modes/" + file) as GameModeData
		if mode != null and mode.has_win_film:
			films.append(mode.id)
	_check(films == PackedStringArray(["dark_point"]), "only the map whose pack holds the film of the win plays one %s" % [films])


## Every file of the project the preset exports, as the export lists them.
func _shipped() -> PackedStringArray:
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	var patterns := PackedStringArray()
	for section in presets.get_sections():
		if presets.get_value(section, "name", "") == PRESET:
			patterns = String(presets.get_value(section, "exclude_filter")).split(",", false)
	var found := PackedStringArray()
	_list("res://", patterns, found)
	return found


func _list(folder: String, patterns: PackedStringArray, found: PackedStringArray) -> void:
	var names := DirAccess.get_files_at(folder)
	for file in names:
		var path := folder.path_join(file)
		var kind := file.get_extension()
		var ships := kind in ["gd", "tscn", "tres", "scn", "res", "gdshader", "gdshaderinc", "json", "dialogue", "material"] or file + ".import" in names
		if ships and not _is_excluded(path, patterns):
			found.append(path)
	for inner in DirAccess.get_directories_at(folder):
		if not inner.begins_with(".") and not FileAccess.file_exists(folder.path_join(inner).path_join(".gdignore")):
			_list(folder.path_join(inner), patterns, found)


func _is_excluded(path: String, patterns: PackedStringArray) -> bool:
	for pattern in patterns:
		if path.trim_prefix("res://").matchn(pattern.strip_edges()):
			return true
	return false
#endregion


#region The files on disk
func _test_pack_file() -> void:
	var whole := ProjectSettings.globalize_path("user://test_web_packs_whole.pck")
	var packer := PCKPacker.new()
	packer.pck_start(whole)
	for i in 3:
		var from := "user://test_web_packs_%d.txt" % i
		var file := FileAccess.open(from, FileAccess.WRITE)
		file.store_string("one text, twice" if i < 2 else "another")
		file.close()
		packer.add_file("res://test_web_packs/%d.txt" % i, from)
	packer.flush()
	var read := PackFile.new(whole)
	_check(read.error.is_empty() and read.entries.size() == 3, "a pack is read back: %s" % read.error)
	var chosen: Array[PackFile.Entry] = [read.entries[0], read.entries[1],
			PackFile.make_entry("test_web_packs/added.txt", "added".to_utf8_buffer())]
	_check(read.write(ProjectSettings.globalize_path(PACK), chosen), "some of its files are written as a pack of their own")
	var again := PackFile.new(ProjectSettings.globalize_path(PACK))
	_check(again.error.is_empty() and again.entries.size() == 3 and again.entries[0].offset == again.entries[1].offset,
			"the same bytes are written once")
	again.close()
	read.close()
	_check(not FileAccess.file_exists("res://test_web_packs/0.txt"), "its files are not there before it is loaded")
	DirAccess.remove_absolute(whole)
	for i in 3:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_web_packs_%d.txt" % i))
#endregion


#region Fetching
func _packs(names: Array[StringName]) -> LevelPacks:
	var packs := LevelPacks.new()
	for pack in names:
		packs.listed[pack] = {"file": "index.%s.pck" % pack, "size": 100}
	packs.source = FakeSource.new()
	add_child(packs)
	return packs


func _test_whole_build() -> void:
	var packs := LevelPacks.new()
	_check(not packs.is_split() and packs.holds(RunLoader.CAVE_SCENE) and packs.is_here(LevelPacks.CLIPS),
			"a build with everything in it asks for nothing")
	packs.free()


func _test_fetching() -> void:
	var packs := _packs([LevelPacks.SHARED, &"cave", &"inferno"])
	var net := packs.source as FakeSource
	_check(packs.missing(RunLoader.CAVE_SCENE) == [LevelPacks.SHARED, &"cave"], "a map asks for its pack and the shared one")
	packs.want([LevelPacks.SHARED])
	var result: Array[bool] = []
	var ask := func() -> void: result.append(await packs.bring(packs.missing(RunLoader.CAVE_SCENE)))
	ask.call()
	_check(net.started == [LevelPacks.SHARED, &"cave"], "a pack on its way is not started again, and no other map comes along")
	net.told[&"cave"] = [LevelPacks.State.COMING, 40, ""]
	await get_tree().process_frame
	await get_tree().process_frame
	_check(packs.progress([LevelPacks.SHARED, &"cave"]) == [40, 200] and result.is_empty(), "it tells how much has come")
	var path := ProjectSettings.globalize_path(PACK)
	net.told[LevelPacks.SHARED] = [LevelPacks.State.HERE, 0, path]
	net.told[&"cave"] = [LevelPacks.State.FAILED, 0, ""]
	for i in 3:
		await get_tree().process_frame
	_check(result == [false] and packs.is_here(LevelPacks.SHARED) and not packs.holds(RunLoader.CAVE_SCENE), "a pack that failed is told, the other stays")
	_check(FileAccess.get_file_as_string("res://test_web_packs/1.txt") == "one text, twice" and FileAccess.get_file_as_string("res://test_web_packs/added.txt") == "added",
			"the files of a pack that came are read like any other")
	result.clear()
	ask.call()
	_check(net.started == [LevelPacks.SHARED, &"cave", &"cave"], "asked again, only what failed is fetched")
	net.told[&"cave"] = [LevelPacks.State.HERE, 0, path]
	for i in 3:
		await get_tree().process_frame
	_check(result == [true] and packs.holds(RunLoader.CAVE_SCENE), "and the run can open")
	ask.call()
	await get_tree().process_frame
	_check(net.started.size() == 3 and result == [true, true], "a second run on the map fetches nothing")
	packs.queue_free()


## A run that has opened puts the packs of the other maps away. One of those is asked for again before its map opens, and
## is back without being opened or told as new.
func _test_resting() -> void:
	var packs := _packs([LevelPacks.SHARED, LevelPacks.CLIPS, &"cave", &"inferno", &"dark_point"])
	var net := packs.source as FakeSource
	var here: Array[StringName] = [LevelPacks.SHARED, LevelPacks.CLIPS, &"cave", &"inferno"]
	packs.want(here)
	for pack in here:
		net.told[pack] = [LevelPacks.State.HERE, 0, ProjectSettings.globalize_path(PACK)]
	for i in 6:
		await get_tree().process_frame
	packs.rest_but(&"inferno")
	_check(net.rested == [&"cave"] and packs.holds(RunLoader.INFERNO_SCENE) and packs.is_here(LevelPacks.CLIPS),
			"a run puts away the other maps' packs that are here, and nothing else")
	_check(packs.missing(RunLoader.CAVE_SCENE) == [&"cave"], "the map of one asks for it again")
	var came: Array[StringName] = []
	packs.arrived.connect(func(pack: StringName) -> void: came.append(pack))
	var opened := net.opened.size()
	packs.want([&"cave"])
	net.told[&"cave"] = [LevelPacks.State.HERE, 0, ProjectSettings.globalize_path(PACK)]
	for i in 3:
		await get_tree().process_frame
	_check(packs.holds(RunLoader.CAVE_SCENE) and came.is_empty() and net.opened.size() == opened, "it is back as it was")
	packs.queue_free()


## Opening a pack takes a long frame, so one that came while the player looks on waits for a loading screen.
func _test_opening() -> void:
	var packs := _packs([LevelPacks.SHARED, &"cave", LevelPacks.CLIPS])
	var net := packs.source as FakeSource
	var covered := [false]
	packs.may_open = func() -> bool: return covered[0]
	packs.want([LevelPacks.SHARED, &"cave", LevelPacks.CLIPS])
	for pack: StringName in net.told:
		net.told[pack] = [LevelPacks.State.HERE, 0, ProjectSettings.globalize_path(PACK)]
	for i in 4:
		await get_tree().process_frame
	_check(net.opened == [LevelPacks.CLIPS] and packs.is_here(LevelPacks.CLIPS) and not packs.is_here(&"cave"),
			"in the menu only the clips are opened")
	_check(packs.progress([LevelPacks.SHARED, &"cave"]) == [200, 200], "the others count as downloaded")
	covered[0] = true
	await get_tree().process_frame
	_check(net.opened.size() == 2, "behind a loading screen they are opened, one a frame")
	for i in 2:
		await get_tree().process_frame
	_check(net.opened.size() == 3 and packs.holds(RunLoader.CAVE_SCENE) and net.started.size() == 3, "then the run can open")
	packs.queue_free()
	var was_booting := ScreenManager.booting
	ScreenManager.booting = false
	_check(not ScreenManager.is_covered(), "nothing covers the menu once the boot is done")
	ScreenManager._arena_loading_card.show()
	ScreenManager._arena_loading_card.modulate.a = 0.5
	var half: bool = ScreenManager.is_covered()
	ScreenManager._arena_loading_card.modulate.a = 1.0
	_check(not half and ScreenManager.is_covered(), "the loading card does, once it is all there")
	ScreenManager._arena_loading_card.hide()
	ScreenManager.booting = was_booting


func _test_run_scene() -> void:
	var kept := ScreenManager.level_packs
	var was_mode := RunLoader.mode_id
	var packs := _packs([LevelPacks.SHARED, &"arena"])
	var net := packs.source as FakeSource
	ScreenManager.level_packs = packs
	RunLoader.mode_id = GameModeData.CAMPAIGN
	if GameState.run_load_status() != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		GameState.take_warmed_run()
	GameState.warm_run_scene()
	_check(net.started.is_empty() and GameState.run_load_status() == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE,
			"the menu alone fetches no map")
	GameState.warm_run_scene(true)
	GameState.warm_run_scene(true)
	_check(net.started == [LevelPacks.SHARED, &"arena"] and GameState.run_load_status() == ResourceLoader.THREAD_LOAD_IN_PROGRESS,
			"a map picked is fetched, once, and counts as loading")
	for pack: StringName in net.told:
		net.told[pack] = [LevelPacks.State.HERE, 0, ProjectSettings.globalize_path(PACK)]
	for i in 4:
		await get_tree().process_frame
	_check(packs.holds(RunLoader.RUN_SCENE) and not GameState._run_load_requested
			and GameState.run_load_status() == ResourceLoader.THREAD_LOAD_IN_PROGRESS, "its files are read first")
	var give_up := Time.get_ticks_msec() + 120000
	while GameState._run_files_coming and Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
	_check(GameState._run_load_requested and RunPreload.files_of(RunLoader.RUN_SCENE).is_empty(),
			"then its scene loads, with nothing else left for the loading thread")
	GameState.take_warmed_run()
	ScreenManager.level_packs = kept
	RunLoader.mode_id = was_mode
	packs.queue_free()


func _test_retry() -> void:
	var kept := ScreenManager.level_packs
	var packs := _packs([&"cave"])
	var net := packs.source as FakeSource
	ScreenManager.level_packs = packs
	for answer: bool in [true, false]:
		var result: Array[bool] = []
		var ask := func() -> void: result.append(await ScreenManager.bring_run_packs(RunLoader.CAVE_SCENE))
		ask.call()
		var before := net.started.size()
		net.told[&"cave"] = [LevelPacks.State.FAILED, 0, ""]
		for i in 5:
			await get_tree().process_frame
		_check(ScreenManager.has_dialog() and result.is_empty(), "a download that broke is told in a dialog")
		var dialog := ScreenManager._dialog_holder.get_child(0) as NoticeDialog
		if answer:
			(dialog.get_node(^"%Confirm") as Button).pressed.emit()
			for i in 3:
				await get_tree().process_frame
			_check(net.started.size() == before + 1 and result.is_empty(), "trying again fetches it again")
			net.told[&"cave"] = [LevelPacks.State.FAILED, 0, ""]
			for i in 5:
				await get_tree().process_frame
			(ScreenManager._dialog_holder.get_child(0) as NoticeDialog).cancel()
		else:
			dialog.cancel()
		for i in 3:
			await get_tree().process_frame
		_check(result == [false] and not ScreenManager.has_dialog(), "going back gives up")
	ScreenManager.level_packs = kept
	packs.queue_free()


## A room is opened on a map whose pack is not here: it is fetched and opened in view, and only then are its parts loaded.
func _test_coop_room() -> void:
	var kept := ScreenManager.level_packs
	var packs := _packs([&"cave"])
	var net := packs.source as FakeSource
	packs.may_open = func() -> bool: return false
	ScreenManager.level_packs = packs
	var loader := CoopLoader.new()
	add_child(loader)
	loader.want(GameModeData.CAVE)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(net.started == [&"cave"] and loader._parts.is_empty() and not loader.is_done(), "the room fetches the pack of its map first")
	net.told[&"cave"] = [LevelPacks.State.COMING, 50, ""]
	await get_tree().process_frame
	await get_tree().process_frame
	_check(is_equal_approx(loader.share(), CoopLoader.FETCH_SHARE * 0.5), "and tells how much of it has come")
	net.told[&"cave"] = [LevelPacks.State.HERE, 0, ProjectSettings.globalize_path(PACK)]
	for i in 4:
		await get_tree().process_frame
	_check(packs.holds(RunLoader.CAVE_SCENE) and not loader._parts.is_empty(), "it is opened with no loading screen, and the map loads")
	await loader.stop()
	loader.queue_free()
	ScreenManager.level_packs = kept
	packs.queue_free()
#endregion


#region The clips of the encyclopedia
func _players(root: Node) -> Array:
	var players := []
	for node in root.find_children("*", "TextureRect", true, false):
		if node.get_script() == CLIP and not node.is_queued_for_deletion():
			players.append(node)
	return players


## The skills whose clips the players under root play, in order.
func _clips_of(root: Node) -> Array:
	var clips := []
	for player: TextureRect in _players(root):
		var sheet: String = player._pending
		if sheet.is_empty():
			sheet = player._atlas.atlas.resource_path.get_file().get_basename()
		clips.append(sheet.trim_suffix("_low").trim_suffix("_high"))
	return clips


## The first page to ask for a clip has none: the pack is fetched, and what is still open shows the clip once it is in.
func _test_clips() -> void:
	var kept := ScreenManager.level_packs
	var packs := _packs([LevelPacks.CLIPS])
	var net := packs.source as FakeSource
	ScreenManager.level_packs = packs
	var data := load("res://data/skills/blade_rain.tres") as SkillData
	_check(not CLIP.has_clip("blade_rain_low") and not CLIP.has_clip("blade_rain_low") and net.started == [LevelPacks.CLIPS],
			"a clip asked for before its pack is not there yet, and the pack is fetched, once")
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(900, 600)
	add_child(scroll)
	var page: VBoxContainer = BOOK_PAGE.new()
	page.preview_all_pages = true
	scroll.add_child(page)
	page.populate("encyclopedia.ky_nang", "skill.blade_rain.name")
	var left: VBoxContainer = BOOK_PAGE.new()
	left.preview_all_pages = true
	add_child(left)
	left.populate("encyclopedia.ky_nang", "skill.blade_rain.name")
	left.populate("encyclopedia.ky_nang", "skill.sword_wave.name")
	var panel := SkillDetailPanel.new()
	add_child(panel)
	panel.show_card(SkillCard.make_id(data.id, SkillRunner.REWARD_CONFIG.tier_of(data.id)), {}, data)
	await get_tree().process_frame
	_check(_players(page).is_empty() and _players(panel).is_empty(), "until then both show no clip")
	net.told[LevelPacks.CLIPS] = [LevelPacks.State.HERE, 0, ProjectSettings.globalize_path(PACK)]
	for i in 4:
		await get_tree().process_frame
	_check(CLIP.has_clip("blade_rain_low") and net.started.size() == 1, "once the pack is in the clip is there, with nothing more to fetch")
	_check(_players(panel).size() == 1, "the open card of the skill shows it when the pack is in (%d)" % _players(panel).size())
	_check(_players(page).size() == 2, "so does the open page, both of its tiers (%d)" % _players(page).size())
	_check(_clips_of(left) == ["sword_wave", "sword_wave"], "a page turned since shows only the clips of what it is on now %s" % [_clips_of(left)])
	panel.queue_free()
	scroll.queue_free()
	left.queue_free()
	ScreenManager.level_packs = kept
	packs.queue_free()
	await get_tree().process_frame
#endregion
