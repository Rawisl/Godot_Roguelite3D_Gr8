extends Node

signal app_state_changed(new_state: AppState, old_state: AppState)
signal session_restore_failed(error: StringName)

enum AppState { BOOT, MAIN_MENU, RUN_LOADING, RUN, RUN_END, META_SHOP, SETTINGS, LEADERBOARD }

const SCENES := {
	AppState.MAIN_MENU: "res://ui/screens/main_menu.tscn",
	AppState.RUN_LOADING: "res://ui/screens/run_loading.tscn",
	AppState.RUN: "res://main.tscn",
	AppState.RUN_END: "res://ui/screens/run_end.tscn",
	AppState.META_SHOP: "res://ui/screens/meta_shop.tscn",
	AppState.SETTINGS: "res://ui/screens/settings.tscn",
	AppState.LEADERBOARD: "res://ui/screens/leaderboard.tscn",
}

## Play enters a prepared run directly. Restart can use the loading screen.
const TRANSITIONS := {
	AppState.BOOT: [AppState.MAIN_MENU],
	AppState.MAIN_MENU: [AppState.RUN, AppState.RUN_LOADING, AppState.META_SHOP, AppState.SETTINGS, AppState.LEADERBOARD],
	AppState.RUN_LOADING: [AppState.RUN, AppState.MAIN_MENU],
	# The tutorial run has no run end screen: it goes on to the real run, or back to the menu.
	AppState.RUN: [AppState.RUN_END, AppState.RUN_LOADING, AppState.MAIN_MENU],
	AppState.RUN_END: [AppState.RUN_LOADING, AppState.META_SHOP, AppState.MAIN_MENU],
	AppState.META_SHOP: [AppState.MAIN_MENU],
	AppState.SETTINGS: [AppState.MAIN_MENU],
	AppState.LEADERBOARD: [AppState.MAIN_MENU],
}

## End type of the tutorial run once it is finished or skipped.
const TUTORIAL_DONE := &"TUTORIAL_DONE"
## End type of a won run in a mode that ends at the victory wave.
const VICTORY := &"VICTORY"

const PAUSE_MENU_SCENE := preload("res://ui/screens/pause_menu.tscn")
const RUN_OUTRO := "res://ui/screens/run_outro.tscn"
const DEFEAT_OUTRO := "res://ui/screens/defeat_outro.gd"
## Meta of a run scene: the script of its own film of a lost run, played as DefeatOutro is.
const DEFEAT_FILM := &"defeat_film"
## Meta of a run scene: the scene of its own film of a won run, played by the wave manager as WinningOutro is.
const WIN_FILM := &"win_film"
## Pages of the main menu: they open and close with a plain cut, as the white fade flashes between two dark screens.
const MENU_PAGES: Array[AppState] = [AppState.SETTINGS, AppState.LEADERBOARD]
const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_SECTION := "settings"

var current: AppState = AppState.BOOT
## The game was opened on the project's main scene in a window, as the editor's F5 does, and not on a
## single scene (F6, test runners) or headless.
var opened_from_main_scene := false
## Set by a screen that sends the player to the shop (RunEnd): the shop lives in the menu room, so
## the menu opens it there on arrival and clears this. The old shop screen is not used.
var open_shop_in_menu := false
## Set by RunEnd as well: the menu opens on the map where the next run is chosen, and clears this.
var open_map_in_menu := false
## Result of the last run, read by the RunEnd screen.
var last_run_end_type: StringName = &""
var last_run_summary: Dictionary = {}
## Last value sent for each setting on EventBus.settings_changed. Parts created later, such as
## the HUD of a new run, read it here instead of starting from a default.
var _settings: Dictionary = {}
## Where settings are kept, apart from the save. Tests point it at a scratch file.
var settings_path: String = SETTINGS_PATH
## A setting changed since settings.cfg was last written.
var _settings_dirty := false
## Last wave state sent on EventBus.state_changed, so HUD parts created after the first PREP
## still know it.
var wave_state: StringName = &""
## Tab the Settings screen opens on next time, then cleared. Empty opens the first tab.
var settings_tab: StringName = &""
## Last state sent on EventBus.sync_state_changed: GUEST, SYNCED, SYNCING, OFFLINE or ERROR.
var sync_state: StringName = &"GUEST"
var sync_detail: String = ""

# The request owns the loaded resource until Play claims it, even across menu changes.
var _run_load_requested := false
## The run scene that request loads: main.tscn, or the tutorial scene for an account that has not
## finished the tutorial (RunLoader.scene_path).
var _run_load_path := ""

## On while the packs of that scene are on their way (LevelPacks), or its files are still being read (RunPreload).
var _run_files_coming := false
## What a lost run plays (hold_defeat_films).
var _defeat_films: Array[Resource] = []

