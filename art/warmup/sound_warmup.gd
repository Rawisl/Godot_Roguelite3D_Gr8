class_name SoundWarmup
extends Node
## Decodes the sounds of a run before they first play. A browser plays a short sound from a decoded copy, which Godot
## makes in the frame that first plays it: about 7 ms for each second of sound on a desktop, more on a phone, right as
## the blow or the skill it belongs to lands. Started at boot; it works through a little of them each frame in
## the menu, more behind the run's loading screen, and finish() does the rest there.
## A decoded sound stays in memory (about 0.4 MB a second), so a phone only gets the short ones of the library, which
## nearly every run plays, and those of a skill once the player takes it (add_soon); bosses' own sounds are left out everywhere. The library's sounds of a single map wait until
## a run opens on it (open_map).

## On a phone a run that opens lets go of what only another map or an earlier run's skills had decoded (_let_go).

## Folders decoded besides the library, on a desktop only.
const FOLDERS: Array[String] = ["res://audio/sfx/combat", "res://audio/sfx/enemy", "res://audio/sfx/skills"]
## Folders of the library's sounds that only one map plays, by map (RunLoader.map_of).
const MAP_FOLDERS: Dictionary[StringName, Array] = {
	&"inferno": ["res://audio/sfx/inferno/", "res://audio/sfx/siege/"],
}
## Files a skill plays round and round, from the copy WebAudio.looped makes.
const LOOPED: Array[String] = ["ice_idle", "soul_hum", "tails_burn", "talisman_idle"]
const EXTENSIONS := ["wav", "ogg", "mp3"]
## Longest sound decoded, in seconds.
const LONGEST := 8.0
const LONGEST_ON_PHONE := 1.5
## Seconds of sound decoded in a frame before it stops for the next one: in the menu, and behind a loading screen.
const MENU_SECONDS := 0.4
const COVERED_SECONDS := 3.0
## What a sound counts at the least, for the reading of its file.
const LEAST_SECONDS := 0.1
## Real seconds between two sounds decoded while the fight goes on (add_soon).
const SOON_GAP := 0.1

var library: SfxLibrary
## True while a loading screen covers the game.
var covered := false
## Whether sounds may be decoded now; empty for always.
var may_decode := Callable()
var on_phone := RunPreload.is_phone_web()
## Decodes one sound; for tests.
var decode := func(sound: AudioStream) -> void: AudioServer.register_stream_as_sample(sound)

## Has the browser let go of every decoded sound but these; for tests. The engine asks the page whether it still has a
## sound each time it plays one, so a sound let go is decoded again then.
var keep_only := func(sounds: Array[AudioStream]) -> void:
	if not OS.has_feature("web"):
		return
	var ids := sounds.map(func(sound: AudioStream) -> String: return str(sound.get_instance_id()))
	JavaScriptBridge.eval("window.gr8KeepSounds && window.gr8KeepSounds(%s)" % JSON.stringify(ids), true)

## Sounds left, taken from the end: the library first. Paths of the folders' files are only loaded in their turn.
var _left: Array = []
## Sounds that wait for their map: map -> its sounds. A map opened has none left here.
var _of_maps: Dictionary[StringName, Array] = {}
## Sounds taken with add_soon, which the run they were taken in alone is sure to play.
var _of_run := {}
## Sounds wanted in a moment, taken from the front, and the real time the next one may be decoded at.
var _soon: Array[AudioStream] = []
var _soon_at := 0.0
## Files of the folders already in _left once: path -> true.
var _swept := {}
## Decoded sounds: a browser drops the copy of one nothing holds.
var _held: Array[AudioStream] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for sound: AudioStream in library_sounds(library):
		var map := _map_of(sound)
		if map == &"":
			_left.append(sound)
		else:
			_of_maps.get_or_add(map, []).append(sound)
	add_new_files()


## The files of the folders, and again those a pack that has just come in brought there (LevelPacks).
func add_new_files() -> void:
	if on_phone:
		return
	for folder in FOLDERS:
		var fresh := ShaderWarmup._files_in(folder, EXTENSIONS).filter(func(path: String) -> bool: return not _swept.has(path))
		for path: String in fresh:
			_swept[path] = true
		_left = fresh + _left
	set_process(not is_done())


## Sounds the player may hear in a moment, those of a skill just taken: decoded one at a time, also in the fight.
func add_soon(sounds: Array[AudioStream]) -> void:
	for sound in sounds:
		if sound != null and not sound in _soon and not sound in _held and sound.can_be_sampled() and sound.get_length() <= LONGEST:
			_soon.append(sound)
			_of_run[sound] = true
	set_process(true)


func _process(_delta: float) -> void:
	if not _soon.is_empty():
		if TimeManager.real_time >= _soon_at:
			_soon_at = TimeManager.real_time + SOON_GAP
			_decode(_soon.pop_front())
		return
	if may_decode.is_valid() and not may_decode.call():
		return
	var allowed := COVERED_SECONDS if covered else MENU_SECONDS
	while not is_done() and allowed > 0.0:
		allowed -= maxf(_next(), LEAST_SECONDS)
	if is_done():
		set_process(false)


## A run opens on this map: its own sounds are next, once a launch, on a phone also after another map.
func open_map(map: StringName) -> void:
	if on_phone:
		_let_go(map)
	if not _of_maps.has(map):
		return
	_left.append_array(_of_maps[map])
	_of_maps.erase(map)
	set_process(true)


## Lets go of the sounds of the other maps and of the skills taken in the last run: a decoded sound is twenty times its
## file, and those of all maps came to 75 MB.
func _let_go(map: StringName) -> void:
	_soon.clear()
	var kept: Array[AudioStream] = []
	for sound in _held:
		var of := _map_of(sound)
		if of != &"" and of != map:
			_of_maps.get_or_add(of, []).append(sound)
		elif not _of_run.has(sound):
			kept.append(sound)
	_held = kept
	_of_run.clear()
	keep_only.call(kept)


## The one map that plays a sound, empty when more do.
static func _map_of(sound: AudioStream) -> StringName:
	for map in MAP_FOLDERS:
		for folder: String in MAP_FOLDERS[map]:
			if sound.resource_path.begins_with(folder):
				return map
	return &""


## Decodes what is left right now.
func finish() -> void:
	while not is_done():
		_next()


func is_done() -> bool:
	return _left.is_empty()


## Every sound of a library with its other takes, each once.
static func library_sounds(from: SfxLibrary) -> Array:
	var sounds := {}
	if from != null:
		for entry in from.entries:
			if entry != null:
				for sound: AudioStream in [entry.stream] + entry.variants:
					if sound != null:
						sounds[sound] = true
	return sounds.keys()


## Decodes the next sound; the seconds of sound that took, 0 for one that is left out.
func _next() -> float:
	var next: Variant = _left.pop_back()
	var sound := (load(next) if next is String else next) as AudioStream
	if sound == null or sound in _held or not sound.can_be_sampled():
		return 0.0
	if sound.get_length() > (LONGEST_ON_PHONE if on_phone else LONGEST):
		return 0.0
	_decode(sound)
	return sound.get_length()


func _decode(sound: AudioStream) -> void:
	if sound.resource_path.get_file().get_basename() in LOOPED:
		sound = WebAudio.looped(sound)
	if sound in _held:
		return
	decode.call(sound)
	_held.append(sound)
