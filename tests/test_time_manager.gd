extends Node
## Manual test for TimeManager. Not shipped. Run with F6, prints OK/FAIL per case then quits.

var _pass := 0
var _fail := 0
var _scale_signals: Array[int] = []
var _pause_signals: Array[bool] = []

func _ready() -> void:
	EventBus.time_scale_changed.connect(func(s: int): _scale_signals.append(s))
	EventBus.pause_changed.connect(func(p: bool): _pause_signals.append(p))
	await _run()
	TimeManager.reset()
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)

func _run() -> void:
	TimeManager.reset()
	_scale_signals.clear()
	_pause_signals.clear()

	# Speed buttons.
	_check("starts at x1", TimeManager.get_time_scale() == 1 and Engine.time_scale == 1.0)
	TimeManager.toggle_time_scale(2)
	_check("x2 on", TimeManager.get_time_scale() == 2 and Engine.time_scale == 2.0)
	TimeManager.toggle_time_scale(2)
	_check("x2 again -> x1", TimeManager.get_time_scale() == 1)
	TimeManager.toggle_time_scale(2)
	TimeManager.toggle_time_scale(3)
	_check("x2 then x3 switches straight to x3", TimeManager.get_time_scale() == 3)
	TimeManager.toggle_time_scale(1)
	_check("x1 button always -> x1", TimeManager.get_time_scale() == 1)
	_check("rejects x0 and x4", not TimeManager.set_time_scale(0) and not TimeManager.set_time_scale(4))
	_check("time_scale_changed only on real change", _scale_signals == [2, 1, 2, 3, 1])

	# Pause is its own state and blocks speed changes.
	TimeManager.request_pause(TimeManager.REASON_USER)
	_check("paused", TimeManager.is_paused and get_tree().paused)
	_check("time_scale untouched by pause", Engine.time_scale == 1.0)
	_check("speed change refused while paused", not TimeManager.set_time_scale(3))

	# Several pause reasons at once.
	TimeManager.request_pause(TimeManager.REASON_WEAPON_PICK)
	TimeManager.release_pause(TimeManager.REASON_USER)
	_check("still paused after USER released (WEAPON_PICK left)", TimeManager.is_paused)
	TimeManager.release_pause(TimeManager.REASON_WEAPON_PICK)
	_check("resumed when last reason released", not TimeManager.is_paused and not get_tree().paused)
	_check("pause_changed only on real change", _pause_signals == [true, false])
	TimeManager.request_pause(&"BOGUS")
	_check("unknown reason ignored", not TimeManager.is_paused)

	# The three clocks, x3 for 0.5 s of real time.
	TimeManager.reset()
	TimeManager.set_time_scale(3)
	# The frame that loaded the scene still counts at x1.
	for i in 2:
		await get_tree().process_frame
	var g0 := TimeManager.game_time
	var p0 := TimeManager.pausable_real_time
	var r0 := TimeManager.real_time
	await TimeManager.wait_real(0.5)
	var dg := TimeManager.game_time - g0
	var dp := TimeManager.pausable_real_time - p0
	var dr := TimeManager.real_time - r0
	_check("x3: game time ~3x real (%.2f vs %.2f)" % [dg, dr], absf(dg - 3.0 * dr) < 0.15)
	_check("x3: pausable real time ~ real (%.2f vs %.2f)" % [dp, dr], absf(dp - dr) < 0.05)

	# Pause freezes game time and pausable real time, not real time.
	TimeManager.reset_time_scale()
	TimeManager.request_pause(TimeManager.REASON_USER)
	g0 = TimeManager.game_time
	p0 = TimeManager.pausable_real_time
	r0 = TimeManager.real_time
	await TimeManager.wait_real(0.3)
	_check("pause: game time frozen", is_equal_approx(TimeManager.game_time, g0))
	_check("pause: pausable real time frozen", is_equal_approx(TimeManager.pausable_real_time, p0))
	_check("pause: real time keeps running", TimeManager.real_time - r0 > 0.25)

	# wait_game / wait_pausable_real do not fire while paused, fire after resume.
	var fired := [false, false]
	TimeManager.wait_game(0.2).connect(func(): fired[0] = true)
	TimeManager.wait_pausable_real(0.2).connect(func(): fired[1] = true)
	await TimeManager.wait_real(0.4)
	_check("timers frozen during pause", not fired[0] and not fired[1])
	TimeManager.release_pause(TimeManager.REASON_USER)
	await TimeManager.wait_real(0.4)
	_check("timers fire after resume", fired[0] and fired[1])

	# Game timer follows time_scale (0.6 game s at x3 is about 0.2 real s).
	TimeManager.set_time_scale(3)
	var t0 := TimeManager.real_time
	await TimeManager.wait_game(0.6)
	var took := TimeManager.real_time - t0
	_check("wait_game(0.6) at x3 took %.2f real s (expect ~0.2)" % took, absf(took - 0.2) < 0.1)

	await _check_hit_stop()
	await _check_run_clock()
	_check_boss_intro()

	# reset() when leaving a run.
	TimeManager.request_pause(TimeManager.REASON_WEAPON_PICK)
	TimeManager.reset()
	_check("reset clears pause, speed and clocks",
			not TimeManager.is_paused and TimeManager.get_time_scale() == 1
			and TimeManager.game_time == 0.0)

