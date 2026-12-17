class_name LateWarmup
extends Node
## Draws the warm-up list's deferred files (what only shows from wave 6 on) during the run instead
## of at boot, so the first load compiles fewer shaders. Each boss intro draws, while its splash
## holds still and the battle is frozen, what the waves before the next boss intro first send
## (ShaderWarmupList.intro_waves); nothing is drawn while the game is in view. A run opened past
## some of those intros (a recovered run) draws what they would have, behind the opening fade.
## Each part is drawn in a small hidden SubViewport that shares the run's world, far below the
## arena, so the run's sun, fog and shadow setup pick the same shader versions and nothing shows.

## A part was drawn; for tests.
signal part_drawn(part: ShaderWarmupList)
## A hidden view was added; for tests.
signal view_opened

const BOSS_SPLASH := preload("res://ui/screens/bulwark_intro/intro.gd")

## Where the hidden camera looks from, out of sight of the run's camera.
const HIDDEN_AT := Vector3(0, -3000, 0)

var list: ShaderWarmupList
## Where the hidden views go; null puts them in the open run scene and draws only there.
var view_parent: Node
## Waves cleared to act on instead of the wave manager's, 0 or more; for tests.
var waves_cleared_override := -1
## Real seconds one part may take before it is given up, so a warm-up that stops half way
## (a script error, a file that fails to load) never holds the boss intro for good.
var part_timeout := 5.0

## Boss waves whose intro parts were drawn or are being drawn.
var _done_waves: Array[int] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.boss_intro_started.connect(_on_boss_intro_started)


## Called once the run scene has opened behind the fade: a run already past some boss intros
## draws what those intros would have now.
func on_run_opened() -> void:
	if list == null:
		return
	var cleared := _waves_cleared()
	for wave in list.intro_wave_list():
		if wave <= cleared:
			await _draw_wave(wave)


func _on_boss_intro_started(_boss_id: StringName, wave_index: int) -> void:
	if list == null:
		return
	# After the splash has slid in and flashed: the art then holds still, and the intro's own tween
	# only waits through this frame, so a long one lengthens the hold instead of making a jump.
	var duration := maxf(GameConfig.boss_intro_duration, 0.01)
	await get_tree().create_timer(BOSS_SPLASH.hold_starts(duration) + 0.05, true, false, true).timeout
	if _waves_cleared() < 0:
		return
	# An intro already over leaves the fight in view: its waves wait for the next intro, or for
	# on_run_opened in a recovered run.
	if not TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO):
		return
	# The intro clock and its splash hold while the parts draw, so the fight never resumes over them.
	TimeManager.request_pause(TimeManager.REASON_WARMUP)
	# An intro that was skipped (a wave sent past it) is caught up here too.
	for wave in list.intro_wave_list():
		if wave <= wave_index:
			await _draw_wave(wave)
	TimeManager.release_pause(TimeManager.REASON_WARMUP)


## Draws the parts of the intro of boss wave `wave`, once a run.
func _draw_wave(wave: int) -> void:
	if wave in _done_waves:
		return
	_done_waves.append(wave)
	for part in list.deferred_parts(wave):
		if not await _draw(part):
			_done_waves.erase(wave)
			return


## Draws one part in the hidden view; false when the run scene went away first or the part ran
## past part_timeout.
func _draw(part: ShaderWarmupList) -> bool:
	var host := view_parent
	if host == null:
		host = get_tree().current_scene
		if host == null or not RunLoader.is_run_scene(host.scene_file_path):
			return false
	var view := WarmupView.make("LateWarmupView", get_viewport(), false)
	var camera := Camera3D.new()
	view.add_child(camera)
	host.add_child(view)
	view_opened.emit()
	camera.global_position = HIDDEN_AT
	camera.make_current()
	var warmup := _make_warmup(part)
	var finished := [false]
	warmup.connect(&"finished", func() -> void: finished[0] = true)
	view.add_child(warmup)
	# Real time: it runs through the pause and ignores the arena speed.
	var deadline := get_tree().create_timer(part_timeout, true, false, true)
	# The run can close while the part draws, freeing the view and the warm-up with it.
	while not finished[0] and is_instance_valid(view):
		if deadline.time_left <= 0.0:
			push_warning("LateWarmup: gave up on a part after %.1f s: %s" % [part_timeout, _part_name(part)])
			break
		await get_tree().process_frame
	if is_instance_valid(view):
		view.queue_free()
	if finished[0]:
		part_drawn.emit(part)
	return finished[0]


## The node that draws a part and sends `finished` once done; tests swap in one that never ends.
func _make_warmup(part: ShaderWarmupList) -> Node:
	var warmup := ShaderWarmup.new()
	warmup.list = part
	return warmup


func _part_name(part: ShaderWarmupList) -> String:
	var paths := PackedStringArray(part.shader_files)
	paths.append_array(part.scenes)
	paths.append_array(part.code_built_scripts)
	return ", ".join(paths) if not paths.is_empty() else "(empty part)"


## Waves cleared in the open run; -1 with no wave manager.
func _waves_cleared() -> int:
	if waves_cleared_override >= 0:
		return waves_cleared_override
	var wm := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	return wm.waves_cleared if wm != null else -1
