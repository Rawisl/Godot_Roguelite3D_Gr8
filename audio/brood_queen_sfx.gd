class_name BroodQueenSfx
extends Node3D
## The voice of one Brood Queen: every sound of her moves (BroodQueen.say), of her steps, her wings, her eggs and of the
## ground she leaves burning. Sounds come from where they happen. A heavy one pushes the heavy one before it down, a wind-up
## is let go when its move is cut, and what burns or blows on for seconds is a loop that fades out.
## Made by tools/audio/make_brood_queen_sfx.py.

## WINDUP goes when the move is cut, HEAVY gives way to the next HEAVY, BROOD is an egg or a whelp and stays under her,
## BODY is what she sounds like at rest and is left out while much else is heard.
enum Kind { WINDUP, HEAVY, PLAIN, BROOD, BODY }

const FOLDER := "res://audio/sfx/brood_queen/%s.wav"
## Name of a sound -> [kind, volume in dB, takes (0 for a single file of that name)]
const CUES: Dictionary[StringName, Array] = {
	&"claw_windup": [Kind.WINDUP, -9.0, 0], &"claw_impact": [Kind.HEAVY, -4.0, 0],
	&"tail_windup": [Kind.WINDUP, -8.0, 0], &"tail_swing": [Kind.PLAIN, -5.0, 0], &"tail_impact": [Kind.HEAVY, -2.0, 0],
	&"breath_windup": [Kind.WINDUP, -7.0, 0], &"breath_fire": [Kind.HEAVY, -1.0, 0],
	&"nest_open": [Kind.WINDUP, -7.0, 0], &"egg_throw": [Kind.PLAIN, -10.0, 0], &"egg_land": [Kind.PLAIN, -7.0, 0],
	&"egg_wake": [Kind.BROOD, -17.0, 0], &"egg_break": [Kind.BROOD, -14.0, 0], &"hatch": [Kind.BROOD, -9.0, 0],
	&"kindle_windup": [Kind.WINDUP, -7.0, 0], &"nest_blast": [Kind.HEAVY, -5.0, 0],
	&"clutch_windup": [Kind.WINDUP, -5.0, 0], &"clutch_link": [Kind.HEAVY, -2.0, 0],
	&"call_roar": [Kind.WINDUP, -3.0, 0], &"portal_open": [Kind.PLAIN, -9.0, 0], &"whelp_out": [Kind.BROOD, -9.0, 0], &"portal_close": [Kind.PLAIN, -7.0, 0],
	&"cover_windup": [Kind.WINDUP, -9.0, 0], &"ward_up": [Kind.PLAIN, -8.0, 0], &"ward_hit": [Kind.PLAIN, -9.0, 0], &"ward_break": [Kind.PLAIN, -9.0, 0],
	&"devour_windup": [Kind.WINDUP, -7.0, 0], &"bite": [Kind.HEAVY, -3.0, 0], &"feed": [Kind.PLAIN, -10.0, 0],
	&"take_off": [Kind.WINDUP, -4.0, 0], &"wing_beat": [Kind.PLAIN, -12.0, 3], &"drop_fall": [Kind.PLAIN, -15.0, 0], &"drop_land": [Kind.PLAIN, -9.0, 0], &"land": [Kind.HEAVY, -3.0, 0],
	&"wrath_up": [Kind.PLAIN, -7.0, 0], &"wrath_full": [Kind.HEAVY, -2.0, 0], &"wrath_blow": [Kind.PLAIN, -9.0, 0],
	&"step": [Kind.BODY, -15.0, 3], &"idle": [Kind.BODY, -15.0, 2], &"fall": [Kind.HEAVY, -2.0, 0],
}
## Real seconds before one of these is heard again.
const GAPS: Dictionary[StringName, float] = {&"ward_hit": 0.12, &"egg_wake": 0.3, &"egg_break": 0.4, &"hatch": 0.1, &"nest_blast": 0.05, &"drop_land": 0.08}
const BURN := &"burn_loop"
const WIND := &"wind_loop"
const BURN_DB := -17.0
const WIND_DB := -15.0
## Fires that are heard at once; the rest burn without a sound.
const MOST_FIRES := 3
const FADE := 0.4
const VOICES := 14
## More than this many voices at work and she is not heard to breathe or walk.
const BUSY := 4
## dB an earlier heavy blow is pushed down by, and seconds a wind-up takes to go.
const YIELDS := 10.0
const LET_GO := 0.12
const NEAR := 34.0
const FAR := 160.0
const IDLE_PAUSE := Vector2(4.0, 7.5)
const SILENT := -60.0

var _queen: BroodQueen
var _rng := RandomNumberGenerator.new()
var _voices: Array[AudioStreamPlayer3D] = []
var _playing: Dictionary[AudioStreamPlayer3D, StringName] = {}
var _next_idle := 2.5
var _wind: AudioStreamPlayer3D
var _fires: Array[AudioStreamPlayer3D] = []
var _clock := 0.0
var _next_at: Dictionary[StringName, float] = {}

static var _streams: Dictionary[String, AudioStream] = {}


func _init() -> void:
	name = "Voice"
	top_level = true
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	for i in VOICES:
		_voices.append(_player(self))


static func _player(parent: Node) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.bus = &"SFX"
	voice.unit_size = NEAR
	voice.max_distance = FAR
	voice.panning_strength = 0.6
	# No muffling with distance: the camera is always far off.
	voice.attenuation_filter_cutoff_hz = 20500.0
	parent.add_child(voice)
	return voice


