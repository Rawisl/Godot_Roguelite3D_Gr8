extends Node
## Plays each skill's sounds on EventBus.skill_cast. AudioManager adds it as a child.
##
## A cue plays at seconds into the cast and should last fit seconds of game time (a number, or the
## name of a func below that reads it from the skill). Each play picks one of the cue's sounds at
## random, sets the pitch so the clip's length meets fit (clamped to PITCH_FIT_MIN..PITCH_FIT_MAX,
## since a large change sounds wrong) and moves it by up to PITCH_JITTER either way so repeats
## differ. A clip still longer than fit fades out over FADE seconds as fit ends. A cue with cut
## stops, with the same fade, when the cast is cut (EventBus.skill_cast_interrupted).
## A skill whose entry is a func name builds its cues on each cast (blade_tempest: one per sword
## wave thrown; sky_blade: one per stroke of the X, with the clip). Blade Rain is followed on its own (_follow_rain):
## one long sound plays while the swords fly and fades when they are gone or first strike the floor;
## each small sword's crack plays a rock smash, and the great sword's landing a deeper, booming one.
## Bulwark reuses the skill clips with its own mix. Its attack events follow the actual strikes,
## even when the boss speeds up. The fox's plain swings are played by its ribbon.
## A dodge plays a whoosh (whirlwind.ogg, a little deeper so it is not taken for the skill) fitted
## to the dodge's length (the commander's stats.dodge_iframe), caught the same way from is_dodging.
## Pitch never follows the game speed (as in AudioManager): at x2 the fit ends sooner and cuts
## the clip short instead.
## The clips are made from the Freesound originals by tools/audio/make_skill_sfx.py.

const DIR := "res://audio/sfx/skills/"
const PITCH_FIT_MIN := 0.85
const PITCH_FIT_MAX := 1.2
const PITCH_JITTER := 0.06
const FADE := 0.12
const VOLUME_DB := -4.0
## Players kept for skill sounds; a new cue past this many takes the oldest.
const MAX_PLAYERS := 10
const GROUND_POUND_PIECES := 3
## Seconds before the Gravity Well burst that its thunder starts, so the crack lands with the burst.
const THUNDER_LEAD := 0.2
const RAIN_VOLUME_DB := -12.0
const IMPACT_VOLUME_DB := -8.0
## The great sword's landing: a deeper, booming rock smash (blade_rain_land.ogg), louder than the rest.
const LAND_VOLUME_DB := -4.0
const FINISHER_PITCH := 0.9
const DODGE_VOLUME_DB := -13.0
const DODGE_PITCH := 0.88

