class_name RunPreload
extends Node
## Loads every resource in the folders a ShaderWarmupList names and keeps it loaded, so the run
## never reads a scene, material, texture or sound from disk the first time it shows. Started at
## boot. Desktop waits for the background queue before the menu. On Web it keeps loading
## through the menu and finish() loads the remainder before the run opens.
## Godot's loading thread can hang for good on scripts that name each other in circles, as those of the run scenes do: a
## boot in five stood at 96 percent, its picture still moving. So the run scenes (main_scenes) are read on the main thread,
## before any other scene and behind the still logo. And one file at a time is on its way on a thread, whoever asked for it
## (read_alone); the queue leaves its other scenes until the boot warm-up has loaded its own.

signal finished

## Files loaded: scenes, resources, shaders, textures and sounds. Model files are left out: the
## scenes that use one load it with them, and the folders hold many source models nothing uses.
const EXTENSIONS := [
	"tscn", "scn", "tres", "res", "material", "gdshader",
	"png", "jpg", "jpeg", "webp", "svg", "exr", "hdr",
	"wav", "ogg", "mp3",
]

const FINISH_PER_FRAME := 16
## Microseconds of a frame spent waiting for the thread, and between two looks at it. Most files take it a fraction of a
## millisecond: looked at in the next frame only, some thousand of them held the boot for as many frames.
const WAIT_PER_FRAME := 6000
const WAIT_STEP := 200

## Files loaded in each menu frame.
@export var files_per_frame := 4

## Whether files may be read now; empty for always. A big one takes a long frame.
var may_read := Callable()
## Whether the thread may read scenes now; empty for always.
var may_read_scenes := Callable()
## Scenes the queue reads on the main thread, one in a frame, after the plain files and before the other scenes.
var main_scenes: Array[String] = []
var list: ShaderWarmupList
## Everything loaded so far; holding it keeps it in the resource cache.
var held: Array[Resource] = []

var _paths: Array = []
## Run scenes whose files are still to be listed, and those whose files were read: path -> true.
var _scenes: Array[String] = []
var _read_scenes := {}
var _next := 0
var _done := false
var threaded := false
var _pending := false
var _wait_left := WAIT_PER_FRAME
## A file is on its way on a thread, and how many wait to ask for one with read_alone: they go first.
static var _is_thread_busy := false
static var _asking := 0


func _ready() -> void:
	_paths = paths_of(list, not is_phone_web())
	if threaded:
		var scenes := _paths.filter(func(path: String) -> bool: return _is_scene(path) and path not in main_scenes)
		_paths = _paths.filter(func(path: String) -> bool: return not _is_scene(path)) + main_scenes + scenes


func _exit_tree() -> void:
	if _pending:
		_pending = false
		_is_thread_busy = false


## Whether all main_scenes were read.
func has_read_main_scenes() -> bool:
	return _done or _paths.slice(_next).all(func(path: String) -> bool: return path not in main_scenes)


static func _is_scene(path: String) -> bool:
	return path.get_extension() in ["tscn", "scn"]


## Loads a file on a thread while the frames go on, with no other on its way there.
static func read_alone(tree: SceneTree, path: String, type_hint := "") -> Resource:
	_asking += 1
	while _is_thread_busy and not ResourceLoader.has_cached(path):
		await tree.process_frame
	_asking -= 1
	if ResourceLoader.has_cached(path) or ResourceLoader.load_threaded_request(path, type_hint) != OK:
		return load(path)
	_is_thread_busy = true
	var wait_left := WAIT_PER_FRAME
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if wait_left > 0:
			wait_left -= WAIT_STEP
			OS.delay_usec(WAIT_STEP)
		else:
			await tree.process_frame
	_is_thread_busy = false
	return ResourceLoader.load_threaded_get(path)


## A phone browser: the whole folder sweep holds every texture in the project (over 1 GB
## uncompressed), past what Safari lets a tab keep, so only the listed scenes are loaded there.
static func is_phone_web() -> bool:
	return OS.has_feature("web_ios") or OS.has_feature("web_android")


func _process(_delta: float) -> void:
	_wait_left = WAIT_PER_FRAME
	if _done or may_read.is_valid() and not may_read.call():
		return
	for i in maxi(files_per_frame, 1):
		if not _has_more():
			break
		if threaded:
			if not _try_next():
				break
			continue
		_load_next()
	if not _has_more():
		_finish_up()


## The files of a pack that has just come in (LevelPacks) are next.
func add_new_files() -> void:
	var known := {}
	for path: String in _paths:
		known[path] = true
	_paths.append_array(paths_of(list, not is_phone_web()).filter(func(path: String) -> bool: return not known.has(path)))
	_done = not _has_more()
	set_process(not _done)


