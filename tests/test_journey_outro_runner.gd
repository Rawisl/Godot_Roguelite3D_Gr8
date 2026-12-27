extends Node
## Automated test runner for the journey outro: that it goes through the four lands and home in their
## order, what each moment shows, its lines, skipping, the battle given back, that the winning
## outro is still the film of the other modes, and a won run of the dark point.

const SCENE := preload("res://ui/screens/journey_outro.tscn")
const Outro := preload("res://ui/screens/journey_outro.gd")
const Words := preload("res://ui/screens/journey_outro_words.gd")
const Road := preload("res://levels/intro_film/journey_road.gd")
const SAVE_PATH := "user://_test_journey_outro.json"
const RUNS := 19
const PEOPLE := [&"parents", &"children", &"village", &"family", &"guard", &"friends"]

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes := 0
var fails := 0
var _sounds: Array[StringName] = []
var _field: Node3D
var _hud: CanvasLayer
var _commander: Node3D
var _camera: Camera3D
var _fortress: Node3D


func _ready() -> void:
	GameState.settings_path = "user://_test_journey_outro.cfg"
	GameConfig.online_enabled = false
	SaveManager.set_repository(LocalSaveRepository.new(SAVE_PATH))
	SaveManager.data = SaveManager.DEFAULT_DATA.duplicate(true)
	SaveManager.can_write = true
	SaveManager.get_section(SaveManager.PROFILE)["stats"]["total_runs"] = RUNS
	EventBus.sfx_requested.connect(func(id: StringName, _at: Vector3, _priority: int) -> void: _sounds.append(id))
	# The root is still adding this runner.
	await get_tree().process_frame
	_test_moments()
	_test_lines()
	_test_the_games_own_film()
	await _test_opened_early()
	await _test_skip()
	await _test_won_dark_point()
	DirAccess.remove_absolute(SAVE_PATH)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


func _check(condition: bool, what: String) -> void:
	if condition:
		passes += 1
		print("  [PASS] %s" % what)
	else:
		fails += 1
		printerr("  [FAIL] %s" % what)


