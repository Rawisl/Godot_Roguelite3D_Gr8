class_name BroodQueenSfx
extends BossSfx
## The voice of one Brood Queen: every sound of her moves (BroodQueen.say), of her steps, her wings, her eggs and of the
## ground she leaves burning. What burns or blows on for seconds is a loop that fades out.
## Made by tools/audio/make_brood_queen_sfx.py.

## Name of a sound -> [kind, volume in dB, takes (0 for a single file of that name)]
const CUES: Dictionary[StringName, Array] = {
	&"claw_windup": [Kind.WINDUP, -9.0, 0], &"claw_impact": [Kind.HEAVY, -4.0, 0],
	&"tail_windup": [Kind.WINDUP, -8.0, 0], &"tail_swing": [Kind.PLAIN, -5.0, 0], &"tail_impact": [Kind.HEAVY, -2.0, 0],
	&"breath_windup": [Kind.WINDUP, -7.0, 0], &"breath_fire": [Kind.HEAVY, -1.0, 0],
	&"nest_open": [Kind.WINDUP, -7.0, 0], &"egg_throw": [Kind.PLAIN, -10.0, 0], &"egg_land": [Kind.PLAIN, -7.0, 0],
	&"egg_wake": [Kind.BROOD, -17.0, 0], &"egg_break": [Kind.BROOD, -14.0, 0], &"hatch": [Kind.BROOD, -9.0, 0],
	&"kindle_windup": [Kind.WINDUP, -7.0, 0], &"nest_blast": [Kind.HEAVY, -5.0, 0],
	&"clutch_windup": [Kind.WINDUP, -5.0, 0], &"clutch_link": [Kind.HEAVY, -2.0, 0],
	&"call_roar": [Kind.WINDUP, -3.0, 0], &"portal_open": [Kind.PLAIN, -9.0, 0], &"whelp_out": [Kind.BROOD, -9.0, 0], &"portal_close": [Kind.PLAIN, -7.0, 0],
	&"cover_windup": [Kind.WINDUP, -9.0, 0], &"ward_up": [Kind.PLAIN, -8.0, 0], &"ward_hit": [Kind.PLAIN, -9.0, 0], &"ward_break": [Kind.PLAIN, -9.0, 0],
	&"devour_windup": [Kind.WINDUP, -7.0, 0], &"bite": [Kind.HEAVY, -3.0, 0], &"feed": [Kind.PLAIN, -10.0, 0],
	&"take_off": [Kind.WINDUP, -4.0, 0], &"wing_beat": [Kind.PLAIN, -12.0, 3], &"drop_fall": [Kind.PLAIN, -15.0, 0], &"drop_land": [Kind.PLAIN, -9.0, 0], &"land": [Kind.HEAVY, -3.0, 0],
	&"wrath_up": [Kind.PLAIN, -7.0, 0], &"wrath_full": [Kind.HEAVY, -2.0, 0], &"wrath_blow": [Kind.PLAIN, -9.0, 0],
	&"step": [Kind.BODY, -15.0, 3], &"idle": [Kind.BODY, -15.0, 2], &"fall": [Kind.HEAVY, -2.0, 0],
}
## Real seconds before one of these is heard again.
const GAPS: Dictionary[StringName, float] = {&"ward_hit": 0.12, &"egg_wake": 0.3, &"egg_break": 0.4, &"hatch": 0.1, &"nest_blast": 0.05, &"drop_land": 0.08}
const BURN := &"burn_loop"
const WIND := &"wind_loop"
const BURN_DB := -17.0
const WIND_DB := -15.0
## Fires that are heard at once; the rest burn without a sound.
const MOST_FIRES := 3
const FADE := 0.4

var _queen: BroodQueen
var _wind: AudioStreamPlayer3D
var _fires: Array[AudioStreamPlayer3D] = []


func _init() -> void:
	super()
	_cues = CUES
	_gaps = GAPS
	_folder = "res://audio/sfx/brood_queen/%s.wav"
	_voice_count = 14
	_yields = 10.0
	_pitch_spread = 0.05
	_paces = Vector2(0.01, 100.0)
	_height = 1.5
	_idle_pause = Vector2(4.0, 7.5)
	_next_idle = 2.5


func listen_to(queen: BroodQueen) -> void:
	_queen = queen
	var body := queen.body()
	if body == null:
		return
	body.stepped.connect(func(at: Vector3) -> void: play(&"step", at))
	body.wing_beat.connect(func(at: Vector3) -> void: play(&"wing_beat", at))


## Fire that crackles for as long as the ground burns.
func burn(pool: DemonPool) -> void:
	CoopMode.act_out(self, &"burn_at", [pool.global_position, pool._left])
	var fire := _light_fire(pool.global_position)
	if fire != null:
		pool.tree_exiting.connect(_fade_out.bind(fire, true))


## The crackle of ground that burns for so many seconds, for a co-op player's copy, which has no pool to follow.
func burn_at(spot: Vector3, seconds: float) -> void:
	var fire := _light_fire(spot)
	if fire != null:
		create_tween().tween_callback(_fade_out.bind(fire, true)).set_delay(seconds)


func _light_fire(spot: Vector3) -> AudioStreamPlayer3D:
	_fires = _fires.filter(func(fire: Variant) -> bool: return is_instance_valid(fire))
	if _fires.size() >= MOST_FIRES or not is_inside_tree():
		return null
	var fire := new_player()
	fire.global_position = spot + Vector3.UP
	fire.stream = stream_of(BURN)
	fire.volume_db = SILENT
	fire.play(_rng.randf() * 2.0)
	_fires.append(fire)
	create_tween().tween_property(fire, ^"volume_db", BURN_DB, FADE)
	return fire


## Air round her while she flies.
func wind(blows: bool) -> void:
	CoopMode.act_out(self, &"wind", [blows])
	if blows and is_inside_tree():
		if _wind == null:
			_wind = new_player()
			_wind.stream = stream_of(WIND)
		_wind.volume_db = SILENT
		_wind.play()
		create_tween().tween_property(_wind, ^"volume_db", WIND_DB, FADE)
	elif _wind != null and _wind.playing:
		_fade_out(_wind, false)


func _fade_out(voice: AudioStreamPlayer3D, for_good: bool) -> void:
	if not is_inside_tree():
		return
	var fade := create_tween()
	fade.tween_property(voice, ^"volume_db", SILENT, FADE)
	fade.tween_callback(voice.queue_free if for_good else voice.stop)


func let_go() -> void:
	wind(false)
	super()


func _speaker() -> DemonBoss:
	return _queen


func _physics_process(delta: float) -> void:
	super(delta)
	if _queen != null and not _queen.is_dead and _wind != null and _wind.playing:
		_wind.global_position = _queen.global_position + Vector3.UP * 3.0
