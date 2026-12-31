class_name MusicLibrary
extends Resource
## Music for each part of the game. Loops should be .ogg at -14 LUFS with loop on in the import
## settings. A missing track plays silence.
## The long tracks of a run are named by path and read when first asked for: the menu plays none of them, and on the web
## they only come with the first run (LevelPacks), or the page plays them and the build has none of them (WebMusicPlayer).

@export_file("*.ogg") var menu_path := ""
@export_file("*.ogg") var prep_path := ""
@export_file("*.ogg") var combat_path := ""
@export_file("*.ogg") var boss_path := ""
@export_file("*.ogg") var run_end_path := ""
@export_file("*.ogg") var winning_outro_path := ""
## Win sting for a cleared wave; nothing plays it at the moment.
@export var win_sting: AudioStream
## Played once when the run is lost (RunEnd).
@export var lose_sting: AudioStream
## Played once when the victory wave is cleared and the victory screen opens; PREP music follows.
@export var victory_sting: AudioStream
## Played once at RunEnd when the run had already passed the victory wave (it ended in endless).
@export var endless_end_sting: AudioStream

## MainMenu, MetaShop and Settings.
var menu: AudioStream:
	get: return _track(&"menu", menu_path)
	set(value): _tracks[&"menu"] = value
## PREP, and after the victory sting.
var prep: AudioStream:
	get: return _track(&"prep", prep_path)
	set(value): _tracks[&"prep"] = value
## COMBAT.
var combat: AudioStream:
	get: return _track(&"combat", combat_path)
	set(value): _tracks[&"combat"] = value
## BOSS_INTRO and BOSS_COMBAT.
var boss: AudioStream:
	get: return _track(&"boss", boss_path)
	set(value): _tracks[&"boss"] = value
## RunEnd, after the lose sting.
var run_end: AudioStream:
	get: return _track(&"run_end", run_end_path)
	set(value): _tracks[&"run_end"] = value
## The film of a won run (WinningOutro).
var winning_outro: AudioStream:
	get: return _track(&"winning_outro", winning_outro_path)
	set(value): _tracks[&"winning_outro"] = value

var _tracks: Dictionary[StringName, AudioStream] = {}


## Reads every track a run can play, so none is read in the middle of a fight.
func read_run_tracks() -> void:
	_track(&"prep", prep_path)
	_track(&"combat", combat_path)
	_track(&"boss", boss_path)
	_track(&"run_end", run_end_path)
	_track(&"winning_outro", winning_outro_path)


## True for the track of a fight or of the time between two.
func is_run_track(stream: AudioStream) -> bool:
	return stream != null and stream in [_tracks.get(&"prep"), _tracks.get(&"combat"), _tracks.get(&"boss")]


func _track(id: StringName, path: String) -> AudioStream:
	if not _tracks.has(id):
		var in_page := WebMusicPlayer.track(path)
		if in_page != null:
			_tracks[id] = in_page
			return in_page
		if path.is_empty() or not ResourceLoader.exists(path):
			return null
		_tracks[id] = load(path)
	return _tracks[id]
