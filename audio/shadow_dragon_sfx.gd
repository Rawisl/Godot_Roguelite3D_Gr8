extends Node3D
## The voice of the Shadow Dragon. Every sound comes from the side of the screen its maker is on, the breath of the false
## copies too, so the player hears that something is standing there. The sounds are made by
## tools/audio/make_shadow_dragon_sfx.py with their echoes in them.

const FOLDER := "res://audio/sfx/shadow_dragon/"
## Cue -> [file, or the start of the names of its takes, how many takes, volume in dB].
const CUES: Dictionary[StringName, Array] = {
	&"footstep": ["footstep_", 3, -15.0], &"wing_open": ["wing_open", 0, -8.0], &"wing_close": ["wing_close", 0, -13.0],
	&"roar_short": ["roar_short", 0, -4.0], &"roar_eclipse": ["roar_eclipse", 0, -2.0],
	&"charge": ["charge", 0, -9.0], &"dissolve": ["dissolve", 0, -6.0], &"dive": ["dive", 0, -5.0], &"underground": ["underground", 0, -7.0],
	&"emerge": ["emerge", 0, -4.0], &"dash": ["dash", 0, -3.0], &"slash": ["slash", 0, -6.0], &"rift": ["rift", 0, -9.0],
	&"rift_burst": ["rift_burst", 0, -4.0], &"tie": ["tie", 0, -9.0], &"snap": ["snap", 0, -5.0], &"hand": ["hand", 0, -8.0],
	&"grab": ["grab", 0, -4.0], &"bind": ["bind", 0, -5.0], &"bite": ["bite", 0, -4.0],
	&"eclipse_end": ["eclipse_end", 0, -7.0],
	&"death_cry": ["death_cry", 0, -2.0], &"death_fall": ["death_fall", 0, -3.0], &"death_unmake": ["death_unmake", 0, -4.0], &"death_end": ["death_end", 0, -2.0],
}
const IDLE_BREATH := preload("res://audio/sfx/shadow_dragon/idle_breath.wav")
const FALSE_BREATH := preload("res://audio/sfx/shadow_dragon/false_breath.wav")
const MIST_LOOP := preload("res://audio/sfx/shadow_dragon/mist_loop.wav")
const ECLIPSE_LOOP := preload("res://audio/sfx/shadow_dragon/eclipse_loop.wav")
## Those that stop when the move they belong to is cut short.
const CUT_SHORT: Array[StringName] = [&"charge", &"dissolve", &"dive", &"underground", &"tie"]
const VOICES := 7
## The same cue again within so many seconds is one too many.
const LEAST_GAP := 0.05

## Real seconds from one breath to the next, and its volume; that of a copy is lower still.
@export var breath_gap: float = 3.4
@export var breath_db: float = -16.0
@export var false_breath_db: float = -19.0
@export var loop_db: float = -11.0
@export var pour_db: float = -4.0
## Seconds the sound of a breath takes to come up and to go.
@export var pour_in: float = 0.15
@export var pour_out: float = 0.35

var _voices: Array[AudioStreamPlayer3D] = []
var _playing: Array[StringName] = []
var _streams: Dictionary[StringName, Array] = {}
var _next := 0
var _clock := 0.0
var _last_at: Dictionary[StringName, float] = {}
var _breath: AudioStreamPlayer3D
var _loop: AudioStreamPlayer3D
var _pour: AudioStreamPlayer3D
var _pours := false
var _pour_share := 0.0
var _to_breath := 1.0
var _breathes := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for i in VOICES:
		_voices.append(_new_player(self))
		_playing.append(&"")
	_breath = _new_player(self)
	_breath.stream = IDLE_BREATH
	_breath.volume_db = breath_db
	_loop = _new_player(self)
	_loop.stream = _looped(ECLIPSE_LOOP)
	_loop.volume_db = loop_db
	_pour = _new_player(self)
	_pour.stream = _looped(MIST_LOOP)
	for cue_name in CUES:
		var takes: Array[AudioStream] = []
		var entry: Array = CUES[cue_name]
		if entry[1] == 0:
			takes.append(load(FOLDER + entry[0] + ".wav"))
		for i in entry[1] as int:
			takes.append(load("%s%s%d.wav" % [FOLDER, entry[0], i + 1]))
		_streams[cue_name] = takes