## Starts loading the next run's scene; a load of the other run scene is dropped first. On the web only fetch does, once
## the player has picked the map: its pack may not be there yet, and with no loading thread the menu would stand still.
func warm_run_scene(fetch := false) -> void:
	# The single-file build releases the menu before loading the arena in RunLoading.
	if OS.has_feature("phone_hud_preview"):
		return
	if _run_load_requested and _run_load_path != RunLoader.scene_path():
		take_warmed_run()
	if not _run_load_requested and not _run_files_coming:
		_run_load_path = RunLoader.scene_path()
		if not fetch and not (OS.has_feature("threads") and ScreenManager.level_packs.holds(_run_load_path)):
			return
		if not ScreenManager.is_run_ready(_run_load_path):
			_bring_run_files()
			return
		_run_load_requested = ResourceLoader.load_threaded_request(_run_load_path, "PackedScene") == OK

func _bring_run_files() -> void:
	_run_files_coming = true
	var is_here: bool = await ScreenManager.bring_run_packs(_run_load_path)
	_run_files_coming = false
	if is_here:
		warm_run_scene(true)

func run_load_status() -> ResourceLoader.ThreadLoadStatus:
	if _run_files_coming:
		return ResourceLoader.THREAD_LOAD_IN_PROGRESS
	if not _run_load_requested:
		return ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
	return ResourceLoader.load_threaded_get_status(_run_load_path)

func take_warmed_run() -> PackedScene:
	if not _run_load_requested:
		return null
	_run_load_requested = false
	return ResourceLoader.load_threaded_get(_run_load_path) as PackedScene

var _pause_layer: CanvasLayer
var _pause_menu: Control
## The window lost the focus and has not got it back.
var _is_away := false

func _exit_tree() -> void:
	# Finish any unclaimed request before Godot tears down its resource loaders.
	if _run_load_requested:
		take_warmed_run()

func _ready() -> void:
	# Pause input and the pause menu must work while the tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 50
	add_child(_pause_layer)
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.state_changed.connect(_on_wave_state_changed.unbind(1))
	EventBus.sync_state_changed.connect(_on_sync_state_changed)
	get_viewport().gui_focus_changed.connect(_on_gui_focus_changed)
	_sync_with_current_scene.call_deferred()
	(func() -> void: ScreenManager.screen_opened.connect(_pause_when_away)).call_deferred()
	# Deferred so every autoload that applies a setting (AudioManager) is listening already.
	load_settings.call_deferred()
	_restore_session.call_deferred()

## Tab never moves focus, even in the pause menu or a dialog.
## Nothing to block when nothing has focus, so Tab still reaches the commander.
func _input(event: InputEvent) -> void:
	if current != AppState.RUN or get_viewport().gui_get_focus_owner() == null:
		return
	if event.is_action(&"ui_focus_next") or event.is_action(&"ui_focus_prev"):
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if current != AppState.RUN or _in_outro() or not event.is_action_pressed(&"pause"):
		return
	# Reached only when no dialog, panel or selection used Esc first.
	if _pause_menu == null:
		open_pause()
	else:
		_pause_menu.go_back()
	get_viewport().set_input_as_handled()

## The keys of an open menu stop here in a co-op run, which is not paused: none reaches the commander behind it.
func _shortcut_input(event: InputEvent) -> void:
	if not is_menu_over_run():
		return
	if event.is_action_pressed(&"pause"):
		_pause_menu.go_back()
	get_viewport().set_input_as_handled()

## Whether the menu is open over a run that goes on.
func is_menu_over_run() -> bool:
	return _pause_menu != null and CoopMode.is_on()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_is_away = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_is_away = true
		_pause_when_away()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and _settings_dirty:
		# A window change still waiting for Keep counts as no answer, so it is not saved.
		get_tree().call_group(&"pending_window_change", &"revert_pending")
		save_settings()

## Regaining focus does not resume: the player closes the pause menu. Behind the loading screen and the story the run
## waits anyway, so the menu only opens as the run comes into view, and only if the player is still away then.
func _pause_when_away() -> void:
	if _is_away and current == AppState.RUN and _pause_menu == null and not _in_outro() and not ScreenManager.is_fading() \
			and not CoopMode.is_on():
		open_pause()

## Returns false if the transition is not allowed or a fade is running.
func change_state(new_state: AppState, prepared_scene: PackedScene = null, already_black: bool = false,
		opening: PackedScene = null) -> bool:
	if ScreenManager.is_fading():
		return false
	if new_state not in TRANSITIONS[current]:
		push_warning("GameState: %s -> %s is not allowed"
				% [AppState.keys()[current], AppState.keys()[new_state]])
		return false
	var old_state := current
	current = new_state
	if old_state == AppState.RUN:
		resume()
		TimeManager.reset()
	app_state_changed.emit(new_state, old_state)
	var path: String = RunLoader.scene_path() if new_state == AppState.RUN else SCENES[new_state]
	if new_state in MENU_PAGES or old_state in MENU_PAGES:
		ScreenManager.cut_next_change()
	ScreenManager.change_scene(path, prepared_scene, already_black, opening)
	return true

