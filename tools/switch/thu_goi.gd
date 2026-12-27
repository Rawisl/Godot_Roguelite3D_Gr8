extends SceneTree
## Tries the Switch pack on the PC: boot, menu, then a run on the map named in the THU_MAP variable with its story, and
## swings on the first map. dua_vao_switch.py runs one of these for each map at the same time, each with a save folder
## of its own, and looks for "THU DAT" in the logs.

const MAPS := {&"campaign": "res://levels/arena/comic/arena_intro.tscn", &"cave": "res://levels/cave/comic/cave_intro.tscn",
	&"dark_point": "res://levels/dark_point/comic/dark_point_intro.tscn"}
const MAP_NAMES := {&"campaign": "Map 1", &"cave": "Map hang", &"dark_point": "Map quỷ"}
const PATIENCE := 60.0

var _failed := false
## Loaded once the autoloads are there: named in this script, which is read before them, it would not compile.
var _loader: GDScript


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	if not OS.get_user_data_dir().contains("luu_thu"):
		print("THU dừng: chỗ lưu không phải chỗ lưu thử, không đụng vào")
		quit(1)
		return
	if not OS.has_feature("switch"):
		_fail("gói không phải bản Switch")
		return
	_loader = load("res://systems/run/run_loader.gd")
	var saves := root.get_node(^"SaveManager")
	saves.mark_guide_page_seen("intro_film")
	saves.get_section(saves.FLAGS)["beginner_done"] = true
	saves.get_section(saves.FLAGS)["campaign_done"] = true
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	if not await _until(func() -> bool: return _scene() == "main_menu.tscn" and not _screens().is_fading()):
		_fail("không vào được menu, đang ở %s" % _scene())
		return
	await create_timer(1.0).timeout
	_tell("Menu mở được", _screens().get(&"preload_on_boot") == false and load("res://common/phone_input.gd").enabled)
	await _try_map(StringName(OS.get_environment("THU_MAP")))
	if not _failed:
		print("THU DAT")
		quit()


func _try_map(map: StringName) -> void:
	var states := root.get_node(^"GameState")
	var story: PackedScene = load(MAPS[map]) if ResourceLoader.exists(MAPS[map]) else null
	_loader.mode_id = map
	_loader.hand_over(_loader.build_player_config())
	if not states.change_state(states.AppState.RUN, null, false, story):
		_fail("%s: game không cho vào trận" % MAP_NAMES[map])
		return
	var quiet := true
	if story != null:
		if not await _until(func() -> bool: return _screens().get(&"_opening") != null):
			_fail("%s: truyện mở đầu không hiện" % MAP_NAMES[map])
			return
		await create_timer(1.5).timeout
		quiet = root.disable_3d
		_screens().get(&"_opening").emit_signal(&"finished")
	if not await _until(func() -> bool: return not _screens().is_fading()):
		_fail("%s: không vào được trận" % MAP_NAMES[map])
		return
	await create_timer(2.0).timeout
	_go_on()
	await create_timer(0.5).timeout
	var hero: Node = null
	for node in get_nodes_in_group(&"commander"):
		if node is CharacterBody3D:
			hero = node
	if hero == null:
		_fail("%s: không thấy nhân vật trong trận" % MAP_NAMES[map])
		return
	_tell("%s mở được" % MAP_NAMES[map], quiet and not root.disable_3d)
	if map == &"campaign":
		await _swing(hero)
	root.get_texture().get_image().save_jpg(OS.get_user_data_dir().path_join("%s.jpg" % map), 0.85)
	# Straight to the menu: abandoning the run would play the fall of the fortress first.
	states.change_state(states.AppState.MAIN_MENU)
	if not await _until(func() -> bool: return _scene() == "main_menu.tscn" and not _screens().is_fading()):
		_fail("%s: không về được menu, đang ở %s" % [MAP_NAMES[map], _scene()])


## Swings with a card whose light lies on the blade (SwitchSetup lays it there again after the clip).
func _swing(hero: Node) -> void:
	var passives := get_first_node_in_group(&"passive_runner")
	passives.set_card_level(&"aftershock", 1)
	var off := 0.0
	var lit := 0
	var end := Time.get_ticks_msec() + 10000
	while lit < 60 and Time.get_ticks_msec() < end:
		_go_on()
		if not hero.is_attacking:
			hero._try_attack()
		await RenderingServer.frame_post_draw
		var fx: Node = passives.fx
		if fx._blade.visible:
			lit += 1
			off = maxf(off, rad_to_deg(fx._blade.global_basis.y.angle_to(fx._mount.global_basis.y)))
	_tell("Đánh được, ánh sáng trên kiếm lệch %.1f độ" % off, lit > 0 and off < 1.0)


## The game pauses itself when its window is not the one in use, and these are several at once.
func _go_on() -> void:
	var states := root.get_node(^"GameState")
	states.set(&"_is_away", false)
	if states.get(&"_pause_menu") != null:
		states.resume()


func _tell(what: String, as_wanted: bool) -> void:
	print("THU %s%s | lệnh vẽ %d, hình %d MB, bộ nhớ %d MB" % [what, "" if as_wanted else " (phần Switch chưa ăn)",
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6])


func _fail(why: String) -> void:
	_failed = true
	print("THU HỎNG: " + why)
	quit(1)


func _screens() -> Node:
	return root.get_node(^"ScreenManager")


func _scene() -> String:
	return current_scene.scene_file_path.get_file() if current_scene != null else ""


func _until(done: Callable) -> bool:
	var end := Time.get_ticks_msec() + PATIENCE * 1000.0
	while not done.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true
