class_name LateWarmup
extends Node
## Draws the warm-up list's deferred files (what only shows from wave 6 on) behind the card of the first
## run that needs them instead of at boot, so the boot compiles fewer shaders. They used to wait for the
## boss intros, but there the picture froze for up to a second just as the boss landed: a boss intro of
## such a map does nothing here, not even look for files, as reading the folders alone takes half a second.
## Each part is drawn in a small hidden SubViewport that shares the run's world, far below the
## arena, so the run's sun, fog and shadow setup pick the same shader versions and nothing shows.
## A map with a RunWarmup of its own draws its opening files behind the card each launch first opens it, and those of the
## bosses this run sends with them (off the web of every boss: the shaders are kept on disk there), so no intro is held.
## Where the engine can compile for a hidden view while the game goes on, the effects of those bosses are left to the
## waves and only their scenes go behind the card: building one takes longer than a frame has, and an intro that was held
## for it stood still for one to two seconds on a phone. Only a boss that came unforeseen is drawn in its intro.
## Where the engine can compile ahead, the shaders of what shows late in a run (WarmupOrder) are drawn during the fight too,
## the soonest first, and no loading screen waits for them. A skill the player has just taken goes before all that: it may
## be cast in a moment.

## A part was drawn; for tests.
signal part_drawn(part: ShaderWarmupList)
## A hidden view was added; for tests.
signal view_opened

## Real seconds into a boss intro that the boss has landed (LAND in boss_entrance.gd): the picture holds still there.
const LANDED_AT := 0.8

## Where the hidden camera looks from, out of sight of the run's camera.
const HIDDEN_AT := Vector3(0, -3000, 0)
## Items the first batches of a part hold, so the spinner turns while a long part draws. See ShaderWarmup.grows.
const ITEMS_PER_FRAME := 2
## Seconds between two parts drawn during the fight, so their work never falls in frames that follow each other.
const LATER_GAP := 0.3
## Files of a boss read in a frame behind the card (RunWarmup.reads).
const READS_PER_FRAME := 6

var list: ShaderWarmupList
## Where the hidden views go; null puts them in the open run scene and draws only there.
var view_parent: Node
## Waves cleared to act on instead of the wave manager's, 0 or more; for tests.
var waves_cleared_override := -1
## Real seconds one part may take before it is given up, so a warm-up that stops half way
## (a script error, a file that fails to load) never holds the boss intro for good.
var part_timeout := 5.0

## The deferred files were drawn or are being drawn, those left to the fight aside.
var _deferred_done := false
## Deferred shader files the fight draws.
var _deferred_later := ShaderWarmupList.new()
## Counts the runs opened, so the queue of one that was left ends.
var _run_number := 0
## Files of a RunWarmup already drawn this launch: path -> true.
var _done_paths := {}
## What the map of the open run draws as it opens and for each boss, read from the folders once: reading them takes
## longer than a frame has.
var _sorted_run: RunWarmup
var _opening: ShaderWarmupList
var _boss_lists: Dictionary[StringName, ShaderWarmupList] = {}
## What the bosses of the open run read as they come, held until the next run opens.
var _read: Array[Resource] = []
## Skills just taken whose shaders are still to be drawn, and whether that is going on.
var _taken: Array[StringName] = []
var _draws_taken := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.boss_intro_started.connect(_on_boss_intro_started)
	EventBus.reward_picked.connect(func(id: StringName, _kind: StringName, _level: int) -> void: _on_skill_taken(id))
	EventBus.skill_granted.connect(func(id: StringName, _kind: StringName, _level: int, _slot: int) -> void: _on_skill_taken(id))


## The shaders of a skill that no loading screen drew, a top tier one or one from outside the pool, would hold the page for
## up to a second at its first cast.
func _on_skill_taken(id: StringName) -> void:
	if list == null or not list.skill_files.has(id) or id in _taken or ScreenManager.is_skill_warmed(id) or not _compiles_ahead():
		return
	_taken.append(id)
	if _draws_taken:
		return
	_draws_taken = true
	while not _taken.is_empty():
		for part in _undrawn(list.skill_list([_taken[0]])).shader_parts():
			if await _draw(part, false):
				_mark_drawn(part)
		_taken.pop_front()
	_draws_taken = false


func _on_boss_intro_started(boss_id: StringName, wave_index: int) -> void:
	# Any other map drew all it shows as it opened.
	if _run_warmup() == null:
		return
	# A long frame then lengthens the hold instead of making a jump. Without a scene the intro is cut short, so the
	# hold comes first.
	if GameState.get_setting(&"reduced_motion", false) != true:
		await get_tree().create_timer(LANDED_AT, true, false, true).timeout
	if _waves_cleared() < 0:
		return
	# An intro already over leaves the fight in view: its boss waits for the next intro.
	# In a co-op run it cannot be held longer than the others watch it.
	if not TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO) or CoopMode.is_on():
		return
	# The intro clock and its scene hold while the parts draw, so the fight never resumes over them.
	TimeManager.request_pause(TimeManager.REASON_WARMUP)
	await _draw_bosses_at_intro(boss_id, wave_index)
	TimeManager.release_pause(TimeManager.REASON_WARMUP)
	_draw_ahead(_boss_after(wave_index))