## skill id -> cues: {at, sounds (file names in DIR), fit, cut}.
var cues := {
	&"whirlwind": [{"at": 0.0, "sounds": ["whirlwind.ogg"], "fit": 0.45}],
	&"sword_wave": [{"at": 0.0, "sounds": ["sword_wave.ogg"], "fit": 0.45}],
	&"firebomb": [{"at": 0.0, "sounds": ["firebomb.ogg"], "fit": &"firebomb_time", "volume_db": VOLUME_DB - 12.0}],
	&"blade_tempest": &"tempest_cues",
	&"sky_blade": &"sky_blade_cues",
	&"triple_dash": [
		{"at": 0.0, "sounds": ["sword.ogg"], "fit": TripleDashSkill.DASH_GAP, "cut": true},
		{"at": TripleDashSkill.DASH_GAP, "sounds": ["sword.ogg"], "fit": TripleDashSkill.DASH_GAP, "cut": true},
		# The third cut is the spin at the end of the long last dash (TripleDashSkill.ring_time()).
		{"at": TripleDashSkill.DASH_GAP * 2.0 + TripleDashSkill.LAST_DASH_TIME, "sounds": ["sword_long.ogg"],
			"fit": TripleDashSkill.RING_LIFE, "cut": true},
	],
	&"ground_pound": [{"at": 0.0, "sounds": _numbered("ground_pound", GROUND_POUND_PIECES), "fit": 0.6}],
	&"vortex_pull": [{"at": 0.0, "sounds": ["vortex_pull.ogg"], "fit": VortexPullSkill.CAST_TIME + 0.5, "cut": true, "volume_db": VOLUME_DB - 6.0}],
	&"gravity_well": [
		{"at": 0.0, "sounds": ["gravity_well_hum.ogg"], "fit": GravityWellSkill.BURST, "cut": true},
		{"at": GravityWellSkill.BURST - THUNDER_LEAD, "sounds": ["gravity_well_burst.ogg"], "fit": 1.8, "cut": true, "volume_db": VOLUME_DB - 6.0},
	],
	&"blade_rain": [],
	# The bolt lands with the cast, so the crack plays at once; the thunder of the Gravity Well is reused.
	# Fox Fire: a soft ignite as the orbs form; the launches and the hits play from its moments below.
	&"fox_fire": [{"at": 0.0, "sounds": ["firebomb.ogg"], "fit": 0.5, "volume_db": VOLUME_DB - 8.0}],
	# Torrent: water pouring down, landing with a thud and a splash (made with tools/audio/sfx_workbench.py);
	# the pool hits play from its moments.
	&"torrent": [{"at": 0.0, "sounds": ["torrent_fall.ogg"], "fit": 1.5, "volume_db": VOLUME_DB}],
	# Mirror Fox: a glassy shimmer as the decoy forms; its pulses and burst play from its moments.
	&"mirror_fox": [{"at": 0.0, "sounds": ["sword_long.ogg"], "fit": 0.5, "volume_db": VOLUME_DB - 8.0, "pitch": 1.15}],
	# Spirit Shield: a low hum as the shell goes up; each blocked blow and the break play from their moments.
	# Phantom Echo: a glassy shimmer as the phantom forms.
	&"phantom_echo": [{"at": 0.0, "sounds": ["sword_long.ogg"], "fit": 0.4, "volume_db": VOLUME_DB - 8.0, "pitch": 1.3}],
	# Arcane Lance: magic gathering, rising in the short charge; the launch, hits and breaking play from moments.
	&"arcane_lance": [{"at": 0.0, "sounds": ["sword_long.ogg"], "fit": 0.3, "volume_db": VOLUME_DB - 8.0, "pitch": 0.75}],
	# Celestial Rupture: a low rising hum while the circle gathers; the fall plays from its moment.
	&"celestial_rupture": [{"at": 0.0, "sounds": ["sword_long.ogg"], "fit": 0.8, "volume_db": VOLUME_DB - 4.0, "pitch": 0.6}],
	&"spirit_shield": [{"at": 0.0, "sounds": ["sword_long.ogg"], "fit": 0.6, "volume_db": VOLUME_DB - 8.0, "pitch": 0.8}],
	&"lightning_strike": [{"at": 0.0, "sounds": ["gravity_well_burst.ogg"], "fit": 1.2, "volume_db": VOLUME_DB - 4.0}],
}