func listen_to(queen: BroodQueen) -> void:
	_queen = queen
	var body := queen.body()
	if body == null:
		return
	body.stepped.connect(func(at: Vector3) -> void: play(&"step", at))
	body.wing_beat.connect(func(at: Vector3) -> void: play(&"wing_beat", at))


## pace above 1 plays it faster.
func play(cue: StringName, at: Vector3, pace: float = 1.0) -> void:
	if not CUES.has(cue) or not is_inside_tree() or _clock < _next_at.get(cue, 0.0):
		return
	if GAPS.has(cue):
		_next_at[cue] = _clock + GAPS[cue]
	var facts: Array = CUES[cue]
	var kind: Kind = facts[0]
	if kind == Kind.BODY and _at_work() > BUSY:
		return
	if kind == Kind.HEAVY:
		_make_way()
	var voice := _free_voice(kind)
	if voice == null:
		return
	var takes: int = facts[2]
	_playing[voice] = cue
	voice.stream = _stream_of("%s_%d" % [cue, _rng.randi_range(1, takes)] if takes > 0 else String(cue))
	voice.volume_db = facts[1]
	voice.pitch_scale = pace * (1.0 if kind == Kind.WINDUP else _rng.randf_range(0.95, 1.05))
	voice.global_position = at + Vector3.UP * 1.5
	voice.play()


static func _stream_of(file: String) -> AudioStream:
	if not _streams.has(file):
		var stream := load(FOLDER % file) as AudioStream
		if file.ends_with("_loop") and stream is AudioStreamWAV:
			var wav := stream as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		_streams[file] = stream
	return _streams[file]


## Fire that crackles for as long as the ground burns.
func burn(pool: DemonPool) -> void:
	_fires = _fires.filter(func(fire: Variant) -> bool: return is_instance_valid(fire))
	if _fires.size() >= MOST_FIRES or not is_inside_tree():
		return
	var fire := _player(self)
	fire.global_position = pool.global_position + Vector3.UP
	fire.stream = _stream_of(BURN)
	fire.volume_db = SILENT
	fire.play(_rng.randf() * 2.0)
	_fires.append(fire)
	create_tween().tween_property(fire, ^"volume_db", BURN_DB, FADE)
	pool.tree_exiting.connect(_fade_out.bind(fire, true))


## Air round her while she flies.
func wind(blows: bool) -> void:
	if blows and is_inside_tree():
		if _wind == null:
			_wind = _player(self)
			_wind.stream = _stream_of(WIND)
		_wind.volume_db = SILENT
		_wind.play()
		create_tween().tween_property(_wind, ^"volume_db", WIND_DB, FADE)
	elif _wind != null and _wind.playing:
		_fade_out(_wind, false)


func _fade_out(voice: AudioStreamPlayer3D, for_good: bool) -> void:
	if not is_inside_tree():
		return
	var fade := create_tween()
	fade.tween_property(voice, ^"volume_db", SILENT, FADE)
	fade.tween_callback(voice.queue_free if for_good else voice.stop)


func _kind_of(voice: AudioStreamPlayer3D) -> Kind:
	return CUES[_playing[voice]][0] if _playing.has(voice) else Kind.BODY


func _at_work() -> int:
	return _voices.filter(func(voice: AudioStreamPlayer3D) -> bool: return voice.playing).size()


## One that is silent, else one that only breathes or is of the brood, else the one that has played the longest.
func _free_voice(kind: Kind) -> AudioStreamPlayer3D:
	var oldest: AudioStreamPlayer3D = null
	for voice in _voices:
		if not voice.playing:
			return voice
		if _kind_of(voice) == Kind.BODY or (_kind_of(voice) == Kind.BROOD and kind != Kind.BROOD):
			return voice
		if oldest == null or voice.get_playback_position() > oldest.get_playback_position():
			oldest = voice
	return oldest if kind != Kind.BODY and kind != Kind.BROOD else null


func _make_way() -> void:
	for voice in _voices:
		if voice.playing and _kind_of(voice) == Kind.HEAVY and voice.get_playback_position() > 0.08:
			voice.volume_db -= YIELDS


## The move was cut short: nothing it was winding up to comes any more.
func let_go() -> void:
	wind(false)
	for voice in _voices:
		if not voice.playing or _kind_of(voice) != Kind.WINDUP or not is_inside_tree():
			continue
		var fade := create_tween()
		fade.tween_property(voice, ^"volume_db", SILENT, LET_GO)
		fade.tween_callback(voice.stop)


## Her last sound, which has to outlive her.
func fall(level: Node) -> void:
	let_go()
	if not level.is_inside_tree():
		return
	var last := AudioStreamPlayer.new()
	last.bus = &"SFX"
	last.stream = _stream_of("fall")
	last.volume_db = CUES[&"fall"][1]
	last.finished.connect(last.queue_free)
	level.add_child(last)
	last.play()


func _physics_process(delta: float) -> void:
	_clock += delta
	if _queen == null or _queen.is_dead:
		return
	if _wind != null and _wind.playing:
		_wind.global_position = _queen.global_position + Vector3.UP * 3.0
	if _queen.move != null:
		return
	_next_idle -= delta * TimeManager.arena_scale_for(self)
	if _next_idle > 0.0:
		return
	_next_idle = _rng.randf_range(IDLE_PAUSE.x, IDLE_PAUSE.y)
	play(&"idle", _queen.global_position)