## In a co-op run the menu opens as well, but the run goes on behind it (TimeManager does not stop it).
func open_pause() -> void:
	TimeManager.request_pause(TimeManager.REASON_USER)
	_pause_menu = PAUSE_MENU_SCENE.instantiate()
	_pause_layer.add_child(_pause_menu)

func resume() -> void:
	if _pause_menu != null:
		_pause_menu.queue_free()
		_pause_menu = null
	TimeManager.release_pause(TimeManager.REASON_USER)

## Run HUD buttons give focus back right away so Space and Enter never press them again.
## Dialogs and anything shown while the run is paused (pause menu, Settings)
## keep focus for arrow and Enter navigation, and so do the replies of a talk. So does a text field, which cannot be
## typed into without it.
func _on_gui_focus_changed(control: Control) -> void:
	if control is LineEdit:
		return
	if current != AppState.RUN or TimeManager.is_paused or ScreenManager.has_dialog() or control is DialogueChoice:
		return
	# A button that loses the focus while it is held down does not count the click.
	if is_menu_over_run() or TimeManager.is_screen_over_run():
		return
	(func() -> void:
		if is_instance_valid(control) and control.has_focus():
			control.release_focus()).call_deferred()

## Exit a replay without marking the lesson complete or settling a scored run.
func exit_lesson() -> void:
	var rs := _get_run_state()
	if rs != null and rs.is_tutorial:
		rs.end_run(&"TUTORIAL_EXIT")

## Concludes the active run as abandoned and transitions to run end.
func abandon_run() -> void:
	var rs := _get_run_state()
	if rs != null and is_instance_valid(rs):
		rs.end_run(&"ABANDONED")
	else:
		_on_run_ended(&"ABANDONED", {})


func quit_game() -> void:
	if OS.has_feature("web"):
		# Stop samples while Chrome's AudioContext still exists. During teardown
		# Godot can otherwise try to pause a sample after closing the context.
		for player_type in ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]:
			for player in get_tree().root.find_children("*", player_type, true, false):
				player.call(&"stop")
	get_tree().quit()


## The run as it stands, for the pause and victory screens: the run end summary as if the run were
## abandoned now, plus owned_weapons. Empty outside a run.
func run_snapshot() -> Dictionary:
	var rs := _get_run_state()
	if rs == null or not is_instance_valid(rs):
		return {}
	var snapshot := rs.build_summary(&"ABANDONED", rs.get_run_result())
	snapshot["owned_weapons"] = rs.owned_weapons.duplicate()
	return snapshot


func _get_run_state() -> RunState:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(&"run_state") as RunState


func _on_run_ended(end_type: StringName, summary: Dictionary) -> void:
	# A co-op player's machine first closes the line (CoopClient), then comes to finish_run by itself.
	if CoopMode.is_on():
		return
	finish_run(end_type, summary)


## The films of a run that has ended, then its results.
func finish_run(end_type: StringName, summary: Dictionary) -> void:
	last_run_end_type = end_type
	last_run_summary = summary
	# Empty when the run had no state to settle: nothing was counted, so there is no number to show.
	var has_summary := not summary.is_empty() and not bool(summary.get("training", false)) and not bool(summary.get("tutorial", false))
	var battlefield := get_tree().current_scene
	var fortress := battlefield.find_child("Fortress", true, false) as Node3D if battlefield else null
	# A map without a gate brings a film of its own, about what the group fortress holds there.
	var own_film: GDScript = null
	if battlefield != null and battlefield.has_meta(DEFEAT_FILM):
		own_film = battlefield.get_meta(DEFEAT_FILM)
	if own_film != null:
		fortress = get_tree().get_first_node_in_group(&"fortress") as Node3D
	# An abandoned run leaves the town to the enemy, so the fortress falls there as well.
	var fortress_falls := fortress != null and (has_summary or end_type == &"FORTRESS_DESTROYED")
	# A won run has had its own film.
	if end_type != VICTORY and current == AppState.RUN and battlefield != null and (fortress_falls or has_summary):
		TimeManager.reset_time_scale()
		TimeManager.request_pause(TimeManager.REASON_DEFEAT_OUTRO)
		# Abandon is pressed in the pause menu, which would stay over the outro.
		resume()
		ScreenManager.close_all_dialogs()
		if fortress_falls:
			var film: GDScript = own_film if own_film != null else load(DEFEAT_OUTRO)
			var fall: CanvasLayer = film.new()
			fall.set(&"ends_black", not has_summary)
			battlefield.add_child(fall)
			await fall.call(&"play", fortress)
		if has_summary and _still_in(battlefield):
			var outro := (load(RUN_OUTRO) as PackedScene).instantiate() as RunOutro
			battlefield.add_child(outro)
			await outro.play()
		if not _still_in(battlefield):
			return
	if bool(summary.get("training", false)):
		change_state(AppState.MAIN_MENU)
		return
	if bool(summary.get("tutorial", false)):
		_end_tutorial_run(end_type)
		return
	change_state(AppState.RUN_END, null, _in_outro())


