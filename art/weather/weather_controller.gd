class_name WeatherController
extends Node
## Weather over the arena. The level's clear look (sun, ambient light, fog, sky) is read once at
## the start and acts as the clear weather; every other kind is a WeatherData whose look the
## light, fog, sky, screen overlay and ambience blend to over its transition_time.
##
## When it changes: no weather before GameConfig.weather_start_wave, then a new one every
## GameConfig.weather_interval waves (the normal wave right after each boss wave), rolled with
## hash(run_seed, "weather", wave_index) of the wave it changes on, so a run
## replays the same skies. Inside the Hazard Trial room the weather is hidden; the main map keeps
## it and it comes back on leaving. The level's sun is left alone while the commander is in the
## room, because the room tints it and puts it back on leaving.
##
## Each weather also changes the fight on the main map through its WeatherData. Code that owns a
## stat (tower range, enemy speed and damage, Burn) reads WeatherController.multiplier(unit, key)
## with a WeatherData stat name as the key; it is 1 when there is no weather, when the
## weather is clear and for a unit inside the Hazard Trial room. The stats change at once when the
## weather is set, while the look still blends. Each change is announced with
## EventBus.weather_changed(weather_id, wave_index), weather_id empty for clear.

const CLEAR := &"clear"
## Volume of an ambience loop that is faded all the way out.
const SILENT_DB := -60.0

## The kinds of weather a run can roll, in any order.
@export var weathers: Array[WeatherData] = []
## The level's WorldEnvironment and sun; the controller works on its own copy of the environment.
@export var world: WorldEnvironment
@export var sun: DirectionalLight3D
## Full-screen layer for rain, dust and mist.
@export var overlay: ColorRect
@export var ambience_player: AudioStreamPlayer
## Second ambience player: on a change of weather the playing loop fades out on one player while
## the new loop fades in on the other.
@export var ambience_crossfade_player: AudioStreamPlayer
## Plays the profile's thunder after each lightning flash.
@export var thunder_player: AudioStreamPlayer
## Lightning, tornadoes, the units lost in the fog and the auras; see WeatherHazards.
@export var hazards: WeatherHazards
## Rain in the world, used only in the third-person view.
@export var rain_near: RainNear
## Sandstorm in the world, used only in the third-person view; the top-down view shows the screen
## dust instead. Its wind direction also steers the screen dust.
@export var sand_near: SandNear
## Fog puffs in the world, used only in the third-person view of a fog with a clear circle.
@export var fog_near: FogNear
## Layered fog sheets in front of the camera, used in every view of a fog with a clear circle.
@export var fog_slices: FogSlices
## Metres past the Frontline aura ring that stay clear of fog around the commander.
@export var clear_margin := 2.0
## Metres over which the fog thickens from the clear circle's edge.
@export var clear_fog_span := 18.0
## The level's CameraRig, to know when the third-person view is on.
@export var camera_rig: CameraRig
## AUTO asks camera_rig; the other two fix the view, for scenes without a CameraRig (tests).
@export_enum("AUTO", "TOP_DOWN", "THIRD_PERSON") var view_override := 0
## Share of the overlay rain and dust kept in the third-person view, where the near particles
## show the weather in the world.
@export_range(0.0, 1.0) var third_person_overlay_rain := 0.5
@export_range(0.0, 1.0) var third_person_overlay_sand := 0.0
## Direction the screen dust blows across the screen (y points down) and its speed in screen
## heights per second.
@export var sand_screen_dir := Vector2(1.0, 0.55)
@export var sand_screen_speed := 1.0
## Real seconds of every change instead of each weather's own transition_time; below 0 it is
## not used. For tests.
@export var transition_override := -1.0
## Real seconds to hide the weather on entering the Hazard Trial room and show it again on leaving.
@export var hazard_fade_time := 0.8
## Seconds between two lightning flashes in a storm, at least and at most.
@export var lightning_gap := Vector2(7.0, 16.0)
## Seconds from a flash to its thunder, at least and at most: the storm is a few kilometres away.
@export var thunder_delay := Vector2(0.6, 2.5)

var current: StringName = CLEAR
## Wave the current weather came with; 0 before any wave.
var current_wave := 0
var _clear: WeatherProfile
var _env: Environment
var _sky: ShaderMaterial
var _overlay_material: ShaderMaterial
## Look on screen now, and the two looks being blended between.
var _from: Dictionary = {}
var _to: Dictionary = {}
var _shown: Dictionary = {}
var _blend_tween: Tween
var _in_hazard := false
## Ambience player -> its running volume tween, killed when a new fade starts on that player.
var _ambience_tweens: Dictionary = {}
var _flash := 0.0
var _next_flash := 0.0
var _rng := RandomNumberGenerator.new()
var _third_person := false
var _near_strength := -1.0
var _near_budget := -1
var _sand_strength := -1.0
var _sand_shift := 0.0
var _fog_strength := -1.0
var _slices_strength := -1.0


