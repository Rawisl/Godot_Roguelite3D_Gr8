extends Node
## Automated test runner for the winning outro: what each moment of the film shows, the number that
## does not go up, skipping, the battle given back as it was, and the victory panel after the film.

const SCENE := preload("res://ui/screens/winning_outro.tscn")
const SAVE_PATH := "user://_test_winning_outro.json"
const RUNS := 19
const FOXES := [&"fox_1", &"fox_2", &"fox_3", &"fox_4"]
const FIGHTS := [&"fight_1", &"fight_2", &"fight_3", &"fight_4", &"fight_5"]
const PEOPLE := [&"parents", &"children", &"village", &"family", &"guard"]

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes := 0
var fails := 0
var _sounds: Array[StringName] = []
var _victories := 0

var _field: Node3D
var _hud: CanvasLayer
var _commander: Node3D
var _camera: Camera3D
var _fortress: Node3D


func _ready() -> void:
	GameState.settings_path = "user://_test_winning_outro.cfg"
	GameConfig.online_enabled = false
	SaveManager.set_repository(LocalSaveRepository.new(SAVE_PATH))
	SaveManager.data = SaveManager.DEFAULT_DATA.duplicate(true)
	SaveManager.can_write = true
	SaveManager.get_section(SaveManager.PROFILE)["stats"]["total_runs"] = RUNS
	EventBus.sfx_requested.connect(func(id: StringName, _at: Vector3, _priority: int) -> void: _sounds.append(id))
	EventBus.run_victory.connect(func(_wave: int, _stats: Dictionary) -> void: _victories += 1)
	# The root is still adding this runner.
	await get_tree().process_frame
	_test_moments()
	_test_lines()
	await _test_left_midway()
	await _test_skip()
	await _test_reduced_motion()
	await _test_before_the_panel()
	await _test_modes_without_it()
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
	_commander.global_position = Vector3(3.0, 0.0, 2.0)
	var outro := _open()
	_check(outro._hero.global_position.is_equal_approx(Vector3(3.0, 0.0, 2.0)), "the fox of the film stands where the commander stood")
	_check(outro._camera.global_transform.is_equal_approx(_camera.global_transform), "the first picture is the battle's own")
	_check(get_tree().paused and not _hud.visible and not _commander.visible, "the battle stands still, HUD and commander hidden")
	_check(get_viewport().get_camera_3d() != _camera, "the film has its own camera")
	_check(GameState._in_outro(), "the pause menu is kept away")
	_sounds.clear()
	outro.show_at(2.0)
	_check(not outro._dark.visible and outro._hero.visible, "it opens on the battlefield and the fox")
	outro.show_at(3.0)
	var middle := outro._camera.unproject_position(outro._hero.global_position + Vector3.UP * Homecoming.OPENING_HEIGHT)
	_check(middle.distance_to(get_viewport().get_visible_rect().size / 2.0) < 4.0, "the camera has come down on the fox")
	_check(is_equal_approx(outro._hero.global_basis.z.normalized().dot(Vector3.BACK), 1.0), "which still faces the way the commander did")
	outro.show_at(5.8)
	_check(outro._dark.visible and outro._dark.modulate.a == 1.0, "then the picture is in the dark of the intro")
	_check(get_viewport().disable_3d, "and the battle under it is not drawn any more")
	_check(outro._home.seen(&"fox_1") and outro._home.seen(&"fight_1") and _none_seen(outro, PEOPLE), "a fox of an earlier loop lies before the first monsters")
	_check(outro._home.lights_carried() == 0, "with no light in the sword yet")
	outro.show_at(7.6)
	_check(outro._home.beaten(&"fight_1") and not outro._home.seen(&"fight_2"), "the first monsters are struck down before the next come")
	outro.show_at(10.0)
	_check(not outro._home.seen(&"fox_1") and outro._home.lights_carried() == 1, "the fox gets up and goes into the sword as a light")
	outro.show_at(19.0)
	_check(_all_beaten(outro, FIGHTS), "every kind of monster lies beaten along the road")
	_check(_none_seen(outro, FOXES) and outro._home.lights_carried() == 4, "the four lights are in the sword")
	_check(outro._home.seen(&"necromancer") and not outro._home.beaten(&"necromancer"), "the necromancer still stands")
	_check(_none_seen(outro, PEOPLE), "nobody comes back while it does")
	outro.show_at(22.4)
	_check(outro._home.beaten(&"necromancer") and outro._home.lights_carried() == 0, "the necromancer falls under the four lights")
	outro.show_at(25.2)
	_check(_none_seen(outro, FIGHTS) and not outro._home.seen(&"necromancer"), "then what was beaten crumbles")
	_check(_all_seen(outro, [&"family", &"guard"]), "the family and the guard stand unharmed")
	_check(outro._words.bubbles.size() == 1, "someone speaks in letters nobody can read")
	outro.show_at(38.6)
	_check(_all_seen(outro, PEOPLE), "everyone who was protected is there together, nobody has crumbled")
	_check(outro._home.hero_place().is_equal_approx(Homecoming.at(0.0, Homecoming.HOME)), "the fox has walked home")
	var hero := outro._home._hero
	var looks := hero.global_basis.z.normalized()
	_check(hero.clip_at(38.6) == "Idle_A" and looks.dot(Homecoming.at(0.0, 1.0)) > 0.99 and _ahead(outro), "it stands and looks at those who are glad")
	outro.show_at(43.9)
	_check(_none_seen(outro, PEOPLE) and not outro._home.seen(&"figure"), "the crowd goes, and only then does anyone else come")
	_check(outro._number.value == RUNS and outro._number.ink == outro._ink, "the number shows the runs played before")
	outro.show_at(44.7)
	_check(outro._number.value > RUNS and outro._number.value < RUNS + 0.5, "it starts to go up")
	outro.show_at(46.1)
	_check(outro._number.value == RUNS and outro._number.ink.is_equal_approx(outro._number.gold), "falls back and turns golden")
	outro.show_at(49.6)
	_check(outro._home.seen(&"figure") and _none_seen(outro, PEOPLE), "the figure of the intro comes to the fox alone")
	_check(outro._number.rise == 1.0 and not outro._screen.visible, "the number is up out of the way")
	outro.show_at(53.3)
	var line := tr("winning_outro.farewell")
	_check(line != "winning_outro.farewell" and outro._words.written >= line.length(), "the whole line is written")
	outro.show_at(WinningOutro.END)
	_check(outro._black.color.a == 1.0, "it ends in black")
	_check(_sounds.count(&"film_tick") == 1 and _sounds.count(&"film_glitch") == 1, "each sound is heard once")
	var crowded: Array[String] = []
	var moment := Homecoming.STAGE_FROM
	var before := {}
	var longest := 0.0
	while moment < WinningOutro.END:
		outro._home.show_at(moment)
		crowded.append_array(outro._home.crowded(0.9))
		var now := outro._home.walkers()
		for body: String in now:
			if before.has(body):
				longest = maxf(longest, (now[body] as Vector3).distance_to(before[body]))
		before = now
		moment += 0.1
	_check(crowded.is_empty(), "nobody stands in anybody, at any moment (%d found)" % crowded.size())
	for index in range(0, crowded.size(), maxi(1, crowded.size() / 40)):
		print("    ", crowded[index])
	_check(longest < 0.6, "nobody jumps as it steps aside (%.2f m in a tenth of a second at most)" % longest)
	outro.free()
	_end_field()


