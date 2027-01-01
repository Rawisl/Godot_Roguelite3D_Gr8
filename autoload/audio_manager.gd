extends Node
## Plays the sound effects requested through EventBus.sfx_requested and the music for each
## part of the game, and applies the audio settings to the buses.
##
## - Pitch and speed never follow the game speed. Engine.time_scale does not touch audio,
##   and nothing here changes pitch_scale.
## - At most max_voices sounds and max_instances of the same sound. When full, a new
##   sound replaces the lowest priority one playing. T1 is never dropped.
## - The same sound plays at most once per repeat_window (repeat_window_x3 at x3).
## - On Pause, gameplay SFX stop, UI SFX keep playing and the music drops to half.
## - A new track crossfades with the old one over crossfade_time real seconds, so it runs
##   the same while paused and at x3.
## - Losing window focus mutes Master (setting mute_on_focus_loss, on by default);
##   getting it back fades Master in over focus_fade_time real seconds.
## - Positional sound is optional, so the request position is ignored and sounds play in stereo.
## - The music dips for a moment when the boss changes phase or enrages, and on duck_requested.
##   The dip runs on real time; a deeper or longer request extends the one in progress.
## - The boss enraging also plays its own cue (boss_enraged), as a T1 so it is never dropped.
## - Game cues, each with its own sound: the Stomp wind-up (boss_stomp_windup, from the stomp
##   telegraph), level up, reward cards on screen, a tower destroyed, a heavy hit on the
##   Fortress (one hit taking fortress_heavy_hit_pct of its max HP or more), the T1 alert siren
##   and a heartbeat when the commander falls to low HP.
## - Stings: victory_sting when the victory panel shows, then the track of the wave state the run
##   is in; lose_sting when the swords fall at RunEnd, or endless_end_sting when the run had already passed the victory
##   wave. Waves follow on without a summary, so no sting plays between them.
## - Skill sounds are played by the SkillSfx child, fitted to each skill's length.
## - Leaving the Hazard Trial room goes back to the track of the wave state still running.
##
## Settings keys on EventBus.settings_changed: volume_master, volume_music, volume_sfx and
## volume_ui (0 to 1), mute_on_focus_loss (bool).

const PRIORITY_UNIT := SfxEntry.Priority.UNIT
const PRIORITY_TOWER := SfxEntry.Priority.TOWER
const PRIORITY_BOSS := SfxEntry.Priority.BOSS
const PRIORITY_COMMANDER := SfxEntry.Priority.COMMANDER
const PRIORITY_T1 := SfxEntry.Priority.T1

## Wave states with a track of their own.
## Cues on a gameplay bus that still sound while the game is paused.
const PAUSE_PROOF: Array[StringName] = [&"boss_horn"]
const RUN_STATES: Array[StringName] = [&"PREP", &"COMBAT", &"BOSS_INTRO", &"BOSS_COMBAT"]

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_SFX := &"SFX"
const BUS_UI := &"UI"

## Used until settings.cfg is loaded: Master 80%, Music 60%, SFX 80%, UI 70%.
const DEFAULT_SETTINGS := {
	&"volume_master": 0.8,
	&"volume_music": 0.6,
	&"volume_sfx": 0.8,
	&"volume_ui": 0.7,
	&"mute_on_focus_loss": true,
}
const VOLUME_BUSES := {
	&"volume_music": BUS_MUSIC,
	&"volume_sfx": BUS_SFX,
	&"volume_ui": BUS_UI,
}

@export var library: SfxLibrary
@export var max_voices: int = 32
@export var max_instances: int = 4
## Crowd sounds (SfxEntry.crowd) heard at once, all of them together.
@export var max_crowd_voices: int = 9
## Real-time seconds.
@export var repeat_window: float = 0.05
@export var repeat_window_x3: float = 0.08
## -6 dB is half the volume.
@export var pause_music_db: float = -6.0

