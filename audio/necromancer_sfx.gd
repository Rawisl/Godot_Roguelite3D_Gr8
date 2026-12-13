extends Node
## Shared by the levels and lab. The boss publishes timing, and this node owns the voices so
## tails can finish after the boss dies. The SFX bus keeps the game's audio settings.

const CUES := {
	&"charge": {label = "Tụ phép", path = "res://audio/sfx/necromancer/charge.wav", db = -6.0},
	&"laser": {label = "Tia phép", path = "res://audio/sfx/necromancer/laser.wav", db = -3.0},
	&"big_charge": {label = "Tụ đại pháo", path = "res://audio/sfx/necromancer/big_charge.wav", db = -5.0},
	&"big_laser": {label = "Tia hủy diệt", path = "res://audio/sfx/necromancer/big_laser.wav", db = -2.0},
	&"shield": {label = "Dựng khiên", path = "res://audio/sfx/necromancer/shield.wav", db = -5.0},
	&"meteor": {label = "Thiên thạch rơi", path = "res://audio/sfx/necromancer/meteor.wav", db = -8.0},
	&"impact": {label = "Nổ chạm đất", path = "res://audio/sfx/necromancer/impact.wav", db = -5.0},
	&"star": {label = "Mưa sao", path = "res://audio/sfx/necromancer/star.wav", db = -9.0},
	&"summon": {label = "Triệu hồi", path = "res://audio/sfx/necromancer/summon.wav", db = -4.0},
	&"phantom": {label = "Gọi bóng ma", path = "res://audio/sfx/necromancer/phantom.wav", db = -5.0},
	&"slash": {label = "Bóng ma chém", path = "res://audio/sfx/necromancer/slash.wav", db = -5.0},
	&"slam": {label = "Bóng ma giáng", path = "res://audio/sfx/necromancer/slam.wav", db = -3.0},
	&"poison": {label = "Mây độc", path = "res://audio/sfx/necromancer/poison.wav", db = -5.0},
	&"teleport": {label = "Dịch chuyển", path = "res://audio/sfx/necromancer/teleport.wav", db = -5.0},
	&"vortex": {label = "Xoáy hút", path = "res://audio/sfx/necromancer/vortex.wav", db = -5.0},
	&"revive": {label = "Hồi sinh", path = "res://audio/sfx/necromancer/revive.wav", db = -3.0},
	&"column": {label = "Cột phép rơi", path = "res://audio/sfx/necromancer/column.wav", db = -8.0},
	&"wave": {label = "Sóng xung kích", path = "res://audio/sfx/necromancer/wave.wav", db = -5.0},
	&"death": {label = "Boss tan biến", path = "res://audio/sfx/necromancer/death.wav", db = -3.0},
	&"glitch": {label = "Nhiễu đầu wave ẩn", path = "res://audio/sfx/necromancer/glitch.wav", db = -6.0},
}

const DEFAULT_VOLUME := 0.5
const MAX_VOICES := 8
## Match the boss's physics clock through pauses and game speed changes.
const MIN_GAP := {&"star": 0.15, &"column": 0.185, &"impact": 0.095}
const VARY_PITCH := [&"star", &"meteor", &"impact", &"column", &"slash", &"wave"]

var _volume := DEFAULT_VOLUME
var _muted := false
var _streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_allowed := {}
var _elapsed := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	EventBus.hidden_wave_started.connect(_on_hidden_wave_started)
	EventBus.enemy_spawned.connect(_on_enemy_spawned)


func _physics_process(delta: float) -> void:
	_elapsed += delta


func _on_hidden_wave_started(_duration: float) -> void:
	play_cue(&"glitch")


func _on_enemy_spawned(enemy: Node) -> void:
	if enemy is Necromancer and not enemy.sound_cue.is_connected(play_cue):
		enemy.sound_cue.connect(play_cue)


func play_cue(cue: StringName) -> void:
	if cue == &"cancel":
		stop_all()
		return
	if _muted or _volume == 0.0 or not CUES.has(cue):
		return
	if MIN_GAP.has(cue):
		if _elapsed < _next_allowed.get(cue, 0.0):
			return
		_next_allowed[cue] = _elapsed + MIN_GAP[cue]
	var pitch := _rng.randf_range(0.92, 1.08) if cue in VARY_PITCH else 1.0
	_play(cue, pitch)


func preview(cue: StringName) -> void:
	stop_all()
	if not _muted and _volume > 0.0 and CUES.has(cue):
		_play(cue, 1.0)


func _play(cue: StringName, pitch: float) -> void:
	if not _streams.has(cue):
		_streams[cue] = load(CUES[cue].path)
	var voice := _get_voice()
	voice.stream = _streams[cue]
	voice.volume_db = CUES[cue].db + linear_to_db(_volume)
	voice.pitch_scale = pitch
	voice.play()


func _get_voice() -> AudioStreamPlayer:
	# Keep the most recent play last, including when a finished slot is reused.
	for i in _voices.size():
		if not _voices[i].playing:
			var idle := _voices[i]
			_voices.remove_at(i)
			_voices.append(idle)
			return idle
	if _voices.size() >= MAX_VOICES:
		var oldest: AudioStreamPlayer = _voices.pop_front()
		oldest.stop()
		_voices.append(oldest)
		return oldest
	var voice := AudioStreamPlayer.new()
	voice.bus = &"SFX"
	add_child(voice)
	_voices.append(voice)
	return voice


func stop_all(keep_death_tail := false) -> void:
	_next_allowed.clear()
	for voice in _voices:
		if keep_death_tail and voice.stream == _streams.get(&"death"):
			continue
		voice.stop()


func set_volume(value: float) -> void:
	var previous := _volume
	_volume = clampf(value, 0.0, 1.0)
	if _volume == 0.0:
		stop_all()
	elif previous > 0.0:
		for voice in _voices:
			if voice.playing:
				voice.volume_db += linear_to_db(_volume / previous)


func set_muted(value: bool) -> void:
	_muted = value
	if _muted:
		stop_all()
