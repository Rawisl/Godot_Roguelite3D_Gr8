extends CanvasLayer
## Switches screens with a fade and owns the system dialog layer.
## Screens that support Back implement go_back(); Esc calls the same function
## Dialogs that support Esc implement cancel(); otherwise they are freed.
## A save problem found while loading at start, before this node listens, is shown once after the first screen change.

signal screen_changed(scene_path: String)
signal dialog_context_changed

const DIALOG_SCENE := preload("res://ui/screens/confirm_dialog.tscn")
const NOTICE_SCENE := preload("res://ui/screens/notice_dialog.tscn")
const ARENA_LOADING_MINIMUM_SECONDS := 5.0
const HAZARD_SHADERS := [
	"res://art/shaders/hazard_realm_transition.gdshader",
	"res://art/shaders/hazard_realm_rim.gdshader",
	"res://art/shaders/hazard_sky.gdshader",
	"res://art/shaders/hazard_mountains.gdshader",
	"res://art/shaders/hazard_cloud_ring.gdshader",
	"res://art/shaders/hazard_floating_rock.gdshader",
]

## Fade duration of each half (out, then in), in real time
@export var fade_duration: float = 0.25

var _is_fading: bool = false
## The next change_scene swaps straight to the new screen, without the fade. See cut_next_change().
var _cut_next_change := false
## The spinner is the page's HTML copy (Web build) instead of the LoadingSpinner node.
var use_html_spinner: bool = OS.has_feature("web")
var _loading_shown := false
## On wherever something is drawn: the Compatibility renderer, on the Web and on desktop, compiles
## each shader the first time it draws, so the first run draws every effect, enemy, tower, weapon,
## card and the weather once behind the covered screen, and those shaders compile there instead of
## mid-wave. See ShaderWarmup.
var warm_shaders_on_first_run: bool = DisplayServer.get_name() != "headless"
var shader_warmup_list: ShaderWarmupList = preload("res://art/warmup/web_shader_warmup.tres")
var _shaders_warmed := false
## Shadow row the boot warm-up drew with, or -1 when it did not run. See warm_at_boot().
var _boot_warmed_shadow := -1
## Loads every resource of the warm-up list's folders from boot on, so the run reads nothing
## from disk the first time it shows it. See RunPreload.
var preload_on_boot: bool = DisplayServer.get_name() != "headless"
var run_preload: RunPreload
var _hazard_shaders_warmed := false
## System notices waiting for the current dialog or fade to finish.
var _pending_notices: Array[Control] = []
## On from the start of the intro film until the player has woken up: no dialog opens, and notices
## wait for the end of it.
var dialogs_held := false:
	set(value):
		dialogs_held = value
		if not value:
			_open_next_notice.call_deferred()

@onready var _fade: ColorRect = %Fade
@onready var _dialog_holder: Control = %DialogHolder
@onready var _loading: LoadingSpinner = %LoadingSpinner
@onready var _arena_loading_card: ArenaLoadingCard = %ArenaLoadingCard

func _ready() -> void:
	if RunPreload.is_phone_web():
		# A phone draws at up to three device pixels a point: the 3D at half size keeps its
		# buffers to a quarter. The UI stays sharp.
		get_viewport().scaling_3d_scale = 0.5
	_dialog_holder.child_entered_tree.connect(func(_node: Node) -> void:
		dialog_context_changed.emit())
	# Deferred: the closing dialog is still a child while it exits the tree.
	_dialog_holder.child_exiting_tree.connect(func(_node: Node) -> void:
		dialog_context_changed.emit()
		_open_next_notice.call_deferred())
	EventBus.save_failed.connect(_on_save_failed)
	EventBus.run_recovered.connect(_on_run_recovered)
	_watch_startup_load_failure()

func _exit_tree() -> void:
	for notice in _pending_notices:
		notice.free()
	_pending_notices.clear()