func _test_moments() -> void:
	_start_field()
	var outro := _open()
	var road := outro._road
	var home := outro._home
	_check(get_tree().paused and not _hud.visible and not _commander.visible, "the battle stands still, HUD and commander hidden")
	outro.show_at(2.0)
	_check(not outro._way.visible and not outro._dark.visible, "it opens on the battlefield")
	_check(not get_viewport().disable_3d, "which is drawn")
	outro.show_at(5.8)
	_check(outro._way.visible and outro._way.modulate.a == 1.0 and Road.land_at(5.8) == 1, "then the road, in the first land")
	_check(get_viewport().disable_3d, "and the battle under it is not drawn any more")
	for clash in Road.CLASHES:
		outro.show_at(float(clash[0]) + 0.6)
		var stood := road.seen(clash[1]) and not road.beaten(clash[1])
		outro.show_at(float(clash[0]) + Road.BLOW + 0.9)
		_check(stood and road.beaten(clash[1]), "%s come at the fox and are beaten, in land %d" % [clash[1], Road.land_at(clash[0])])
	var lands: Array[int] = []
	for clash in Road.CLASHES:
		if not lands.has(Road.land_at(clash[0])):
			lands.append(Road.land_at(clash[0]))
	_check(lands == [1, 2, 3, 4], "there is a fight in each of the four lands, in their order")
	outro.show_at(9.0)
	_check(road.seen(&"land_gate") and not road.seen(&"land_cave") and road.seen(&"friends"), "the six are with the fox before the gate")
	outro.show_at(13.5)
	_check(road.seen(&"souls_ahead"), "the fallen soldiers go ahead")
	outro.show_at(18.5)
	_check(road.seen(&"land_cave") and not road.seen(&"land_gate") and road.seen(&"ice_0"), "they are found in the ice of the cave")
	outro.show_at(Road.BREAK - 0.2)
	_check(road.seen(&"land_fire") and road.seen(&"crystal") and road.eye_open() == 0.0, "the last crystal stands at the end of the fire")
	outro.show_at(Road.EYE_OPENS + 1.0)
	_check(not road.seen(&"crystal") and road.seen(&"souls") and road.eye_open() == 1.0, "it breaks: they are free, and the eye is open")
	outro.show_at(Road.RAIN - 0.3)
	_check(road.seen(&"demon_lord") and road.seen(&"host") and not road.beaten(&"demon_lord"), "the demon lord stands under the eye with his host")
	_check(road.seen(&"friends") and road.seen(&"souls"), "the six and the freed stand with the fox")
	outro.show_at(Road.EYE_SHUTS + 0.8)
	_check(road.beaten(&"host") and road.eye_open() == 0.0, "all of them fall, and the eye is shut")
	outro.show_at(Outro.HOME_AT - 0.1)
	_check(Road.land_at(outro.time) == 0 and not road.seen(&"land_dark") and road._environment.background_color.get_luminance() < 0.06, "the land goes as well, and it stays dark")
	outro.show_at(Outro.HOME_AT + 0.4)
	var on_the_road := road._camera.unproject_position(road.hero_place())
	_check(outro._way.visible and outro._dark.visible and on_the_road.distance_to(home._camera.unproject_position(home.hero_place())) < 6.0, "the home comes up with the fox in the same place of the picture")
	outro.show_at(Outro.HOME_AT + Outro.HOME_SECONDS + 0.1)
	_check(outro._dark.modulate.a == 1.0 and not outro._way.visible, "and it is home")
	_check(get_viewport().disable_3d, "with the battle still not drawn")
	_check(home._environment.background_color.get_luminance() < 0.06, "in the dark as well")
	outro.show_at(64.0)
	_check(PEOPLE.all(func(group: StringName) -> bool: return home.seen(group)) and home.seen(&"freed"), "everyone is there, the six and the freed as well")
	outro.show_at(69.0)
	_check(not home.seen(&"freed") and home.seen(&"friends"), "the freed go up into the light, the six stay")
	outro.show_at(Outro.GOLD_AT + Outro.SHIFT + 0.9)
	_check(outro._number.value == RUNS and outro._number.ink.is_equal_approx(outro._number.gold), "the number does not go up, and turns golden")
	outro.show_at(76.5)
	_check(home.seen(&"figure") and not home.seen(&"friends"), "the figure comes to the fox alone")
	outro.show_at(Outro.LAST)
	_check(outro._black.color.a == 1.0, "it ends in black")
	# Once from the first moment to the last, as it is played.
	outro.show_at(0.0)
	_sounds.clear()
	var crowded: Array[String] = []
	var moment := 0.0
	while moment < Outro.LAST:
		moment += 0.1
		outro.show_at(moment)
		if outro._way.visible:
			crowded.append_array(road.crowded(0.8))
		elif outro._dark.visible and moment < Homecoming.PARTING + Outro.SHIFT:
			crowded.append_array(home.crowded(0.8))
	_check(_sounds.count(&"film_portal") == 4 and _sounds.count(&"film_tick") == 1 and _sounds.count(&"boss_enraged") == 1, "each sound is heard once")
	_check(_sounds.count(&"enemy_hit") == Road.CLASHES.size(), "with a blow for each fight")
	_check(crowded.is_empty(), "nobody stands in anybody, at any moment (%d found)" % crowded.size())
	for index in range(0, crowded.size(), maxi(1, crowded.size() / 25)):
		print("    ", crowded[index])
	outro.free()
	_check(not get_viewport().disable_3d, "the battle is drawn again when the film is taken away in the middle")
	_end_field()


func _test_lines() -> void:
	var written := true
	var alone := true
	var last := 0.0
	for line in Words.TOLD:
		var text := tr(line[0])
		written = written and text != line[0] and float(line[1]) + text.length() / LoopNumber.LINE_WRITING <= float(line[2]) - LoopNumber.LINE_OUT
		alone = alone and line[1] >= last and line[2] <= Outro.WORDS_FROM + Outro.SHIFT
		alone = alone and not Outro.BUBBLES.any(func(bubble: Array) -> bool: return line[1] < bubble[2] + Outro.SHIFT and line[2] > bubble[1] + Outro.SHIFT)
		last = line[2]
	_check(written, "every line is translated and written out before it goes")
	_check(alone, "no line runs into another, a bubble or the last words")


func _test_the_games_own_film() -> void:
	var own := (load("res://ui/screens/winning_outro.tscn") as PackedScene).instantiate()
	_check(own.get_script() == WinningOutro and own.get_node("Home").get_script() == Homecoming, "the winning outro is still its own film")
	own.free()


