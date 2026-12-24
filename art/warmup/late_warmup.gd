class_name LateWarmup
extends Node
## Draws the warm-up list's deferred files (what only shows from wave 6 on) during the run instead
## of at boot, so the first load compiles fewer shaders. Each boss intro draws, while its splash
## holds still and the battle is frozen, what the waves before the next boss intro first send
## (ShaderWarmupList.intro_waves); nothing is drawn while the game is in view. A run opened past
## some of those intros (a recovered run) draws what they would have, behind the opening fade.
## Each part is drawn in a small hidden SubViewport that shares the run's world, far below the
## arena, so the run's sun, fog and shadow setup pick the same shader versions and nothing shows.
## A map with a RunWarmup of its own draws its opening files behind the card each launch first opens it, and the files of
## a boss one boss ahead: the first boss behind that card, each next one while the intro before it holds still. Where the
## engine can compile for a hidden view while the game goes on (the patched Web template), the next boss is drawn during
## the waves instead and no wait grows for it.

## A part was drawn; for tests.
signal part_drawn(part: ShaderWarmupList)
## A hidden view was added; for tests.
signal view_opened

const BOSS_SPLASH := preload("res://ui/screens/bulwark_intro/intro.gd")

## Where the hidden camera looks from, out of sight of the run's camera.
const HIDDEN_AT := Vector3(0, -3000, 0)
## Items the first batches of a part hold, so the spinner turns while a long part draws. See ShaderWarmup.grows.
const ITEMS_PER_FRAME := 2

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
## Files of a RunWarmup already drawn this launch: path -> true.
var _done_paths := {}
## What the map of the open run draws as it opens and for each boss, read from the folders once: reading them takes
## longer than a frame has.
var _sorted_run: RunWarmup
var _opening: ShaderWarmupList
var _boss_lists: Dictionary[StringName, ShaderWarmupList] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.boss_intro_started.connect(_on_boss_intro_started)


## Called once the run scene has opened behind the fade: a run already past some boss intros
## draws what those intros would have now.
func on_run_opened() -> void:
	# A map with files of its own shows none of these.
	if list == null or _run_warmup() != null:
		return
	var cleared := _waves_cleared()
	for wave in list.intro_wave_list():
		if wave <= cleared:
			await _draw_wave(wave)


func _on_boss_intro_started(boss_id: StringName, wave_index: int) -> void:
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
	if _run_warmup() != null:
		await _draw_bosses_at_intro(boss_id, wave_index)
	else:
		# An intro that was skipped (a wave sent past it) is caught up here too.
		for wave in list.intro_wave_list():
			if wave <= wave_index:
				await _draw_wave(wave)
	TimeManager.release_pause(TimeManager.REASON_WARMUP)
	_draw_ahead(_boss_after(wave_index))


## Draws the parts of the intro of boss wave `wave`, once a run.
func _draw_wave(wave: int) -> void:
	if wave in _done_waves:
		return
	_done_waves.append(wave)
	for part in list.deferred_parts(wave):
		if not await _draw(part):
			_done_waves.erase(wave)
			return


## Called every time a run scene has opened, still behind its card: what the map of its mode shows from the first wave
## on, and the first boss.
func on_map_opened() -> void:
	var run := _run_warmup()
	if run == null:
		return
	_sort_files(run)
	await _draw_new(_opening)
	var first := _boss_after(maxi(_waves_cleared(), 0))
	if _compiles_ahead():
		_draw_ahead(first)
	else:
		await _draw_boss(first)


## The boss of this intro, when nothing drew it ahead, and the next one unless that can be drawn during the waves.
func _draw_bosses_at_intro(boss_id: StringName, wave: int) -> void:
	_sort_files(_run_warmup())
	var due: Array[StringName] = [boss_id]
	if not _compiles_ahead():
		due.append(_boss_after(wave))
	due = due.filter(_is_boss_left)
	if due.is_empty():
		return
	ScreenManager.show_loading()
	for id in due:
		await _draw_boss(id)
	# A run left meanwhile has the spinner of its own screen change up.
	if not ScreenManager.is_fading():
		ScreenManager.hide_loading()


