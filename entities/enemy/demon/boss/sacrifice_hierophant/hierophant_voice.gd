class_name HierophantVoice
extends Node3D
## What the Sacrifice Hierophant sounds like. Each sound comes from where it happens: its breast, a hand, the ground of a
## blow. It stands beside the boss, so that the last sounds end when the boss is gone. The sounds, their loudness and how
## often they may repeat are in audio/hierophant_sfx.tres.

const LIBRARY := preload("res://audio/hierophant_sfx.tres")
const MOST_VOICES := 16
## Metres the sounds are as loud as they were made, and the farthest they carry: the camera is some twenty metres up.
const NEAR := 26.0
const FAR := 90.0

var _entries: Dictionary[StringName, SfxEntry] = {}
var _voices: Array[AudioStreamPlayer3D] = []
var _next: Dictionary[StringName, float] = {}
var _clock := 0.0
var _dice := RandomNumberGenerator.new()


## Not in _ready: it enters the tree after its boss, and a stage may have told it by then to go on through the pause.
func _init() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	for entry in LIBRARY.entries:
		_entries[entry.id] = entry


## Plays a sound at a point. pitch and louder (in dB) let one sound grow over a row of blows. False when it was held back.
func play(id: StringName, at: Vector3, pitch: float = 1.0, louder: float = 0.0) -> bool:
	var entry: SfxEntry = _entries.get(id)
	if entry == null:
		push_warning("HierophantVoice: no sound for '%s'" % id)
		return false
	if _clock < _next.get(id, 0.0):
		return false
	var voice := _free_voice()
	if voice == null:
		return false
	_next[id] = _clock + entry.min_gap
	voice.stream = entry.pick_stream()
	voice.bus = entry.bus
	voice.volume_db = entry.volume_db + louder
	voice.pitch_scale = maxf(pitch * _dice.randf_range(0.96, 1.04), 0.05)
	voice.global_position = at
	voice.play()
	return true


func _free_voice() -> AudioStreamPlayer3D:
	for voice in _voices:
		if not voice.playing:
			return voice
	if _voices.size() >= MOST_VOICES:
		return null
	var voice := AudioStreamPlayer3D.new()
	voice.unit_size = NEAR
	voice.max_distance = FAR
	voice.attenuation_filter_db = 0.0
	voice.panning_strength = 0.5
	add_child(voice)
	_voices.append(voice)
	return voice


func _process(delta: float) -> void:
	_clock += delta


## Goes when the last sound has ended.
func leave() -> void:
	get_tree().create_timer(3.0, false).timeout.connect(queue_free)