## The film is opened while its stages are still being built, a little a frame.
func _test_opened_early() -> void:
	_start_field()
	var outro := SCENE.instantiate() as Outro
	_field.add_child(outro)
	var road := outro._road
	road.build(true)
	await get_tree().process_frame
	_check(not road.built and not road._left.is_empty(), "a stage built slowly is not called built before it is")
	outro.open(_fortress)
	var bodies := road._bodies.size()
	_check(road.built and outro._home_stage.built and road.eye_open() == 0.0, "opened early, the film finishes its stages first")
	for frame in 3:
		await get_tree().process_frame
	_check(road._bodies.size() == bodies and road._left.is_empty(), "and nothing is built twice")
	outro.free()
	_end_field()


func _test_skip() -> void:
	_start_field()
	var outro := _open()
	outro.playing = true
	# Past the end of the shorter film: it can still be left.
	outro.time = Outro.BLACK_FROM + 3.0
	var ended := [0]
	outro.finished.connect(func() -> void: ended[0] += 1)
	var press := InputEventKey.new()
	press.physical_keycode = KEY_SPACE
	press.pressed = true
	Input.parse_input_event(press)
	var started := Time.get_ticks_msec()
	while ended[0] == 0 and Time.get_ticks_msec() - started < 8000:
		await get_tree().process_frame
	_check(ended[0] == 1 and Time.get_ticks_msec() - started < 5000, "a held key skips the film")
	await get_tree().process_frame
	_check(not get_tree().paused and _hud.visible and _commander.visible and get_viewport().get_camera_3d() == _camera and not get_viewport().disable_3d, "the battle is given back as it was")
	press = press.duplicate()
	press.pressed = false
	Input.parse_input_event(press)
	_end_field()


## The last boss of the real map falls: the film of this map, then the summary of a won run.
func _test_won_dark_point() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	TimeManager.reset()
	GameState.current = GameState.AppState.RUN
	SaveManager._run_recorded = false
	var game := (load(RunLoader.DARK_POINT_SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	for frame in 20:
		await get_tree().process_frame
	var waves := game.find_child("WaveManager", true, false) as WaveManager
	_check(waves.hidden_boss_id == &"demon_lord" and waves.enable_winning_outro, "the dark point ends with the demon lord, and with a film")
	waves.wave_clock_enabled = false
	waves.current_wave = GameConfig.victory_wave
	waves.waves_cleared = GameConfig.victory_wave
	waves._finish_hidden_wave()
	await get_tree().process_frame
	var found := game.get_children().filter(func(child: Node) -> bool: return child is WinningOutro)
	_check(found.size() == 1 and found[0] is Outro, "it is the journey, not the film of the gate")
	if found.is_empty():
		return
	var outro := found[0] as Outro
	_check(not outro.playing and not get_tree().paused, "the boss is seen to its end first")
	_check(await _until(func() -> bool: return outro.playing, outro.wait_seconds + 6.0), "then it plays")
	_check(outro._road.built and outro._home_stage.built and get_tree().paused, "with both stages built and the battle held")
	outro.time = Outro.LAST - 0.1
	_check(await _until(func() -> bool:
		var screen := get_tree().current_scene
		return screen != null and screen.scene_file_path == "res://ui/screens/run_end.tscn" and not ScreenManager.is_fading(), 12.0), "after it comes the summary")
	_check(GameState.last_run_end_type == GameState.VICTORY and not get_tree().paused, "of a won run")


func _until(done: Callable, seconds: float) -> bool:
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < seconds * 1000.0:
		if done.call():
			return true
		await get_tree().process_frame
	return false


func _open() -> Outro:
	var outro := SCENE.instantiate() as Outro
	_field.add_child(outro)
	outro.open(_fortress)
	return outro


## A battlefield with no more on it than the film touches.
func _start_field() -> void:
	_field = Node3D.new()
	add_child(_field)
	_camera = Camera3D.new()
	_field.add_child(_camera)
	_camera.look_at_from_position(Vector3(16.0, 14.0, 11.0), Vector3.ZERO)
	_camera.make_current()
	_hud = CanvasLayer.new()
	_field.add_child(_hud)
	_fortress = Node3D.new()
	_field.add_child(_fortress)
	_commander = Node3D.new()
	_commander.add_to_group(&"commander")
	_field.add_child(_commander)


func _end_field() -> void:
	_field.free()