func _is_boss_left(id: StringName) -> bool:
	return _boss_lists.has(id) and not _is_empty(_undrawn(_boss_lists[id]))


func _draw_boss(id: StringName) -> void:
	if _boss_lists.has(id):
		await _draw_new(_boss_lists[id])


## The shaders of a boss in small parts while the game goes on. Its scenes stay for the intro: building one takes longer
## than a frame has.
func _draw_ahead(id: StringName) -> void:
	if not _compiles_ahead() or _run_warmup() == null or not _boss_lists.has(id):
		return
	for part in _undrawn(_boss_lists[id]).shader_parts():
		if not await _draw(part, false):
			return
		_mark_drawn(part)


func _draw_new(wanted: ShaderWarmupList) -> void:
	var part := _undrawn(wanted)
	if _is_empty(part):
		return
	if await _draw(part):
		_mark_drawn(part)


func _sort_files(run: RunWarmup) -> void:
	if _sorted_run == run:
		return
	_sorted_run = run
	var held := list.files_of(run)
	_opening = held.picked(run.opens_with)
	_boss_lists.clear()
	for id in run.bosses:
		_boss_lists[id] = held.picked(run.boss_shows.bind(id))


func _undrawn(part: ShaderWarmupList) -> ShaderWarmupList:
	return part.picked(func(path: String) -> bool: return not _done_paths.has(path))


static func _is_empty(part: ShaderWarmupList) -> bool:
	return part.scenes.is_empty() and part.shader_files.is_empty()


func _mark_drawn(part: ShaderWarmupList) -> void:
	for path in part.scenes + part.shader_files:
		_done_paths[path] = true


## The warm-up of the map of the open run, null when its mode has none.
func _run_warmup() -> RunWarmup:
	if list == null:
		return null
	return list.run_warmup_of(GameModeData.of_run(get_tree()).id)


## The boss that comes after wave: the hidden one behind the victory wave, else that of the next boss wave.
func _boss_after(wave: int) -> StringName:
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if waves == null:
		return &""
	if wave == GameConfig.victory_wave and waves.hidden_boss_id != &"":
		return waves.hidden_boss_id
	var next := wave + 1
	while not waves.is_boss_wave(next):
		next += 1
	return waves.get_boss_id(next)


## Whether shaders of a hidden view can compile while the game is in use.
func _compiles_ahead() -> bool:
	return WarmupView.compiles_hidden_views()


## Draws one part in the hidden view; false when the run scene went away first or the part drew nothing for part_timeout.
## With covered false the player is in the fight meanwhile (_compiles_ahead).
func _draw(part: ShaderWarmupList, covered := true) -> bool:
	var host := view_parent
	if host == null:
		host = get_tree().current_scene
		if host == null or not RunLoader.is_run_scene(host.scene_file_path):
			return false
	var view := WarmupView.make("LateWarmupView", get_viewport(), false)
	var camera := Camera3D.new()
	view.add_child(camera)
	host.add_child(view)
	if not covered:
		view.size = WarmupView.HIDDEN_SIZE
	view_opened.emit()
	camera.global_position = HIDDEN_AT
	camera.make_current()
	var warmup := _make_warmup(part, covered)
	var finished := [false]
	warmup.connect(&"finished", func() -> void: finished[0] = true)
	# Real time: it runs through the pause and ignores the arena speed.
	var deadline := get_tree().create_timer(part_timeout, true, false, true)
	# A long part is only stuck once its batches stop coming.
	if warmup.has_signal(&"progress"):
		warmup.connect(&"progress", func(_done: int, _total: int) -> void: deadline.time_left = part_timeout)
	view.add_child(warmup)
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
func _make_warmup(part: ShaderWarmupList, covered := true) -> Node:
	var warmup := ShaderWarmup.new()
	warmup.list = part
	warmup.items_per_frame = ITEMS_PER_FRAME if covered else 1
	warmup.grows = covered
	warmup.covered = covered
	warmup.hidden_view = not covered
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