func _input(event: InputEvent) -> void:
	# Lock all input while fading
	if _is_fading:
		get_viewport().set_input_as_handled()
		return

	if not event.is_action_pressed(&"ui_cancel"):
		return

	# Esc closes the top dialog first, one step per press.
	if has_dialog():
		close_top_dialog()
		get_viewport().set_input_as_handled()
		return

	# Outside Run, Esc does the same as the screen's Back button
	# The Run scene has no go_back(), so Esc falls through to handling.
	var screen := get_tree().current_scene
	if screen != null and screen.has_method(&"go_back"):
		screen.go_back()
		get_viewport().set_input_as_handled()

## Makes the next screen change a plain cut. Boot asks for it so the white fade does not flash
## between its loading bar and the main menu. Input stays locked until the new
## screen is in, and notices still wait for it like after a fade.
func cut_next_change() -> void:
	_cut_next_change = true

func change_scene(scene_path: String, prepared_scene: PackedScene = null, already_black: bool = false) -> void:
	if _is_fading:
		return
	_is_fading = true
	var cut := _cut_next_change
	_cut_next_change = false
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	# Carry the final frame of a cinematic across the deferred scene swap.
	if already_black:
		_fade.color = Color.BLACK
	else:
		_fade.color = Color.WHITE if prepared_scene else Color.TRANSPARENT
	_fade.visible = not cut

	if prepared_scene == null and not already_black and not cut:
		await _tween_fade(1.0)
	if prepared_scene != null and RunLoader.is_run_scene(scene_path):
		show_loading(true)
		# Paint the spinner before instantiating the arena can block the next frame.
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
	if RunLoader.is_run_scene(scene_path):
		finish_preload()
	close_all_dialogs()
	var err := get_tree().change_scene_to_packed(prepared_scene) if prepared_scene else get_tree().change_scene_to_file(scene_path)
	if err == OK:
		# The swap is deferred; wait until current_scene is the new screen.
		await get_tree().scene_changed
		screen_changed.emit(scene_path)
		await _warm_shaders(scene_path)
		await _warm_hazard(scene_path)
	else:
		push_error("ScreenManager: cannot load %s (error %d)" % [scene_path, err])
	if (prepared_scene != null or already_black) and err == OK and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	# The new screen has drawn (or failed to load): the wait the spinner stood for is over.
	hide_loading()
	if not cut:
		await _tween_fade(0.0)

	_fade.visible = false
	_arena_loading_card.hide()
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_fading = false
	_open_next_notice()

## Draws shader_warmup_list once per launch, the first time the run scene opens, while the fade
## still covers the screen.
func _warm_shaders(scene_path: String) -> void:
	if not warm_shaders_on_first_run or _shaders_warmed:
		return
	if not RunLoader.is_run_scene(scene_path):
		return
	_shaders_warmed = true
	var warmup := ShaderWarmup.new()
	# Boot drew the list already in the run's light; the run only adds what lives in its own tree.
	# A shadow row changed since boot asks for other shader versions, so the list is drawn again.
	var boot_matches := _boot_warmed_shadow == int(QualitySettings.current(&"shadow_quality"))
	warmup.list = ShaderWarmupList.new() if boot_matches else shader_warmup_list
	warmup.live_root = get_tree().current_scene
	get_tree().current_scene.add_child(warmup)
	await warmup.finished


func _warm_hazard(scene_path: String) -> void:
	if not RunLoader.is_run_scene(scene_path) or DisplayServer.get_name() == "headless":
		return
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig == null:
		return
	rig.warm_hazard_capture()
	if _shaders_warmed or _hazard_shaders_warmed:
		await RenderingServer.frame_post_draw
		return
	_hazard_shaders_warmed = true
	var list := ShaderWarmupList.new()
	list.shader_files = PackedStringArray(HAZARD_SHADERS)
	var warmup := ShaderWarmup.new()
	warmup.list = list
	get_tree().current_scene.add_child(warmup)
	await warmup.finished