## Called every time a run scene has opened, still behind its card: what the map of its mode shows from the first wave
## on, and the first boss. A map with no files of its own draws all the deferred ones, once a launch. `later` is what the
## caller leaves to the fight; only where _compiles_ahead().
func on_map_opened(later: ShaderWarmupList = null) -> void:
	if list == null:
		return
	_run_number += 1
	_read.clear()
	var run := _run_warmup()
	if run == null:
		await _draw_deferred()
		var left := ShaderWarmupList.new()
		if later != null:
			left.add(later)
		left.add(_deferred_later)
		_draw_later(left)
		return
	if later != null:
		_draw_later(later)
	_sort_files(run)
	await _draw_new(_opening)
	var coming := _bosses_of_run()
	await _read_files(run, coming)
	if _opens_with_every_boss():
		for id in _boss_lists:
			await _draw_boss(id)
		return
	for id in coming:
		if _compiles_ahead() and _boss_lists.has(id):
			await _draw_new(_scenes_of(_boss_lists[id]))
		else:
			await _draw_boss(id)
	_draw_all_ahead(coming)


func _draw_all_ahead(ids: Array[StringName]) -> void:
	var number := _run_number
	for id in ids:
		if number != _run_number:
			return
		await _draw_ahead(id)


func _read_files(run: RunWarmup, ids: Array[StringName]) -> void:
	var paths: Array[String] = []
	for id in ids:
		for start: String in run.reads.get(id, PackedStringArray()):
			paths.append_array(ShaderWarmup._files_in(start, SoundWarmup.EXTENSIONS) if start.ends_with("/") else [start])
	for i in paths.size():
		if ResourceLoader.exists(paths[i]):
			_read.append(load(paths[i]))
		if i % READS_PER_FRAME == READS_PER_FRAME - 1:
			await get_tree().process_frame


## New files came in (LevelPacks): the next run looks for deferred ones again.
func add_new_files() -> void:
	_deferred_done = false


func _draw_deferred() -> void:
	if _deferred_done:
		return
	_deferred_done = true
	var whole := true
	for part in list.deferred_parts():
		if _compiles_ahead() and part.scenes.is_empty() and part.code_built_scripts.is_empty():
			_deferred_later.add(part)
			continue
		var left := part if not part.code_built_scripts.is_empty() else _undrawn(part)
		if left != part and _is_empty(left):
			continue
		if await _draw(left):
			_mark_drawn(left)
		else:
			whole = false
	# A part given up or cut off by the run closing is drawn again as the next run opens.
	_deferred_done = whole


## Draws shader files a few at a time while the fight goes on, the soonest first, until the run is left.
func _draw_later(later: ShaderWarmupList) -> void:
	if not _compiles_ahead():
		return
	var number := _run_number
	var ordered := WarmupOrder.sorted(_undrawn(later), list, wave_script(get_tree()), WarmupOrder.OPENING_WAVES + 1)
	for part in ordered.shader_parts():
		await get_tree().create_timer(LATER_GAP, true, false, true).timeout
		while _draws_taken:
			await get_tree().process_frame
		if number != _run_number:
			return
		var left := _undrawn(part)
		if _is_empty(left):
			continue
		if not await _draw(left, false):
			return
		_mark_drawn(left)


## The wave script of the open run, null with none.
static func wave_script(tree: SceneTree) -> WaveScript:
	var waves := tree.get_first_node_in_group(&"wave_manager") as WaveManager
	return waves.wave_script if waves != null else null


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


## Where shaders compile while the game goes on, an effect not drawn yet shows a moment late and holds nothing.
func _is_boss_left(id: StringName) -> bool:
	if not _boss_lists.has(id):
		return false
	return not _is_empty(_undrawn(_scenes_of(_boss_lists[id]) if _compiles_ahead() else _boss_lists[id]))


static func _scenes_of(part: ShaderWarmupList) -> ShaderWarmupList:
	return part.picked(func(path: String) -> bool: return path.ends_with(".tscn"))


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


## The bosses the open run sends up to its win and the hidden one behind it; only the next one where they are not known.
func _bosses_of_run() -> Array[StringName]:
	var found: Array[StringName] = []
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if waves != null:
		for wave in waves.get_boss_schedule():
			found.append(waves.get_boss_id(wave))
		if waves.hidden_boss_id != &"":
			found.append(waves.hidden_boss_id)
	if found.is_empty():
		found.append(_boss_after(maxi(_waves_cleared(), 0)))
	return found


## Whether shaders of a hidden view can compile while the game is in use.
func _compiles_ahead() -> bool:
	return WarmupView.compiles_hidden_views()


func _opens_with_every_boss() -> bool:
	return not OS.has_feature("web")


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
