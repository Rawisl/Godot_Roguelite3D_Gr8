extends Node
## Each centipede owns its voices so interrupting one leaves the others alone.
const ROAR := preload("res://audio/sfx/centipede/roar.wav")
const SLASHES: Array[AudioStream] = [preload("res://audio/sfx/centipede/slash_1.wav"),
		preload("res://audio/sfx/centipede/slash_2.wav")]
const HEAVY_SLASHES: Array[AudioStream] = [preload("res://audio/sfx/centipede/slash_heavy_1.wav"),
		preload("res://audio/sfx/centipede/slash_heavy_2.wav")]
const SPIT := preload("res://audio/sfx/centipede/spit.wav")
const SPLASH := preload("res://audio/sfx/centipede/splash.wav")
const ROLL := preload("res://audio/sfx/centipede/roll_loop.wav")
const ARMOR_BREAK := preload("res://audio/sfx/centipede/armor_break.wav")
const DEATH := preload("res://audio/sfx/centipede/death.wav")

var _rng := RandomNumberGenerator.new()
var _voice := AudioStreamPlayer.new()
var _motion := AudioStreamPlayer.new()
var _strike := AudioStreamPlayer.new()
var _bones := AudioStreamPlayer.new()
var _roll := AudioStreamPlayer.new()
var _fade: Tween


## The players join in _ready; freed before that, this node has to free them itself.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	for player: AudioStreamPlayer in [_voice, _motion, _strike, _bones, _roll]:
		if is_instance_valid(player) and player.get_parent() == null:
			player.free()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for player: AudioStreamPlayer in [_voice, _motion, _strike, _bones, _roll]:
		player.bus = &"SFX"
		add_child(player)
	var loop := ROLL.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	_roll.stream = loop


func _play(player: AudioStreamPlayer, sound: AudioStream, db: float, pitch: float) -> void:
	player.stream = sound
	player.volume_db = db
	player.pitch_scale = pitch * _rng.randf_range(0.95, 1.05)
	player.play()


func roar() -> void:
	CoopMode.act_out(self, &"roar", [])
	_play(_voice, ROAR, -5.0, 1.0)


func slash(heavy: bool) -> void:
	CoopMode.act_out(self, &"slash", [heavy])
	var takes := HEAVY_SLASHES if heavy else SLASHES
	_play(_strike, takes[_rng.randi() % takes.size()], -4.0 if heavy else -7.0, 1.0)


## The bones creaking as it draws back to spring.
func coil() -> void:
	CoopMode.act_out(self, &"coil", [])
	_play(_bones, HEAVY_SLASHES[0], -3.0, 0.55)


## The rolling body, share 0..1 of its top speed: louder and faster the faster it goes.
func roll(share: float) -> void:
	CoopMode.act_out(self, &"roll", [share])
	if share <= 0.05:
		_roll.stop()
		return
	_roll.volume_db = lerpf(-18.0, -6.0, share)
	_roll.pitch_scale = lerpf(0.8, 1.15, share)
	if not _roll.playing:
		_roll.play()


func end_motion() -> void:
	CoopMode.act_out(self, &"end_motion", [])
	_roll.stop()
	if not _motion.playing or _fade != null:
		return
	_fade = create_tween()
	_fade.tween_property(_motion, "volume_db", -60.0, 0.12)
	_fade.tween_callback(_motion.stop)


func spit() -> void:
	CoopMode.act_out(self, &"spit", [])
	if _fade != null:
		_fade.kill()
		_fade = null
	_play(_motion, SPIT, -5.0, 1.0)


## The venom landing as a pool.
func splash() -> void:
	CoopMode.act_out(self, &"splash", [])
	_play(_bones, SPLASH, -6.0, 1.0)


func stop_move() -> void:
	CoopMode.act_out(self, &"stop_move", [])
	end_motion()
	_voice.stop()
	_strike.stop()
	_bones.stop()


func break_armor() -> void:
	CoopMode.act_out(self, &"break_armor", [])
	_play(_bones, ARMOR_BREAK, -3.0, 1.0)


func die() -> void:
	_roll.stop()
	_play(_voice, DEATH, -3.0, 1.0)
