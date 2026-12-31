extends ColorRect
## Restart releases the previous scene first, then uses the same illustrated card as Play.
func _ready() -> void:
	# Read and cleared before anything can fail, so a failed load never leaves it for a later one.
	var wants_opening := RunLoader.wants_opening
	RunLoader.wants_opening = false
	RunLoader.hand_over(RunLoader.build_player_config())
	var path := RunLoader.scene_path()
	var requested := ResourceLoader.load_threaded_request(path, "PackedScene") == OK
	var opening_path := RunLoader.opening_path(path) if wants_opening else ""
	var opening_requested := not opening_path.is_empty() \
			and ResourceLoader.load_threaded_request(opening_path, "PackedScene") == OK
	# ScreenManager clears its card at the end of the incoming transition.
	while ScreenManager.is_fading():
		await get_tree().process_frame
	if requested:
		await ScreenManager.wait_for_arena_load(ResourceLoader.load_threaded_get_status.bind(path))
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
			var scene := ResourceLoader.load_threaded_get(path) as PackedScene
			# A comic that fails to load is left out: the run starts without it.
			var opening: PackedScene = null
			if opening_requested:
				opening = ResourceLoader.load_threaded_get(opening_path) as PackedScene
				opening_requested = false
			if scene != null and GameState.change_state(GameState.AppState.RUN, scene, false, opening):
				return
		await ScreenManager.hide_arena_loading()
	# A request is never left behind.
	if opening_requested:
		ResourceLoader.load_threaded_get(opening_path)
	RunLoader.hand_over(null)
	GameState.change_state(GameState.AppState.MAIN_MENU)
	ScreenManager.show_notice(&"loading.failed.title", &"loading.failed.body")
