extends Node
## Game clock: speed x1/x2/x3 and Pause.
##
## Game time is Engine.time_scale plus SceneTree.paused, so _process/_physics_process
## deltas, Tween, Timer and particles follow it automatically. Gameplay timers must use
## game time, never wall-clock tick counters.
##
## Three clocks:
##   game time           scaled by time_scale, stops on Pause
##   pausable real time  not scaled, stops on Pause
##   real time           not scaled, never stops (UI, camera)
##
## Speed is changed only through this API, there is no hotkey.

const SCALE_MIN := 1
const SCALE_MAX := 3
const PHONE_FPS_FLOOR := 40.0
const PHONE_FPS_DURATION := 1.0

const REASON_USER := &"USER"
const REASON_BOSS_INTRO := &"BOSS_INTRO"
const REASON_WEAPON_PICK := &"WEAPON_PICK"
const REASON_STRUCTURE_CONFIRM := &"STRUCTURE_CONFIRM"
## An encyclopedia page that opened by itself; separate from USER so the pause menu keeps its own hold.
const REASON_GUIDE := &"GUIDE"
const REASON_DEFEAT_OUTRO := &"DEFEAT_OUTRO"
const REASON_HAZARD_OUTRO := &"HAZARD_OUTRO"
const REASON_VICTORY_OUTRO := &"VICTORY_OUTRO"
## LateWarmup draws shaders during a boss intro: the intro clock and its scene hold until it is done.
const REASON_WARMUP := &"WARMUP"
## A cave boss's armour giving way, staged (levels/cave/enemies/boss_break_cutscene.gd).
const REASON_BOSS_BREAK := &"BOSS_BREAK"
## The skill wheel after a boss (systems/reward/boss_wheel_service.gd).
const REASON_BOSS_WHEEL := &"BOSS_WHEEL"
## The details of a skill, opened from the character panel (ui/panels/character_panel.gd).
const REASON_SKILL_DETAIL := &"SKILL_DETAIL"
## The commander pulling a sword out of the ground (systems/reward/sword_draw_scene.gd).
const REASON_SWORD_DRAW := &"SWORD_DRAW"
## The lesson about the armour of a boss (ui/hud/parts/boss_armor_intro.gd).
const REASON_BOSS_ARMOR := &"BOSS_ARMOR"
## A run that has opened behind the loading screen: held until its shaders are drawn and its story is read.
const REASON_OPENING := &"OPENING"
const REASONS: Array[StringName] = [REASON_OPENING, REASON_USER, REASON_BOSS_INTRO, REASON_WEAPON_PICK, REASON_STRUCTURE_CONFIRM, REASON_GUIDE, REASON_DEFEAT_OUTRO, REASON_HAZARD_OUTRO, REASON_VICTORY_OUTRO, REASON_WARMUP, REASON_BOSS_BREAK, REASON_BOSS_WHEEL, REASON_SWORD_DRAW, REASON_BOSS_ARMOR, REASON_SKILL_DETAIL]

## The pauses of a screen the player answers with the mouse.
const SCREEN_REASONS: Array[StringName] = [REASON_WEAPON_PICK, REASON_GUIDE, REASON_BOSS_WHEEL]

## Float slack of the summed frame times of the boss intro.
const INTRO_EPSILON := 0.0001
## A co-op fight stands at most this long for a boss's change.
const LONGEST_SCENE := 9.0

## The boss intro ran its full time: the game runs again at the speed it had before.
signal boss_intro_finished
## A co-op fight goes on after standing for a boss's change (begin_boss_scene).
signal boss_scene_finished
## The arena speed changed (Hazard room fight starts or ends).
signal arena_scale_changed(scale: float)

var game_time: float = 0.0
var pausable_real_time: float = 0.0
var real_time: float = 0.0