## skill id -> moment -> cue, played when the skill reports that moment (EventBus.skill_moment).
var moment_cues := {
	&"spirit_shield": {
		&"block": {"sounds": ["sword.ogg"], "fit": 0.25, "volume_db": VOLUME_DB - 4.0, "pitch": 1.4},
		&"break": {"sounds": ["ground_pound_1.ogg"], "fit": 0.7, "volume_db": VOLUME_DB - 3.0, "pitch": 1.15},
	},
	&"mirror_fox": {
		&"pulse": {"sounds": ["sword.ogg"], "fit": 0.25, "volume_db": VOLUME_DB - 10.0, "pitch": 0.9},
		&"explode": {"sounds": ["ground_pound_3.ogg"], "fit": 0.8, "volume_db": VOLUME_DB - 4.0, "pitch": 1.1},
	},
	# Phantom Echo: a short, sharp cut at each swing of the phantom, the last one fuller.
	&"celestial_rupture": {
		&"pulse": {"sounds": ["ground_pound_1.ogg"], "fit": 0.6, "volume_db": VOLUME_DB - 6.0, "pitch": 0.9},
		&"strike": {"sounds": ["ground_pound_3.ogg"], "fit": 1.3, "volume_db": VOLUME_DB + 2.0, "pitch": 0.75},
	},
	&"arcane_lance": {
		&"launch": {"sounds": ["sword_wave.ogg"], "fit": 0.45, "volume_db": VOLUME_DB - 3.0, "pitch": 0.8},
		&"hit": {"sounds": ["sword.ogg"], "fit": 0.15, "volume_db": VOLUME_DB - 8.0, "pitch": 1.7},
		&"end": {"sounds": ["gravity_well_burst.ogg"], "fit": 0.35, "volume_db": VOLUME_DB - 10.0, "pitch": 1.8},
	},
	&"phantom_echo": {
		&"slash": {"sounds": ["sword.ogg"], "fit": 0.25, "volume_db": VOLUME_DB - 6.0, "pitch": 1.45},
		&"final": {"sounds": ["sword_wave.ogg"], "fit": 0.4, "volume_db": VOLUME_DB - 4.0, "pitch": 1.2},
	},
	&"torrent": {
		&"tick": {"sounds": ["torrent_drip.ogg"], "fit": 0.3, "volume_db": VOLUME_DB - 8.0},
	},
	&"wind_step": {
		&"pulse": {"sounds": ["whirlwind.ogg"], "fit": 0.4, "volume_db": VOLUME_DB - 9.0, "pitch": 1.1},
	},
	&"fox_fire": {
		&"launch": {"sounds": ["sword_wave.ogg"], "fit": 0.3, "volume_db": VOLUME_DB - 8.0},
		&"hit": {"sounds": ["sword.ogg"], "fit": 0.12, "volume_db": VOLUME_DB - 7.0, "pitch": 1.1},
	},
}
## Fewest game seconds between two plays of one moment, so a piercing orb does not stack sounds.
const MOMENT_GAP := 0.06
var _moment_times: Dictionary = {}
var _streams: Dictionary = {}  # file name -> AudioStream, null when missing
var _players: Array[AudioStreamPlayer] = []
## Player -> skill id it plays for a cue that stops on a cut.
var _cut_on: Dictionary = {}
## Cast number per skill: a cue still waiting for its time is dropped when the cast was cut.
var _cast_serial: Dictionary = {}
## Distinguish the rain loop from a later sound reusing its player.
var _play_count := 0
var _fades: Dictionary = {}
var _pending: Array[Tween] = []
## The Blade Rain being followed: its looping player, the commander, the strikes heard so far.
var _rain_player: AudioStreamPlayer
## Play id of the rain sound on _rain_player: once it has faded the player is handed to other
## sounds (the strikes), which must not be faded as if they were the rain.
var _rain_play_id := 0
var _rain_following := false
## The commander's dodge flag at the last frame, to catch it turning true.
var _was_dodging := false
var _rain_caster: Node3D
var _rain_seen := false
var _rain_cracks := 0
var _rain_landed := false


func _ready() -> void:
	# Gameplay sounds stop on Pause.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	GameState.app_state_changed.connect(_on_app_state_changed)
	EventBus.skill_cast.connect(_on_skill_cast)
	EventBus.skill_cast_interrupted.connect(_on_skill_cast_interrupted)
	EventBus.skill_moment.connect(_on_skill_moment)
	EventBus.bulwark_sfx.connect(_on_bulwark_sfx)


func _on_app_state_changed(state: int, _previous: int) -> void:
	if state not in [GameState.AppState.MAIN_MENU, GameState.AppState.RUN_LOADING, GameState.AppState.RUN_END]:
		return
	for pending in _pending:
		pending.kill()
	_pending.clear()
	_cast_serial.clear()
	_cut_on.clear()
	_rain_following = false
	_rain_player = null
	_rain_caster = null
	_was_dodging = false
	for player in _players:
		_cancel_fade(player)
		player.stop()


