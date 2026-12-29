extends Node
## The voices of the Chained Dragon: iron, weight, rage and broken ground. The dragon says what happens and this node plays
## it. It lives beside the dragon, not on it, so that tails ring out after its death, and goes once they have. On the SFX
## bus, so the game's audio settings hold; it stops with the pause.

const DIR := "res://audio/sfx/chained_dragon/%s.ogg"
## cue -> files (one is picked), db, and the least seconds from one play to the next.
const CUES: Dictionary[StringName, Dictionary] = {
	&"idle_breath": {files = ["rl_idle_breath_01"], db = -15.0},
	&"idle_growl": {files = ["rl_idle_growl_01"], db = -13.0},
	&"footstep": {files = ["rl_footstep_01", "rl_footstep_02", "rl_footstep_03", "rl_footstep_04"], db = -12.0, gap = 0.09},
	&"tail_swing": {files = ["rl_tail_swing"], db = -6.0},
	&"chain_drag": {files = ["rl_chain_drag_01", "rl_chain_drag_02", "rl_chain_drag_03"], db = -25.0, gap = 0.45},
	&"chain_tension": {files = ["rl_chain_tension"], db = -16.0},
	&"chain_heat": {files = ["rl_chain_heat"], db = -11.0},
	&"chain_break": {files = ["rl_chain_break_01", "rl_chain_break_02"], db = -13.0, gap = 0.08},
	&"chain_impact": {files = ["rl_chain_impact_01", "rl_chain_impact_02", "rl_chain_impact_03"], db = -23.0, gap = 0.05},
	&"energy_charge_small": {files = ["rl_energy_charge_small"], db = -9.0},
	&"energy_charge_large": {files = ["rl_energy_charge_large"], db = -7.0},
	&"neck_thrust": {files = ["rl_neck_thrust"], db = -4.0},
	&"chain_whirl": {files = ["rl_chain_whirl"], db = -9.5},
	&"chain_whirl_hit": {files = ["rl_chain_whirl_hit"], db = -12.0},
	&"binding_breath": {files = ["rl_binding_breath"], db = -4.0},
	&"chain_harpoon": {files = ["rl_chain_harpoon"], db = -11.5},
	&"chain_cage": {files = ["rl_chain_cage"], db = -15.0},
	&"cage_shut": {files = ["rl_cage_shut"], db = -16.0},
	&"stake_mark": {files = ["rl_stake_mark"], db = -14.0},
	&"stake_drive": {files = ["rl_stake_drive"], db = -5.0},
	&"stake_hit": {files = ["rl_stake_hit"], db = -8.0},
	&"demonic_link": {files = ["rl_demonic_link"], db = -17.5},
	&"link_connect": {files = ["rl_link_connect"], db = -15.5},
	&"roar": {files = ["rl_roar"], db = -5.0},
	&"roar_cut": {files = ["rl_roar_cut"], db = -7.0},
	&"leg_break": {files = ["rl_leg_break"], db = -8.0},
	&"charge_growl": {files = ["rl_charge_growl"], db = -7.0},
	&"charge": {files = ["rl_charge"], db = -8.0},
	&"wing_break": {files = ["rl_wing_break"], db = -7.0},
	&"wing_flap_heavy": {files = ["rl_wing_flap_heavy"], db = -6.0},
	&"dive_takeoff": {files = ["rl_dive_takeoff"], db = -7.0},
	&"dive_impact": {files = ["rl_dive_impact"], db = -1.0},
	&"rampage_01": {files = ["rl_rampage_01"], db = -4.0},
	&"rampage_02": {files = ["rl_rampage_02"], db = -5.0},
	&"rampage_03": {files = ["rl_rampage_03"], db = -5.0},
	&"exhausted_breath": {files = ["rl_exhausted_breath"], db = -6.0},
	&"death": {files = ["rl_death"], db = -8.0},
}
const MAX_VOICES := 14

var _dragon: Node
var _voices: Array[AudioStreamPlayer] = []
var _next_allowed: Dictionary[StringName, float] = {}
var _clock := 0.0
var _silent := false

## File -> its sound, read once: the disk is not to be waited for in a fight.
static var _streams: Dictionary[String, AudioStream] = {}


func setup(dragon: Node) -> void:
	name = "ChainedDragonSfx"
	_dragon = dragon
	_silent = DisplayServer.get_name() == "headless"


## Called as the dragon comes and not in the fight, where a frame would wait for the disk.
static func read_all() -> void:
	for cue in CUES:
		for file: String in CUES[cue].files:
			_stream(file)


static func _stream(file: String) -> AudioStream:
	if not _streams.has(file):
		_streams[file] = load(DIR % file) as AudioStream
	return _streams[file]


func _process(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(_dragon) and _voices.all(func(voice: AudioStreamPlayer) -> bool: return not voice.playing):
		queue_free()


func play_cue(cue: StringName, pitch: float = 1.0) -> void:
	if _silent or not CUES.has(cue) or not is_inside_tree():
		return
	var said := CUES[cue]
	if said.has("gap"):
		if _clock < _next_allowed.get(cue, 0.0):
			return
		_next_allowed[cue] = _clock + said.gap
	var voice := _free_voice()
	voice.stream = _stream((said.files as Array).pick_random())
	voice.volume_db = said.db
	voice.pitch_scale = pitch
	voice.play()


func _free_voice() -> AudioStreamPlayer:
	for voice in _voices:
		if not voice.playing:
			_voices.erase(voice)
			_voices.append(voice)
			return voice
	if _voices.size() >= MAX_VOICES:
		# The one that has played the longest gives way.
		var oldest: AudioStreamPlayer = _voices.pop_front()
		_voices.append(oldest)
		return oldest
	var voice := AudioStreamPlayer.new()
	voice.bus = &"SFX"
	add_child(voice)
	_voices.append(voice)
	return voice
