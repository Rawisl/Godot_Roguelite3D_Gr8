class_name CoopLoader
extends Node
## Loads what a map needs and tells how far it is, on the server and on every player's machine. The engine's own
## progress of one big scene stands still for most of its time, so the parts of the run are loaded one after another
## and counted instead.
##
## A player loads on a thread of its own, so the page goes on moving. ResourceLoader.load_threaded_request is not used:
## asked for so many parts in a row, about one time in six it never came back.

## The last part is there.
signal finished

## Seconds of a frame spent on loading where that happens in between the frames.
const FRAME_SHARE := 0.05

## A server has nothing that would stutter: it loads in between its frames.
var uses_thread := true

var _parts: Array[String] = []
var _known: Dictionary[String, bool] = {}
## Loaded parts, so none is dropped again before the run is built.
var _kept: Array[Resource] = []
## Parts that are there. While the thread runs only the thread counts it up.
var _at := 0
var _thread: Thread = null
var _is_stopped := false
var _has_told := false


func _ready() -> void:
	# The web build may come without threads.
	uses_thread = uses_thread and (not OS.has_feature("web") or OS.has_feature("threads"))


## Adds what the map needs to what is loaded already.
func want(map: StringName) -> void:
	for part in CoopMaps.parts_of(map):
		if not _known.has(part):
			_known[part] = true
			_parts.append(part)
			_has_told = false


## 0 to 1.
func share() -> float:
	return float(_at) / _parts.size() if not _parts.is_empty() else 0.0


func is_done() -> bool:
	return _at >= _parts.size() and not _parts.is_empty()


## Loads no further. Waits for the part that is on its way, so nothing else loads at the same time.
func stop() -> void:
	_is_stopped = true
	if _thread != null:
		_kept.append_array(_thread.wait_to_finish())
		_thread = null


func _process(_delta: float) -> void:
	if _thread != null:
		if _thread.is_alive():
			return
		_kept.append_array(_thread.wait_to_finish())
		_thread = null
	if is_done():
		if not _has_told:
			_has_told = true
			finished.emit()
		return
	# The menu may still be loading the run for a game alone.
	if _is_stopped or _parts.is_empty() or GameState.run_load_status() == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	if uses_thread:
		_thread = Thread.new()
		_thread.start(_load_all.bind(_parts.slice(_at)))
		return
	var until := CoopClock.real_now() + FRAME_SHARE
	while _at < _parts.size() and CoopClock.real_now() < until:
		_kept.append(load(_parts[_at]))
		_at += 1


## On the thread, with a list of its own: more may be wanted meanwhile.
func _load_all(parts: Array[String]) -> Array[Resource]:
	var loaded: Array[Resource] = []
	for part in parts:
		if _is_stopped:
			break
		loaded.append(ResourceLoader.load(part))
		_at += 1
	return loaded


func _exit_tree() -> void:
	stop()
