class_name MoonBeatSkill
extends TimedSkill
## Moon Beat: a ring of light closes from RING_START metres to the target line at TARGET_RADIUS metres round
## the caster, three times in a row, BEAT_TIME seconds each, at a constant speed. Every beat ends with the ring on
## the line. A press of the skill key within WINDOW seconds of that moment, before or after it, is on the beat;
## the window therefore runs WINDOW seconds into the start of the next beat, and a press there belongs to the beat
## that just ended. Each beat takes only its first press. A press on the beat
## sets off a wave of radius metres at the next physics step after the press (a press is judged with the clock at
## the press itself, not the step) for the damage value; a first press outside the window, or none at all, makes
## the beat a miss, and the small wave (MISS_RADIUS_SHARE of the radius, MISS_DAMAGE_SHARE of the damage) goes off
## when the beat's window is over. Every wave is centred on the caster at that moment and hits each enemy once.
## The third wave is the main beat of the cast, when it is on the beat. With all three beats on the beat the third
## wave hits for perfect_mult times the damage and stuns every enemy it hits for stun seconds (a boss is never
## stunned).
## The clock is real time that holds on Pause (TimeManager.pausable_real_time), not game time: x2 and x3 do not
## close the ring faster, and a hit stop does not slow it. A test can take the clock into its own hands with
## hold_clock() and move it with set_clock(). The cooldown counts from the end of the effect. The skill is carried
## on the commander: it goes when the commander dies or enters Commander mode, and the waves not yet made are
## lost. A stunned or dead commander cannot press again (SkillRunner.press_again), so such a beat is a miss. It
## never moves or holds an enemy. Its moments for the sound are "tick" and "bell" (a beat starts, a beat ends),
## "wave" and "miss". A single tier skill.

const BEAT_COUNT := 3
## Seconds of one beat.
const BEAT_TIME := 0.8
## Seconds either side of the end of a beat in which a press is on the beat.
const WINDOW := 0.25
## Metres from the caster of the ring when a beat starts and of the target line it closes on.
const RING_START := 4.0
const TARGET_RADIUS := 1.0
## The small wave of a miss, as a share of the radius and of the damage.
const MISS_RADIUS_SHARE := 0.5833
const MISS_DAMAGE_SHARE := 0.5
## Slack for float seconds when a press is compared with the window, and before the window of a beat is called over.
const TIMING_EPSILON := 0.0001

enum Result { PENDING, HIT, MISS }

## A wave went off at point with radius metres. on_beat tells the full one from the small one of a miss;
## main_beat is true for the third wave when it is on the beat: the only one that shakes the camera and stops the
## game for a moment.
signal wave(point: Vector3, radius: float, on_beat: bool, main_beat: bool)
## A wave hit an enemy at point.
signal struck(point: Vector3, on_beat: bool)

## Per beat: how it went, and the second of the cast of the first press it took (-1 when it took none).
var _results: Array[int] = [Result.PENDING, Result.PENDING, Result.PENDING]
var _press_times: Array[float] = [-1.0, -1.0, -1.0]
## The waves of presses on the beat that wait for the next step: the beat of each.
var _pending_waves: Array[int] = []
## Seconds of TimeManager's clock when the skill was cast, and the clock a test holds in its own hands.
var _start_time := 0.0
var _manual := false
var _manual_elapsed := 0.0


## Seconds of the cast at which beat ends (0, 1 or 2).
static func beat_end(beat: int) -> float:
	return BEAT_TIME * (beat + 1)


## The second at which beat's window is over and its small wave goes off when it was not on the beat.
static func window_end(beat: int) -> float:
	return beat_end(beat) + WINDOW + TIMING_EPSILON * 2.0


## Seconds from the cast to the end of the effect: the window of the last beat is over.
static func total_time() -> float:
	return window_end(BEAT_COUNT - 1)


## The ring's distance from the caster at second t of the cast. The effect draws the ring from this too, so the
## picture and the window cannot drift apart. After the last beat the ring rests on the target line.
static func ring_radius_at(t: float) -> float:
	if t <= 0.0:
		return RING_START
	var beat := floori(t / BEAT_TIME)
	if beat >= BEAT_COUNT:
		return TARGET_RADIUS
	return lerpf(RING_START, TARGET_RADIUS, (t - beat * BEAT_TIME) / BEAT_TIME)


## True when a press at second t of the cast is within the window of beat's end.
static func is_on_beat(t: float, beat: int) -> bool:
	return absf(t - beat_end(beat)) <= WINDOW + TIMING_EPSILON


func effect_length() -> float:
	return total_time()


func cooldown_from_end() -> bool:
	return true


func ends_with_commander() -> bool:
	return true


func accepts_repress() -> bool:
	return true


func _ready() -> void:
	super._ready()
	_start_time = TimeManager.pausable_real_time