## The files of this run scene are read after the rest, a few a frame. Godot 4.7 can hang for good on a scene that a
## loading thread reads together with scripts that name each other in a circle, and then the game cannot even close: with
## its files in memory, that thread has only the scene itself left. A web page has no such thread.
func add_scene(path: String) -> void:
	if not OS.has_feature("threads") or _read_scenes.has(path) or _scenes.has(path):
		return
	_scenes.append(path)
	_done = false
	set_process(true)


func has_read(path: String) -> bool:
	return not OS.has_feature("threads") or _done and _read_scenes.has(path)


## Loads the files left a few a frame, so the page behind a loading screen never stands still for long. report, when
## set, gets the share of them loaded, 0 to 1.
func finish_in_steps(report := Callable()) -> void:
	var from := _next
	while _has_more():
		if report.is_valid():
			report.call(float(_next - from) / (_paths.size() - from))
		_wait_left = WAIT_PER_FRAME
		for i in FINISH_PER_FRAME:
			# A file still on its way from the background queue is waited for, not read on the spot.
			if not _has_more() or threaded and not _try_next():
				break
			if not threaded:
				_load_next()
		await get_tree().process_frame
	_finish_up()


## Loads the files left right now.
func finish() -> void:
	while _has_more():
		_load_next()
	_finish_up()


func is_done() -> bool:
	return _done


## Share of the files loaded, 0 to 1.
func progress() -> float:
	return 1.0 if _paths.is_empty() else float(_next) / _paths.size()


## Every file the list points at, each once: its scenes, UI scenes and, with folders, all folders.
static func paths_of(warm_list: ShaderWarmupList, folders := true) -> Array:
	var paths := []
	if warm_list == null:
		return paths
	var seen := {}
	var found := Array(warm_list.scenes) + Array(warm_list.ui_scenes) + Array(warm_list.shader_files)
	var swept: Array = []
	if folders:
		swept = Array(warm_list.preload_folders) + Array(warm_list.scene_folders) + Array(warm_list.shader_folders)
	for folder in swept:
		for path: String in ShaderWarmup._files_in(folder, EXTENSIONS):
			if not warm_list.skips(path):
				found.append(path)
	for path: String in found:
		if not seen.has(path):
			seen[path] = true
			paths.append(path)
	return paths


## One request at a time: neighbouring scenes can depend on each other's
## scripts and resources. finish() drains this request before loading the rest.
func _try_next() -> bool:
	var path: String = _paths[_next]
	if path in main_scenes:
		if _is_thread_busy or _wait_left < WAIT_PER_FRAME:
			return false
		_wait_left = 0
		_load_next()
		return true
	if not _pending and not ResourceLoader.has_cached(path) and ResourceLoader.exists(path):
		if _is_thread_busy or _asking > 0 or _is_scene(path) and may_read_scenes.is_valid() and not may_read_scenes.call():
			return false
		_pending = ResourceLoader.load_threaded_request(path) == OK
		_is_thread_busy = _pending
	while _pending and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if _wait_left <= 0:
			return false
		_wait_left -= WAIT_STEP
		OS.delay_usec(WAIT_STEP)
	_load_next()
	return true


## Every file a scene is made of that is not in memory yet, but for the scene itself; what a file needs comes before it.
static func files_of(scene_path: String) -> Array[String]:
	var files: Array[String] = []
	var seen := {scene_path: true}
	# [file, whether what it needs is listed already]
	var left: Array = [[scene_path, false]]
	while not left.is_empty():
		var file: Array = left.pop_back()
		var path: String = file[0]
		if file[1]:
			files.append(path)
			continue
		if path != scene_path:
			left.append([path, true])
		for needed in ResourceLoader.get_dependencies(path):
			var needed_path := _path_of(needed)
			if not seen.has(needed_path) and not ResourceLoader.has_cached(needed_path):
				seen[needed_path] = true
				left.append([needed_path, false])
	return files


## A dependency is told as "uid::type::path", or as a path alone.
static func _path_of(dependency: String) -> String:
	var uid := dependency.get_slice("::", 0)
	if uid.begins_with("uid://") and ResourceUID.has_id(ResourceUID.text_to_id(uid)):
		return ResourceUID.get_id_path(ResourceUID.text_to_id(uid))
	return dependency.get_slice("::", 2) if dependency.contains("::") else dependency


func _has_more() -> bool:
	while _next >= _paths.size() and not _scenes.is_empty():
		var scene: String = _scenes.pop_front()
		_read_scenes[scene] = true
		_paths.append_array(files_of(scene))
	return _next < _paths.size()


func _load_next() -> void:
	var path: String = _paths[_next]
	_next += 1
	var resource: Resource
	if _pending:
		_pending = false
		_is_thread_busy = false
		resource = ResourceLoader.load_threaded_get(path)
	elif ResourceLoader.exists(path):
		resource = load(path)
	if resource != null:
		held.append(resource)


func _finish_up() -> void:
	if _done:
		return
	_done = true
	set_process(false)
	finished.emit()
