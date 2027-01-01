extends Node
## Manual test for AudioManager voice limits, priorities, repeat window, Pause, pitch, music
## crossfade and tracks per state, music dips and the boss cues, audio settings and focus mute.
## Not shipped.
## Run with F6, prints OK/FAIL per case then quits.

const AM_SCENE := preload("res://autoload/audio_manager.tscn")

var _pass := 0
var _fail := 0
var _am: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The autoload AudioManager would also answer the EventBus signals sent here, with the
	# shipped library, so it is unplugged while the test instances run.
	var autoload := get_node("/root/AudioManager")
	EventBus.sfx_requested.disconnect(autoload._on_sfx_requested)
	EventBus.pause_changed.disconnect(autoload._on_pause_changed)
	EventBus.settings_changed.disconnect(autoload._on_settings_changed)
	EventBus.duck_requested.disconnect(autoload.duck)
	EventBus.boss_phase_changed.disconnect(autoload._on_boss_phase_changed)
	EventBus.boss_enraged.disconnect(autoload._on_boss_enraged)
	_run()
	_free_manager()
	_test_skill_cleanup()
	EventBus.sfx_requested.connect(autoload._on_sfx_requested)
	EventBus.pause_changed.connect(autoload._on_pause_changed)
	EventBus.settings_changed.connect(autoload._on_settings_changed)
	EventBus.duck_requested.connect(autoload.duck)
	EventBus.boss_phase_changed.connect(autoload._on_boss_phase_changed)
	EventBus.boss_enraged.connect(autoload._on_boss_enraged)
	# The test instances wrote to the shared buses; put back the autoload's volumes.
	autoload._apply_buses()
	TimeManager.reset()
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	# The AudioServer lets go of finished playbacks on its next mix; quitting in this frame leaks them.
	for i in 3:
		await get_tree().process_frame
	get_tree().quit(1 if _fail > 0 else 0)

## Stops every voice first, so no playback is left with the AudioServer.
func _free_manager() -> void:
	if _am == null:
		return
	for player in _am.find_children("*", "AudioStreamPlayer", true, false):
		(player as AudioStreamPlayer).stop()
	_am.free()
	_am = null

func _test_skill_cleanup() -> void:
	var skills := preload("res://audio/skill_sfx.gd").new()
	add_child(skills)
	var cue := {"sounds": ["whirlwind.ogg"]}
	var first := skills._play_cue(cue, &"whirlwind", 0.0)
	skills._fade_out(first)
	var old: Tween = skills._fades[first]
	skills._fade_out(first)
	_check("repeat fade cancels the previous tween", not old.is_valid())
	var fade: Tween = skills._fades[first]
	for i in skills.MAX_PLAYERS:
		skills._play_cue(cue, &"whirlwind", 0.0)
	_check("reused skill voice loses stale fade", not fade.is_valid() and first.playing)
	skills._on_skill_cast(&"triple_dash", 0, 1, Vector3.ZERO, 0.0)
	skills._start_rain(false)
	_check("dash and rain active before exit", not skills._pending.is_empty() and skills._rain_following)
	var pending: Tween = skills._pending.front()
	skills._on_app_state_changed(GameState.AppState.MAIN_MENU, GameState.AppState.RUN)
	_check("run exit cancels delayed skills and rain", not pending.is_valid() and not skills._rain_following and skills._fades.is_empty())
	_check("no skill audio survives run exit", skills._players.all(func(p): return not p.playing))
	# A stand-in in the commander group (a demo, a preview) has no is_dodging.
	var stand_in := Node3D.new()
	stand_in.add_to_group(&"commander")
	add_child(stand_in)
	skills._was_dodging = true
	skills._watch_dodge()
	_check("a commander without is_dodging is not dodging", not skills._was_dodging)
	stand_in.free()
	skills.free()


