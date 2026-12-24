class_name BossSfx
extends Node3D
## The voice of one boss whose every sound has a place and a rank. Sounds come from where they happen. A heavy one pushes
## the heavy one before it down, so that two never add up to mud, and a wind-up is let go when its move is cut.
## A boss extends it, hands over its table of cues in _init and plays them by name.

## WINDUP goes when the move is cut, HEAVY gives way to the next HEAVY, WARNING is never dropped, BROOD is of what the boss
## called and stays under it, BODY is what it sounds like at rest and is left out while much else is heard.
enum Kind { WINDUP, HEAVY, PLAIN, WARNING, BROOD, BODY }

## More than this many voices at work and it is not heard to breathe or walk.
const BUSY := 4
## Seconds a wind-up takes to go, and the loudness it goes to.
const LET_GO := 0.12
const SILENT := -60.0
## Metres it is heard in full, and at all.
const NEAR := 34.0
const FAR := 160.0

## Cue -> [Kind, dB, takes: 0 for one file by the name of the cue, or how many files name_1, name_2...], and their folder.
var _cues: Dictionary[StringName, Array] = {}
var _folder := ""
var _voice_count := 12
## Cues heard all over the field alike.
var _flat_cues: Array[StringName] = []
## Real seconds before one of these is heard again.
var _gaps: Dictionary[StringName, float] = {}
## dB an earlier heavy blow is pushed down by.
var _yields := 12.0
## Share a sound is higher or lower than the last one of its cue, and the least and the most a pace may do.
var _pitch_spread := 0.04
var _paces := Vector2(0.6, 1.6)
## Metres over the point given that it sounds from.
var _height := 2.0
## Game seconds between two sounds at rest.
var _idle_pause := Vector2(3.5, 6.5)

var _rng := RandomNumberGenerator.new()
var _voices: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
## Player -> the cue it plays.
var _playing: Dictionary[Node, StringName] = {}
var _next_idle := 2.0
var _clock := 0.0
var _next_at: Dictionary[StringName, float] = {}

static var _streams: Dictionary[String, AudioStream] = {}


func _init() -> void:
	name = "Voice"
	top_level = true
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	for i in _voice_count:
		_voices.append(new_player())
	for i in (0 if _flat_cues.is_empty() else 2):
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		_flat.append(voice)
	_read_all()


## Now and not in the fight, where a frame would wait for the disk.
func _read_all() -> void:
	for cue in _cues:
		var takes: int = _cues[cue][2]
		if takes == 0:
			stream_of(String(cue))
		for i in takes:
			stream_of("%s_%d" % [cue, i + 1])


func new_player() -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.bus = &"SFX"
	voice.unit_size = NEAR
	voice.max_distance = FAR
	voice.panning_strength = 0.6
	# No muffling with distance: the camera is always far off.
	voice.attenuation_filter_cutoff_hz = 20500.0
	add_child(voice)
	return voice


## pace above 1 plays it faster, for a wind-up that is shorter than the one it was made for.
func play(cue: StringName, at: Vector3, pace: float = 1.0) -> void:
	if not _cues.has(cue) or not is_inside_tree() or _clock < _next_at.get(cue, 0.0):
		return
	if _gaps.has(cue):
		_next_at[cue] = _clock + _gaps[cue]
	var facts := _cues[cue]
	var kind: Kind = facts[0]
	if kind == Kind.BODY and _at_work() > BUSY:
		return
	if kind == Kind.HEAVY:
		_make_way()
	var takes: int = facts[2]
	var stream := stream_of("%s_%d" % [cue, _rng.randi_range(1, takes)] if takes > 0 else String(cue))
	var pitch := clampf(pace, _paces.x, _paces.y) * (1.0 if kind == Kind.WINDUP else _rng.randf_range(1.0 - _pitch_spread, 1.0 + _pitch_spread))
	if _flat_cues.has(cue):
		var flat := _free_flat()
		_playing[flat] = cue
		flat.stream = stream
		flat.volume_db = facts[1]
		flat.pitch_scale = pitch
		flat.play()
		return
	var voice := _free_voice(kind)
	if voice == null:
		return
	_playing[voice] = cue
	voice.stream = stream
	voice.volume_db = facts[1]
	voice.pitch_scale = pitch
	voice.global_position = at + Vector3.UP * _height
	voice.play()


## A file whose name ends in _loop goes round and round.
func stream_of(file: String) -> AudioStream:
	var path := _folder % file
	if not _streams.has(path):
		var stream := load(path) as AudioStream
		if file.ends_with("_loop") and stream is AudioStreamWAV:
			var wav := stream as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		_streams[path] = stream
	return _streams[path]


func _kind_of(voice: Node) -> Kind:
	return _cues[_playing[voice]][0] if _playing.has(voice) else Kind.BODY


func _at_work() -> int:
	return _voices.filter(func(voice: AudioStreamPlayer3D) -> bool: return voice.playing).size()


## One that is silent, else one that only breathes or is of the brood, else the one that has played the longest and warns of
## nothing.
func _free_voice(kind: Kind) -> AudioStreamPlayer3D:
	var oldest: AudioStreamPlayer3D = null
	for voice in _voices:
		if not voice.playing:
			return voice
		var its := _kind_of(voice)
		if its == Kind.WARNING:
			continue
		if its == Kind.BODY or (its == Kind.BROOD and kind != Kind.BROOD):
			return voice
		if oldest == null or voice.get_playback_position() > oldest.get_playback_position():
			oldest = voice
	return oldest if kind != Kind.BODY and kind != Kind.BROOD else null


func _free_flat() -> AudioStreamPlayer:
	for voice in _flat:
		if not voice.playing:
			return voice
	return _flat[0]


func _make_way() -> void:
	for voice in _voices:
		if voice.playing and _kind_of(voice) == Kind.HEAVY and voice.get_playback_position() > 0.08:
			voice.volume_db -= _yields


## The move was cut short: nothing it was winding up to comes any more.
func let_go() -> void:
	if not is_inside_tree():
		return
	for voice in _voices:
		if not voice.playing or _kind_of(voice) != Kind.WINDUP:
			continue
		var fade := create_tween()
		fade.tween_property(voice, ^"volume_db", SILENT, LET_GO)
		fade.tween_callback(voice.stop)


## Its last sound, which has to outlive it.
func fall(level: Node) -> void:
	let_go()
	if not level.is_inside_tree():
		return
	var last := AudioStreamPlayer.new()
	last.bus = &"SFX"
	last.stream = stream_of("fall")
	last.volume_db = _cues[&"fall"][1]
	last.finished.connect(last.queue_free)
	level.add_child(last)
	last.play()


## The boss it is the voice of. Override.
func _speaker() -> DemonBoss:
	return null


## What it sounds like at rest. Override.
func _idle_cue() -> StringName:
	return &"idle"


func _physics_process(delta: float) -> void:
	_clock += delta
	var boss := _speaker()
	if boss == null or boss.is_dead or boss.move != null:
		return
	_next_idle -= delta * TimeManager.arena_scale_for(self)
	if _next_idle > 0.0:
		return
	_next_idle = _rng.randf_range(_idle_pause.x, _idle_pause.y)
	play(_idle_cue(), boss.global_position)