@export_group("Music")
@export var music: MusicLibrary
## Added to the run's tracks (prep, combat, boss), so the skills and hits are heard over them;
## the menu, the run end and the stings keep their volume.
@export var run_music_db: float = -20.0
## Level of the film of a won run, a little over the battle's: nothing else is heard under it for long.
@export var outro_music_db: float = -14.0
## Real-time seconds for one track to replace another.
@export var crossfade_time: float = 1.5

@export_group("Cues")
## Share of the Fortress max HP one hit must take to play fortress_heavy_hit.
@export_range(0.0, 1.0) var fortress_heavy_hit_pct: float = 0.05
## Real-time seconds for Master to come back after the window gets focus again.
@export var focus_fade_time: float = 0.5

@export_group("Ducking")
## Music dip when the boss changes phase or enrages: depth in dB and how long it holds,
## in real seconds.
@export var boss_duck_db: float = -8.0
@export var boss_duck_time: float = 0.5
## Real seconds for the music to go down at the start of a dip and to come back after it.
@export var duck_attack: float = 0.05
@export var duck_release: float = 0.25

class Voice:
	var player: AudioStreamPlayer
	var id: StringName
	var priority: int
	var started: float
	var overflow: bool
	var crowd: bool

var _entries: Dictionary = {}  # StringName -> SfxEntry
var _voices: Array[Voice] = []
var _last_played: Dictionary = {}  # StringName -> real time
var _warned: Dictionary = {}  # unknown ids already reported
var _music_db: float = 0.0
## The two music players take turns: one fades in while the other fades out.
## AudioStreamPlayer nodes, or WebMusicPlayer ones where the page plays the music.
var _decks: Array[Node] = []
var _deck_gain: Array[float] = [0.0, 0.0]
var _deck_target: Array[float] = [0.0, 0.0]
var _front := 0
var _sting: AudioStreamPlayer
## Last wave state of the run outside the Hazard Trial room, for the track to come back to.
var _run_state: StringName = &"PREP"
## True while the commander is in the Hazard Trial room: the arena is not heard from there.
var _in_room := false
## Track to start once the sting playing now ends.
var _after_sting: AudioStream
var _settings: Dictionary = DEFAULT_SETTINGS.duplicate()
## Dip applied to the music now, in dB (0 or below), the deepest one asked for, and when it ends.
var _duck_db := 0.0
var _duck_depth := 0.0
var _duck_until := 0.0
## The browser gets its music mixed by the page's only thread: behind a loading screen, whose frames are long, it would
## crackle, so there it fades out and stands still (hush_music). Not needed for music the page plays (WebMusicPlayer).
var hushes_for_loading := OS.has_feature("web") and WebMusicPlayer.files().is_empty()
var _hush_gain := 1.0
var _hush_target := 1.0
var _hush_time := 0.0
var _focus_gain := 1.0
var _focus_target := 1.0
var _last_real := 0.0
## True for the autoload in a headless run. There is no audio device there, and a stream still
## playing at quit is kept by the dummy driver, so every runner printed the music as leaked at
## exit. Test instances of this scene are not the autoload and still play.
var _silent := false

@onready var _music: AudioStreamPlayer = $MusicPlayer
@onready var _pool: Node = $SfxPool

