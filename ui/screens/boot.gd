extends Control
## Reads the save, warms the run's shaders and recovers an interrupted run before MainMenu.
## The bar starts at start_percent, where the web page's download bar stops, and fills the rest
## over fill_seconds;
## MainMenu comes once it is full and the warm-up is done, through a cut instead of a fade.

## Value the bar starts at: the web page's download bar fills up to it (DOWNLOAD_SHARE in
## export_templates/game_web.html), so keep both the same.
@export_range(0.0, 100.0) var start_percent: float = 70.0
## Seconds the bar then takes to go from start_percent to full. Boot stays at least this long.
@export var fill_seconds: float = 4.0

@onready var _bar: ProgressBar = %ProgressBar
@onready var _logo: TextureRect = %TextureRect


func _ready() -> void:
	_place_logo()
	get_viewport().size_changed.connect(_place_logo)
	_bar.value = start_percent
	var fill := create_tween().set_ignore_time_scale(true)
	fill.tween_property(_bar, "value", _bar.max_value, fill_seconds)
	GameState.warm_run_scene()
	ScreenManager.start_preload()
	await get_tree().process_frame
	# Behind the boot screen: the run's shaders compile here instead of on the first run.
	await ScreenManager.warm_at_boot()
	if fill.is_running():
		await fill.finished
	# Right before the screen change: the recovery notice then waits for the change instead of being closed by it.
	SaveManager.recover_interrupted_run()
	ScreenManager.cut_next_change()
	GameState.change_state(GameState.AppState.MAIN_MENU)


## Puts the logo where the engine's default splash draws it: at the image's own pixel size in the
## window, shrunk to fit only when the window is smaller, and centred. The stretch scale is undone,
## so the logo does not seem to grow or move when the splash gives way to this screen.
func _place_logo() -> void:
	var window := Vector2(get_window().size)
	var view := get_viewport_rect().size
	if _logo.texture == null or window.x <= 0.0 or window.y <= 0.0:
		return
	var image := _logo.texture.get_size()
	var fit := minf(1.0, minf(window.x / image.x, window.y / image.y))
	var pixels_per_unit := window.y / view.y
	_logo.size = image * fit / pixels_per_unit
	_logo.position = (view - _logo.size) * 0.5
