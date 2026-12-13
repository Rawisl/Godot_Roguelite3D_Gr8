extends ColorRect
## Restart releases the previous scene first, then uses the same illustrated card as Play.
func _ready() -> void:
	RunLoader.hand_over(RunLoader.build_player_config())
	var path := RunLoader.scene_path()
	var requested := ResourceLoader.load_threaded_request(path, "PackedScene") == OK
	# ScreenManager clears its card at the end of the incoming transition.
	while ScreenManager.is_fading():
		await get_tree().process_frame
	if requested:
		await ScreenManager.wait_for_arena_load(ResourceLoader.load_threaded_get_status.bind(path))
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
			var scene := ResourceLoader.load_threaded_get(path) as PackedScene
			if scene != null and GameState.change_state(GameState.AppState.RUN, scene):
				return
		await ScreenManager.hide_arena_loading()
	RunLoader.hand_over(null)
	GameState.change_state(GameState.AppState.MAIN_MENU)
	ScreenManager.show_notice(&"loading.failed.title", &"loading.failed.body")
