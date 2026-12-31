extends Node
## The voices of one Black Dragon. Each moment of a move has a sound of its own: the charge, the blow, what goes on and
## what is left. Hangs on the dragon, so cutting one short leaves the others alone.
## Built by tools/audio/make_black_dragon_sfx.py.

const PATH := "res://audio/sfx/black_dragon/%s.wav"
## Name -> [volume in dB, takes: 1 for a sound with one file, or how many files name_1, name_2 ...].
const CUES: Dictionary[StringName, Array] = {
	&"step": [-11.0, 3], &"idle_breath": [-20.0, 1], &"flap": [-13.0, 2], &"takeoff": [-7.0, 1], &"rage": [-3.0, 1], &"death_cry": [-1.0, 1],
	&"death_fall": [-1.0, 1], &"death_burn": [-5.0, 1], &"death_burst": [-1.0, 1], &"portal_open": [-13.0, 1],
	&"claw_charge": [-10.0, 1], &"claw_hit": [-4.0, 1], &"bite_charge": [-9.0, 1], &"bite_hit": [-3.0, 1],
	&"tail_charge": [-10.0, 1], &"tail_hit": [-4.0, 1], &"wing_beat_charge": [-9.0, 1], &"wing_beat_hit": [-3.5, 1],
	&"black_breath_charge": [-7.0, 1], &"black_breath_hit": [-3.5, 1], &"fire_sweep_charge": [-7.0, 1], &"slice": [-7.0, 3], &"breath_end": [-9.0, 1],
	&"fire_nova_charge": [-6.0, 1], &"fire_nova_hit": [-2.5, 1],
	&"dark_roar_charge": [-6.0, 1], &"dark_roar_hit": [-1.0, 1],
	&"orb_warning": [-14.0, 1], &"orb_launch": [-6.0, 1], &"meteor_fall": [-12.0, 1], &"meteor_hit": [-6.0, 1], &"meteor_hit_small": [-11.0, 2],
	&"spit": [-11.0, 1], &"spit_aimed": [-9.0, 1], &"chase_fire_charge": [-8.0, 1], &"chase_fire_hit": [-4.5, 1], &"drop": [-13.0, 1], &"brake": [-9.0, 1],
	&"dive": [-6.0, 1], &"landing_hit": [-1.0, 1], &"aftershock": [-8.0, 1],
	&"fire_loop": [-9.0, 1], &"jet": [-10.0, 1],
}
## Never cut short with a move: its body, and what has already landed.
const STAYS: Array[StringName] = [&"step", &"idle_breath", &"flap", &"takeoff", &"rage", &"death_cry", &"death_fall", &"death_burn", &"death_burst", &"meteor_hit", &"meteor_hit_small", &"landing_hit", &"aftershock"]
const VOICES := 10
const FADE_TIME := 0.18
## In its last stage every blow is lower, with one more layer of bass under it.
const RAGE_PITCH := 0.9
const RAGE_DB := -9.0

static var _streams: Dictionary[String, AudioStream] = {}

var _rng := RandomNumberGenerator.new()
var _voices: Array[AudioStreamPlayer] = []
var _what: Dictionary[AudioStreamPlayer, StringName] = {}
var _loop: AudioStreamPlayer
var _loop_left := INF
var _fade: Tween
var _raging := false
var _last_take := 0


func _init() -> void:
	name = "Voices"
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		_voices.append(voice)
	_loop = AudioStreamPlayer.new()
	_loop.bus = &"SFX"
	add_child(_loop)
	_read_all()


## Now and not in the fight, where a frame would wait for the disk.
func _read_all() -> void:
	for cue in CUES:
		var takes: int = CUES[cue][1]
		if takes == 1:
			_stream(String(cue))
			continue
		for i in takes:
			_stream("%s_%d" % [cue, i + 1])


func _process(delta: float) -> void:
	if _loop_left == INF:
		return
	_loop_left -= delta * TimeManager.arena_scale_for(self)
	if _loop_left <= 0.0:
		end_loop()
		# A co-op player's machine hears the end from the server.
		if not CoopMode.is_client():
			play(&"breath_end")


## A move without a sound of that name is silent.
func play(cue: StringName) -> void:
	CoopMode.act_out(get_parent(), &"hear", [cue])
	if not CUES.has(cue) or not is_inside_tree():
		return
	_say(cue, CUES[cue][0], 1.0)
	if _raging and String(cue).ends_with("_hit"):
		_say(&"aftershock", RAGE_DB, 0.8)


func _say(cue: StringName, db: float, pitch: float) -> void:
	var voice := _free_voice()
	voice.stream = _take(cue)
	voice.volume_db = db
	voice.pitch_scale = pitch * (RAGE_PITCH if _raging else 1.0) * _rng.randf_range(0.96, 1.04)
	voice.play()
	_what[voice] = cue


## Another take than the last one.
func _take(cue: StringName) -> AudioStream:
	var takes: int = CUES[cue][1]
	if takes == 1:
		return _stream(String(cue))
	_last_take = (_last_take + _rng.randi_range(1, takes - 1)) % takes
	return _stream("%s_%d" % [cue, _last_take + 1])


static func _stream(file: String) -> AudioStream:
	if not _streams.has(file):
		_streams[file] = load(PATH % file) as AudioStream
	return _streams[file]


## One that is silent, or the one that has been speaking longest.
func _free_voice() -> AudioStreamPlayer:
	for i in _voices.size():
		if not _voices[i].playing:
			var idle := _voices[i]
			_voices.remove_at(i)
			_voices.append(idle)
			return idle
	var oldest: AudioStreamPlayer = _voices.pop_front()
	_voices.append(oldest)
	return oldest


func step() -> void:
	play(&"step")


func rage() -> void:
	CoopMode.act_out(self, &"rage", [])
	_raging = true
	play(&"rage")


## The fire of a breath for so many seconds, and its end.
func pour(seconds: float) -> void:
	CoopMode.act_out(self, &"pour", [seconds])
	loop(&"fire_loop")
	_loop_left = seconds


## Goes round and round until end_loop().
func loop(cue: StringName) -> void:
	CoopMode.act_out(self, &"loop", [cue])
	if _fade != null:
		_fade.kill()
	var stream := _stream(String(cue)).duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	_loop_left = INF
	_loop.stream = stream
	_loop.volume_db = CUES[cue][0]
	_loop.pitch_scale = RAGE_PITCH if _raging else 1.0
	_loop.play()


func end_loop() -> void:
	CoopMode.act_out(self, &"end_loop", [])
	_loop_left = INF
	if not _loop.playing or not is_inside_tree():
		return
	_fade = create_tween()
	_fade.tween_property(_loop, ^"volume_db", -60.0, FADE_TIME)
	_fade.tween_callback(_loop.stop)


## The move was cut short: what belongs to it falls silent.
func hush() -> void:
	CoopMode.act_out(self, &"hush", [])
	end_loop()
	for voice in _voices:
		if voice.playing and not STAYS.has(_what.get(voice, &"")):
			voice.stop()
