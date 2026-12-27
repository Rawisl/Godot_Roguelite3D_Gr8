extends WinningOutro
## Another film of a won run, for the end of the campaign: the same opening on the battle and the same
## end as WinningOutro, and between them the whole way, land after land (journey_road.gd), and the way
## home in the dark (journey_home.gd). A won run of the dark point plays it (GameState.WIN_FILM);
## tools/journey_outro_preview shows it alone.

const Road := preload("res://levels/intro_film/journey_road.gd")
const HomeStage := preload("res://levels/intro_film/journey_home.gd")

## The home and all that follows it are WinningOutro's own, this many seconds later.
const SHIFT := 27.0
const LAST := END + SHIFT
const HOME_AT := HomeStage.HOME_FROM + SHIFT
## Seconds the home takes to come up over the road, both of them dark and the fox in the same place of the picture.
const HOME_SECONDS := 0.9
## Sounds of the moments outside the fights, in the seconds of this film.
const ROAD_CUES: Array[Array] = [
	[STAGE_START, &"film_ripple_fox"], [Road.GATE, &"film_portal"], [6.6, &"film_ripple_people"], [Road.SOULS_FROM, &"film_whisper"],
	[Road.CAVE, &"film_portal"], [Road.FIRE, &"film_portal"], [Road.CRYSTAL, &"film_ripple_people"],
	[Road.BREAK, &"table_collapse"], [Road.BREAK + 0.1, &"film_glitch"], [Road.EYE_OPENS, &"boss_enraged"], [Road.EYE_OPENS + 0.9, &"film_heartbeat"],
	[Road.DARK, &"film_portal"], [Road.LORD + 0.2, &"film_toll"], [Road.LINE + 0.6, &"film_heartbeat"],
	[Road.RAIN, &"fortress_heavy_hit"], [Road.RAIN + 0.45, &"fortress_heavy_hit"], [Road.EYE_SHUTS, &"film_glitch"], [Road.QUIET, &"film_whisper"],
]
const STAGE_START := Homecoming.STAGE_FROM

@onready var _road: Road = %Road
@onready var _home_stage: HomeStage = %Home
@onready var _way: TextureRect = %Way


func _ready() -> void:
	super()
	_way.texture = _road.get_texture()


## The boss is seen to its end first, and the stages are built meanwhile.
func play(fortress: Node3D) -> void:
	var fallen := get_tree().create_timer(wait_seconds, false, false, true)
	await _road.build(true)
	await _home_stage.build(true)
	if fallen.time_left > 0.0:
		await fallen.timeout
	open(fortress)
	playing = true
	await finished


func open(fortress: Node3D) -> void:
	_road.build()
	_home_stage.build()
	super(fortress)
	_road.calm = _home.calm
	_road.still = _home.still
	_road.size = _home.size
	_road.msaa_3d = _home.msaa_3d
	_road.scaling_3d_scale = _home.scaling_3d_scale
	_road.opening_pitch = _home.opening_pitch
	_road.opening_yaw = _home.opening_yaw


func _process(delta: float) -> void:
	if not playing or _away:
		return
	delta = minf(delta, MAX_STEP)
	_watch_skip(delta)
	if _leaving > 0.0:
		_leaving -= delta
		_black.color.a = maxf(_black.color.a, 1.0 - maxf(_leaving, 0.0) / SKIP_FADE)
		_show_hint()
		if _leaving <= 0.0:
			_end()
		return
	show_at(time + delta)
	if time >= LAST:
		_end()


func show_at(moment: float) -> void:
	for cue in ROAD_CUES:
		_sound(cue[0], moment, cue[1])
	for clash in Road.CLASHES:
		_sound(clash[0], moment, &"film_ripple_enemy")
		_sound(float(clash[0]) + Road.BLOW, moment, &"enemy_hit")
	for cue in CUES:
		if float(cue[0]) >= Homecoming.FAMILY:
			_sound(float(cue[0]) + SHIFT, moment, cue[1])
	time = moment
	_place_camera()
	_hero.show_at(time)
	_dawn.modulate.a = smoothstep(DAWN_FROM, DAWN_TO, time)
	_show_road()
	# From the home on it is the end of the winning outro, later by SHIFT.
	time = moment - SHIFT
	_show_dark()
	_show_number()
	_show_bubbles()
	time = moment
	_words.time = time
	_words.written = int(maxf(0.0, time - WORDS_FROM - SHIFT) * WRITING)
	_words.alpha = smoothstep(WORDS_FROM + SHIFT, WORDS_FROM + SHIFT + 0.2, time)
	_show_hint()
	_black.color.a = smoothstep(BLACK_FROM + SHIFT, LAST, time)


## Each stage is drawn only while it shows.
func _show_road() -> void:
	var shown := smoothstep(STAGE_START, STAGE_START + DARK_SECONDS, time) if time < HOME_AT + HOME_SECONDS else 0.0
	_way.visible = shown > 0.0
	_way.modulate.a = shown
	_road.render_target_update_mode = SubViewport.UPDATE_ALWAYS if shown > 0.0 else SubViewport.UPDATE_DISABLED
	if shown > 0.0:
		_road.show_at(time)


func _show_dark() -> void:
	var shown := clampf((time - HomeStage.HOME_FROM) / HOME_SECONDS, 0.0, 1.0)
	_dark.visible = shown > 0.0
	_dark.modulate.a = shown
	_home.render_target_update_mode = SubViewport.UPDATE_ALWAYS if shown > 0.0 else SubViewport.UPDATE_DISABLED
	if shown > 0.0:
		_home.show_at(time)


func _watch_skip(delta: float) -> void:
	var pressing := not _held.is_empty()
	skip_hint_left = SKIP_HINT if pressing else maxf(0.0, skip_hint_left - delta)
	skip_held = minf(skip_held + delta / SKIP_HOLD, 1.0) if pressing else 0.0
	if skip_held >= 1.0 and _leaving <= 0.0 and time < BLACK_FROM + SHIFT:
		_leaving = SKIP_FADE


func _end() -> void:
	_way.hide()
	_road.render_target_update_mode = SubViewport.UPDATE_DISABLED
	super()