## Draws shader_warmup_list under the boot screen, in the run's environment and sun (WarmupStage),
## so the first run only has its own tree left to warm. Boot waits for it.
func warm_at_boot() -> void:
	if not warm_shaders_on_first_run or _shaders_warmed or _boot_warmed_shadow >= 0:
		return
	var stage := WarmupStage.new()
	stage.list = shader_warmup_list
	get_tree().current_scene.add_child(stage)
	await stage.finished
	_boot_warmed_shadow = int(QualitySettings.current(&"shadow_quality"))

## Starts RunPreload once per launch; boot calls it.
func start_preload() -> void:
	if not preload_on_boot or run_preload != null:
		return
	run_preload = RunPreload.new()
	run_preload.list = shader_warmup_list
	add_child(run_preload)

## Loads what RunPreload has not reached yet, while the screen is covered before the run.
func finish_preload() -> void:
	if run_preload != null and not run_preload.is_done():
		run_preload.finish()

func is_fading() -> bool:
	return _is_fading

func wait_for_arena_load(status: Callable) -> void:
	_arena_loading_card.show_random_entry()
	_arena_loading_card.modulate.a = 0.0
	show_loading(true)
	var fade_in := create_tween().set_ignore_time_scale(true)
	fade_in.tween_property(_arena_loading_card, "modulate:a", 1.0, fade_duration)
	await fade_in.finished

	# Hold the card while resources load. Finish any extra display time before
	# swapping scenes so the arena countdown cannot run during that extra wait.
	var reveal_after := TimeManager.real_time + ARENA_LOADING_MINIMUM_SECONDS
	if await wait_for_load(status) != ResourceLoader.THREAD_LOAD_LOADED:
		return
	while TimeManager.real_time < reveal_after:
		await get_tree().process_frame

func hide_arena_loading() -> void:
	var fade_out := create_tween().set_ignore_time_scale(true)
	fade_out.tween_property(_arena_loading_card, "modulate:a", 0.0, fade_duration)
	await fade_out.finished
	_arena_loading_card.hide()
	hide_loading()

## On Web, the HTML spinner keeps turning while the page's main thread is busy.
func show_loading(immediate := false) -> void:
	if _loading_shown and (not immediate or use_html_spinner):
		return
	_loading_shown = true
	if use_html_spinner:
		JavaScriptBridge.eval("window.gr8ShowLoading && window.gr8ShowLoading()")
	else:
		_loading.start(immediate)

func hide_loading() -> void:
	_loading_shown = false
	_loading.stop()
	if use_html_spinner:
		JavaScriptBridge.eval("window.gr8HideLoading && window.gr8HideLoading()")

func is_loading_shown() -> bool:
	return _loading_shown

## Shows the spinner early (the menu calls it when the fox looks back at the door) if there will be
## a wait: the run scene is still loading, or this is the Web build, where building it blocks.
func show_loading_if(status: Callable) -> void:
	if use_html_spinner or status.call() == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		show_loading()

## Waits until status (returns a ResourceLoader.ThreadLoadStatus) is no longer in progress and
## returns its last value. The spinner shows only when the first check is still loading, and always
## on the Web build, where building the loaded scene still blocks the page for a while. On success
## it stays on until change_scene has drawn the new scene; any other result hides it here.
func wait_for_load(status: Callable) -> ResourceLoader.ThreadLoadStatus:
	var result: ResourceLoader.ThreadLoadStatus = status.call()
	if result != ResourceLoader.THREAD_LOAD_IN_PROGRESS and not use_html_spinner:
		return result
	show_loading()
	# One frame first, so the Web page paints its spinner before the load blocks the main thread.
	await get_tree().process_frame
	while result == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		result = status.call()
	if result != ResourceLoader.THREAD_LOAD_LOADED:
		hide_loading()
	return result

func open_dialog(dialog: Control) -> bool:
	if has_dialog() or dialogs_held:
		dialog.queue_free()
		return false
	_dialog_holder.add_child(dialog)
	return true

## Unlike open_dialog, a notice is never dropped: it waits until no dialog is open
## and no fade is running, so one sent right before a screen change still shows.
func show_notice(title_key: StringName, body_key: StringName, params: Dictionary = {}) -> void:
	var dialog := DIALOG_SCENE.instantiate()
	dialog.setup_notice(title_key, body_key, params)
	_queue_notice(dialog)

