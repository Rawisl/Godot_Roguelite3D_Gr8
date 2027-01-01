extends Control
## Reads the save, warms the run's shaders and recovers an interrupted run before MainMenu.
## The bar runs through four status lines, each with its own time and share of the bar, standing
## still between them. On the Web build the page has shown the first two and part of the shading
## line already, so Boot carries on from the page's bar on the shading line. MainMenu comes once
## the runner finishes its last encounter and fades out. A new player sees the
## intro film in between and wakes up in the menu.

## Value the bar starts at where there is no web page bar to carry on from (desktop builds), so
## the bar runs the whole way there.
@export_range(0.0, 100.0) var start_percent: float = 0.0
## Most frame time one frame may add to the bar. The warm-up blocks the Web page for long frames,
## and counting them whole made the bar jump to full in one step.
@export var max_frame_seconds: float = 1.0 / 30.0
## Seconds the bar runs under each status line of STEPS, in the same order. Each line also gets
## this share of the bar, so a longer line moves it further. The web page uses the same marks
## (LOADING_MARK, COMPILE_MARK, SHADING_MARK in export_templates/game_web.html).
@export var step_seconds: Array[float] = [3.0, 2.0, 4.0, 1.0]
## Seconds the bar stands still before the next status line goes up.
@export var step_pause_seconds: float = 1.0

## Status lines in order. On the Web build Boot starts at WEB_FIRST_STEP.
const STEPS: Array[StringName] = [&"boot.status.loading", &"boot.status.compiling",
		&"boot.status.shading", &"boot.status.post_processing"]
const SHADING_STEP := 2
const INTRO_FILM := "res://levels/intro_film/intro_film.tscn"
const WEB_FIRST_STEP := SHADING_STEP

## The bar moves towards _fill_target at _fill_speed (units per second of capped frame time).
var _fill_speed := 0.0
var _fill_target := 0.0
var _steps_done := 0

@onready var _bar: ProgressBar = %ProgressBar
## The line under the bar; on the Web build it takes over from the page's line in the same place.
@onready var _status: Label = %StatusLabel


func _ready() -> void:
	_bar.value = _start_value()
	_fill_target = _bar.value
	if OS.has_feature("web"):
		await _warm_up_web()
	else:
		await _warm_up_desktop()
	while _bar.value < _bar.max_value:
		await get_tree().process_frame
	# From here on nothing heavy is read: the runner's last steps and the menu stay smooth.
	ScreenManager.booting = false
	var show_film := RunLoader.wants_intro_film()
	var rendered := DisplayServer.get_name() != "headless"
	if rendered:
		# Match the film's opening cover or carry black into the menu's first frame.
		await $Runner.finish_loading($Runner.SPLASH if show_film else Color.BLACK)
	if show_film:
		await _play_intro_film()
	# Right before the screen change: the recovery notice then waits for the change instead of being closed by it.
	SaveManager.recover_interrupted_run()
	if show_film or not rendered:
		ScreenManager.cut_next_change()
	GameState.change_state(GameState.AppState.MAIN_MENU, null, rendered and not show_film)


## The film leaves the screen black, and IntroFilmWaking keeps it so until the menu is there.
func _play_intro_film() -> void:
	# A notice already on screen is read first; later ones wait until the player has woken up.
	while ScreenManager.has_dialog():
		await get_tree().process_frame
	ScreenManager.dialogs_held = true
	var film := (load(INTRO_FILM) as PackedScene).instantiate() as IntroFilm
	add_child(film)
	# This screen would be drawn over the film.
	hide()
	film.play()
	await film.finished
	get_tree().root.add_child(IntroFilmWaking.create(film.skipped))


## The page showed loading and compiling and stopped on the shading line; Boot goes on from there.
func _warm_up_web() -> void:
	$Runner.begin_arrival()
	_steps_done = WEB_FIRST_STEP
	_begin_step()
	ScreenManager.start_preload()
	GameState.warm_run_scene()
	await get_tree().process_frame
	# Behind the boot screen: the run's shaders compile here instead of on the first run, a batch
	# at a time.
	await _follow_warm_up(ScreenManager.warm_at_boot)
	await _end_step()
	_begin_step()
	if ScreenManager.level_packs.is_split():
		await _follow_warm_up(ScreenManager.warm_skills_at_boot)
	await _end_step()