func _on_bulwark_sfx(boss_id: int, action: StringName) -> void:
	# Only the interrupted boss's moving weapon fades. Impacts and defeat can ring out.
	var key := StringName("bulwark_%d" % boss_id)
	if action == &"cancel" or action == &"impact":
		for player: AudioStreamPlayer in _cut_on.keys():
			if _cut_on[player] == key:
				_fade_out(player)
	match action:
		&"slash", &"stab", &"downswing", &"impact":
			var pitches := {&"slash": 0.66, &"stab": 0.82, &"downswing": 0.76, &"impact": 0.54}
			_play_cue({"sounds": ["whirlwind.ogg"], "pitch": pitches[action], "volume_db": -7.0,
				"cut": action != &"impact"}, key, 0.0)
		&"armor_break", &"death":
			var rocks := _numbered("ground_pound", GROUND_POUND_PIECES)
			_play_cue({"sounds": rocks, "pitch": 0.87, "volume_db": -10.0,
				"offsets": {"ground_pound_3.ogg": 0.10}}, key, 0.0)
			if action == &"armor_break":
				_play_cue({"sounds": ["blade_rain_land.ogg"], "pitch": 1.13, "volume_db": -7.0}, key, 0.0)
			elif action == &"death":
				_play_cue({"sounds": ["gravity_well_burst.ogg"], "pitch": 0.84,
					"volume_db": -6.0, "offsets": {"gravity_well_burst.ogg": 0.20}}, key, 0.0)


static func _numbered(base: String, count: int) -> Array:
	var names := []
	for i in count:
		names.append("%s_%d.ogg" % [base, i + 1])
	return names


func _on_skill_cast(skill_id: StringName, _slot: int, level: int, _origin: Vector3, _radius: float) -> void:
	if not cues.has(skill_id):
		return
	var serial := int(_cast_serial.get(skill_id, 0)) + 1
	_cast_serial[skill_id] = serial
	var high := _is_high_tier(skill_id)
	if skill_id == &"blade_rain":
		_start_rain(high)
	var list: Variant = cues[skill_id]
	if list is StringName:
		list = call(list, high)
	for cue: Dictionary in list:
		var fit := _fit_of(cue, skill_id, level, high)
		var at := float(cue.get("at", 0.0))
		if at <= 0.0:
			_play_cue(cue, skill_id, fit)
		else:
			var pending := create_tween()
			_pending.append(pending)
			pending.tween_interval(at)
			pending.tween_callback(func() -> void:
				_pending.erase(pending)
				if _cast_serial.get(skill_id, 0) == serial:
					_play_cue(cue, skill_id, fit))


func _on_skill_moment(skill_id: StringName, moment: StringName, _point: Vector3) -> void:
	var cue: Variant = moment_cues.get(skill_id, {}).get(moment)
	if cue == null:
		return
	var key := StringName("%s:%s" % [skill_id, moment])
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_moment_times.get(key, -INF)) < MOMENT_GAP:
		return
	_moment_times[key] = now
	_play_cue(cue, skill_id, float(cue.get("fit", 0.0)))


func _on_skill_cast_interrupted(skill_id: StringName) -> void:
	_cast_serial[skill_id] = int(_cast_serial.get(skill_id, 0)) + 1
	for player: AudioStreamPlayer in _cut_on.keys():
		if _cut_on[player] == skill_id:
			_fade_out(player)