func _ready() -> void:
	add_to_group(&"weather")
	if RunPreload.is_phone_web():
		# The near rain and sand are GPU particles, and Safari on a phone closes the page when
		# they start. There the screen overlays alone show rain and sand.
		for near: Node in [rain_near, sand_near]:
			if near != null:
				near.queue_free()
		rain_near = null
		sand_near = null
	# The weather loops run 24-32 s; streamed, the browser does not hold each of them whole.
	for player: AudioStreamPlayer in [ambience_player, ambience_crossfade_player, thunder_player]:
		WebAudio.stream_long(player)
	# The level copies the arena's environment and sun in its own _ready, after this one.
	_set_up.call_deferred()
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.hazard_trial_entered.connect(_on_hazard_trial_entered)
	EventBus.hazard_trial_exited.connect(_on_hazard_trial_exited)


func _set_up() -> void:
	if world != null and world.environment != null:
		_env = world.environment.duplicate(true)
		world.environment = _env
		if _env.sky != null and _env.sky.sky_material is ShaderMaterial:
			_sky = _env.sky.sky_material as ShaderMaterial
	if overlay != null:
		_overlay_material = overlay.material as ShaderMaterial
	_clear = _read_clear()
	_shown = _look(_clear)
	_apply(_shown)


## The WeatherData with this id, or null (also for &"clear").
func get_data(id: StringName) -> WeatherData:
	for data in weathers:
		if data != null and data.id == id:
			return data
	return null


## The look with this id, the level's clear look for &"clear", or null.
func get_profile(id: StringName) -> WeatherProfile:
	if id == CLEAR:
		return _clear
	var data := get_data(id)
	return data.look if data != null else null


## Blends to the weather with this id; instant skips the blend (loading a save, tests).
## wave_index is the wave it comes with, sent on with EventBus.weather_changed.
func set_weather(id: StringName, instant := false, wave_index := current_wave) -> void:
	var profile := get_profile(id)
	if profile == null:
		push_warning("Weather: no weather '%s'" % id)
		return
	# Clearing blends over the leaving weather's time, any other change over the new one's.
	var data := get_data(id) if id != CLEAR else get_data(current)
	current = id
	current_wave = wave_index
	_rng.seed = hash([_run_seed(), "lightning", id])
	_next_flash = _rng.randf_range(lightning_gap.x, lightning_gap.y)
	# The Hazard Trial room has no weather: its ambience starts on leaving the room.
	if not _in_hazard:
		_play_ambience(profile)
	EventBus.weather_changed.emit(&"" if id == CLEAR else id, wave_index)
	if not _in_hazard:
		_blend_to(_look(profile), 0.0 if instant else _blend_time(data))


func _blend_time(data: WeatherData) -> float:
	if transition_override >= 0.0:
		return transition_override
	return data.transition_time if data != null else 6.0


## Data of the current weather; null while clear.
func get_stats() -> WeatherData:
	return get_data(current)


## Multiplier of the current weather for a WeatherData stat such as &"tower_range_mult".
func get_multiplier(key: StringName) -> float:
	var stats := get_stats()
	if stats == null:
		return 1.0
	var value: Variant = stats.get(key)
	if typeof(value) != TYPE_FLOAT:
		push_warning("Weather: no stat '%s'" % key)
		return 1.0
	return value


## Multiplier for a unit or a tower on the map: 1 when there is no weather controller in the
## scene and for anything inside the Hazard Trial room.
static func multiplier(node: Node, key: StringName) -> float:
	if node == null or not node.is_inside_tree() or node.get(&"in_hazard_room") == true:
		return 1.0
	var controller := node.get_tree().get_first_node_in_group(&"weather") as WeatherController
	return 1.0 if controller == null else controller.get_multiplier(key)


## Which weather a wave has: clear before weather_start_wave, then one roll on every
## weather_interval-th wave from it, seeded with hash(run_seed, "weather", that wave).
func weather_for_wave(wave_index: int, run_seed: int) -> StringName:
	var start := GameConfig.weather_start_wave
	var interval := maxi(GameConfig.weather_interval, 1)
	if wave_index < start or weathers.is_empty():
		return CLEAR
	var change_wave := wave_index - (wave_index - start) % interval
	var previous := CLEAR
	if change_wave > start:
		previous = weather_for_wave(change_wave - interval, run_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "weather", change_wave])
	var pick := rng.randi_range(0, weathers.size() - 1)
	if weathers.size() > 1 and weathers[pick].id == previous:
		pick = (pick + 1 + rng.randi_range(0, weathers.size() - 2)) % weathers.size()
	return weathers[pick].id