func _ready() -> void:
	# UI sounds and the music must keep running while paused. Gameplay voices opt back in to pausing.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_silent = DisplayServer.get_name() == "headless" and get_parent() == get_tree().root
	_music_db = _music.volume_db
	var second := AudioStreamPlayer.new()
	second.name = "MusicPlayerB"
	add_child(second)
	_sting = AudioStreamPlayer.new()
	_sting.name = "StingPlayer"
	add_child(_sting)
	_sting.finished.connect(_on_sting_finished)
	_decks = [_music, second]
	if not WebMusicPlayer.files().is_empty():
		_decks.clear()
		for deck_name: String in ["WebMusicA", "WebMusicB"]:
			var deck := WebMusicPlayer.new()
			deck.name = deck_name
			deck.bus = BUS_MUSIC
			add_child(deck)
			_decks.append(deck)
	for player: AudioStreamPlayer in [_music, second, _sting]:
		player.bus = BUS_MUSIC
		# A browser plays a sample by decoding all of it first: the 9-minute combat track is about
		# 200 MB of sound, past what Safari lets a phone tab hold, and decoding it stalls the frame
		# the track starts in (over a second at the first wave). Streamed, it decodes as it plays.
		if OS.has_feature("phone_hud_preview") or OS.has_feature("web"):
			player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	_update_music_volume()
	set_library(library)
	for i in max_voices:
		_voices.append(_new_voice(false))
	_last_real = TimeManager.real_time
	_apply_buses()
	EventBus.sfx_requested.connect(_on_sfx_requested)
	if not _silent:
		add_child(preload("res://audio/skill_sfx.gd").new())
	EventBus.pause_changed.connect(_on_pause_changed)
	EventBus.state_changed.connect(_on_wave_state_changed.unbind(1))
	EventBus.hazard_trial_entered.connect(_on_hazard_trial_entered)
	EventBus.hazard_trial_exited.connect(_on_hazard_trial_exited)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.duck_requested.connect(duck)
	EventBus.boss_phase_changed.connect(_on_boss_phase_changed)
	EventBus.boss_enraged.connect(_on_boss_enraged)
	EventBus.telegraph_started.connect(_on_telegraph_started)
	EventBus.level_up.connect(func(_level: int, _picks: int) -> void: play(&"level_up"))
	EventBus.reward_offered.connect(func(_cards: Array, _rerolls: int) -> void: play(&"reward_cards"))
	EventBus.kill_gold_paid.connect(func(_amount: int, _pos: Vector3) -> void: play(&"kill_gold"))
	EventBus.tower_destroyed.connect(func(_slot_id: StringName) -> void: play(&"tower_destroyed"))
	EventBus.fortress_hp_changed.connect(_on_fortress_hp_changed)
	EventBus.alert_requested.connect(_on_alert_requested)
	EventBus.commander_low_hp_changed.connect(_on_commander_low_hp_changed)
	EventBus.run_victory.connect(_on_run_victory)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.wave_started.connect(_on_wave_horn)
	EventBus.boss_intro_started.connect(_on_boss_intro_horn)
	EventBus.boss_defeated.connect(func() -> void: play(&"boss_defeated"))
	EventBus.enemy_exploded.connect(func(_at: Vector3, _radius: float, _center: Vector3) -> void: play(&"enemy_explode"))
	EventBus.tower_built.connect(func(_slot: StringName, _type: StringName) -> void: play(&"tower_build"))
	EventBus.tower_upgraded.connect(func(_slot: StringName, _type: StringName, _level: int) -> void: play(&"tower_upgrade"))
	EventBus.commander_died.connect(func() -> void: play(&"commander_die"))
	EventBus.commander_revived.connect(func() -> void: play(&"commander_revive"))
	EventBus.potion_used.connect(func() -> void: play(&"potion"))
	EventBus.build_denied.connect(_on_denied.unbind(2))
	EventBus.emergency_repair_denied.connect(_on_denied.unbind(1))
	EventBus.fortress_repair_denied.connect(_on_denied.unbind(1))
	EventBus.weapon_swap_denied.connect(_on_denied.unbind(2))
	GameState.app_state_changed.connect(_on_app_state_changed)

func set_library(value: SfxLibrary) -> void:
	library = value
	_entries.clear()
	if library == null:
		return
	for entry in library.entries:
		if entry != null and entry.id != &"":
			_entries[entry.id] = entry