var _time_scale: int = SCALE_MIN
## Slows the whole game under the chosen speed; real time clocks do not follow it. 1.0 for none.
var _slow: float = 1.0
## Name -> most the game speed may be while that name holds it (see hold_speed).
var _speed_holds: Dictionary[StringName, float] = {}
## Factor of a hit stop (see hit_stop): HIT_STOP_SCALE while one runs, 1.0 otherwise.
var _stop: float = 1.0
## Real seconds (TimeManager.real_time) at which the running hit stop ends, and before which no new one starts.
var _stop_until: float = 0.0
var _stop_ready_at: float = 0.0
## Engine.time_scale the running frame's delta was made with, when it changed before _process came; 0 otherwise.
var _delta_scale: float = 0.0
## The last frame (Engine.get_process_frames) _process has counted, and the scale its delta was made with.
var _counted_frame: int = -1
var _counted_scale: float = 1.0
var _pause_requests: Dictionary = {}  # used as a set
## SCREEN_REASONS asked for in a co-op run, which goes on behind their screens; used as a set.
var _screens_over_run: Dictionary[StringName, bool] = {}
## Real seconds the frame rate has stayed under the floor at x3.
var _low_fps_time: float = 0.0
## Real seconds left of the boss intro pause; 0 when none is running.
var _intro_left: float = 0.0
var _scene_left: float = 0.0
var _intro_resume_scale: int = SCALE_MIN

## Speed of the arena against game time: 1.0, or GameConfig.hazard_arena_time_scale while the
## boss fight runs in the Hazard room. The room itself, the commander and the UI keep full speed.
## Arena systems multiply their own delta with arena_scale_for(self).
var arena_scale: float = 1.0

## Game speed a hit stop leaves: the game is all but still, not stopped, so nothing divides by zero.
const HIT_STOP_SCALE := 0.02
## Longest hit stop in real seconds, and the real seconds that must pass after one before the next may start,
## so a run of hits cannot hold the game still.
const HIT_STOP_MAX := 0.15
const HIT_STOP_GAP := 0.2

var is_paused: bool:
	get:
		return not _pause_requests.is_empty()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.state_changed.connect(_on_state_changed.unbind(1))

func _on_state_changed(new_state: StringName) -> void:
	if new_state == &"BOSS_INTRO" or new_state == &"SUMMARY" or new_state == &"REWARD_PICK":
		reset_time_scale()

func _process(delta: float) -> void:
	_counted_scale = _delta_scale if _delta_scale > 0.0 else Engine.time_scale
	_delta_scale = 0.0
	_counted_frame = Engine.get_process_frames()
	var real_delta := real_seconds(delta)
	_end_hit_stop_when_due()
	real_time += real_delta
	# Checks the tree, not is_paused, so a pause set outside TimeManager also stops the clocks.
	if not get_tree().paused:
		pausable_real_time += real_delta
		game_time += delta
	tick_boss_intro(real_delta)
	tick_boss_scene(real_delta)
	check_frame_rate(real_delta, Engine.get_frames_per_second())

## Real seconds of a _process delta of the running frame. delta is multiplied by Engine.time_scale as it was when the
## frame began, so it must not be divided by the scale of now: a hit stop set since, by a physics tick, would make
## the frame fifty times as long.
func real_seconds(delta: float) -> float:
	var scale := _counted_scale
	if _counted_frame != Engine.get_process_frames():
		scale = _delta_scale if _delta_scale > 0.0 else Engine.time_scale
	return delta / maxf(scale, 0.001)

## Drops x3 to x2 when the frame rate stays under fps_downscale_floor for fps_downscale_duration
## real seconds, without a message. Slowing the game comes before touching AI or scan rates.
## Only x3 is lowered; Pause and the other speeds reset the count.
func check_frame_rate(real_delta: float, fps: float) -> void:
	# A phone drops x3 sooner: three physics steps per frame turn a slow frame into a spiral.
	var floor_fps := PHONE_FPS_FLOOR if PhoneInput.enabled else GameConfig.fps_downscale_floor
	var duration := PHONE_FPS_DURATION if PhoneInput.enabled else GameConfig.fps_downscale_duration
	if _time_scale != SCALE_MAX or is_paused or fps >= floor_fps:
		_low_fps_time = 0.0
		return
	_low_fps_time += real_delta
	if _low_fps_time < duration:
		return
	_low_fps_time = 0.0
	_apply_time_scale(SCALE_MAX - 1)

## Freezes the whole battle for boss_intro_duration at x1, then gives the chosen speed back and
## sends boss_intro_finished. A second call while one runs changes nothing.
func begin_boss_intro() -> void:
	if _intro_left > 0.0:
		return
	_intro_resume_scale = _time_scale
	_intro_left = maxf(GameConfig.boss_intro_duration, INTRO_EPSILON * 2.0)
	_apply_time_scale(SCALE_MIN)
	request_pause(REASON_BOSS_INTRO)

