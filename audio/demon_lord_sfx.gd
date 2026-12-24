class_name DemonLordSfx
extends Node3D
## The voice of one Demon Lord: every sound of its moves (DemonLord.sound), its steps, its heart, and what it does when it
## does nothing. Sounds come from where they happen; the few that fill the whole field are played flat. A blow in the low
## range pushes the one before it down, so that two never add up to mud, and a wind-up is let go when its move is cut.
## Made by tools/audio/make_demon_lord_sfx.py.

## WINDUP goes when the move is cut, HEAVY gives way to the next HEAVY, WARNING is never dropped, BODY is what it sounds
## like at rest and is left out while much else is heard.
enum Kind { WINDUP, HEAVY, PLAIN, WARNING, BODY }

const FOLDER := "res://audio/sfx/demon_lord/%s.wav"
## Name of a sound -> [kind, volume in dB, takes (0 for a single file of that name)]
const CUES: Dictionary[StringName, Array] = {
	&"sword_windup": [Kind.WINDUP, -7.0, 0], &"sword_windup_light": [Kind.WINDUP, -8.0, 0], &"cleave_swing": [Kind.PLAIN, -5.0, 0],
	&"sweep_swing": [Kind.PLAIN, -4.0, 0], &"fist_swing": [Kind.PLAIN, -7.0, 0], &"cleave_impact": [Kind.HEAVY, -2.0, 0],
	&"sweep_end": [Kind.PLAIN, -6.0, 0], &"fists_windup": [Kind.WINDUP, -8.0, 0], &"fists_impact": [Kind.HEAVY, -2.0, 0],
	&"chain_windup": [Kind.WINDUP, -8.0, 0], &"chain_throw": [Kind.PLAIN, -5.0, 0], &"chain_hit": [Kind.PLAIN, -4.0, 0],
	&"chain_miss": [Kind.PLAIN, -6.0, 0], &"plant_windup": [Kind.WINDUP, -6.0, 0], &"plant_impact": [Kind.HEAVY, -1.0, 0],
	&"throne_fire": [Kind.PLAIN, -11.0, 0],
	&"gate_cast": [Kind.WINDUP, -8.0, 0], &"gate_open": [Kind.PLAIN, -6.0, 0], &"gate_spawn": [Kind.PLAIN, -7.0, 0],
	&"gate_close": [Kind.PLAIN, -7.0, 0], &"drain_cast": [Kind.WINDUP, -8.0, 0], &"soul_fly": [Kind.PLAIN, -13.0, 0],
	&"soul_absorb": [Kind.PLAIN, -7.0, 0], &"dragon_cast": [Kind.WINDUP, -4.0, 0], &"dragon_pass": [Kind.HEAVY, -3.0, 0],
	&"dragon_end": [Kind.PLAIN, -8.0, 0], &"double_cast": [Kind.WINDUP, -9.0, 0], &"double_appear": [Kind.PLAIN, -13.0, 0],
	&"double_true": [Kind.PLAIN, -5.0, 0], &"double_cut": [Kind.PLAIN, -9.0, 0], &"double_vanish": [Kind.PLAIN, -9.0, 0],
	&"chains_cast": [Kind.WINDUP, -8.0, 0], &"chains_fall": [Kind.HEAVY, -4.0, 0], &"cage_lock": [Kind.PLAIN, -6.0, 0],
	&"cage_bolt_1": [Kind.HEAVY, -5.0, 0], &"cage_bolt_2": [Kind.HEAVY, -4.0, 0], &"cage_bolt_3": [Kind.HEAVY, -2.5, 0],
	&"chains_up": [Kind.PLAIN, -9.0, 0], &"brood_cast": [Kind.WINDUP, -9.0, 0], &"egg_fall": [Kind.WARNING, -9.0, 0],
	&"egg_land": [Kind.PLAIN, -6.0, 0],
	&"wing_windup": [Kind.WINDUP, -7.0, 0], &"wing_beat": [Kind.PLAIN, -5.0, 0], &"wing_dash": [Kind.PLAIN, -5.0, 0],
	&"wing_close": [Kind.PLAIN, -6.0, 0], &"leap_air": [Kind.WINDUP, -9.0, 0], &"pounce_impact": [Kind.HEAVY, -1.0, 0],
	&"kneel": [Kind.PLAIN, -6.0, 0], &"breath": [Kind.PLAIN, -12.0, 0], &"eye_windup": [Kind.WINDUP, -7.0, 0],
	&"eye_open": [Kind.PLAIN, -8.0, 0], &"eye_lock": [Kind.WINDUP, -10.0, 0], &"eye_hit": [Kind.HEAVY, -2.0, 0],
	&"eye_close": [Kind.PLAIN, -7.0, 0], &"ruin_start": [Kind.WARNING, -2.0, 0], &"ruin_blast": [Kind.HEAVY, -4.0, 0],
	&"ruin_last": [Kind.HEAVY, 0.0, 0], &"power_return": [Kind.PLAIN, -7.0, 0],
	&"armour_crack": [Kind.PLAIN, -4.0, 0], &"armour_burst": [Kind.WARNING, -2.0, 0], &"plate_clank": [Kind.PLAIN, -11.0, 0],
	&"body_opens": [Kind.PLAIN, -4.0, 0], &"wings_out": [Kind.WARNING, -1.0, 0], &"fall": [Kind.WARNING, -2.0, 0],
	&"fall_body": [Kind.HEAVY, -1.0, 0], &"burn_out": [Kind.PLAIN, -3.0, 0],
	&"step_armour": [Kind.BODY, -13.0, 3], &"step_rite": [Kind.BODY, -15.0, 3], &"step_flesh": [Kind.BODY, -12.0, 3],
	&"idle_armour": [Kind.BODY, -15.0, 0], &"idle_rite": [Kind.BODY, -15.0, 0], &"idle_flesh": [Kind.BODY, -14.0, 0],
	&"heart": [Kind.BODY, -14.0, 0],
}
## Heard all over the field alike.
const FLAT: Array[StringName] = [&"armour_burst", &"wings_out", &"ruin_start", &"ruin_last", &"eye_hit"]
## By stage.
const STEPS: Array[StringName] = [&"step_armour", &"step_rite", &"step_flesh"]
const IDLES: Array[StringName] = [&"idle_armour", &"idle_rite", &"idle_flesh"]
## The sound of a limb on its way, by the pose that is thrown.
const SWINGS: Dictionary[StringName, StringName] = {&"strike": &"cleave_swing", &"sweep": &"sweep_swing", &"slam": &"fist_swing"}
const VOICES := 12
## More than this many voices at work and it is not heard to breathe or walk.
const BUSY := 4
## dB an earlier heavy blow is pushed down by, and seconds a wind-up takes to go.
const YIELDS := 12.0
const LET_GO := 0.12
## Metres it is heard in full, and at all.
const NEAR := 34.0
const FAR := 160.0
## Game seconds between two sounds at rest.
const IDLE_PAUSE := Vector2(3.5, 6.5)

