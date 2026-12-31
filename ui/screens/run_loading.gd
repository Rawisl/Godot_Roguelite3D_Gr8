extends ColorRect
## Restart releases the previous scene first, then uses the same illustrated card as Play.
var _path := ""
var _opening_path := ""
## On until the scene has been asked for, or cannot be had.
var _coming := true
var _requested := false
var _opening_requested := false


func _ready() -> void:
	# Read and cleared before anything can fail, so a failed load never leaves it for a later one.
	var wants_opening := RunLoader.wants_opening
	RunLoader.wants_opening = false
	RunLoader.hand_over(RunLoader.build_player_config())
	_path = RunLoader.scene_path()
	_opening_path = RunLoader.opening_path(_path) if wants_opening else ""
	_start_loading()
	# ScreenManager clears its card at the end of the incoming transition.
	while ScreenManager.is_fading():
		await get_tree().process_frame
	await ScreenManager.wait_for_arena_load(_status)
	if _status() == ResourceLoader.THREAD_LOAD_LOADED:
		var scene := ResourceLoader.load_threaded_get(_path) as PackedScene
		# A comic that fails to load is left out: the run starts without it.
		var opening: PackedScene = null
		if _opening_requested:
			opening = ResourceLoader.load_threaded_get(_opening_path) as PackedScene
			_opening_requested = false
		if scene != null and GameState.change_state(GameState.AppState.RUN, scene, false, opening):
			return
	await ScreenManager.hide_arena_loading()
	# A request is never left behind.
	if _opening_requested:
		ResourceLoader.load_threaded_get(_opening_path)
	RunLoader.hand_over(null)
	GameState.change_state(GameState.AppState.MAIN_MENU)
	if ScreenManager.level_packs.holds(_path):
		ScreenManager.show_notice(&"loading.failed.title", &"loading.failed.body")


## The map after the one just won is often not here yet, and its comic lies in the same pack. They come behind the card.
func _start_loading() -> void:
	if ScreenManager.is_run_ready(_path) or await ScreenManager.bring_run_packs(_path):
		_requested = _request(_path)
		_opening_requested = _request(_opening_path)
	_coming = false


func _status() -> ResourceLoader.ThreadLoadStatus:
	if _coming:
		return ResourceLoader.THREAD_LOAD_IN_PROGRESS
	return ResourceLoader.load_threaded_get_status(_path) if _requested else ResourceLoader.THREAD_LOAD_FAILED


func _request(path: String) -> bool:
	return not path.is_empty() and ResourceLoader.load_threaded_request(path, "PackedScene") == OK