## False once the run was left while its outro played.
func _still_in(battlefield: Node) -> bool:
	return is_instance_valid(battlefield) and get_tree().current_scene == battlefield and current == AppState.RUN


## True while a film over the battlefield, of a run won or lost, keeps the pause menu away.
func _in_outro() -> bool:
	return TimeManager.has_pause_reason(TimeManager.REASON_DEFEAT_OUTRO) \
			or TimeManager.has_pause_reason(TimeManager.REASON_VICTORY_OUTRO)

## A tutorial lesson leaves no result: however it ends (finished, skipped, lost, left from the pause
## menu) the game goes back to the menu, which opens on the lesson board.
func _end_tutorial_run(_end_type: StringName) -> void:
	RunLoader.lesson = &""
	TutorialService.lesson_steps = []
	RunLoader.open_lessons = not RunLoader.lesson_to_lobby
	RunLoader.lesson_to_lobby = false
	change_state(AppState.MAIN_MENU)

## Reads what a lost run plays, behind the loading screen of the run, and keeps it. Read as the fortress fell, the scripts
## took some 13 MB for a moment, when a long fight had the memory at its fullest, and a web page had to ask for 54 MB more.
func hold_defeat_films() -> void:
	if _defeat_films.is_empty():
		_defeat_films = [load(DEFEAT_OUTRO), load(RUN_OUTRO)]


## Lets F6 on any screen start from the matching state.
func _sync_with_current_scene() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var main_scene := ResourceUID.ensure_path(ProjectSettings.get_setting("application/run/main_scene", ""))
	opened_from_main_scene = scene.scene_file_path == main_scene and DisplayServer.get_name() != "headless"
	if RunLoader.is_run_scene(scene.scene_file_path):
		current = AppState.RUN
		return
	for state in SCENES:
		if SCENES[state] == scene.scene_file_path:
			current = state
			return

func get_setting(key: StringName, default_value: Variant = null) -> Variant:
	return _settings.get(key, default_value)

## Sends every stored setting on EventBus.settings_changed, so each part applies it the same way
## as a change in the Settings tabs. A file that cannot be read is kept as .corrupt and the game
## runs on defaults; the save is never touched.
func load_settings() -> Error:
	# A player with no settings.cfg gets the defaults of the machine applied too, not only the stored rows.
	QualitySettings.apply(&"shadow_quality", QualitySettings.current(&"shadow_quality"))
	DisplaySettings.apply(&"max_fps", DisplaySettings.current(&"max_fps"))
	if not FileAccess.file_exists(settings_path):
		return OK
	var config := ConfigFile.new()
	var error := config.load(settings_path)
	if error != OK:
		push_warning("GameState: %s cannot be read (error %d), using defaults" % [settings_path, error])
		DirAccess.rename_absolute(settings_path, settings_path + ".corrupt")
		return error
	if config.has_section(SETTINGS_SECTION):
		for key in config.get_section_keys(SETTINGS_SECTION):
			EventBus.settings_changed.emit(&"settings", StringName(key), config.get_value(SETTINGS_SECTION, key))
	_settings_dirty = false
	return OK

## Written when the Settings screen closes, not on every change.
func save_settings() -> Error:
	var config := ConfigFile.new()
	for key: StringName in _settings:
		config.set_value(SETTINGS_SECTION, String(key), _settings[key])
	var error := config.save(settings_path)
	if error != OK:
		push_warning("GameState: cannot write %s (error %d)" % [settings_path, error])
		return error
	_settings_dirty = false
	return OK

func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	_settings[key] = value
	_settings_dirty = true
	DisplaySettings.apply(key, value)
	QualitySettings.apply(key, value)

## Runs in the background, so a slow network never holds the boot screen. A failure only
## refreshes the account button on the menu; the player keeps playing as before.
func _restore_session() -> void:
	var result: Dictionary = await AuthService.restore_session()
	if not result["ok"]:
		session_restore_failed.emit(result.get("error", AuthService.ERR_SERVER))

func _on_wave_state_changed(new_state: StringName) -> void:
	wave_state = new_state

func _on_sync_state_changed(state: StringName, detail: String) -> void:
	sync_state = state
	sync_detail = detail