var _lord: DemonLord
var _rng := RandomNumberGenerator.new()
var _voices: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
## Player -> the cue it plays.
var _playing: Dictionary[Node, StringName] = {}
var _next_idle := 2.0

static var _streams: Dictionary[String, AudioStream] = {}


func _init() -> void:
	name = "Voice"
	top_level = true
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = &"SFX"
		voice.unit_size = NEAR
		voice.max_distance = FAR
		voice.panning_strength = 0.6
		# No muffling with distance: the camera is always far off.
		voice.attenuation_filter_cutoff_hz = 20500.0
		add_child(voice)
		_voices.append(voice)
	for i in 2:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		_flat.append(voice)


## Its body tells it when a foot falls, a limb is thrown or its heart beats.
func listen_to(lord: DemonLord) -> void:
	_lord = lord
	var model := lord.model()
	model.stepped.connect(func() -> void: play(STEPS[clampi(lord.stage, 1, 3) - 1], lord.global_position))
	model.heart_beat.connect(func() -> void:
		if lord.move == null:
			play(&"heart", lord.global_position))
	model.swung.connect(func(pose: StringName) -> void:
		if SWINGS.has(pose):
			play(SWINGS[pose], lord.global_position))
	model.plate_fell.connect(func(at: Vector3) -> void: play(&"plate_clank", at))