func _test_lines() -> void:
	var words := preload("res://ui/screens/winning_outro_words.gd")
	var written := true
	var alone := true
	var last := 0.0
	for line in words.LINES:
		var text := tr(line[0])
		var full: float = line[1] + text.length() / LoopNumber.LINE_WRITING
		written = written and text != line[0] and full <= line[2] - LoopNumber.LINE_OUT
		alone = alone and line[1] >= last and line[2] <= WinningOutro.WORDS_FROM
		alone = alone and not WinningOutro.BUBBLES.any(func(bubble: Array) -> bool: return line[1] < bubble[2] and line[2] > bubble[1])
		last = line[2]
	_check(written, "every line is translated and written out before it goes")
	_check(alone, "no line runs into another, a bubble or the last words")


func _test_left_midway() -> void:
	_start_field()
	var outro := _open()
	outro.show_at(5.0)
	outro.free()
	await get_tree().process_frame
	_check_given_back("freed in the middle")
	_end_field()


func _test_skip() -> void:
	_start_field()
	var outro := _open()
	outro.playing = true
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
	_check_given_back("skipped")
	press = press.duplicate()
	press.pressed = false
	Input.parse_input_event(press)
	_end_field()


func _test_reduced_motion() -> void:
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", true)
	_start_field()
	var outro := _open()
	var first := outro._camera.global_transform
	outro.show_at(2.0)
	_check(outro._camera.global_transform.is_equal_approx(first), "reduced motion: the camera does not travel")
	outro.show_at(44.7)
	_check(outro._number.value == RUNS, "reduced motion: the number does not roll")
	outro.free()
	_end_field()
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", false)