func _new_manager() -> void:
	_free_manager()
	_am = AM_SCENE.instantiate()
	add_child(_am)
	var lib := SfxLibrary.new()
	for i in 10:
		lib.entries.append(_entry(StringName("unit_%d" % i), &"SFX", AudioManager.PRIORITY_UNIT))
	for i in 10:
		lib.entries.append(_entry(StringName("t1_%d" % i), &"UI", AudioManager.PRIORITY_T1))
	lib.entries.append(_entry(&"tower", &"SFX", AudioManager.PRIORITY_TOWER))
	lib.entries.append(_entry(&"commander", &"SFX", AudioManager.PRIORITY_COMMANDER))
	lib.entries.append(_entry(&"click", &"UI", AudioManager.PRIORITY_COMMANDER))
	lib.entries.append(_entry(&"boss_enraged", &"SFX", AudioManager.PRIORITY_T1))
	for id in [&"boss_stomp_windup", &"level_up", &"reward_cards", &"tower_destroyed", &"fortress_heavy_hit", &"alert_t1", &"low_hp_heartbeat"]:
		lib.entries.append(_entry(id, &"SFX", AudioManager.PRIORITY_T1))
	_am.set_library(lib)
	TimeManager.real_time = 100.0

func _entry(id: StringName, bus: StringName, priority: int) -> SfxEntry:
	var e := SfxEntry.new()
	e.id = id
	e.bus = bus
	e.priority = priority
	# Two seconds of silence so a voice stays busy for the whole test.
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(22050 * 2 * 2)
	wav.data = data
	e.stream = wav
	return e

func _wait(seconds: float) -> void:
	TimeManager.real_time += seconds

func _run() -> void:
	# Library from the autoload scene loads every placeholder sound.
	var shipped: Node = AM_SCENE.instantiate()
	add_child(shipped)
	for id in [&"ui_click", &"alert_t1", &"commander_hit", &"boss_stomp_windup", &"tower_arrow_shot", &"enemy_hit", &"boss_enraged",
			&"level_up", &"reward_cards", &"tower_destroyed", &"fortress_heavy_hit", &"low_hp_heartbeat",
			&"result_clash_left", &"result_clash_right"]:
		_check("shipped library has %s" % id, shipped._entries.has(id) and shipped._entries[id].stream != null)
	_check("pool has 32 voices", shipped._voices.size() == 32)
	# every state has a track; loops loop, stings play once.
	var tracks: MusicLibrary = shipped.music
	for key in [&"menu", &"prep", &"combat", &"boss", &"run_end"]:
		var t: AudioStream = tracks.get(key)
		_check("shipped %s track loops" % key, t is AudioStreamOggVorbis and t.loop)
	for key in [&"win_sting", &"lose_sting", &"victory_sting", &"endless_end_sting"]:
		var t: AudioStream = tracks.get(key)
		_check("shipped %s plays once" % key, t is AudioStreamOggVorbis and not t.loop)
	_check("combat and boss tracks differ", tracks.combat != tracks.boss)
	shipped.free()

	_new_manager()
	_check("unknown id is ignored", not _am.play(&"missing"))

	# repeat window, 50 ms at x1 and 80 ms at x3.
	_check("first play starts", _am.play(&"unit_0"))
	_check("same sound inside 50 ms is skipped", not _am.play(&"unit_0"))
	_wait(0.06)
	_check("same sound after 50 ms plays", _am.play(&"unit_0"))
	TimeManager.set_time_scale(3)
	_wait(0.06)
	_check("at x3, 60 ms is still inside the window", not _am.play(&"unit_0"))
	_wait(0.03)
	_check("at x3, 90 ms plays", _am.play(&"unit_0"))
	TimeManager.set_time_scale(1)
	TimeManager.real_time = 50.0
	_check("a clock set back does not silence the sound", _am.play(&"unit_0"))
	TimeManager.real_time = 100.5
	TimeManager.set_time_scale(3)
	# the game speed never reaches the pitch.
	_check("pitch stays 1 at x3", _all_pitch_one() and is_equal_approx(AudioServer.playback_speed_scale, 1.0))
	TimeManager.set_time_scale(1)

	# at most 4 copies of one sound.
	_new_manager()
	for i in 4:
		_am.play(&"unit_1")
		_wait(0.1)
	_check("fifth copy of a unit sound is dropped", not _am.play(&"unit_1") and _am.playing_count(&"unit_1") == 4)
	for i in 4:
		_am.play(&"t1_0")
		_wait(0.1)
	_check("fifth copy of a T1 restarts the oldest", _am.play(&"t1_0") and _am.playing_count(&"t1_0") == 4)

	# 32 voices, lower priority replaced first, equal priority not replaced.
	_new_manager()
	_fill(&"unit_", 8)
	_check("32 unit sounds fill the pool", _am.playing_count() == 32)
	_check("another unit sound is dropped when full", not _am.play(&"unit_8"))
	_check("a tower sound replaces a unit sound", _am.play(&"tower") and _am.playing_count() == 32 and _am.playing_count(&"tower") == 1)
	_check("the oldest unit sound was the one replaced", _am.playing_count(&"unit_0") == 3)
	_check("a commander sound replaces a unit before a tower", _am.play(&"commander") and _am.playing_count(&"tower") == 1)

	# T1 is never dropped, even when every voice is a T1.
	_new_manager()
	_fill(&"t1_", 8)
	_check("T1 still plays when 32 T1 sounds are playing", _am.play(&"t1_8") and _am.playing_count() == 33)
	_check("a commander sound cannot replace a T1", not _am.play(&"commander"))

	# Pause stops gameplay SFX, UI keeps playing, music drops by half.
	_new_manager()
	var music: AudioStreamPlayer = _am.get_node("MusicPlayer")
	_am.play_music(_track(1.0))
	_tick(2.0)
	music = _am._decks[_am._front]
	_am.play(&"unit_0")
	TimeManager.request_pause(TimeManager.REASON_USER)
	_wait(0.1)
	_check("gameplay sound is not started while paused", not _am.play(&"unit_1"))
	_check("UI sound plays while paused", _am.play(&"click"))
	_check("music is half volume while paused", is_equal_approx(music.volume_db, -6.0))
	TimeManager.release_pause(TimeManager.REASON_USER)
	_check("music is back after Pause", is_equal_approx(music.volume_db, 0.0))
	_check("gameplay sound plays again after Pause", _am.play(&"unit_1"))

	# EventBus path with a negative priority uses the entry's priority.
	_new_manager()
	_fill(&"unit_", 8)
	EventBus.sfx_requested.emit(&"tower", Vector3.ZERO, -1)
	_check("sfx_requested plays through EventBus with the entry priority", _am.playing_count(&"tower") == 1)

	_test_new_cues()
	_run_music()
	_run_page_music()
	_run_ducking()
	_run_settings()