## TIME-12, TIME-14: the intro freezes the game at x1, stands while the player pauses, then gives
## the chosen speed back.
func _check_boss_intro() -> void:
	var finished: Array[bool] = []
	var on_finished := func() -> void: finished.append(true)
	TimeManager.boss_intro_finished.connect(on_finished)
	var length := GameConfig.boss_intro_duration
	TimeManager.reset()
	TimeManager.set_time_scale(3)
	TimeManager.begin_boss_intro()
	_check("intro pauses at x1", TimeManager.is_paused and TimeManager.get_time_scale() == 1
			and TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO))
	_check("no speed change in the intro", not TimeManager.set_time_scale(2))
	TimeManager.tick_boss_intro(length * 0.5)
	TimeManager.request_pause(TimeManager.REASON_USER)
	TimeManager.tick_boss_intro(length * 5.0)
	_check("intro stands under the player pause", finished.is_empty()
			and TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO))
	TimeManager.release_pause(TimeManager.REASON_USER)
	_check("still frozen by the intro after Esc is closed", TimeManager.is_paused)
	TimeManager.tick_boss_intro(length * 0.5)
	_check("intro ends after its full length", finished.size() == 1 and not TimeManager.is_paused)
	_check("chosen speed comes back", TimeManager.get_time_scale() == 3 and Engine.time_scale == 3.0)
	TimeManager.begin_boss_intro()
	TimeManager.cancel_boss_intro()
	_check("a cancelled intro frees the game silently", not TimeManager.is_paused and finished.size() == 1)
	TimeManager.boss_intro_finished.disconnect(on_finished)
	TimeManager.reset()

## A hit stop holds the game for the time it was asked for, whether a physics tick or a frame asks for it.
func _check_hit_stop() -> void:
	TimeManager.set_time_scale(1)
	for ask: Signal in [get_tree().physics_frame, get_tree().process_frame]:
		await TimeManager.wait_real(0.3)
		await ask
		var real := TimeManager.real_time
		var began := Time.get_ticks_usec()
		TimeManager.hit_stop(0.12)
		while TimeManager.is_hit_stopped():
			await get_tree().process_frame
		var held := (Time.get_ticks_usec() - began) / 1000000.0
		_check("a hit stop of 0.12 s holds %.3f s" % held, held > 0.1 and held < 0.2)
		_check("and the real clock does not jump (%.3f s)" % (TimeManager.real_time - real), TimeManager.real_time - real < 0.2)


## A hit stop holds the game, not the clock of the run, and does not push it forward either.
func _check_run_clock() -> void:
	var run := RunState.new()
	add_child(run)
	for i in 2:
		await get_tree().process_frame
	run.run_elapsed = 0.0
	var began := Time.get_ticks_usec()
	for i in 3:
		await get_tree().physics_frame
		TimeManager.hit_stop(0.1)
		await TimeManager.wait_real(0.4)
	var real := (Time.get_ticks_usec() - began) / 1000000.0
	_check("run_elapsed over three hit stops: %.2f of %.2f s" % [run.run_elapsed, real], absf(run.run_elapsed - real) < 0.1)
	run.queue_free()


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("[test] %s %s" % [label, "OK" if ok else "FAIL"])
