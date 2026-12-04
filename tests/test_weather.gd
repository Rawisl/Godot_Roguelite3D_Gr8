extends Node
## Weather over the arena: which wave gets which weather, that a run replays the same skies, that
## a change blends instead of jumping, and that the Hazard Trial room hides it and gives it back.

const WEATHER := preload("res://art/weather/weather.tscn")

var passes := 0
var fails := 0
var world: WorldEnvironment
var sun: DirectionalLight3D
var weather: WeatherController


func _ready() -> void:
	world = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.fog_enabled = true
	world.environment.fog_density = 0.3
	world.environment.ambient_light_energy = 0.5
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1, 0.9, 0.8)
	sun.light_energy = 1.0
	add_child(sun)
	weather = WEATHER.instantiate() as WeatherController
	weather.world = world
	weather.sun = sun
	weather.transition_override = 0.2
	weather.hazard_fade_time = 0.1
	add_child(weather)
	await get_tree().process_frame
	_test_schedule()
	_test_profiles()
	await _test_blend()
	await _test_hazard()
	_test_fog_sheets()
	_test_stats()
	_test_signal_and_ambience()
	await _test_ambience_crossfade()
	await _test_sounds()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _test_schedule() -> void:
	_check(weather.weather_for_wave(1, 42) == WeatherController.CLEAR
			and weather.weather_for_wave(5, 42) == WeatherController.CLEAR, "no weather before wave 6")
	_check(weather.weather_for_wave(6, 42) != WeatherController.CLEAR, "wave 6 gets a weather")
	var same := true
	var holds := true
	var changes := true
	for stretch in 8:
		var wave := 6 + stretch * 5
		same = same and weather.weather_for_wave(wave, 42) == weather.weather_for_wave(wave, 42)
		for offset in 5:
			holds = holds and weather.weather_for_wave(wave + offset, 42) == weather.weather_for_wave(wave, 42)
		if stretch > 0:
			changes = changes and weather.weather_for_wave(wave, 42) != weather.weather_for_wave(wave - 5, 42)
	_check(same, "the same seed gives the same weather")
	_check(holds, "a weather lasts the five waves up to the next boss wave")
	_check(changes, "the weather never rolls the same kind twice in a row")
	# WTH-01: the roll of the first change is seeded with hash(run_seed, "weather", wave_index).
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([42, "weather", GameConfig.weather_start_wave])
	var expected := weather.weathers[rng.randi_range(0, weather.weathers.size() - 1)].id
	_check(weather.weather_for_wave(GameConfig.weather_start_wave, 42) == expected,
			"the first weather is rolled with hash(run_seed, \"weather\", wave_index)")
	_check(GameConfig.weather_start_wave == 6 and GameConfig.weather_interval == 5,
			"the schedule comes from GameConfig (6, then every 5 waves)")
	EventBus.wave_started.emit(5, true)
	_check(weather.current == WeatherController.CLEAR, "the first boss wave keeps clear weather")
	EventBus.wave_started.emit(6, false)
	_check(weather.current != WeatherController.CLEAR, "the wave-start signal applies weather to wave 6")
	weather.set_weather(WeatherController.CLEAR, true)


func _test_profiles() -> void:
	var ids := {}
	for data in weather.weathers:
		ids[data.id] = true
		_check(data.name_key != &"" and data.look != null and data.look.id == data.id,
				"%s has a name key and its own look" % data.id)
	_check(ids.has(&"rain") and ids.has(&"fog") and ids.has(&"sandstorm") and ids.has(&"blood_moon"),
			"the four planned weathers are in the scene")


func _test_blend() -> void:
	var clear_energy := sun.light_energy
	weather.set_weather(&"blood_moon")
	await get_tree().process_frame
	var target := weather.get_profile(&"blood_moon").sun_energy
	_check(not is_equal_approx(sun.light_energy, target) or is_equal_approx(clear_energy, target),
			"a change does not jump straight to the new light")
	await get_tree().create_timer(0.35).timeout
	_check(is_equal_approx(sun.light_energy, target), "after the blend the sun has the blood moon's light")
	_check(world.environment.fog_depth_begin < 60.0, "the weather brings its own fog")


func _test_hazard() -> void:
	weather.set_weather(&"rain", true)
	var overlay := weather.get_node("Layer/Overlay") as ColorRect
	_check(overlay.visible, "rain shows the screen overlay")
	EventBus.hazard_trial_entered.emit(6, [])
	await get_tree().create_timer(0.2).timeout
	_check(not overlay.visible, "the overlay is hidden in the Hazard Trial room")
	_check(weather.current == &"rain", "the main map keeps its weather while the room is in use")
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)
	await get_tree().create_timer(0.45).timeout
	_check(overlay.visible, "leaving the room brings the rain back")
	_check(is_equal_approx(sun.light_energy, 0.45), "leaving the room brings the rain's light back")


func _test_fog_sheets() -> void:
	var slices := weather.fog_slices
	slices.set_budget(500)
	_check(slices.get_sheet_count() == 4, "the lowest particle limit draws 4 fog sheets")
	slices.set_budget(3000)
	_check(slices.get_sheet_count() == 8, "the highest particle limit draws every fog sheet")


