extends Node
## Each centipede owns its voices so interrupting one leaves the others alone.
const CRY := preload("res://audio/sfx/565954__algoto__monster-cry.wav")
const CHAIN := preload("res://audio/sfx/sign_chain.wav")
const CUT := preload("res://audio/sfx/skills/whirlwind.ogg")
const SPRAY := preload("res://audio/sfx/53413__bernzsed__spray.mp3")
const CRACK := preload("res://audio/sfx/skills/ground_pound_2.ogg")
const COLLAPSE := preload("res://audio/sfx/skills/blade_rain_land.ogg")

var _rng := RandomNumberGenerator.new()
var _voice := AudioStreamPlayer.new()
var _motion := AudioStreamPlayer.new()
var _strike := AudioStreamPlayer.new()
var _bones := AudioStreamPlayer.new()
var _fade: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for player: AudioStreamPlayer in [_voice, _motion, _strike, _bones]:
		player.bus = &"SFX"
		add_child(player)


func _play(player: AudioStreamPlayer, sound: AudioStream, db: float, pitch: float) -> void:
	player.stream = sound
	player.volume_db = db
	player.pitch_scale = pitch * _rng.randf_range(0.95, 1.05)
	player.play()


func roar() -> void:
	_play(_voice, CRY, -9.0, 1.18)


func slash(heavy: bool) -> void:
	_play(_strike, CUT, -7.0, 0.92 if heavy else 1.24)


func end_motion() -> void:
	if not _motion.playing or _fade != null:
		return
	_fade = create_tween()
	_fade.tween_property(_motion, "volume_db", -60.0, 0.12)
	_fade.tween_callback(_motion.stop)


func spit() -> void:
	if _fade != null:
		_fade.kill()
		_fade = null
	# The spray is about 9 dB quieter than the ambient hiss at source.
	_play(_motion, SPRAY, 2.0, 1.0)


func stop_move() -> void:
	end_motion()
	_voice.stop()
	_strike.stop()
	_bones.stop()


func break_armor() -> void:
	_play(_bones, CHAIN, -6.0, 1.22)
	_play(_strike, CRACK, -6.0, 1.08)


func die() -> void:
	_play(_voice, CRY, -8.0, 0.83)
	_play(_bones, COLLAPSE, -9.0, 1.18)
