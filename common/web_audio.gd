class_name WebAudio
extends RefCounted
## In a browser a player in sample mode (the web default) has the browser decode the whole sound
## into 32-bit floats, keep that for as long as the stream lives, and copy all of it again each
## time the sound starts. For a short hit that is nothing; a 24 s loop is about 9 MB kept plus
## 9 MB more per start, which on a phone adds up until Safari closes the page. Long loops stream
## instead: the engine decodes them as they play, like the music.


## Looping copies made by looped(): sound -> its copy.
static var _loops: Dictionary[AudioStream, AudioStream] = {}


## Makes a player of a long or looping sound stream on the web. Elsewhere it changes nothing.
static func stream_long(player: Node) -> void:
	if player == null or not (OS.has_feature("web") or OS.has_feature("phone_hud_preview")):
		return
	if player is AudioStreamPlayer:
		(player as AudioStreamPlayer).playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	elif player is AudioStreamPlayer3D:
		(player as AudioStreamPlayer3D).playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	elif player is AudioStreamPlayer2D:
		(player as AudioStreamPlayer2D).playback_type = AudioServer.PLAYBACK_TYPE_STREAM


## The sound as one that repeats without end, the same copy each time. A browser decodes a new copy from the start, so
## a skill that made its own at every cast held up the frame each time. It also keeps what it decoded until the page
## closes, even once the copy is freed: one made anew each run or cast adds up.
static func looped(sound: AudioStream) -> AudioStream:
	if sound == null:
		return null
	if not _loops.has(sound):
		var copy := sound.duplicate() as AudioStream
		if copy is AudioStreamWAV:
			var wav := copy as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_end = int(wav.get_length() * wav.mix_rate)
		else:
			copy.set(&"loop", true)
		_loops[sound] = copy
	return _loops[sound]