## The victory panel is told of the win only once the film is over.
func _test_before_the_panel() -> void:
	var rules := GameModeData.of_run(get_tree())
	rules.has_win_film = true
	_start_field()
	var waves := (load("res://systems/wave/wave_manager.tscn") as PackedScene).instantiate() as WaveManager
	waves.enable_winning_outro = true
	_field.add_child(waves)
	await get_tree().process_frame
	_victories = 0
	waves._announce_victory()
	_check(_victories == 0 and not get_tree().paused, "the fallen boss is seen first")
	var outro: WinningOutro
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 8000:
		await get_tree().process_frame
		for node in _field.get_children():
			if node is WinningOutro:
				outro = node
		if outro != null and outro.playing:
			break
	_check(outro != null and outro.playing and _victories == 0, "then the film plays, with no panel yet")
	if outro != null:
		outro.show_at(WinningOutro.END - 0.05)
		while is_instance_valid(outro) and Time.get_ticks_msec() - started < 16000:
			await get_tree().process_frame
	_check(_victories == 1, "after it the panel is told once")
	_check_given_back("played through")
	_end_field()
	rules.has_win_film = false


## Only the dark point ends with a film: the others go on to what follows a win of theirs once the last boss is down, and the endless
## straight to its next wave, with the panel it had before the hidden boss and no other.
func _test_modes_without_it() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_check(GameModeData.load_mode(GameModeData.DARK_POINT).has_win_film, "the dark point has a film")
	SaveManager.mark_beginner_done()
	for id: StringName in [GameModeData.CAMPAIGN, GameModeData.CAVE, GameModeData.NIGHTMARE, GameModeData.ENDLESS]:
		var was := RunLoader.mode_id
		RunLoader.mode_id = id
		var config := RunLoader.build_config(RunLoader.saved_meta_levels())
		config.mode = GameModeData.load_mode(id)
		RunLoader.hand_over(config)
		TimeManager.reset()
		GameState.current = GameState.AppState.RUN
		SaveManager._run_recorded = false
		var game := (load(RunLoader.CAVE_SCENE if id == GameModeData.CAVE else RunLoader.RUN_SCENE) as PackedScene).instantiate()
		get_tree().root.add_child(game)
		get_tree().current_scene = game
		for frame in 20:
			await get_tree().process_frame
		_check(GameModeData.of_run(get_tree()).id == id, "%s: a run of that mode" % id)
		var waves := game.find_child("WaveManager", true, false) as WaveManager
		waves.wave_clock_enabled = false
		waves.current_wave = GameConfig.victory_wave
		waves.waves_cleared = GameConfig.victory_wave
		_victories = 0
		if id == GameModeData.ENDLESS:
			await _check_endless_goes_on(game, waves)
			game.free()
			RunLoader.mode_id = was
			continue
		waves._announce_victory()
		await get_tree().process_frame
		_check(waves._waiting_victory_continue and _victories == 0 and get_tree().current_scene == game, "%s: the last boss is seen to fall" % id)
		var film := false
		var over := false
		var started := Time.get_ticks_msec()
		while not over and Time.get_ticks_msec() - started < 12000:
			await get_tree().process_frame
			film = film or (is_instance_valid(game) and game.get_children().any(func(child: Node) -> bool: return child is WinningOutro))
			var screen := get_tree().current_scene
			# A mode with the survival challenge goes on to that first. Asked for by name: it may go from the game.
			var challenge: bool = is_instance_valid(waves) and waves.get(&"survival_active") == true
			over = challenge or (screen != null and screen.scene_file_path == "res://ui/screens/run_end.tscn" and not ScreenManager.is_fading())
		if not over:
			print("    paused %s, held by %s" % [get_tree().paused, TimeManager.REASONS.filter(func(reason: StringName) -> bool: return TimeManager.has_pause_reason(reason))])
		_check(over and not film, "%s: no film, and what follows the win" % id)
		if is_instance_valid(game):
			game.free()
		RunLoader.mode_id = was
	TimeManager.reset()