## The sounds of kills, building and refusals, and the per-sound limits.
func _test_new_cues() -> void:
	var shipped: Node = AM_SCENE.instantiate()
	add_child(shipped)
	for id in [&"wave_horn", &"boss_horn", &"boss_defeated", &"ui_click", &"tower_arrow_shot", &"tower_cannon_shot", &"enemy_death", &"enemy_explode", &"tower_build",
			&"tower_upgrade", &"commander_die", &"commander_revive", &"potion", &"deny", &"commander_hit",
			&"sword_hit_bone", &"sword_hit_armor", &"sword_finisher", &"enemy_swing", &"enemy_bow", &"enemy_siege"]:
		var entry: SfxEntry = shipped._entries.get(id)
		_check("shipped library has %s" % id, entry != null and entry.stream != null
				and not entry.variants.has(null))
	shipped.free()

	_new_manager()
	var lib: SfxLibrary = _am.library
	for id in [&"enemy_death", &"deny", &"tower_build"]:
		lib.entries.append(_entry(id, &"SFX", AudioManager.PRIORITY_UNIT))
	var death: SfxEntry = lib.entries[-3]
	death.min_gap = 0.2
	death.max_instances = 2
	_am.set_library(lib)
	var died := func(source: StringName, type: StringName, in_hazard: bool) -> void:
		EventBus.enemy_died.emit(type, 1, 0, 0.0, 0, Vector3.ZERO, source, true, in_hazard)
	died.call(&"OTHER", &"grunt", false)
	died.call(&"HERO", &"bulwark", false)
	died.call(&"HERO", &"grunt", true)
	_check("a unit removed, a boss and a unit of the other place die silently", _am.playing_count(&"enemy_death") == 0)
	died.call(&"TOWER", &"grunt", false)
	_wait(0.1)
	died.call(&"TOWER", &"grunt", false)
	_check("its own gap holds a dense sound back", _am.playing_count(&"enemy_death") == 1)
	for i in 3:
		_wait(0.3)
		died.call(&"HERO", &"grunt", false)
	_check("its own limit caps the copies", _am.playing_count(&"enemy_death") == 2)
	EventBus.build_denied.emit(&"PAUSED", 0)
	_check("a refusal is heard", _am.playing_count(&"deny") == 1)
	EventBus.tower_built.emit(&"slot", &"arrow")
	_check("building is heard", _am.playing_count(&"tower_build") == 1)

	_new_manager()
	lib = _am.library
	for i in 4:
		var mob := _entry(StringName("mob_%d" % i), &"SFX", AudioManager.PRIORITY_UNIT)
		mob.crowd = true
		lib.entries.append(mob)
	var big := _entry(&"big", &"SFX", AudioManager.PRIORITY_T1)
	big.duck_db = -9.0
	big.duck_time = 1.0
	lib.entries.append(big)
	_am.set_library(lib)
	_am.max_crowd_voices = 3
	for i in 4:
		_am.play(StringName("mob_%d" % i))
	_check("crowd sounds share one limit", _am.playing_count() == 3)
	_check("others still play over a full crowd", _am.play(&"tower"))
	_am.play(&"big")
	_tick(0.1)
	_check("a sound with a dip turns the music down", _am.duck_db() < -8.0)

	_new_manager()
	lib = _am.library
	for id in [&"wave_horn", &"boss_horn"]:
		lib.entries.append(_entry(id, &"SFX", AudioManager.PRIORITY_UNIT))
	_am.set_library(lib)
	EventBus.wave_started.emit(5, true)
	_check("a boss wave opens without a horn of its own", _am.playing_count(&"wave_horn") + _am.playing_count(&"boss_horn") == 0)
	get_tree().paused = true
	EventBus.boss_intro_started.emit(&"bulwark", 5)
	_check("the boss horn sounds in the paused intro", _am.playing_count(&"boss_horn") == 1)
	get_tree().paused = false



