class_name RunPreload
extends Node
## Loads every resource in the folders a ShaderWarmupList names and keeps it loaded, so the run
## never reads a scene, material, texture or sound from disk the first time it shows. Started at
## boot; it loads a few files a frame while the menu is up, and finish() loads whatever is left in
## one go before the run opens. ShaderWarmup then finds everything already in memory.

signal finished

## Files loaded: scenes, resources, shaders, textures and sounds. Model files are left out: the
## scenes that use one load it with them, and the folders hold many source models nothing uses.
const EXTENSIONS := [
	"tscn", "scn", "tres", "res", "material", "gdshader",
	"png", "jpg", "jpeg", "webp", "svg", "exr", "hdr",
	"wav", "ogg", "mp3",
]

## Time spent loading in each menu frame, in milliseconds.
@export var frame_budget_msec := 6.0

var list: ShaderWarmupList
## Everything loaded so far; holding it keeps it in the resource cache.
var held: Array[Resource] = []

var _paths: Array = []
var _next := 0
var _done := false


func _ready() -> void:
	_paths = paths_of(list)


func _process(_delta: float) -> void:
	if _done:
		return
	# At least one file a frame, then more while the budget lasts.
	var start := Time.get_ticks_usec()
	while _next < _paths.size():
		_load_next()
		if Time.get_ticks_usec() - start >= frame_budget_msec * 1000.0:
			break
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


## Every file the list points at, each once: its scenes, UI scenes and all folders.
static func paths_of(warm_list: ShaderWarmupList) -> Array:
	var paths := []
	if warm_list == null:
		return paths
	var seen := {}
	var found := Array(warm_list.scenes) + Array(warm_list.ui_scenes) + Array(warm_list.shader_files)
	for folder in Array(warm_list.preload_folders) + Array(warm_list.scene_folders) + Array(warm_list.shader_folders):
		found.append_array(ShaderWarmup._files_in(folder, EXTENSIONS))
	for path: String in found:
		if not seen.has(path):
			seen[path] = true
			paths.append(path)
	return paths


func _load_next() -> void:
	var path: String = _paths[_next]
	_next += 1
	if not ResourceLoader.exists(path):
		return
	var resource := load(path)
	if resource != null:
		held.append(resource)


func _finish_up() -> void:
	if _done:
		return
	_done = true
	set_process(false)
	finished.emit()