## Seconds of the clock since the cast: pausable real time, or the value held by hold_clock(). Both the hits and
## the picture read this.
func clock_elapsed() -> float:
	if _manual:
		return _manual_elapsed
	return maxf(TimeManager.pausable_real_time - _start_time, 0.0)


## Takes the clock out of TimeManager's hands, standing where it is now; set_clock moves it from then on.
func hold_clock() -> void:
	_manual_elapsed = clock_elapsed()
	_manual = true


## Sets the held clock to seconds since the cast and steps the skill to it.
func set_clock(seconds: float) -> void:
	_manual_elapsed = seconds
	tick(0.0)


## Result of beat: PENDING until a press or the end of its window settles it.
func result_of(beat: int) -> int:
	return _results[beat]


## True while a press would count: the clock is in the window of a beat that has had no press yet.
func press_counts() -> bool:
	return _counting_beat(clock_elapsed()) != -1


## The beat a press at second t of the cast would be on the beat for, -1 when none.
func _counting_beat(t: float) -> int:
	for beat in BEAT_COUNT:
		if _results[beat] == Result.PENDING and is_on_beat(t, beat):
			return beat
	return -1


## The beat a press at second t of the cast belongs to, -1 when it is past the last one. A press in the window of
## a beat belongs to it even when it has had a press already (then it is the extra one and is swallowed), so a
## second press just after the beat never spends the next beat; so does a press in the first WINDOW seconds of a
## beat for the beat before. Any other press is an early press of the beat it falls in.
func _beat_of_press(t: float) -> int:
	for beat in BEAT_COUNT:
		if is_on_beat(t, beat):
			return beat
	return mini(floori(t / BEAT_TIME), BEAT_COUNT - 1)


## The key was pressed again: judged with the clock now. The extra press of a beat that has one is swallowed.
func repress() -> void:
	var t := clock_elapsed()
	if t >= total_time():
		return
	var beat := _beat_of_press(t)
	if _press_times[beat] >= 0.0:
		return
	_press_times[beat] = t
	if is_on_beat(t, beat):
		_results[beat] = Result.HIT
		_pending_waves.append(beat)
		return
	_results[beat] = Result.MISS


## Steps to the clock instead of adding delta, which is game time and so follows x2, x3 and a hit stop.
func tick(_delta: float) -> void:
	if is_queued_for_deletion():
		return
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree():
		queue_free()
		return
	var from := elapsed
	elapsed = maxf(clock_elapsed(), from)
	if not _advance(from, elapsed):
		queue_free()


func _advance(from: float, to: float) -> bool:
	global_position = caster.global_position
	_sound_beats(from, to)
	_fire_pending_waves()
	for beat in BEAT_COUNT:
		if crossed(from, to, window_end(beat)):
			_close_window(beat)
	return to < total_time()


## The tick at the start of each beat after the first (the cast sound is the first) and the bell at each end.
func _sound_beats(from: float, to: float) -> void:
	for beat in BEAT_COUNT:
		if beat > 0 and crossed(from, to, beat * BEAT_TIME):
			EventBus.skill_moment.emit(data.id, &"tick", caster.global_position)
		if crossed(from, to, beat_end(beat)):
			EventBus.skill_moment.emit(data.id, &"bell", caster.global_position)


func _fire_pending_waves() -> void:
	var waiting := _pending_waves.duplicate()
	_pending_waves.clear()
	for beat: int in waiting:
		_fire_wave(beat, true)


## The window of beat is over: a beat with no press is a miss, and every miss sets off its small wave.
func _close_window(beat: int) -> void:
	if _results[beat] == Result.HIT:
		return
	_results[beat] = Result.MISS
	_fire_wave(beat, false)


## Hits every enemy in the wave once and tells the picture and the sound.
func _fire_wave(beat: int, on_beat: bool) -> void:
	var centre := caster.global_position
	var radius := value(&"radius")
	var base_damage := value(&"damage")
	if not on_beat:
		radius *= MISS_RADIUS_SHARE
		base_damage *= MISS_DAMAGE_SHARE
	var main_beat := on_beat and beat == BEAT_COUNT - 1
	var perfect := main_beat and _results.all(func(result: int) -> bool: return result == Result.HIT)
	if perfect:
		base_damage *= value(&"perfect_mult")
	EventBus.skill_moment.emit(data.id, &"wave" if on_beat else &"miss", centre)
	wave.emit(centre, radius, on_beat, main_beat)
	for enemy in targets_in_circle(centre, radius):
		if not is_instance_valid(enemy):
			continue
		var at := enemy.global_position
		hit(enemy, base_damage, flat_dir(centre, enemy))
		if perfect and is_instance_valid(enemy) and enemy.has_method(&"apply_hard_stun"):
			enemy.call(&"apply_hard_stun", value(&"stun"))
		struck.emit(at, on_beat)