func _run_music() -> void:
	# 1.5 s crossfade in real time, the same while paused and at x3.
	_new_manager()
	var a := _track(1.0)
	var b := _track(1.0)
	_am.play_music(a)
	_tick(0.75)
	_check("a new track is half in after 0.75 s", is_equal_approx(_am.music_gains().max(), 0.5))
	_tick(0.75)
	_check("a new track is fully in after 1.5 s", is_equal_approx(_am.music_gains().max(), 1.0))
	_am.play_music(a)
	_check("asking for the track already playing changes nothing", _am.current_music() == a and is_equal_approx(_am.music_gains().max(), 1.0))
	TimeManager.set_time_scale(3)
	TimeManager.request_pause(TimeManager.REASON_USER)
	_am.play_music(b)
	_tick(0.75)
	var g: Array = _am.music_gains()
	_check("paused at x3, the crossfade is halfway after 0.75 real s", is_equal_approx(g[0], 0.5) and is_equal_approx(g[1], 0.5))
	_check("both tracks play during the crossfade", _am._decks[0].playing and _am._decks[1].playing)
	_tick(0.75)
	_check("the old track stops when the crossfade ends", _am.current_music() == b and _playing_decks() == 1)
	_am.hush_music(0.3)
	_tick(0.3)
	_check("off the web a loading screen leaves the music alone", not _am._decks[_am._front].stream_paused and _am._hush_gain == 1.0)
	_am.hushes_for_loading = true
	_am.hush_music(0.3)
	_tick(0.15)
	_check("on the web the music fades out behind it", is_equal_approx(_am._hush_gain, 0.5) and not _am._decks[_am._front].stream_paused)
	_tick(0.2)
	_check("then stands still", _am._decks[_am._front].stream_paused and _am.current_music() == b)
	_am.unhush_music()
	_tick(1.5)
	_check("and goes on afterwards", not _am._decks[_am._front].stream_paused and _am._decks[_am._front].playing and _am._hush_gain == 1.0)
	_check("music pitch stays 1", _am._decks[0].pitch_scale == 1.0 and _am._decks[1].pitch_scale == 1.0)
	TimeManager.release_pause(TimeManager.REASON_USER)
	TimeManager.set_time_scale(1)

	# Tracks per state.
	_new_manager()
	var lib := MusicLibrary.new()
	for key in [&"menu", &"prep", &"combat", &"boss", &"run_end"]:
		lib.set(key, _track(1.0))
	lib.win_sting = _track(0.2, false)
	lib.lose_sting = _track(0.2, false)
	lib.victory_sting = _track(0.2, false)
	lib.endless_end_sting = _track(0.2, false)
	_am.music = lib
	for pair in [[&"PREP", lib.prep], [&"COMBAT", lib.combat], [&"BOSS_INTRO", lib.boss], [&"BOSS_COMBAT", lib.boss]]:
		_am._on_wave_state_changed(pair[0])
		_check("%s plays its track" % pair[0], _am.current_music() == pair[1])
	_am._on_app_state_changed(GameState.AppState.MAIN_MENU, GameState.AppState.BOOT)
	_check("MainMenu plays the menu track", _am.current_music() == lib.menu)
	_am._on_app_state_changed(GameState.AppState.META_SHOP, GameState.AppState.MAIN_MENU)
	_check("MetaShop keeps the menu track", _am.current_music() == lib.menu)
	_am._on_wave_state_changed(&"PREP")
	_am._on_wave_state_changed(&"SUMMARY")
	_check("SUMMARY no longer changes the music or plays a sting", _am.current_music() == lib.prep and not _am._sting.playing)
	_am._on_app_state_changed(GameState.AppState.RUN_END, GameState.AppState.RUN)
	_check("RunEnd waits for the swords before the loss cue", _am.current_music() == null and not _am._sting.playing)
	_am.play_defeat_sting()
	_check("The falling swords play the lose sting", _am.current_music() == null and _am._sting.stream == lib.lose_sting)
	var saved_summary := GameState.last_run_summary
	GameState.last_run_summary = {"victory_reached": true}
	_am._on_app_state_changed(GameState.AppState.RUN_END, GameState.AppState.RUN)
	_check("RunEnd after the victory wave plays the endless sting", _am._sting.stream == lib.endless_end_sting)
	GameState.last_run_summary = saved_summary
	_am._on_wave_state_changed(&"BOSS_COMBAT")
	EventBus.run_victory.emit(30, {})
	_check("the victory panel plays the victory sting, then the track of the running state", _am._sting.stream == lib.victory_sting and _am._after_sting == lib.boss)
	_am._on_wave_state_changed(&"PREP")
	_check("a new state cancels the track waiting for the sting", _am._after_sting == null and _am.current_music() == lib.prep)
	# Hazard Trial room (HAZARD_TRIAL row of the music table).
	_am._on_wave_state_changed(&"PREP")
	_am._on_wave_state_changed(&"HAZARD_TRIAL")
	_check("the HAZARD_TRIAL state alone keeps the PREP track", _am.current_music() == lib.prep)
	_am._on_hazard_trial_entered(3, [&"grunt", &"archer"])
	_check("a room without a boss plays the COMBAT track", _am.current_music() == lib.combat)
	var shipped: SfxLibrary = load("res://audio/sfx_library.tres")
	var muted := shipped.entries.filter(func(entry: SfxEntry) -> bool: return entry.muted_in_room) \
			.map(func(entry: SfxEntry) -> StringName: return entry.id)
	# Not compared as a sorted array: StringNames do not sort by their letters.
	# The Inferno's siege engines (siege_*) are out in the world too.
	var towers := muted.filter(func(id: StringName) -> bool: return not String(id).begins_with("siege_"))
	_check("tower shots and blows on towers are the sounds muted in the room",
			towers.size() == 8 and towers.has(&"enemy_siege") and towers.has(&"tower_arrow_shot")
			and towers.has(&"tower_cannon_shot") and towers.has(&"tower_chain_zap") and towers.has(&"tower_laser_shot")
			and towers.has(&"tower_giant_arrow_shot") and towers.has(&"tower_gravity_field")
			and towers.has(&"tower_smoke_cloud"))
	_am._on_hazard_trial_exited(&"CLEARED", 5, 20, 3.0, 1)
	_check("leaving the room goes back to the PREP track, no sting", _am.current_music() == lib.prep and not _am._sting.playing)
	_am._on_wave_state_changed(&"PREP")
	_check("the PREP state after leaving keeps the same track", _am.current_music() == lib.prep)
	_am._on_hazard_trial_entered(5, [&"bulwark", &"grunt"])
	_check("a room with the boss plays the boss track", _am.current_music() == lib.boss)
	_tick(0.75)
	var mid: float = _am.music_gains().max()
	_tick(0.8)
	_check("the room track crossfades in about 1.5 s (half way %.2f)" % mid, mid < 0.99 and is_equal_approx(_am.music_gains().max(), 1.0))
	_am._on_hazard_trial_exited(&"DIED", 1, 4, 1.0, 0)
	_check("leaving a boss room goes back to the PREP track", _am.current_music() == lib.prep)
	_am._on_wave_state_changed(&"COMBAT")
	_am._on_wave_state_changed(&"HAZARD_TRIAL")
	_am._on_hazard_trial_entered(7, [&"grunt"])
	_am._on_hazard_trial_exited(&"LEFT", 2, 8, 1.0, 0)
	_check("leaving the room mid combat goes back to the COMBAT track", _am.current_music() == lib.combat and not _am._sting.playing)
	_am._on_wave_state_changed(&"PREP")
	_tick(0.75)
	var prep_mid: float = _am.music_gains().max()
	_check("a short PREP between waves still crossfades (half way %.2f)" % prep_mid, _am.current_music() == lib.prep and prep_mid < 0.99)
	_tick(0.8)
	_am.music = MusicLibrary.new()
	_am._on_wave_state_changed(&"COMBAT")
	_check("a missing track fades to silence", _am.current_music() == null)