## Returns true when the sound started. A negative priority uses the entry's priority.
func play(id: StringName, priority: int = -1) -> bool:
	if _silent:
		return false
	var entry: SfxEntry = _entries.get(id)
	if entry == null or entry.stream == null:
		if not _warned.has(id):
			_warned[id] = true
			push_warning("AudioManager: no sound for id '%s'" % id)
		return false
	if priority < 0:
		priority = entry.priority
	# The boss horn belongs to the intro, which holds the game paused.
	var gameplay := entry.bus != BUS_UI and not id in PAUSE_PROOF
	if gameplay and get_tree().paused:
		return false
	var now: float = TimeManager.real_time
	var window := repeat_window_x3 if TimeManager.get_time_scale() >= 3 else repeat_window
	window = maxf(window, entry.min_gap)
	if _last_played.has(id):
		# A clock set back (TimeManager.reset) must not silence the sound until it catches up.
		var elapsed: float = now - float(_last_played[id])
		if elapsed >= 0.0 and elapsed < window:
			return false
	if entry.crowd and _crowd_playing() >= max_crowd_voices:
		return false
	var voice := _pick_voice(id, priority, entry.max_instances if entry.max_instances > 0 else max_instances)
	if voice == null:
		return false
	_last_played[id] = now
	_start(voice, entry, priority, gameplay, now)
	if entry.duck_db < 0.0:
		duck(entry.duck_db, entry.duck_time)
	return true


func _crowd_playing() -> int:
	var count := 0
	for voice in _voices:
		if voice.crowd and _busy(voice):
			count += 1
	return count

func playing_count(id: StringName = &"") -> int:
	var count := 0
	for voice in _voices:
		if _busy(voice) and (id == &"" or voice.id == id):
			count += 1
	return count

## Cuts every copy of one sound, for the long ones of a film that was skipped.
func stop_sound(id: StringName) -> void:
	for voice in _voices:
		if voice.id == id:
			voice.player.stop()

func set_music_volume_db(value: float) -> void:
	_music_db = value
	_update_music_volume()

func _process(_delta: float) -> void:
	# Real time, so fades run the same while paused and at x2/x3.
	var now: float = TimeManager.real_time
	var real_delta := maxf(now - _last_real, 0.0)
	_last_real = now
	var step := real_delta / maxf(crossfade_time, 0.001)
	for i in _decks.size():
		_deck_gain[i] = move_toward(_deck_gain[i], _deck_target[i], step)
		if _deck_gain[i] <= 0.0 and _deck_target[i] <= 0.0 and _decks[i].playing:
			_decks[i].stop()
	_update_hush(real_delta)
	_update_duck(now, real_delta)
	_update_music_volume()
	if _focus_gain != _focus_target:
		_focus_gain = move_toward(_focus_gain, _focus_target, real_delta / maxf(focus_fade_time, 0.001))
		_apply_master()

#region Music
## Crossfades to stream, or fades out when it is null. The track already playing keeps going.
func play_music(stream: AudioStream) -> void:
	if _silent:
		return
	_after_sting = null
	_sting.stop()
	_crossfade(stream)

## Fades the music out, plays sting once, then crossfades into next.
func play_sting(sting: AudioStream, next: AudioStream) -> void:
	if _silent:
		return
	if sting == null:
		play_music(next)
		return
	_crossfade(null)
	_after_sting = next
	_sting.stream = sting
	_sting.play()

## Track playing or fading in, null for silence.
func current_music() -> AudioStream:
	return _decks[_front].stream if _deck_target[_front] > 0.0 else null

## Fades the music out over these real seconds and holds it there; unhush_music brings it back where it stopped.
func hush_music(seconds: float) -> void:
	if hushes_for_loading:
		_hush_target = 0.0
		_hush_time = seconds

func unhush_music() -> void:
	_hush_target = 1.0
	_hush_time = crossfade_time

func _update_hush(real_delta: float) -> void:
	_hush_gain = move_toward(_hush_gain, _hush_target, real_delta / maxf(_hush_time, 0.001))
	var still := _hush_gain <= 0.0
	for player: Node in [_decks[0], _decks[1], _sting]:
		if player.stream_paused != still and (player.playing or player.stream_paused):
			player.stream_paused = still

## Volume of each music player from 0 to 1, before Pause and the bus volumes. For tests.
func music_gains() -> Array[float]:
	return _deck_gain.duplicate()