## Heard from its side of the screen, as loud from anywhere: the camera stands far off.
static func _new_player(parent: Node) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.bus = &"SFX"
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.attenuation_filter_cutoff_hz = 20500.0
	player.panning_strength = 1.4
	player.position = Vector3.UP * 2.0
	parent.add_child(player)
	return player


static func _looped(stream: AudioStreamWAV) -> AudioStreamWAV:
	var loop := stream.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	return loop


func cue(cue_name: StringName, pitch: float = 1.0) -> void:
	CoopMode.act_out(get_parent(), &"hear", [cue_name, pitch])
	if not is_inside_tree() or _clock - _last_at.get(cue_name, -1.0) < LEAST_GAP:
		return
	_last_at[cue_name] = _clock
	_next = _free_voice()
	var player := _voices[_next]
	var takes := _streams[cue_name]
	player.stream = takes[randi() % takes.size()]
	player.volume_db = CUES[cue_name][2]
	player.pitch_scale = pitch * randf_range(0.95, 1.05)
	player.play()
	_playing[_next] = cue_name


## A cue once from somewhere else than the dragon.
func cue_from(who: Node3D, cue_name: StringName) -> void:
	CoopMode.act_out(self, &"cue_from", [who, cue_name])
	var player := _new_player(who)
	var takes := _streams[cue_name]
	player.stream = takes[randi() % takes.size()]
	player.volume_db = CUES[cue_name][2]
	player.pitch_scale = randf_range(0.95, 1.05)
	player.finished.connect(player.queue_free)
	player.play()


## One that is silent, else the one after the last.
func _free_voice() -> int:
	for i in VOICES:
		if not _voices[i].playing:
			return i
	return (_next + 1) % VOICES


## The move is cut short: what announced it stops.
func hush() -> void:
	CoopMode.act_out(self, &"hush", [])
	for i in VOICES:
		if CUT_SHORT.has(_playing[i]):
			_voices[i].stop()


func breathe() -> void:
	_breathes = true


## A false copy breathes too, through a wall and from where it stands, until it is gone.
func breathe_from(copy: Node3D) -> void:
	CoopMode.act_out(self, &"breathe_from", [copy])
	var player := _new_player(copy)
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.stream = _looped(FALSE_BREATH)
	player.volume_db = false_breath_db
	player.pitch_scale = randf_range(0.88, 1.12)
	player.play(randf() * 2.0)


## The breath that pours, for as long as it does.
func pour(on: bool) -> void:
	CoopMode.act_out(self, &"pour", [on])
	_pours = on
	if on and not _pour.playing:
		_pour.volume_db = -60.0
		_pour.play()


func _tick_pour(delta: float) -> void:
	if not _pour.playing:
		return
	_pour_share = move_toward(_pour_share, 1.0 if _pours else 0.0, delta / (pour_in if _pours else pour_out))
	_pour.volume_db = pour_db + linear_to_db(maxf(_pour_share, 0.001))
	if _pour_share <= 0.0 and not _pours:
		_pour.stop()


## The low sound under the eclipse, and the light coming back after it.
func eclipse(on: bool) -> void:
	if on == _loop.playing:
		return
	if on:
		_loop.play()
		return
	_loop.stop()
	cue(&"eclipse_end")


func _process(delta: float) -> void:
	_clock += delta
	_tick_pour(delta)
	if not _breathes:
		return
	var dragon := get_parent() as Enemy
	if dragon == null or dragon.is_dead or not dragon.visible:
		if dragon != null and dragon.is_dead:
			_loop.stop()
		return
	_to_breath -= delta
	if _to_breath <= 0.0:
		_to_breath = breath_gap * randf_range(0.9, 1.2)
		_breath.pitch_scale = randf_range(0.94, 1.06)
		_breath.play()