func _check_endless_goes_on(game: Node, waves: WaveManager) -> void:
	var panel := game.find_child("VictoryScreen", true, false) as VictoryScreen
	waves._begin_fake_victory()
	await get_tree().process_frame
	_check(panel.visible, "endless: the panel comes before the hidden boss")
	panel.hide()
	waves.hidden_wave = WaveManager.HiddenWave.FIGHT
	waves._finish_hidden_wave()
	await get_tree().process_frame
	_check(_victories == 1 and not waves._waiting_victory_continue and waves._can_call_next_wave(), "endless: once it falls the next wave can be called at once")
	for frame in 30:
		await get_tree().process_frame
	_check(not panel.visible and get_tree().current_scene == game and not get_tree().paused
			and not game.get_children().any(func(child: Node) -> bool: return child is WinningOutro), "endless: no film and no second panel")


func _check_given_back(how: String) -> void:
	_check(not get_tree().paused and not GameState._in_outro() and not ScreenManager.dialogs_held, "%s: the game goes on" % how)
	_check(_hud.visible and _commander.visible and get_viewport().get_camera_3d() == _camera, "%s: HUD, commander and camera are back" % how)


## Whether everyone who is glad stands up the road from the fox.
func _ahead(outro: WinningOutro) -> bool:
	var up := Homecoming.at(0.0, 1.0)
	var fox := outro._home.hero_place().dot(up)
	return PEOPLE.all(func(group: StringName) -> bool: return outro._home._groups[group]["actors"].all(func(actor: HomecomingActor) -> bool: return actor.position.dot(up) > fox + 1.0))


func _all_beaten(outro: WinningOutro, groups: Array) -> bool:
	return groups.all(func(group: StringName) -> bool: return outro._home.beaten(group))


func _all_seen(outro: WinningOutro, groups: Array) -> bool:
	return groups.all(func(group: StringName) -> bool: return outro._home.seen(group))


func _none_seen(outro: WinningOutro, groups: Array) -> bool:
	return not groups.any(func(group: StringName) -> bool: return outro._home.seen(group))


func _open() -> WinningOutro:
	var outro := SCENE.instantiate() as WinningOutro
	_field.add_child(outro)
	outro.open(_fortress)
	return outro


func _start_field() -> void:
	_field = Node3D.new()
	var run_state := RunState.new()
	run_state.name = "RunState"
	_field.add_child(run_state)
	_fortress = Node3D.new()
	_fortress.name = "Fortress"
	_field.add_child(_fortress)
	_hud = CanvasLayer.new()
	_field.add_child(_hud)
	_commander = Node3D.new()
	_commander.add_to_group(&"commander")
	_field.add_child(_commander)
	_camera = Camera3D.new()
	_field.add_child(_camera)
	get_tree().root.add_child(_field)
	_camera.make_current()
	get_tree().current_scene = _field
	GameState.current = GameState.AppState.RUN


func _end_field() -> void:
	get_tree().current_scene = self
	GameState.current = GameState.AppState.MAIN_MENU
	_field.free()