func _crossfade(stream: AudioStream) -> void:
	if stream != null and stream == current_music():
		return
	_deck_target[_front] = 0.0
	if stream == null:
		return
	_front = 1 - _front
	var deck := _decks[_front]
	if deck.stream != stream or not deck.playing:
		deck.stream = stream
		_deck_gain[_front] = 0.0
		deck.play()
	_deck_target[_front] = 1.0

func _on_sting_finished() -> void:
	if _after_sting != null:
		var next := _after_sting
		_after_sting = null
		_crossfade(next)

## Track for each wave state; a short PREP between waves still crossfades like any change.
## HAZARD_TRIAL: the track comes from hazard_trial_entered, which knows the group.
var _hazard_music_active := false

func _on_wave_state_changed(new_state: StringName) -> void:
	if new_state in RUN_STATES:
		_run_state = new_state
	if music == null or _hazard_music_active or not new_state in RUN_STATES:
		return
	play_music(_state_track(_run_state))

func _state_track(state: StringName) -> AudioStream:
	match state:
		&"PREP":
			return music.prep
		&"COMBAT":
			return music.combat
		&"BOSS_INTRO", &"BOSS_COMBAT":
			return music.boss
	return null

## Hazard Trial room: the COMBAT track, or the boss track when the group has a boss (BossData.find).
func _on_hazard_trial_entered(_wave_index: int, enemy_types: Array) -> void:
	_in_room = true
	_hazard_music_active = true
	if music == null:
		return
	var has_boss := enemy_types.any(func(id: Variant) -> bool: return BossData.is_boss_id(StringName(str(id))))
	play_music(music.boss if has_boss else music.combat)

## Leaving the room goes back to the track of the wave state the run is in (combat keeps going
## while the commander is inside), with no sting.
func _on_hazard_trial_exited(_result: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void:
	_in_room = false
	_hazard_music_active = false
	if music != null:
		play_music(_state_track(_run_state))

func _on_app_state_changed(new_state: int, _old_state: int) -> void:
	if music == null:
		return
	match new_state:
		GameState.AppState.MAIN_MENU, GameState.AppState.META_SHOP, GameState.AppState.SETTINGS:
			play_music(music.menu)
		GameState.AppState.RUN:
			# Behind the loading card: a track read as its fight begins would hold that frame.
			if not _silent:
				music.read_run_tracks()
		GameState.AppState.RUN_LOADING:
			_run_state = &"PREP"
			_hazard_music_active = false
			play_music(null)
		GameState.AppState.RUN_END:
			# A run that already passed the victory wave ended in endless: its own sting.
			var endless: bool = GameState.last_run_summary.get("victory_reached", false) == true
			if GameState.last_run_end_type == GameState.VICTORY:
				play_sting(music.victory_sting, music.run_end)
			elif endless:
				var sting := music.endless_end_sting if music.endless_end_sting != null else music.lose_sting
				play_sting(sting, music.run_end)
			else:
				# Let the two blade impacts land before the defeat jingle.
				play_music(null)

func play_defeat_sting() -> void:
	if music != null:
		play_sting(music.lose_sting, music.run_end)

func _update_music_volume() -> void:
	# The boss intro, a cave boss's armour break and the film of a won run freeze the battle but their
	# music plays at full volume.
	var paused := get_tree().paused and not TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO) \
			and not TimeManager.has_pause_reason(TimeManager.REASON_VICTORY_OUTRO) \
			and not TimeManager.has_pause_reason(TimeManager.REASON_BOSS_BREAK)
	var offset := _music_db + _duck_db + (pause_music_db if paused else 0.0) + linear_to_db(maxf(_hush_gain, 0.0001))
	for i in _decks.size():
		var run_db := run_music_db if _is_run_track(_decks[i].stream) else 0.0
		# The film of a won run shares its track with RunEnd, where it keeps its own level.
		if music != null and GameState.current == GameState.AppState.RUN and _decks[i].stream == music.winning_outro:
			run_db = outro_music_db
		_decks[i].volume_db = linear_to_db(maxf(_deck_gain[i], 0.0001)) + offset + run_db
	_sting.volume_db = offset