## On the web the page plays the tracks its export put beside it (WebMusicPlayer).
func _run_page_music() -> void:
	var said: Array[String] = []
	var was_page: Callable = WebMusicPlayer.page
	const MENU := "res://audio/music/Skye Cuillin.ogg"
	const LIGHT := "res://audio/music/Silver Blue Light.ogg"
	var files := {MENU: "index.music_a.m4a", LIGHT: "index.music_b.m4a"}
	WebMusicPlayer._files = null
	WebMusicPlayer.page = func(code: String) -> Variant:
		if code.contains("JSON.stringify"):
			return JSON.stringify(files)
		said.append(code)
		return null
	_new_manager()
	var lib := (load("res://audio/music_library.tres") as MusicLibrary).duplicate() as MusicLibrary
	lib._tracks = {}
	_am.music = lib
	_check("the page's decks play the music", _am._decks[0] is WebMusicPlayer and _am._decks[1] is WebMusicPlayer and not _am.hushes_for_loading)
	_check("a track of the page is known by its path", lib.menu != null and lib.run_end == lib.winning_outro and lib.menu != lib.run_end
			and lib.combat is AudioStreamOggVorbis)
	_am.play_music(lib.menu)
	_check("the page is told the file", said.any(func(code: String) -> bool: return code.contains(".play(") and code.contains("index.music_a.m4a")))
	_tick(0.75)
	said.clear()
	for deck: Node in _am._decks:
		deck._process(0.0)
	var half: float = _am._decks[_am._front]._told
	_tick(0.75)
	for deck: Node in _am._decks:
		deck._process(0.0)
	var full: float = _am._decks[_am._front]._told
	_check("its volume follows the fade", said.size() == 2 and said[0].contains(".volume(") and full > 0.0 and is_equal_approx(half, full * 0.5))
	var master := AudioServer.get_bus_volume_db(0)
	AudioServer.set_bus_volume_db(0, master - 6.0)
	_am._decks[_am._front]._process(0.0)
	_check("and the volume settings", is_equal_approx(_am._decks[_am._front]._told, full * db_to_linear(-6.0)))
	AudioServer.set_bus_volume_db(0, master)
	_am._decks[_am._front]._process(0.0)
	said.clear()
	_am._decks[_am._front]._process(0.0)
	_check("a volume that stands is told once", said.is_empty())
	_am.play_music(lib.run_end)
	_tick(1.6)
	_check("the old track stops in the page after the crossfade", said.any(func(code: String) -> bool: return code.contains(".stop("))
			and _am.current_music() == lib.winning_outro and _playing_decks() == 1)
	_free_manager()
	WebMusicPlayer.page = was_page
	WebMusicPlayer._files = null
	WebMusicPlayer._tracks.clear()
	for key: String in ["menu_path", "prep_path", "combat_path", "boss_path", "run_end_path", "winning_outro_path"]:
		var copy := "res://export_templates/music/" + WebMusicPlayer.copy_name(lib.get(key))
		_check("the web has a copy of %s" % copy.get_file(), FileAccess.file_exists(copy))