func _test_signal_and_ambience() -> void:
	var heard: Array = []
	var listen := func(id: StringName, wave_index: int) -> void: heard.append([id, wave_index])
	EventBus.weather_changed.connect(listen)
	weather.set_weather(&"fog", true, 11)
	weather.set_weather(WeatherController.CLEAR, true, 12)
	EventBus.weather_changed.disconnect(listen)
	_check(heard == [[&"fog", 11], [&"", 12]],
			"EventBus.weather_changed carries the weather and its wave, an empty id for clear")
	var player := weather.ambience_player
	if player == null:
		_check(false, "the weather scene has an ambience player")
		return
	var rain := weather.get_profile(&"rain")
	var saved: AudioStream = rain.ambience
	rain.ambience = AudioStreamGenerator.new()
	player.stop()
	EventBus.hazard_trial_entered.emit(16, [])
	weather.set_weather(&"rain", true, 16)
	_check(not player.playing, "a weather set while in the Hazard Trial room plays no ambience there")
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)
	_check(player.playing, "its ambience starts on leaving the room")
	player.stop()
	rain.ambience = saved
	weather.set_weather(WeatherController.CLEAR, true)



func _test_ambience_crossfade() -> void:
	var rain := weather.get_profile(&"rain").ambience
	var fog := weather.get_profile(&"fog").ambience
	weather.set_weather(&"rain")
	await get_tree().create_timer(0.3).timeout
	weather.set_weather(&"fog")
	var players := _playing_ambience()
	_check(players.size() == 2 and players.any(func(p: AudioStreamPlayer) -> bool: return p.stream == rain)
			and players.any(func(p: AudioStreamPlayer) -> bool: return p.stream == fog),
			"on a change of weather the old loop keeps playing while the new one fades in")
	await get_tree().create_timer(0.3).timeout
	players = _playing_ambience()
	_check(players.size() == 1 and players[0].stream == fog and is_equal_approx(players[0].volume_db, weather.get_profile(&"fog").ambience_db),
			"once the fade is over only the new loop plays, at its own volume")
	weather.set_weather(WeatherController.CLEAR)
	weather.set_weather(&"fog")
	await get_tree().create_timer(0.3).timeout
	players = _playing_ambience()
	_check(players.size() == 1 and players[0].stream == fog,
			"a weather back before its loop has faded out keeps playing instead of being stopped")
	weather.set_weather(WeatherController.CLEAR)
	await get_tree().create_timer(0.3).timeout
	_check(_playing_ambience().is_empty(), "clear weather fades every loop out and stops it")


func _playing_ambience() -> Array[AudioStreamPlayer]:
	var playing: Array[AudioStreamPlayer] = []
	for player in [weather.ambience_player, weather.ambience_crossfade_player]:
		if player != null and player.playing:
			playing.append(player)
	return playing

func _test_sounds() -> void:
	var looping := true
	for data in weather.weathers:
		var stream := data.look.ambience as AudioStreamOggVorbis
		looping = looping and stream != null and stream.loop
	_check(looping, "every weather has a looping ambience")
	var rain := weather.get_profile(&"rain")
	_check(rain.thunder != null and not (rain.thunder as AudioStreamOggVorbis).loop,
			"rain has a distant thunder that plays once")
	var player := weather.thunder_player
	weather.lightning_gap = Vector2(0.05, 0.05)
	weather.thunder_delay = Vector2(0.05, 0.05)
	weather.set_weather(&"rain", true)
	await get_tree().create_timer(0.4).timeout
	_check(player != null and player.playing and player.stream == rain.thunder, "thunder rolls after a lightning flash")
	player.stop()
	EventBus.hazard_trial_entered.emit(16, [])
	await get_tree().create_timer(0.4).timeout
	_check(not player.playing, "no thunder inside the Hazard Trial room")
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)
	weather.set_weather(WeatherController.CLEAR, true)
	weather.lightning_gap = Vector2(7.0, 16.0)


## The gameplay stats table of docs/update1/weather/design_weather.md.
const STATS_TABLE := {
	&"rain": {&"burn_duration_mult": 0.5},
	&"fog": {&"tower_range_mult": 0.85},
	&"sandstorm": {&"arrow_range_mult": 0.9, &"enemy_speed_mult": 0.9},
	&"blood_moon": {&"enemy_speed_mult": 1.1, &"enemy_damage_mult": 1.1},
}
const STAT_KEYS: Array[StringName] = [&"burn_duration_mult", &"tower_range_mult",
		&"arrow_range_mult", &"enemy_speed_mult", &"enemy_damage_mult"]


func _test_stats() -> void:
	for id: StringName in STATS_TABLE:
		weather.set_weather(id, true)
		var table: Dictionary = STATS_TABLE[id]
		var ok := weather.get_stats() != null and weather.get_stats().id == id
		for key in STAT_KEYS:
			ok = ok and is_equal_approx(weather.get_multiplier(key), table.get(key, 1.0))
		_check(ok, "%s puts exactly its table stats on the fight" % id)
	var unit := Node3D.new()
	add_child(unit)
	weather.set_weather(&"blood_moon", true)
	_check(is_equal_approx(WeatherController.multiplier(unit, &"enemy_damage_mult"), 1.1),
			"a unit on the main map gets the weather's multiplier")
	var room_unit := HazardProbe.new()
	room_unit.in_hazard_room = true
	add_child(room_unit)
	_check(is_equal_approx(WeatherController.multiplier(room_unit, &"enemy_damage_mult"), 1.0),
			"a unit in the Hazard Trial room gets no weather stats")
	EventBus.hazard_trial_entered.emit(26, [])
	_check(is_equal_approx(WeatherController.multiplier(unit, &"enemy_speed_mult"), 1.1),
			"the main map keeps the weather's stats while the room is in use")
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)
	weather.set_weather(WeatherController.CLEAR, true)
	var neutral := weather.get_stats() == null
	for key in STAT_KEYS:
		neutral = neutral and is_equal_approx(WeatherController.multiplier(unit, key), 1.0)
	_check(neutral, "when the weather clears every stat is back to 1")
	unit.queue_free()
	room_unit.queue_free()


## Stands in for a unit inside the Hazard Trial room.
class HazardProbe extends Node3D:
	var in_hazard_room := false


func _check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)
