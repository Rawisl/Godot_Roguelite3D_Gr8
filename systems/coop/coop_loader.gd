class_name CoopLoader
extends Node
## Loads what a map needs and tells how far it is, on the server and on every player's machine. The engine's own
## progress of one big scene stands still for most of its time, so the parts of the run are loaded one after another
## and counted instead.
##
## A player loads on a thread of its own, so the page goes on moving. ResourceLoader.load_threaded_request is not used:
## asked for so many parts in a row, about one time in six it never came back.

## The parts one thread loads. It belongs to no node, so the loader may go while the thread is still at it.
class Batch extends RefCounted:
	var parts: Array[String] = []
	## Counted up by the thread alone.
	var done := 0
	var loaded: Array[Resource] = []
	var is_stopped := false
	var thread := Thread.new()

	func run() -> void:
		for part in parts:
			if is_stopped:
				return
			loaded.append(ResourceLoader.load(part))
			done += 1


## Sees the last part of a loader that has gone to its end.
class Rest extends Node:
	var batch: Batch

	func _ready() -> void:
		process_mode = PROCESS_MODE_ALWAYS

	func _process(_delta: float) -> void:
		if not batch.thread.is_alive():
			batch.thread.wait_to_finish()
			queue_free()


## The last part is there.
signal finished

## Seconds of a frame spent on loading where that happens in between the frames.
const FRAME_SHARE := 0.05
## Part of the way that is the download of a map, where there is one.
const FETCH_SHARE := 0.5
## Seconds before a download that broke is asked for again.
const FETCH_AGAIN := 5.0

## A server has nothing that would stutter: it loads in between its frames.
var uses_thread := true

var _parts: Array[String] = []
var _known: Dictionary[String, bool] = {}
## Maps whose packs a split web build has still to fetch (LevelPacks): their parts cannot be listed before.
var _coming: Array[StringName] = []
var _fetch_in := 0.0
## Loaded parts, so none is dropped again before the run is built.
var _kept: Array[Resource] = []
## Parts that are there, without those of the batch on its way.
var _at := 0
var _batch: Batch = null
var _is_stopped := false
var _has_told := false


func _ready() -> void:
	# The web build may come without threads.
	uses_thread = uses_thread and (not OS.has_feature("web") or OS.has_feature("threads"))


## Adds what the map needs to what is loaded already.
func want(map: StringName) -> void:
	if not ScreenManager.level_packs.holds(RunLoader.scene_of(map)):
		if not map in _coming:
			_coming.append(map)
			_has_told = false
		return
	for part in CoopMaps.parts_of(map):
		if not _known.has(part):
			_known[part] = true
			_parts.append(part)
			_has_told = false


## 0 to 1.
func share() -> float:
	if not _coming.is_empty():
		var packs: LevelPacks = ScreenManager.level_packs
		var told: Array[int] = packs.progress(packs.missing(RunLoader.scene_of(_coming[0])))
		return FETCH_SHARE * told[0] / maxi(told[1], 1)
	return float(_at + (_batch.done if _batch != null else 0)) / _parts.size() if not _parts.is_empty() else 0.0


func is_done() -> bool:
	return _coming.is_empty() and _at >= _parts.size() and not _parts.is_empty()


func _fetch(delta: float) -> void:
	var packs: LevelPacks = ScreenManager.level_packs
	var scene := RunLoader.scene_of(_coming[0])
	if packs.holds(scene):
		_fetch_in = 0.0
		want(_coming.pop_front())
		return
	_fetch_in -= delta
	if _fetch_in <= 0.0:
		_fetch_in = FETCH_AGAIN
		packs.want_at_once(packs.missing(scene))


## Loads no further, and comes back once the part on its way is there, so nothing else loads at the same time. The
## frames go on meanwhile: a big scene needs the main thread while it loads, so one that only waited would wait for good.
func stop() -> void:
	_is_stopped = true
	if _batch != null:
		_batch.is_stopped = true
	while _batch != null and is_inside_tree():
		await get_tree().process_frame


func _process(delta: float) -> void:
	if not _coming.is_empty() and not _is_stopped:
		_fetch(delta)
	if _batch != null:
		if _batch.thread.is_alive():
			return
		_batch.thread.wait_to_finish()
		_kept.append_array(_batch.loaded)
		_at += _batch.done
		_batch = null
	if is_done():
		if not _has_told:
			_has_told = true
			finished.emit()
		return
	# The menu may still be loading the run for a game alone.
	if _is_stopped or _parts.is_empty() or GameState.run_load_status() == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	if uses_thread:
		_batch = Batch.new()
		# A list of its own: more may be wanted meanwhile.
		_batch.parts = _parts.slice(_at)
		_batch.thread.start(_batch.run)
		return
	var until := CoopClock.real_now() + FRAME_SHARE
	while _at < _parts.size() and CoopClock.real_now() < until:
		_kept.append(load(_parts[_at]))
		_at += 1


func _exit_tree() -> void:
	if _batch == null:
		return
	_batch.is_stopped = true
	var rest := Rest.new()
	rest.batch = _batch
	_batch = null
	get_tree().root.add_child.call_deferred(rest)