## pace above 1 plays it faster, for a wind-up that is shorter than the one it was made for.
func play(cue: StringName, at: Vector3, pace: float = 1.0) -> void:
	if not CUES.has(cue) or not is_inside_tree():
		return
	var facts: Array = CUES[cue]
	var kind: Kind = facts[0]
	if kind == Kind.BODY and _at_work() > BUSY:
		return
	if kind == Kind.HEAVY:
		_make_way()
	var stream := _stream_of(cue, facts[2])
	var pitch := clampf(pace, 0.6, 1.6) * (1.0 if kind == Kind.WINDUP else _rng.randf_range(0.96, 1.04))
	if FLAT.has(cue):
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
	voice.global_position = at + Vector3.UP * 2.0
	voice.play()


func _stream_of(cue: StringName, takes: int) -> AudioStream:
	var file := "%s_%d" % [cue, _rng.randi_range(1, takes)] if takes > 0 else String(cue)
	if not _streams.has(file):
		_streams[file] = load(FOLDER % file)
	return _streams[file]


func _kind_of(voice: Node) -> Kind:
	return CUES[_playing[voice]][0] if _playing.has(voice) else Kind.BODY


func _at_work() -> int:
	return _voices.filter(func(voice: AudioStreamPlayer3D) -> bool: return voice.playing).size()


## One that is silent, else one that only breathes, else the one that has played the longest and warns of nothing.
func _free_voice(kind: Kind) -> AudioStreamPlayer3D:
	var oldest: AudioStreamPlayer3D = null
	for voice in _voices:
		if not voice.playing:
			return voice
		if _kind_of(voice) == Kind.WARNING:
			continue
		if _kind_of(voice) == Kind.BODY:
			return voice
		if oldest == null or voice.get_playback_position() > oldest.get_playback_position():
			oldest = voice
	return oldest if kind != Kind.BODY else null


func _free_flat() -> AudioStreamPlayer:
	for voice in _flat:
		if not voice.playing:
			return voice
	return _flat[0]


func _make_way() -> void:
	for voice in _voices:
		if voice.playing and _kind_of(voice) == Kind.HEAVY and voice.get_playback_position() > 0.08:
			voice.volume_db -= YIELDS


## The move was cut short: nothing it was winding up to comes any more.
func let_go() -> void:
	for voice in _voices:
		if not voice.playing or _kind_of(voice) != Kind.WINDUP:
			continue
		var fade := create_tween()
		fade.tween_property(voice, ^"volume_db", -50.0, LET_GO)
		fade.tween_callback(voice.stop)


## Its last sound, which has to outlive it.
func fall(level: Node) -> void:
	let_go()
	var last := AudioStreamPlayer.new()
	last.bus = &"SFX"
	last.stream = _stream_of(&"fall", 0)
	last.volume_db = CUES[&"fall"][1]
	last.finished.connect(last.queue_free)
	level.add_child(last)
	last.play()


func _physics_process(delta: float) -> void:
	if _lord == null or _lord.is_dead or _lord.move != null:
		return
	_next_idle -= delta * TimeManager.arena_scale_for(self)
	if _next_idle > 0.0:
		return
	_next_idle = _rng.randf_range(IDLE_PAUSE.x, IDLE_PAUSE.y)
	play(IDLES[clampi(_lord.stage, 1, 3) - 1], _lord.global_position)