func _play_cue(cue: Dictionary, skill_id: StringName, fit: float) -> AudioStreamPlayer:
	var sounds: Array = cue.sounds
	var file: String = sounds[randi() % sounds.size()]
	var stream := _stream(file)
	if stream == null:
		return null
	var player := _free_player()
	_cancel_fade(player)
	var offset := float(cue.get("offsets", {}).get(file, 0.0))
	var length := stream.get_length() - offset
	var pitch := float(cue.get("pitch", 1.0))
	if fit > 0.0 and length > 0.0:
		pitch *= clampf(length / fit, PITCH_FIT_MIN, PITCH_FIT_MAX)
	pitch *= randf_range(1.0 - PITCH_JITTER, 1.0 + PITCH_JITTER)
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = float(cue.get("volume_db", VOLUME_DB))
	player.play(offset)
	_play_count += 1
	player.set_meta(&"play_id", _play_count)
	if bool(cue.get("cut", false)):
		_cut_on[player] = skill_id
	else:
		_cut_on.erase(player)
	if fit > 0.0 and length / pitch > fit + 0.02:
		_fade_out(player, maxf(fit - FADE, 0.0))
	return player


func _cancel_fade(player: AudioStreamPlayer) -> void:
	if _fades.has(player):
		_fades[player].kill()
		_fades.erase(player)


func _fade_out(player: AudioStreamPlayer, delay := 0.0) -> void:
	_cancel_fade(player)
	if delay == 0.0:
		_cut_on.erase(player)
	if not player.playing:
		return
	var tween := player.create_tween()
	_fades[player] = tween
	tween.tween_property(player, ^"volume_db", -60.0, FADE).set_delay(delay)
	tween.tween_callback(func() -> void:
		_fades.erase(player)
		_cut_on.erase(player)
		player.stop())


func _free_player() -> AudioStreamPlayer:
	for player in _players:
		if not player.playing:
			return player
	if _players.size() < MAX_PLAYERS:
		var player := AudioStreamPlayer.new()
		player.bus = &"SFX"
		add_child(player)
		_players.append(player)
		return player
	var oldest: AudioStreamPlayer = _players.pop_front()
	_players.append(oldest)
	oldest.stop()
	return oldest


func _stream(file: String) -> AudioStream:
	if not _streams.has(file):
		var path := DIR + file
		_streams[file] = load(path) as AudioStream if ResourceLoader.exists(path) else null
		if _streams[file] == null:
			push_warning("SkillSfx: no sound at %s" % path)
	return _streams[file]


func _fit_of(cue: Dictionary, skill_id: StringName, level: int, high: bool) -> float:
	var fit: Variant = cue.get("fit", 0.0)
	if fit is StringName:
		return float(call(fit, skill_id, level, high))
	return float(fit)


func _is_high_tier(skill_id: StringName) -> bool:
	var runner := _runner()
	return runner != null and runner.is_high_tier(skill_id)


func _runner() -> SkillRunner:
	for node in get_tree().get_nodes_in_group(&"commander"):
		var runner: Variant = node.get(&"skill_runner")
		if runner is SkillRunner:
			return runner
	return null


func _process(_delta: float) -> void:
	if _rain_following:
		_follow_rain()
	_watch_dodge()


## Only the dodge needs polling. Combo ribbons handle their own sweeps.
func _watch_dodge() -> void:
	var commander := get_tree().get_first_node_in_group(&"commander")
	if commander == null:
		_was_dodging = false
		return
	var dodging := bool(commander.get(&"is_dodging"))
	if dodging and not _was_dodging:
		var stats: Variant = commander.get(&"stats")
		var length: float = stats.dodge_iframe if stats != null else 0.3
		_play_cue({"sounds": ["whirlwind.ogg"], "volume_db": DODGE_VOLUME_DB, "pitch": DODGE_PITCH}, &"dodge", length)
	_was_dodging = dodging


## The sound is made as long as the swords fly on that tier (tools/audio/make_skill_sfx.py): the
## rise, the chase and the launch on the low tier, the rise and the chase on the high tier.
func _start_rain(high: bool) -> void:
	_stop_rain()
	var file := "blade_rain_high.ogg" if high else "blade_rain.ogg"
	_rain_caster = get_tree().get_first_node_in_group(&"commander") as Node3D
	_rain_seen = false
	_rain_cracks = 0
	_rain_landed = false
	_rain_player = _play_cue({"sounds": [file], "volume_db": RAIN_VOLUME_DB}, &"blade_rain", 0.0)
	_rain_play_id = _play_count if _rain_player != null else 0
	_rain_following = _rain_player != null