func _run_ducking() -> void:
	# A dip goes down fast, holds for its time in real seconds, then comes back.
	_new_manager()
	_am.play_music(_track(1.0))
	_tick(2.0)
	var deck: AudioStreamPlayer = _am._decks[_am._front]
	EventBus.duck_requested.emit(-8.0, 0.5)
	_tick(0.05)
	_check("duck_requested dips the music by its depth", is_equal_approx(_am.duck_db(), -8.0) and is_equal_approx(deck.volume_db, -8.0))
	_tick(0.4)
	_check("the dip holds for its time", is_equal_approx(_am.duck_db(), -8.0))
	_tick(0.05 + _am.duck_release)
	_check("the music comes back after the dip", is_equal_approx(_am.duck_db(), 0.0) and is_equal_approx(deck.volume_db, 0.0))

	_am.duck(-4.0, 1.0)
	_am.duck(8.0, 0.2)
	_tick(0.6)
	_check("two dips together keep the deeper depth and the later end", is_equal_approx(_am.duck_db(), -8.0))
	_tick(0.4 + _am.duck_release)
	_check("and end together", is_equal_approx(_am.duck_db(), 0.0))

	TimeManager.set_time_scale(3)
	TimeManager.request_pause(TimeManager.REASON_USER)
	_am.duck(-8.0, 0.5)
	_tick(0.05)
	_check("paused at x3 the dip adds to the Pause drop", is_equal_approx(deck.volume_db, -8.0 + _am.pause_music_db))
	_tick(0.45 + _am.duck_release)
	_check("paused at x3 the dip still ends after its real time", is_equal_approx(_am.duck_db(), 0.0))
	TimeManager.release_pause(TimeManager.REASON_USER)
	TimeManager.set_time_scale(1)

	# The boss armor breaking dips the music; other phases do not.
	EventBus.boss_phase_changed.emit(&"EXPOSED")
	_tick(0.05)
	_check("EXPOSED alone does not dip the music", is_equal_approx(_am.duck_db(), 0.0))
	EventBus.boss_phase_changed.emit(&"TRANSITION")
	_tick(0.05)
	_check("the armor breaking dips the music", is_equal_approx(_am.duck_db(), _am.boss_duck_db))
	_tick(_am.boss_duck_time + _am.duck_release)
	_check("for boss_duck_time", is_equal_approx(_am.duck_db(), 0.0))

	# Enrage: dip and its own cue, never dropped even with every voice taken.
	_fill(&"unit_", 10)
	_fill(&"t1_", 8)
	EventBus.boss_enraged.emit()
	_tick(0.05)
	_check("boss_enraged dips the music", is_equal_approx(_am.duck_db(), _am.boss_duck_db))
	_check("boss_enraged plays its cue over a full pool", _am.playing_count(&"boss_enraged") == 1)

	# Game cues, one sound each.
	_new_manager()
	EventBus.telegraph_started.emit(&"stomp", Vector3.ZERO, 3.0, 1.0)
	_check("the stomp telegraph plays the wind-up", _am.playing_count(&"boss_stomp_windup") == 1)
	EventBus.telegraph_started.emit(&"other", Vector3.ZERO, 3.0, 1.0)
	_check("another telegraph plays nothing more", _am.playing_count(&"boss_stomp_windup") == 1)
	EventBus.level_up.emit(4, 1)
	_check("level up plays its cue", _am.playing_count(&"level_up") == 1)
	EventBus.reward_offered.emit([], 0)
	_check("reward cards on screen play their cue", _am.playing_count(&"reward_cards") == 1)
	EventBus.tower_destroyed.emit(&"W1")
	_check("a tower destroyed plays its cue", _am.playing_count(&"tower_destroyed") == 1)
	EventBus.fortress_hp_changed.emit(990, 1000, -10)
	_check("a small hit on the Fortress is silent", _am.playing_count(&"fortress_heavy_hit") == 0)
	EventBus.fortress_hp_changed.emit(900, 1000, -90)
	_check("a heavy hit on the Fortress plays its cue", _am.playing_count(&"fortress_heavy_hit") == 1)
	EventBus.fortress_hp_changed.emit(1000, 1000, 100)
	_check("a repair is silent", _am.playing_count(&"fortress_heavy_hit") == 1)
	EventBus.alert_requested.emit(2, &"x", {})
	_check("a T2 alert has no siren", _am.playing_count(&"alert_t1") == 0)
	EventBus.alert_requested.emit(1, &"x", {})
	_check("a T1 alert plays the siren", _am.playing_count(&"alert_t1") == 1)
	EventBus.commander_low_hp_changed.emit(false)
	_check("leaving low HP plays no heartbeat", _am.playing_count(&"low_hp_heartbeat") == 0)
	EventBus.commander_low_hp_changed.emit(true)
	_check("falling to low HP plays the heartbeat", _am.playing_count(&"low_hp_heartbeat") == 1)

	# The boss track runs on from BOSS_INTRO into BOSS_COMBAT without starting over.
	_new_manager()
	var lib := MusicLibrary.new()
	lib.prep = _track(1.0)
	lib.boss = _track(1.0)
	_am.music = lib
	_am._on_wave_state_changed(&"PREP")
	_tick(2.0)
	_am._on_wave_state_changed(&"BOSS_INTRO")
	_tick(2.0)
	var front: int = _am._front
	_am._on_wave_state_changed(&"BOSS_COMBAT")
	_tick(0.1)
	_check("BOSS_COMBAT keeps the boss track from BOSS_INTRO playing", _am._front == front and _am.current_music() == lib.boss
		and is_equal_approx(_am.music_gains()[front], 1.0) and _playing_decks() == 1)

