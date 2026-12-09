extends Control
## Reads the save, warms the run's shaders and recovers an interrupted run before MainMenu.

func _ready() -> void:
	GameState.warm_run_scene()
	ScreenManager.start_preload()
	await get_tree().process_frame
	# Behind the boot screen: the run's shaders compile here instead of on the first run.
	ScreenManager.show_loading(true)
	await ScreenManager.warm_at_boot()
	ScreenManager.hide_loading()
	# Right before the screen change: the recovery notice then waits for the fade instead of being closed by it.
	SaveManager.recover_interrupted_run()
	GameState.change_state(GameState.AppState.MAIN_MENU)
