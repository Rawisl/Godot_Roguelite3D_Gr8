extends Control
## Reads the save, warms the run's shaders and recovers an interrupted run before MainMenu.
## The bar starts where the web page's loading bar stopped (start_percent outside the Web build)
## and fills the rest over fill_seconds;
## MainMenu comes once it is full and the warm-up is done, through a cut instead of a fade.

## Value the bar starts at where there is no web page bar to carry on from. Matches the share the
## page's download fills (DOWNLOAD_SHARE in export_templates/game_web.html).
@export_range(0.0, 100.0) var start_percent: float = 60.0
## Seconds the bar then takes to go from its start to full. Boot stays at least this long.
@export var fill_seconds: float = 4.0
## Most frame time one frame may add to the bar. The warm-up blocks the Web page for long frames,
## and counting them whole made the bar jump to full in one step.
@export var max_frame_seconds: float = 1.0 / 30.0

var _fill_speed := 0.0

@onready var _bar: ProgressBar = %ProgressBar
@onready var _logo: TextureRect = %TextureRect
## The line under the bar; on the Web build it takes over from the page's line in the same place.
@onready var _status: Label = %StatusLabel


func _ready() -> void:
	_place_logo()
	get_viewport().size_changed.connect(_place_logo)
	_bar.value = _start_value()
	_fill_speed = (_bar.max_value - _bar.value) / maxf(fill_seconds, 0.001)
	GameState.warm_run_scene()
	ScreenManager.start_preload()
	_status.text = tr(&"boot.status.shading")
	await get_tree().process_frame
	# Behind the boot screen: the run's shaders compile here instead of on the first run.
	await ScreenManager.warm_at_boot()
	_status.text = tr(&"boot.status.finishing")
	while _bar.value < _bar.max_value:
		await get_tree().process_frame
	# Right before the screen change: the recovery notice then waits for the change instead of being closed by it.
	SaveManager.recover_interrupted_run()
	ScreenManager.cut_next_change()
	GameState.change_state(GameState.AppState.MAIN_MENU)


func _process(delta: float) -> void:
	_bar.value = minf(_bar.value + _fill_speed * minf(delta, max_frame_seconds), _bar.max_value)


## Where the web page's bar stopped, so the two read as one bar; start_percent elsewhere.
func _start_value() -> float:
	if not OS.has_feature("web"):
		return start_percent
	var stopped: Variant = JavaScriptBridge.eval("window.gr8BootProgress || 0", true)
	if typeof(stopped) not in [TYPE_INT, TYPE_FLOAT] or stopped <= 0.0:
		return start_percent
	return clampf(stopped, 0.0, _bar.max_value)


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