func _run_settings() -> void:
	_new_manager()
	var buses := {&"Master": 0.8, &"Music": 0.6, &"SFX": 0.8, &"UI": 0.7}
	var ok := true
	for bus in buses:
		ok = ok and is_equal_approx(_bus_linear(bus), buses[bus])
	_check("bus defaults are Master 80%, Music 60%, SFX 80%, UI 70%", ok)
	EventBus.settings_changed.emit(&"settings", &"volume_music", 0.3)
	_check("volume_music sets the Music bus", is_equal_approx(_bus_linear(&"Music"), 0.3))
	EventBus.settings_changed.emit(&"settings", &"volume_sfx", 0.0)
	_check("volume 0 mutes the bus", AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")))
	EventBus.settings_changed.emit(&"settings", &"volume_sfx", 0.8)
	_check("raising it again unmutes", not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")))

	# focus out mutes Master at once, focus in fades back over 0.5 s.
	_am._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check("losing focus mutes Master", AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")))
	_am._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_tick(0.25)
	_check("halfway back after 0.25 s", is_equal_approx(_bus_linear(&"Master"), 0.4))
	_tick(0.25)
	_check("back to the Master volume after 0.5 s", is_equal_approx(_bus_linear(&"Master"), 0.8))
	EventBus.settings_changed.emit(&"settings", &"mute_on_focus_loss", false)
	_am._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check("with the option off, losing focus keeps the sound", is_equal_approx(_bus_linear(&"Master"), 0.8))
	EventBus.settings_changed.emit(&"settings", &"mute_on_focus_loss", true)
	EventBus.settings_changed.emit(&"settings", &"volume_music", 0.6)

	# Audio tab sends the same keys.
	var tab: Control = load("res://ui/screens/tab_audio.tscn").instantiate()
	add_child(tab)
	var slider: HSlider = tab.get_node("%Rows/volume_ui/Slider")
	_check("audio tab starts at the current UI volume", is_equal_approx(slider.value, 70.0))
	slider.value = 40
	_check("moving the UI slider sets the UI bus", is_equal_approx(_bus_linear(&"UI"), 0.4))
	var mute: CheckButton = tab.get_node("%MuteOnFocusLoss")
	mute.button_pressed = false
	_check("the focus checkbox sets mute_on_focus_loss", _am.get_setting(&"mute_on_focus_loss") == false)
	mute.button_pressed = true
	slider.value = 70
	tab.free()

## Silent stream; looped ones stand in for music, the others for stings.
func _track(seconds: float, looped := true) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(int(22050 * seconds) * 2)
	wav.data = data
	if looped:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = int(22050 * seconds)
	return wav

## Advances real time and runs one AudioManager frame.
func _tick(seconds: float) -> void:
	_am._last_real = TimeManager.real_time
	TimeManager.real_time += seconds
	_am._process(0.0)

func _playing_decks() -> int:
	var count := 0
	for deck in _am._decks:
		if deck.playing:
			count += 1
	return count

func _bus_linear(bus: StringName) -> float:
	return db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus)))

func _fill(prefix: String, ids: int) -> void:
	for round in 4:
		for i in ids:
			_am.play(StringName(prefix + str(i)))
		_wait(0.1)

func _all_pitch_one() -> bool:
	for voice in _am._voices:
		if not is_equal_approx(voice.player.pitch_scale, 1.0):
			return false
	return true

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("[test] OK   ", label)
	else:
		_fail += 1
		print("[test] FAIL ", label)