func _is_run_track(stream: AudioStream) -> bool:
	return music != null and music.is_run_track(stream)
#endregion

#region Ducking
## Dips the music by amount_db (the sign is ignored) for duration real seconds. A dip already in
## progress keeps the deeper depth and the later end.
func duck(amount_db: float, duration: float) -> void:
	var now: float = TimeManager.real_time
	var depth := -absf(amount_db)
	_duck_depth = minf(_duck_depth, depth) if now < _duck_until else depth
	_duck_until = maxf(_duck_until, now + maxf(duration, 0.0))

## Dip applied to the music now, in dB. For tests.
func duck_db() -> float:
	return _duck_db

func _update_duck(now: float, real_delta: float) -> void:
	var goal := _duck_depth if now < _duck_until else 0.0
	var time := duck_attack if goal < _duck_db else duck_release
	var speed := absf(_duck_depth) / maxf(time, 0.001)
	_duck_db = move_toward(_duck_db, goal, speed * real_delta)
	if goal == 0.0 and _duck_db == 0.0:
		_duck_depth = 0.0

## The armor breaking (ARMORED to TRANSITION) dips the music once.
func _on_boss_phase_changed(phase: StringName) -> void:
	if phase == &"TRANSITION":
		duck(boss_duck_db, boss_duck_time)

func _on_boss_enraged() -> void:
	duck(boss_duck_db, boss_duck_time)
	play(&"boss_enraged", PRIORITY_T1)

## HOLD repeats while E is held and HEALING is sent once per channel; the pulse plays only on the
## step into HEALING. DEPLETED means the source station ran out while healing.
func _on_telegraph_started(kind: StringName, _position: Vector3, _radius: float, _duration: float) -> void:
	if kind == &"stomp":
		play(&"boss_stomp_windup")

## One hit that takes fortress_heavy_hit_pct of the max HP or more; small hits stay silent.
func _on_fortress_hp_changed(_new_hp: int, max_hp: int, delta: int) -> void:
	if delta < 0 and max_hp > 0 and float(-delta) >= fortress_heavy_hit_pct * max_hp:
		play(&"fortress_heavy_hit")

## The T1 siren always comes with its banner.
func _on_alert_requested(tier: int, _key: StringName, _params: Dictionary) -> void:
	if tier == 1:
		play(&"alert_t1")

func _on_commander_low_hp_changed(is_low: bool) -> void:
	if is_low:
		play(&"low_hp_heartbeat")

## The game keeps running behind the victory panel, so the sting hands back to the current track.
func _on_run_victory(_wave_index: int, _stats: Dictionary) -> void:
	if music != null:
		play_sting(music.victory_sting, _state_track(_run_state))

#endregion

#region Settings and focus
func get_setting(key: StringName) -> Variant:
	return _settings.get(key)

func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if not DEFAULT_SETTINGS.has(key):
		return
	_settings[key] = value
	if key == &"mute_on_focus_loss" and not value:
		_focus_target = 1.0
	_apply_buses()

func _apply_buses() -> void:
	for key in VOLUME_BUSES:
		_set_bus(VOLUME_BUSES[key], float(_settings[key]))
	_apply_master()

func _apply_master() -> void:
	_set_bus(BUS_MASTER, float(_settings[&"volume_master"]) * _focus_gain)