## Advances the intro by real seconds. It stands while anything else also pauses the game.
func tick_boss_intro(real_delta: float) -> void:
	if _intro_left <= 0.0 or _pause_requests.size() > 1:
		return
	_intro_left -= real_delta
	if _intro_left > INTRO_EPSILON:
		return
	_intro_left = 0.0
	_apply_time_scale(_intro_resume_scale)
	release_pause(REASON_BOSS_INTRO)
	boss_intro_finished.emit()

## Ends a running intro on the next frame, or once nothing else pauses the game: there is nothing to show in it.
func cut_boss_intro() -> void:
	if _intro_left > 0.0:
		_intro_left = INTRO_EPSILON

## Co-op: the whole battle stands for so many seconds while a boss's armour gives way or it changes its shape, on the
## server and on every player's machine alike, and boss_scene_finished tells the end. A second call while one runs
## changes nothing.
func begin_boss_scene(seconds: float) -> void:
	if _scene_left > 0.0:
		return
	_scene_left = clampf(seconds, 0.0, LONGEST_SCENE)
	if _scene_left > 0.0:
		_add_pause(REASON_BOSS_BREAK)

## Advances the scene by real seconds, as tick_boss_intro does the intro.
func tick_boss_scene(real_delta: float) -> void:
	if _scene_left <= 0.0 or _pause_requests.size() > 1:
		return
	_scene_left -= real_delta
	if _scene_left > INTRO_EPSILON:
		return
	_scene_left = 0.0
	release_pause(REASON_BOSS_BREAK)
	boss_scene_finished.emit()

## Drops a running scene without sending boss_scene_finished, for a run that is left or ends in the middle of one.
func cancel_boss_scene() -> void:
	if _scene_left <= 0.0:
		return
	_scene_left = 0.0
	release_pause(REASON_BOSS_BREAK)

## Seconds the battle still stands for a boss that comes in or changes, 0 while it does neither.
func standing_left() -> float:
	return maxf(_intro_left, _scene_left)

## Drops a running intro without sending boss_intro_finished, for a run that is left mid-intro.
func cancel_boss_intro() -> void:
	if _intro_left <= 0.0:
		return
	_intro_left = 0.0
	release_pause(REASON_BOSS_INTRO)

func get_time_scale() -> int:
	return _time_scale

## Returns false and changes nothing when paused or when level is not 1..3.
func set_time_scale(level: int) -> bool:
	if CoopMode.is_on() or is_paused or level < SCALE_MIN or level > SCALE_MAX:
		return false
	_apply_time_scale(level)
	return true

## HUD button behaviour: an inactive level turns on, the active level turns off (x1).
func toggle_time_scale(level: int) -> bool:
	if level == SCALE_MIN or level == _time_scale:
		return set_time_scale(SCALE_MIN)
	return set_time_scale(level)

## Gives a speed back even while paused, for what held it at x1 for a while (a staged moment).
func restore_time_scale(level: int) -> void:
	_apply_time_scale(clampi(level, SCALE_MIN, SCALE_MAX))

## Back to x1 even while paused, for automatic resets on state changes.
func reset_time_scale() -> void:
	_apply_time_scale(SCALE_MIN)

## Refused in a co-op run: the other player's fight goes on. A screen is still noted (is_screen_over_run). Only the intro
## of a boss stops it, and a boss's change (begin_boss_scene), on the server and on every player's machine alike.
func request_pause(reason: StringName) -> void:
	if CoopMode.is_on() and reason != REASON_BOSS_INTRO:
		if reason in SCREEN_REASONS:
			_screens_over_run[reason] = true
		return
	if not REASONS.has(reason):
		push_warning("TimeManager: unknown pause reason '%s'" % reason)
		return
	_add_pause(reason)

func _add_pause(reason: StringName) -> void:
	var was_paused := is_paused
	_pause_requests[reason] = true
	if not was_paused:
		_apply_pause(true)

## The game resumes only when no reason is left.
func release_pause(reason: StringName) -> void:
	_screens_over_run.erase(reason)
	if not _pause_requests.erase(reason):
		return
	if not is_paused:
		_apply_pause(false)

## Whether a screen that waits for the mouse is up over a run that goes on.
func is_screen_over_run() -> bool:
	return not _screens_over_run.is_empty()

func has_pause_reason(reason: StringName) -> bool:
	return _pause_requests.has(reason)