func _process(delta: float) -> void:
	_update_near_particles()
	_update_sand_shift(delta)
	_update_clear_circle()
	_update_lightning(delta)


## The world rain and sand in front of the camera follow the third-person view and the weather.
func _update_near_particles() -> void:
	var third := _is_third_person() and not _in_hazard
	if third != _third_person:
		_third_person = third
		# The near particles belong to one view; the other view should not see them drift away.
		if not third:
			for near: Node in [rain_near, sand_near, fog_near]:
				if near != null:
					near.call(&"clear_now")
		if not _shown.is_empty():
			_apply_overlay_rain(float(_shown[&"rain"]))
			_apply_overlay_sand(float(_shown[&"sand"]))
	if ParticleBudget.limit != _near_budget:
		_near_budget = ParticleBudget.limit
		if rain_near != null:
			rain_near.set_budget(_near_budget)
		if sand_near != null:
			sand_near.set_budget(_near_budget)
		if fog_near != null:
			fog_near.set_budget(_near_budget)
		if fog_slices != null:
			fog_slices.set_budget(_near_budget)
	if rain_near != null:
		var strength := float(_shown.get(&"rain", 0.0)) if third else 0.0
		if not is_equal_approx(strength, _near_strength):
			_near_strength = strength
			rain_near.set_strength(strength)
	if sand_near != null:
		var sand := float(_shown.get(&"sand", 0.0)) if third else 0.0
		if not is_equal_approx(sand, _sand_strength):
			_sand_strength = sand
			sand_near.set_strength(sand)
	if fog_slices != null:
		var layered := float(_shown.get(&"clear_ring", 0.0))
		if not is_equal_approx(layered, _slices_strength):
			_slices_strength = layered
			fog_slices.set_strength(layered)
	if fog_near != null:
		var fog := float(_shown.get(&"clear_ring", 0.0)) if third else 0.0
		if not is_equal_approx(fog, _fog_strength):
			_fog_strength = fog
			fog_near.set_strength(fog)


func _is_third_person() -> bool:
	match view_override:
		1:
			return false
		2:
			return true
	return camera_rig != null and camera_rig.is_third_person()


## Radius around the commander kept clear of fog: the Frontline aura ring and a little more.
func clear_radius() -> float:
	return GameConfig.frontline_aura_radius + clear_margin


## With a clear-circle fog, the depth fog starts where the clear circle ends as seen from the camera,
## and the near fog puffs fade inside the circle.
func _update_clear_circle() -> void:
	var ring := float(_shown.get(&"clear_ring", 0.0))
	if ring <= 0.001 or _env == null:
		return
	var camera := get_viewport().get_camera_3d()
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	if camera == null or commander == null:
		return
	var reach := camera.global_position.distance_to(commander.global_position) + clear_radius()
	var begin := lerpf(float(_shown[&"fog_begin"]), reach, ring)
	_env.fog_depth_begin = begin
	_env.fog_depth_end = begin + lerpf(float(_shown[&"fog_end"]) - float(_shown[&"fog_begin"]), clear_fog_span, ring)
	if fog_near != null:
		fog_near.set_clear_circle(commander.global_position, clear_radius())
	if fog_slices != null:
		fog_slices.set_clear_circle(commander.global_position, clear_radius())


## Moves the screen dust along sand_screen_dir at a steady speed. Like the rain streaks it keeps one
## direction on screen whatever the camera does.
func _update_sand_shift(delta: float) -> void:
	if _overlay_material == null or float(_shown.get(&"sand", 0.0)) <= 0.001:
		return
	_sand_shift = fmod(_sand_shift + sand_screen_speed * delta, 1000.0)
	_overlay_material.set_shader_parameter(&"sand_shift", _sand_shift)
	_overlay_material.set_shader_parameter(&"sand_dir", sand_screen_dir.normalized())


func _update_lightning(delta: float) -> void:
	var profile := get_profile(current)
	if _in_hazard or profile == null or not profile.lightning:
		if _flash > 0.0:
			_flash = 0.0
			_apply_flash()
		return
	_next_flash -= delta
	if _next_flash <= 0.0:
		_next_flash = _rng.randf_range(lightning_gap.x, lightning_gap.y)
		_flash = 1.0
		_rumble_after(profile, _rng.randf_range(thunder_delay.x, thunder_delay.y))
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 2.5, 0.0)
		_apply_flash()