## The line's share of the bar follows the batches of a warm-up instead of a set time.
func _follow_warm_up(warm_up: Callable) -> void:
	var from := _bar.value
	var to := _mark(_steps_done)
	_fill_to(from, 0.0)
	var follow := func(ratio: float) -> void:
		var target := lerpf(from, to, ratio)
		_bar.value = target
		_fill_to(target, 0.0)
	ScreenManager.boot_warm_progress.connect(follow)
	await warm_up.call()
	ScreenManager.boot_warm_progress.disconnect(follow)
	_fill_to(to, 0.0)
	_bar.value = to


## Draw the still logo before loading. Let the first shader batch release the fox;
## the remaining work runs alongside the animation and the four progress steps.
func _warm_up_desktop() -> void:
	_steps_done = 0
	_begin_step()
	await WarmupView.frame_drawn(get_tree())
	await get_tree().process_frame
	# First the queue: the run scene is asked for once the files it is made of were read.
	ScreenManager.start_preload()
	GameState.warm_run_scene()
	var release := func(_ratio: float) -> void: $Runner.begin_arrival()
	ScreenManager.boot_warm_progress.connect(release, CONNECT_ONE_SHOT)
	var warmed := [false]
	var warm := func() -> void:
		await ScreenManager.warm_at_boot()
		if ScreenManager.boot_warm_progress.is_connected(release):
			ScreenManager.boot_warm_progress.disconnect(release)
			$Runner.begin_arrival()
		warmed[0] = true
	warm.call()
	await _end_step()
	_begin_step()
	await _end_step()
	_begin_step()
	while not warmed[0]:
		await get_tree().process_frame
	await _end_step()
	_begin_step()
	# Finish desktop preloading here, so starting a run immediately cannot
	# turn the remaining background work into a synchronous load.
	var loader := ScreenManager.run_preload
	if loader != null and loader.threaded and _is_reading():
		var from := _bar.value
		var initial := loader.progress()
		var target := _fill_target
		while _is_reading():
			_fill_target = lerpf(from, target, (loader.progress() - initial) / maxf(1.0 - initial, 0.001))
			await get_tree().process_frame
		_fill_target = target
	await _end_step()


## Whether the files of the runs, or the scene of the next one, are still on their way: read later, they would hold the
## menu and the fox's way to the door.
func _is_reading() -> bool:
	return ScreenManager.is_reading_files() or GameState.run_load_status() == ResourceLoader.THREAD_LOAD_IN_PROGRESS


## Puts up the next status line and runs the bar to the line's mark over its seconds, or over the
## part of them left when the bar is already into the line's share (the web page's hand-off).
func _begin_step() -> void:
	var i := _steps_done
	_status.text = tr(STEPS[i])
	var seconds := _step_seconds(i)
	var from := _mark(i - 1)
	var to := _mark(i)
	var left := clampf((to - _bar.value) / maxf(to - from, 0.001), 0.0, 1.0)
	_fill_to(to, seconds * left)


func _step_seconds(i: int) -> float:
	return step_seconds[i] if i < step_seconds.size() else 0.0


## Bar value at the end of step i (start_percent before the first): each step's share follows its
## seconds, and the last one ends full.
func _mark(i: int) -> float:
	if i < 0:
		return start_percent
	if i >= STEPS.size() - 1:
		return _bar.max_value
	var total := 0.0
	var upto := 0.0
	for j in STEPS.size():
		total += _step_seconds(j)
		if j <= i:
			upto += _step_seconds(j)
	return start_percent + (_bar.max_value - start_percent) * upto / maxf(total, 0.001)


## Waits for the bar to finish the line's share, then stands still step_pause_seconds unless it
## was the last line.
func _end_step() -> void:
	while _bar.value < _fill_target:
		await get_tree().process_frame
	_steps_done += 1
	if _steps_done >= STEPS.size():
		return
	var waited := 0.0
	while waited < step_pause_seconds:
		await get_tree().process_frame
		waited += minf(get_process_delta_time(), max_frame_seconds)


func _fill_to(target: float, seconds: float) -> void:
	_fill_target = minf(target, _bar.max_value)
	_fill_speed = (_fill_target - _bar.value) / maxf(seconds, 0.001)


func _process(delta: float) -> void:
	_bar.value = minf(_bar.value + _fill_speed * minf(delta, max_frame_seconds), _fill_target)


## Where the web page's bar stopped, so the two read as one bar; start_percent elsewhere.
func _start_value() -> float:
	if not OS.has_feature("web"):
		return start_percent
	var stopped: Variant = JavaScriptBridge.eval("window.gr8BootProgress || 0", true)
	if typeof(stopped) not in [TYPE_INT, TYPE_FLOAT] or stopped <= 0.0:
		return start_percent
	return clampf(stopped, 0.0, _bar.max_value)