func _set_bus(bus_name: StringName, linear: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(index, linear <= 0.0)

## Losing focus mutes at once, getting it back fades in.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _settings[&"mute_on_focus_loss"]:
		_focus_target = 0.0
		_focus_gain = 0.0
		_apply_master()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focus_target = 1.0
#endregion

## A kill: a unit that goes without one (a self-destruct, a cull) is silent, and a boss has its own
## death sound.
func _on_enemy_died(enemy_type: StringName, _wave: int, _gold: int, _xp: float, _mithril: int,
		_at: Vector3, killer_source: StringName, _by_commander: bool, in_hazard: bool) -> void:
	if killer_source == &"OTHER" or in_hazard != _in_room:
		return
	if not BossData.is_boss_id(enemy_type):
		play(&"enemy_death")


## The horn that opens a wave. A boss wave waits for its boss: the intro sounds its own horn a
## moment later, and two horns would run over each other.
func _on_wave_horn(_wave: int, is_boss: bool) -> void:
	if not is_boss:
		play(&"wave_horn")


func _on_boss_intro_horn(_boss_id: StringName, _wave: int) -> void:
	play(&"boss_horn")


func _on_denied() -> void:
	play(&"deny")


func _on_sfx_requested(sound_id: StringName, _position: Vector3, priority: int) -> void:
	var entry: SfxEntry = _entries.get(sound_id)
	if _in_room and entry != null and entry.muted_in_room:
		return
	play(sound_id, priority)

func _on_pause_changed(_is_paused: bool) -> void:
	_update_music_volume()

func _pick_voice(id: StringName, priority: int, limit: int) -> Voice:
	var same: Array[Voice] = []
	for voice in _voices:
		if _busy(voice) and voice.id == id:
			same.append(voice)
	if same.size() >= limit:
		# A repeated T1 restarts its oldest copy instead of being dropped.
		return _oldest(same) if priority >= PRIORITY_T1 else null
	for voice in _voices:
		if not _busy(voice) and not voice.overflow:
			return voice
	var victim: Voice = null
	for voice in _voices:
		if voice.priority >= priority:
			continue
		if victim == null or voice.priority < victim.priority \
				or (voice.priority == victim.priority and voice.started < victim.started):
			victim = voice
	if victim != null:
		return victim
	if priority >= PRIORITY_T1:
		# Every voice is a T1 already: play above the limit rather than lose an alert.
		var extra := _new_voice(true)
		_voices.append(extra)
		return extra
	return null

## Lets what is playing now carry on through a pause, for a moment staged over a held battle.
## Returns what give_voices_back takes.
func keep_voices_through_pause() -> Array:
	var kept: Array = []
	for node in find_children("*", "AudioStreamPlayer", true, false):
		var player := node as AudioStreamPlayer
		if player.has_stream_playback() and player.process_mode != Node.PROCESS_MODE_ALWAYS:
			kept.append([player, player.process_mode, player.stream])
			player.process_mode = Node.PROCESS_MODE_ALWAYS
	return kept

## A player given another sound since was set up afresh by that play, and is left alone.
func give_voices_back(kept: Array) -> void:
	for voice: Array in kept:
		if is_instance_valid(voice[0]) and voice[0].stream == voice[2]:
			voice[0].process_mode = voice[1]

func _start(voice: Voice, entry: SfxEntry, priority: int, gameplay: bool, now: float) -> void:
	var player := voice.player
	player.stop()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE if gameplay else Node.PROCESS_MODE_ALWAYS
	player.bus = entry.bus
	player.stream = entry.pick_stream()
	player.volume_db = entry.volume_db
	voice.id = entry.id
	voice.priority = priority
	voice.crowd = entry.crowd
	voice.started = now
	player.play()

func _new_voice(overflow: bool) -> Voice:
	var voice := Voice.new()
	voice.player = AudioStreamPlayer.new()
	voice.overflow = overflow
	voice.priority = -1
	_pool.add_child(voice.player)
	if overflow:
		voice.player.finished.connect(_free_overflow.bind(voice))
	return voice

func _free_overflow(voice: Voice) -> void:
	_voices.erase(voice)
	voice.player.queue_free()

func _busy(voice: Voice) -> bool:
	return voice.player.playing or voice.player.stream_paused

func _oldest(voices: Array[Voice]) -> Voice:
	var result := voices[0]
	for voice in voices:
		if voice.started < result.started:
			result = voice
	return result