## A NoticeDialog built by the caller (tone, short lines, value rows), queued like show_notice.
func show_notice_dialog(dialog: NoticeDialog) -> void:
	_queue_notice(dialog)

## A save problem: the lines say what happened, the note what the action does. Without an
## action it is a plain notice.
func _show_save_notice(tone: StringName, prefix: String, action_key: StringName = &"", action: Callable = Callable()) -> void:
	var dialog := NOTICE_SCENE.instantiate() as NoticeDialog
	dialog.setup(tone, StringName(prefix + ".title"), [tr(StringName(prefix + ".line1")), tr(StringName(prefix + ".line2"))],
		[], tr(StringName(prefix + ".note")))
	if action.is_valid():
		dialog.set_buttons(action_key, &"dialog.close")
		dialog.confirmed.connect(func() -> void: action.call())
	else:
		dialog.set_buttons(&"dialog.ok")
	_queue_notice(dialog)

func _queue_notice(dialog: Control) -> void:
	_pending_notices.append(dialog)
	_open_next_notice.call_deferred()

func has_dialog() -> bool:
	return _dialog_holder.get_child_count() > 0

## A sell or repair dialog is open, so starting the wave must wait.
func has_transaction_dialog() -> bool:
	for dialog in _dialog_holder.get_children():
		if dialog.has_method(&"is_transaction") and dialog.is_transaction():
			return true
	return false

func close_top_dialog() -> void:
	if not has_dialog():
		return
	var dialog := _dialog_holder.get_child(-1)
	if dialog.has_method(&"cancel"):
		dialog.cancel()
	else:
		dialog.queue_free()

func close_all_dialogs() -> void:
	for dialog in _dialog_holder.get_children():
		dialog.queue_free()

func _open_next_notice() -> void:
	if _is_fading or dialogs_held or has_dialog() or _pending_notices.is_empty():
		return
	_dialog_holder.add_child(_pending_notices.pop_front())

func _on_save_failed(reason: StringName) -> void:
	push_warning("ScreenManager: save failed (%s)" % reason)
	match reason:
		SaveManager.REASON_CORRUPT:
			_show_save_notice(NoticeDialog.DANGER, "dialog.save_corrupt", &"dialog.save_corrupt.new", SaveManager.start_new_save)
		SaveManager.REASON_WRITE_ERROR:
			_show_save_notice(NoticeDialog.WARNING, "dialog.save_failed", &"dialog.save_failed.retry", SaveManager.save)
		SaveManager.REASON_VERSION_TOO_NEW:
			_show_save_notice(NoticeDialog.WARNING, "dialog.save_too_new")
		_:
			_show_save_notice(NoticeDialog.WARNING, "dialog.save_blocked")

## SaveManager loads before this node listens, so a failure from that first load is missed.
## Wait for the first screen change: the fade has closed all dialogs by then and the notice
## opens on the new screen.
func _watch_startup_load_failure() -> void:
	if SaveManager.load_failure == &"":
		return
	if screen_changed.is_connected(_show_startup_load_failure):
		return
	screen_changed.connect(_show_startup_load_failure, CONNECT_ONE_SHOT)

func _show_startup_load_failure(_scene_path: String) -> void:
	if SaveManager.load_failure == &"":
		return
	_on_save_failed(SaveManager.load_failure)

func _on_run_recovered(prestige_gain: int) -> void:
	show_notice(&"dialog.run_recovered.title", &"dialog.run_recovered.body", {"value": prestige_gain})

func _tween_fade(target_alpha: float) -> void:
	# Real time: ignores Engine.time_scale (x2/x3) and keeps running while paused.
	var tween := create_tween()
	tween.set_ignore_time_scale(true)
	tween.tween_property(_fade, "color:a", target_alpha, fade_duration)
	if _arena_loading_card.visible and target_alpha == 0.0:
		tween.parallel().tween_property(_arena_loading_card, "modulate:a", 0.0, fade_duration)
	await tween.finished