## Keeps the rain sound while the swords fly; strikes play rock smashes and end the loop.
func _follow_rain() -> void:
	var fx := _area_fx()
	if fx == null or not is_instance_valid(_rain_caster):
		_stop_rain()
		return
	var state: Dictionary = fx.blade_rain_blades(_rain_caster)
	if state.phase == &"over":
		# The effect may show a frame after the cast.
		if _rain_seen:
			_stop_rain()
		return
	_rain_seen = true
	if state.phase != &"finale":
		return
	var cracks: Array = state.get("cracks", [])
	var struck: bool = cracks.size() > _rain_cracks or (state.get("landed", false) and not _rain_landed)
	while _rain_cracks < cracks.size():
		_rain_cracks += 1
		_impact()
	if state.get("landed", false) and not _rain_landed:
		_rain_landed = true
		_play_cue({"sounds": ["blade_rain_land.ogg"], "volume_db": LAND_VOLUME_DB}, &"blade_rain", 0.0)
	if struck:
		_fade_rain()


func _impact() -> void:
	_play_cue({"sounds": _numbered("ground_pound", GROUND_POUND_PIECES), "volume_db": IMPACT_VOLUME_DB},
		&"blade_rain", 0.6)


## Stops following the rain; its loop fades. Strikes still to come in the finale are followed on.
func _stop_rain() -> void:
	_fade_rain()
	_rain_following = false


## Fades the rain sound, only while its player still plays it.
func _fade_rain() -> void:
	if _rain_player != null and _rain_player.get_meta(&"play_id", 0) == _rain_play_id:
		_fade_out(_rain_player)
	_rain_player = null


func _area_fx() -> Node:
	var manager := get_tree().get_first_node_in_group(&"skill_fx")
	if manager == null or not manager.has_method(&"area_fx"):
		return null
	return manager.call(&"area_fx")


## One sword wave sound for each wave the sweep throws, as it throws it.
func tempest_cues(high: bool) -> Array:
	var turn_time := BladeTempestSkill.HIGH_TURN_TIME if high else BladeTempestSkill.TURN_TIME
	var gap := turn_time / BladeTempestSkill.waves_per_turn(high)
	var list := []
	for mark in BladeTempestSkill.wave_marks(high):
		list.append({"at": mark / TAU * turn_time, "sounds": ["sword_wave.ogg"], "fit": maxf(gap * 2.0, 0.2),
			"volume_db": VOLUME_DB - 3.0, "cut": true})
	return list


## A cut for each stroke of the X, timed with the commander's clip: the first stroke runs from the
## top of the leap (SkyLeap.TOP) to the end of the first cut (SkyLeap.CUT), the second from there to
## the backflip (SkyLeap.FLIP). The clip is played faster than its own speed by the same factor that
## turns SkyLeap.CUT into the commander's cut time. The strokes are closer together than the clip
## is long, so each plays whole (no fit) and the second rings over the first's tail.
func sky_blade_cues(_high: bool) -> Array:
	var cut := SkyBladeSkill.DEFAULT_CUT
	var commander := get_tree().get_first_node_in_group(&"commander")
	if commander != null and commander.has_method(&"get_sky_blade_cut_time"):
		cut = commander.call(&"get_sky_blade_cut_time")
	var scale := cut / SkyLeap.CUT
	return [
		{"at": SkyLeap.TOP * scale, "sounds": ["sword.ogg"], "fit": 0.0, "cut": true},
		{"at": SkyLeap.CUT * scale, "sounds": ["sword.ogg"], "fit": 0.0, "cut": true},
	]


func firebomb_time(skill_id: StringName, level: int, high: bool) -> float:
	for data in SkillRunner.SKILLS:
		if data.id == skill_id:
			return data.get_tier_value(&"duration", level, high)
	return 4.0
