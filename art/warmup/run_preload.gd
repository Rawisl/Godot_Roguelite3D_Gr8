class_name RunPreload
extends Node
## Loads every resource in the folders a ShaderWarmupList names and keeps it loaded, so the run
## never reads a scene, material, texture or sound from disk the first time it shows. Started at
## boot. Desktop waits for the background queue before the menu. On Web it keeps loading
## through the menu and finish() loads the remainder before the run opens.

signal finished

## Files loaded: scenes, resources, shaders, textures and sounds. Model files are left out: the
## scenes that use one load it with them, and the folders hold many source models nothing uses.
const EXTENSIONS := [
	"tscn", "scn", "tres", "res", "material", "gdshader",
	"png", "jpg", "jpeg", "webp", "svg", "exr", "hdr",
	"wav", "ogg", "mp3",
]

## Files loaded in each menu frame.
@export var files_per_frame := 4

var list: ShaderWarmupList
## Everything loaded so far; holding it keeps it in the resource cache.
var held: Array[Resource] = []

var _paths: Array = []
var _next := 0
var _done := false
var threaded := false
var _pending := false


func _ready() -> void:
	_paths = paths_of(list, not is_phone_web())


## A phone browser: the whole folder sweep holds every texture in the project (over 1 GB
## uncompressed), past what Safari lets a tab keep, so only the listed scenes are loaded there.
static func is_phone_web() -> bool:
	return OS.has_feature("web_ios") or OS.has_feature("web_android")


func _process(_delta: float) -> void:
	if _done:
		return
	var started := Time.get_ticks_usec()
	for i in maxi(files_per_frame, 1):
		if _next >= _paths.size():
			break
		if threaded:
			if not _try_next() or Time.get_ticks_usec() - started >= 4000:
				break
			continue
		_load_next()
	if _next >= _paths.size():
		_finish_up()


## Loads the files left right now.
func finish() -> void:
	while _next < _paths.size():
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
	if not _pending and not ResourceLoader.has_cached(path) and ResourceLoader.exists(path):
		_pending = ResourceLoader.load_threaded_request(path) == OK
	if _pending and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return false
	_load_next()
	return true


func _load_next() -> void:
	var path: String = _paths[_next]
	_next += 1
	var resource: Resource
	if _pending:
		_pending = false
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