## Whether anything but reason holds the game paused.
func is_paused_besides(reason: StringName) -> bool:
	return _pause_requests.size() > (1 if _pause_requests.has(reason) else 0)

## Sets the arena speed. Sends arena_scale_changed when it changes.
func set_arena_scale(value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	if is_equal_approx(value, arena_scale):
		return
	arena_scale = value
	arena_scale_changed.emit(arena_scale)

## The factor a node multiplies its game delta with: 1.0 inside the Hazard room, arena_scale on
## the arena. Cheap when the arena runs at full speed.
func arena_scale_for(node: Node) -> float:
	if arena_scale >= 1.0:
		return 1.0
	var spatial := node as Node3D
	if spatial != null and spatial.is_inside_tree():
		var room := get_tree().get_first_node_in_group(&"hazard_room")
		if room != null and room.has_method(&"contains_point") and bool(room.call(&"contains_point", spatial.global_position)):
			return 1.0
	return arena_scale

func reset_clocks() -> void:
	game_time = 0.0
	pausable_real_time = 0.0

## Used when leaving a run: drops every pause reason, back to x1, zeroes the clocks.
func reset() -> void:
	_intro_left = 0.0
	_scene_left = 0.0
	_pause_requests.clear()
	_screens_over_run.clear()
	_apply_pause(false)
	_stop = 1.0
	_stop_ready_at = 0.0
	_speed_holds.clear()
	set_slow(1.0)
	_apply_time_scale(SCALE_MIN)
	set_arena_scale(1.0)
	reset_clocks()

## Scaled by time_scale, frozen by Pause.
func wait_game(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout

## Ignores time_scale, frozen by Pause.
func wait_pausable_real(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false, false, true).timeout

## Ignores both time_scale and Pause.
func wait_real(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, true, false, true).timeout

## Set by the beginner run around the first revive, and back to 1.0 after it.
func set_slow(factor: float) -> void:
	if CoopMode.is_on():
		factor = 1.0
	_slow = factor
	_apply_engine_scale()


## Keeps the game at speed or slower, whatever speed the player chose, until release_speed; 1.0 is the normal
## speed. The slowest hold counts. The chosen speed itself does not change, so it is back on release. Nothing slows a
## co-op run.
func hold_speed(holder: StringName, speed: float) -> void:
	if CoopMode.is_on():
		return
	_speed_holds[holder] = speed
	_apply_engine_scale()


func release_speed(holder: StringName) -> void:
	if _speed_holds.erase(holder):
		_apply_engine_scale()


## A hit stop: the whole game all but stands still for seconds of real time (at most HIT_STOP_MAX), so a heavy
## hit has weight. Game time, physics, animation and timers follow Engine.time_scale and hold with it; audio and
## the UI do not. A hit stop already running is lengthened when this one is longer, never stacked, and none starts
## within HIT_STOP_GAP after the last one ended. Nothing happens while paused.
func hit_stop(seconds: float) -> void:
	if seconds <= 0.0 or is_paused or CoopMode.is_on():
		return
	var now := TimeManager.real_time
	var until := now + minf(seconds, HIT_STOP_MAX)
	if _stop < 1.0:
		_stop_until = maxf(_stop_until, until)
		return
	if now < _stop_ready_at:
		return
	_stop = HIT_STOP_SCALE
	_stop_until = until
	_apply_engine_scale()


## True while a hit stop runs.
func is_hit_stopped() -> bool:
	return _stop < 1.0


func _end_hit_stop_when_due() -> void:
	if _stop >= 1.0:
		return
	var now := TimeManager.real_time
	if now < _stop_until and not is_paused:
		return
	_stop = 1.0
	_stop_ready_at = now + HIT_STOP_GAP
	_apply_engine_scale()


func _apply_engine_scale() -> void:
	var speed := float(_time_scale) * _slow
	for held: float in _speed_holds.values():
		speed = minf(speed, held)
	if _delta_scale <= 0.0 and _counted_frame != Engine.get_process_frames():
		_delta_scale = Engine.time_scale
	Engine.time_scale = speed * _stop

func _apply_time_scale(level: int) -> void:
	if level == _time_scale:
		return
	_time_scale = level
	_apply_engine_scale()
	EventBus.time_scale_changed.emit(level)

func _apply_pause(paused: bool) -> void:
	if get_tree().paused == paused:
		return
	get_tree().paused = paused
	EventBus.pause_changed.emit(paused)
