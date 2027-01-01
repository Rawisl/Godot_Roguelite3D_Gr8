class_name WebMusicPlayer
extends Node
## Plays a music track in an <audio> element of the page (window.gr8Music, export_templates/game_web.html), used by
## AudioManager in place of an AudioStreamPlayer. The browser decodes and mixes it on threads of its own, while the web
## build has a single one for the game: mixed there, the music crackled whenever a frame took long.
## The web export puts an .m4a copy of each track beside the page and leaves the .ogg out (addons/web_pck_split); the copies
## lie in export_templates/music/. A build without them plays its music as any other sound.
## It has what AudioManager uses of an AudioStreamPlayer. Every track repeats.

## Volume below which nothing is heard.
const SILENCE := 0.0001

## What runs a line of JavaScript in the page and gives its result; for tests.
static var page := func(code: String) -> Variant: return JavaScriptBridge.eval(code, true) if OS.has_feature("web") else null
## Track (path of the .ogg) -> its file beside the page; null until the page was asked.
static var _files: Variant = null
## What stands for a track the build has no .ogg of, by path: AudioManager only tells tracks apart by them.
static var _tracks: Dictionary[String, AudioStream] = {}

var stream: AudioStream
var volume_db := 0.0
var bus := &"Master"
var playing := false
var stream_paused := false:
	set(value):
		if value != stream_paused:
			stream_paused = value
			_tell("pause", [value])
## Volume the page has now; below 0 when it was not told yet.
var _told := -1.0


## The tracks this build plays in the page.
static func files() -> Dictionary:
	if _files == null:
		var told: Variant = page.call("window.gr8Music ? JSON.stringify(window.gr8Music.files) : ''")
		var read: Variant = JSON.parse_string(told) if told is String and not told.is_empty() else null
		_files = read if read is Dictionary else {}
	return _files


## The track of that path, always the same one; null when the page does not play it.
static func track(path: String) -> AudioStream:
	if not files().has(path):
		return null
	if not _tracks.has(path):
		var stands_for := AudioStreamGenerator.new()
		stands_for.resource_name = path
		_tracks[path] = stands_for
	return _tracks[path]


## Name of the copy of a track in export_templates/music/: "Crusade - Heavy Industry.ogg" is crusade_heavy_industry.m4a.
static func copy_name(path: String) -> String:
	return path.get_file().get_basename().to_lower().replace(" - ", "_").replace(" ", "_") + ".m4a"


func _process(_delta: float) -> void:
	if playing:
		_tell_volume()


func _exit_tree() -> void:
	stop()


func play() -> void:
	var path := stream.resource_name if stream != null else ""
	if not files().has(path):
		stop()
		return
	playing = true
	_tell_volume()
	_tell("play", [files()[path]])


func stop() -> void:
	if playing:
		playing = false
		_tell("stop", [])


## The buses do not reach the page, so their volumes go along.
func _tell_volume() -> void:
	var linear := db_to_linear(volume_db)
	var at := AudioServer.get_bus_index(bus)
	while at >= 0:
		linear *= 0.0 if AudioServer.is_bus_mute(at) else db_to_linear(AudioServer.get_bus_volume_db(at))
		at = AudioServer.get_bus_index(AudioServer.get_bus_send(at)) if at > 0 else -1
	if linear < SILENCE:
		linear = 0.0
	if _told < 0.0 or not is_equal_approx(linear, _told):
		_told = linear
		_tell("volume", [linear])


func _tell(what: String, args: Array) -> void:
	var told := PackedStringArray([JSON.stringify(String(name))])
	for arg: Variant in args:
		told.append(JSON.stringify(arg))
	page.call("window.gr8Music.%s(%s)" % [what, ", ".join(told)])