## Debug builds only: the ] key steps through every weather, to check the looks without playing to wave 6.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not OS.is_debug_build() or key == null or not key.pressed or key.echo or key.keycode != KEY_BRACKETRIGHT:
		return
	var ids: Array[StringName] = [CLEAR]
	for data in weathers:
		ids.append(data.id)
	set_weather(ids[(ids.find(current) + 1) % ids.size()])
	get_viewport().set_input_as_handled()


func _on_wave_started(wave_index: int, _is_boss: bool) -> void:
	follow_wave(wave_index)


## The weather that wave brings, unless it is on already. Also for a player who comes into a co-op run in the middle.
func follow_wave(wave_index: int) -> void:
	var id := weather_for_wave(wave_index, _run_seed())
	if id != current:
		set_weather(id, false, wave_index)


func _on_hazard_trial_entered(_wave_index: int, _enemy_types: Array) -> void:
	_in_hazard = true
	_blend_to(_look(_clear, false), hazard_fade_time)
	# The loops keep playing silently, so the same weather comes back where it was on leaving.
	for player in _ambience_players():
		if player.playing:
			_fade_ambience(player, SILENT_DB, hazard_fade_time, false)


func _on_hazard_trial_exited(_result: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void:
	_in_hazard = false
	var profile := get_profile(current)
	_blend_to(_look(profile, false), hazard_fade_time)
	_play_ambience(profile)
	# The room fades the sun back to what it was on entering; the weather's sun follows after it.
	get_tree().create_timer(hazard_fade_time + 0.1).timeout.connect(func() -> void:
		if not _in_hazard:
			_blend_to(_look(get_profile(current)), hazard_fade_time))


## The level's own look, used as the clear weather.
func _read_clear() -> WeatherProfile:
	var clear := WeatherProfile.new()
	clear.id = CLEAR
	if sun != null:
		clear.sun_color = sun.light_color
		clear.sun_energy = sun.light_energy
	if _env != null:
		clear.ambient_color = _env.ambient_light_color
		clear.ambient_energy = _env.ambient_light_energy
		clear.fog_color = _env.fog_light_color
		clear.fog_density = _env.fog_density if _env.fog_enabled else 0.0
		clear.fog_begin = _env.fog_depth_begin
		clear.fog_end = _env.fog_depth_end
	return clear


## The values a profile puts on screen. Without the sun, the sun keeps what it shows now.
func _look(profile: WeatherProfile, with_sun := true) -> Dictionary:
	var look := {
		&"ambient_color": profile.ambient_color, &"ambient_energy": profile.ambient_energy,
		&"fog_color": profile.fog_color, &"fog_density": profile.fog_density,
		&"fog_begin": profile.fog_begin, &"fog_end": profile.fog_end,
		&"sky_tint": profile.sky_tint, &"moon": profile.moon, &"moon_color": profile.moon_color,
		&"overcast": profile.overcast,
		&"rain": profile.rain, &"sand": profile.sand, &"mist": profile.mist,
		&"screen_tint": profile.screen_tint,
		&"clear_ring": 1.0 if profile.clear_around_commander else 0.0,
	}
	if with_sun:
		look[&"sun_color"] = profile.sun_color
		look[&"sun_energy"] = profile.sun_energy
	return look


func _blend_to(target: Dictionary, time: float) -> void:
	if _blend_tween != null:
		_blend_tween.kill()
	_from = _shown.duplicate()
	if sun != null:
		_from[&"sun_color"] = sun.light_color
		_from[&"sun_energy"] = sun.light_energy
	_to = target
	if time <= 0.0:
		_step(1.0)
		return
	_blend_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_blend_tween.tween_method(_step, 0.0, 1.0, time)


func _step(weight: float) -> void:
	var look := {}
	for key: StringName in _to:
		var a: Variant = _from.get(key, _to[key])
		var b: Variant = _to[key]
		if a is Color:
			look[key] = (a as Color).lerp(b, weight)
		else:
			look[key] = lerpf(float(a), float(b), weight)
	_shown.merge(look, true)
	_apply(look)


func _apply(look: Dictionary) -> void:
	if not _in_hazard and sun != null and look.has(&"sun_color"):
		sun.light_color = look[&"sun_color"]
		sun.light_energy = look[&"sun_energy"]
	if _env != null:
		_env.ambient_light_color = look[&"ambient_color"]
		_env.ambient_light_energy = look[&"ambient_energy"]
		_env.fog_enabled = look[&"fog_density"] > 0.001
		_env.fog_light_color = look[&"fog_color"]
		_env.fog_density = look[&"fog_density"]
		_env.fog_depth_begin = look[&"fog_begin"]
		_env.fog_depth_end = look[&"fog_end"]
		_update_clear_circle()
	if _sky != null:
		var tint: Color = look[&"sky_tint"]
		_sky.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
		_sky.set_shader_parameter(&"moon", look[&"moon"])
		_sky.set_shader_parameter(&"overcast", look[&"overcast"])
		var fog_color: Color = look[&"fog_color"]
		_sky.set_shader_parameter(&"overcast_horizon", Vector3(fog_color.r, fog_color.g, fog_color.b))
		var top := fog_color.darkened(0.18)
		_sky.set_shader_parameter(&"overcast_top", Vector3(top.r, top.g, top.b))
		var moon_color: Color = look[&"moon_color"]
		_sky.set_shader_parameter(&"moon_color", Vector3(moon_color.r, moon_color.g, moon_color.b))
	if _overlay_material != null:
		_apply_overlay_rain(look[&"rain"])
		_apply_overlay_sand(look[&"sand"])
		_overlay_material.set_shader_parameter(&"mist", look[&"mist"])
		_overlay_material.set_shader_parameter(&"tint", look[&"screen_tint"])
		_overlay_material.set_shader_parameter(&"aspect", _aspect())
		var on: bool = look[&"rain"] + look[&"sand"] + look[&"mist"] + (look[&"screen_tint"] as Color).a > 0.001
		overlay.visible = on


func _apply_overlay_rain(rain: float) -> void:
	if _overlay_material != null:
		_overlay_material.set_shader_parameter(&"rain",
				rain * (third_person_overlay_rain if _third_person else 1.0))


func _apply_overlay_sand(sand: float) -> void:
	if _overlay_material != null:
		_overlay_material.set_shader_parameter(&"sand",
				sand * (third_person_overlay_sand if _third_person else 1.0))


func _apply_flash() -> void:
	if _sky != null:
		_sky.set_shader_parameter(&"flash", _flash * 0.6)
	if _overlay_material != null:
		_overlay_material.set_shader_parameter(&"flash", _flash * 0.5)


## Thunder for this flash after delay seconds, unless the weather changed or the player went into
## the Hazard Trial room meanwhile.
func _rumble_after(profile: WeatherProfile, delay: float) -> void:
	if thunder_player == null or profile.thunder == null:
		return
	var id := current
	await get_tree().create_timer(delay).timeout
	if not is_inside_tree() or _in_hazard or current != id:
		return
	thunder_player.stream = profile.thunder
	thunder_player.volume_db = profile.thunder_db
	thunder_player.pitch_scale = _rng.randf_range(0.85, 1.1)
	thunder_player.play()


func _play_ambience(profile: WeatherProfile) -> void:
	var players := _ambience_players()
	if players.is_empty():
		return
	var time := _blend_time(get_data(current)) * 0.5
	var stream: AudioStream = profile.ambience if profile != null else null
	# The player already on this loop (back from the Hazard room, or a weather that came back
	# while it was still fading out) keeps it and fades up from where it is.
	var next: AudioStreamPlayer = null
	for player in players:
		if stream != null and player.playing and player.stream == stream:
			next = player
	if next == null and stream != null:
		next = players[0]
		for player in players:
			if not player.playing:
				next = player
				break
	for player in players:
		if player != next and player.playing:
			_fade_ambience(player, SILENT_DB, time, true)
	if next == null:
		return
	if not next.playing or next.stream != stream:
		next.stream = stream
		next.volume_db = SILENT_DB
		next.play()
	_fade_ambience(next, profile.ambience_db, time, false)


func _ambience_players() -> Array[AudioStreamPlayer]:
	var players: Array[AudioStreamPlayer] = []
	for player in [ambience_player, ambience_crossfade_player]:
		if player != null:
			players.append(player)
	return players


func _fade_ambience(player: AudioStreamPlayer, db: float, time: float, stop_after: bool) -> void:
	var running: Tween = _ambience_tweens.get(player)
	if running != null and running.is_valid():
		running.kill()
	var tween := create_tween()
	tween.tween_property(player, "volume_db", db, time)
	if stop_after:
		tween.tween_callback(player.stop)
	_ambience_tweens[player] = tween


func _aspect() -> float:
	var size := overlay.get_viewport_rect().size if overlay != null else Vector2(16, 9)
	return size.x / maxf(size.y, 1.0)


func _run_seed() -> int:
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState if is_inside_tree() else null
	return run_state.run_seed if run_state != null else 0
