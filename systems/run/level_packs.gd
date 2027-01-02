class_name LevelPacks
extends Node
## The packs a web build keeps outside its first download: one for each map, one for what the maps share, one for the
## encyclopedia's clips. The export makes them (addons/web_pck_split, level_pack_list.gd says of what) and lists them in a file
## of the main pack. A build without that file, a PC one or a run from the editor, holds everything and nothing here does anything.
## A pack comes once a session, when a run asks for it (ScreenManager.bring_run_packs); from then on its files are read like any
## other. On a phone a map's pack is put away while another map is played (rest_but): all of them together came to 75 MB
## that the page held for nothing. The browser keeps it meanwhile, so it is back in a moment and nothing is downloaded again.

## A pack came in.
signal arrived(pack: StringName)
## A pack came in or was given up.
signal settled

const List := preload("res://systems/run/level_pack_list.gd")
const SHARED := List.SHARED
const CLIPS := List.CLIPS

enum State { AWAY, COMING, HERE, FAILED }

## Pack -> {"file": its name beside the page, "size": bytes}.
var listed: Dictionary[StringName, Dictionary] = {}
## Gets the packs: start(pack, file, size), state(pack) as [State, bytes so far, path once here], open(pack) right
## before the game reads one that is here, and rest(pack) to put one away, true when it did. Tests bring their own.
var source: RefCounted
## Whether a pack may be opened now; empty for always. Opening one takes a long frame, so it waits for a loading screen
## (ScreenManager.is_covered) while the download goes on at any time. The clips are opened at once, on their own page.
var may_open := Callable()

var _states: Dictionary[StringName, State] = {}
var _bytes: Dictionary[StringName, int] = {}
## Packs opened as soon as they are in, whatever may_open says: pack -> true.
var _at_once := {}
## Packs put away: pack -> true. The game knows their files already.
var _resting := {}


## The browser downloads: the page keeps count, starts a broken download again and writes the file (game_web.html).
class PageSource:
	extends RefCounted

	func start(pack: StringName, file: String, size: int) -> void:
		JavaScriptBridge.eval("window.gr8Packs.start(%s, %s, %d)" % [JSON.stringify(pack), JSON.stringify(file), size], true)

	func state(pack: StringName) -> Array:
		var told := str(JavaScriptBridge.eval("window.gr8Packs.state(%s)" % JSON.stringify(pack), true)).split(" ")
		match told[0]:
			"here":
				return [State.HERE, 0, "/level_packs/%s.pck" % pack]
			"failed":
				return [State.FAILED, 0, ""]
		return [State.COMING, int(told[1]) if told.size() > 1 else 0, ""]

	func open(pack: StringName) -> void:
		JavaScriptBridge.eval("window.gr8Packs.open(%s)" % JSON.stringify(pack), true)

	func rest(pack: StringName) -> bool:
		return bool(JavaScriptBridge.eval("window.gr8Packs.rest(%s)" % JSON.stringify(pack), true))


## The packs lie beside the program: a web build opened with a PC engine, to look at it without a browser.
class FolderSource:
	extends RefCounted

	var files: Dictionary[StringName, String] = {}

	func start(pack: StringName, file: String, _size: int) -> void:
		files[pack] = OS.get_executable_path().get_base_dir().path_join(file)

	func state(pack: StringName) -> Array:
		return [State.HERE if FileAccess.file_exists(files[pack]) else State.FAILED, 0, files[pack]]

	func open(_pack: StringName) -> void:
		pass

	func rest(_pack: StringName) -> bool:
		return false


func _init() -> void:
	name = "LevelPacks"
	process_mode = Node.PROCESS_MODE_ALWAYS
	if FileAccess.file_exists(List.LIST):
		var packs: Variant = JSON.parse_string(FileAccess.get_file_as_string(List.LIST))
		if packs is Dictionary:
			for pack: String in packs:
				listed[StringName(pack)] = packs[pack]
	source = PageSource.new() if OS.has_feature("web") else FolderSource.new()
	set_process(false)


## Whether this build keeps anything outside its first download.
func is_split() -> bool:
	return not listed.is_empty()


func is_here(pack: StringName) -> bool:
	return not listed.has(pack) or _states.get(pack, State.AWAY) == State.HERE


## The packs a run scene needs that are not here yet.
func missing(scene_path: String) -> Array[StringName]:
	var packs: Array[StringName] = [SHARED, RunLoader.map_of(scene_path)]
	return packs.filter(func(pack: StringName) -> bool: return not is_here(pack))


func holds(scene_path: String) -> bool:
	return missing(scene_path).is_empty()


## Starts what is neither here nor on its way.
func want(packs: Array[StringName]) -> void:
	for pack in packs:
		if is_here(pack) or _states.get(pack, State.AWAY) == State.COMING:
			continue
		_states[pack] = State.COMING
		_bytes[pack] = 0
		source.start(pack, listed[pack]["file"], int(listed[pack]["size"]))
		set_process(true)


## The same for a page that waits for them in view, where a long frame does no harm (CoopLoader).
func want_at_once(packs: Array[StringName]) -> void:
	for pack in packs:
		_at_once[pack] = true
	want(packs)


## Puts away the packs of every map but this one. Right once a run has opened on it: nothing reads the others then.
func rest_but(map: StringName) -> void:
	for pack in listed:
		if pack not in [SHARED, CLIPS, map] and _states.get(pack, State.AWAY) == State.HERE and source.rest(pack):
			_states[pack] = State.AWAY
			_resting[pack] = true


## Waits for these packs; false when one of them could not be had. Asking again tries again.
func bring(packs: Array[StringName]) -> bool:
	want(packs)
	while packs.any(func(pack: StringName) -> bool: return _states.get(pack, State.HERE) == State.COMING):
		await settled
	return packs.all(is_here)


## [bytes in, bytes in all] of these packs.
func progress(packs: Array[StringName]) -> Array[int]:
	var done := 0
	var total := 0
	for pack in packs:
		if listed.has(pack):
			var size := int(listed[pack]["size"])
			total += size
			done += size if is_here(pack) else mini(_bytes.get(pack, 0), size)
	return [done, total]


func _process(_delta: float) -> void:
	var coming := 0
	var opened := false
	# A copy: who hears of one may ask for another.
	for pack: StringName in _states.keys():
		if _states[pack] != State.COMING:
			continue
		var told: Array = source.state(pack)
		if told[0] == State.COMING:
			_bytes[pack] = told[1]
			coming += 1
			continue
		if told[0] == State.HERE and _resting.erase(pack):
			_states[pack] = State.HERE
			settled.emit()
			continue
		if told[0] == State.HERE:
			# One a frame.
			if opened or pack != CLIPS and not _at_once.has(pack) and may_open.is_valid() and not may_open.call():
				_bytes[pack] = int(listed[pack]["size"])
				coming += 1
				continue
			opened = true
			source.open(pack)
		if told[0] == State.HERE and ProjectSettings.load_resource_pack(told[2]):
			_states[pack] = State.HERE
			ShaderWarmup.forget_folders()
			arrived.emit(pack)
		else:
			push_warning("LevelPacks: could not get %s" % listed[pack]["file"])
			_states[pack] = State.FAILED
		settled.emit()
	set_process(coming > 0 or _states.values().has(State.COMING))
