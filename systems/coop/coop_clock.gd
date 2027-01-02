class_name CoopClock
extends RefCounted
## The server's clock as a client knows it. Every pong gives a guess of how far the two clocks are
## apart; the ones with the shortest round trip are right most often, so the best of the last few
## counts. The guess slides toward it and only jumps when it is far off. render_time() lags behind
## server_now() by enough for the next snapshot to have arrived.

const SAMPLES := 12
## Off by more than this the clock jumps, else it slides at SLIDE of real time.
const JUMP := 0.25
const SLIDE := 0.05
## Limits of the lag kept on top of the trip from the server.
const BUFFER_MIN := 0.1
const BUFFER_MAX := 0.2
const SNAPSHOT_GAP := 1.0 / 15.0
## How fast the lag grows when snapshots come late, and shrinks again.
const BUFFER_GROW := 0.25
const BUFFER_SHRINK := 0.02

static var _epoch := -1.0

var rtt := 0.0
var buffer := BUFFER_MIN
var is_set := false
var _offset := 0.0
var _wanted_offset := 0.0
## {rtt, offset}, newest last.
var _samples: Array[Dictionary] = []
## Recent lateness of snapshots beyond the shortest trip.
var _late: Array[float] = []
## Seconds the server's clock stands (hold), below 0 while it runs.
var _standing := -1.0


## Seconds of the system clock since the first call, for the network only: TimeManager's clocks add up
## frame times, so they fall behind a slow frame. If the system clock is set meanwhile, the next pong
## starts the guess over (on_pong).
static func real_now() -> float:
	if _epoch < 0.0:
		_epoch = Time.get_unix_time_from_system()
	return Time.get_unix_time_from_system() - _epoch


func start(server_now_guess: float) -> void:
	_offset = server_now_guess - real_now()
	_wanted_offset = _offset
	is_set = true


## The server's clock stands for `seconds`, and the fight here with it: a boss comes in.
func hold(seconds: float) -> void:
	_standing = seconds


## It runs again, behind by what it stood there, however long the standing here took.
func go_on() -> void:
	if _standing < 0.0:
		return
	_offset -= _standing
	_wanted_offset = _offset
	_standing = -1.0
	_samples.clear()
	_late.clear()


func on_pong(sent_usec: int, server_time: float) -> void:
	if _standing >= 0.0:
		return
	var now := real_now()
	var trip := now - sent_usec / 1000000.0
	if trip < 0.0 or trip > 10.0:
		return
	var offset := server_time + trip * 0.5 - now
	# Further off than a slow answer can explain: the server stood still for a while, or a system clock
	# was set. What was measured before says nothing any more.
	if is_set and absf(offset - _offset) > JUMP + trip * 0.5:
		_samples.clear()
	_samples.append({"rtt": trip, "offset": offset})
	if _samples.size() > SAMPLES:
		_samples.pop_front()
	var best := _samples[0]
	for sample in _samples:
		if sample["rtt"] < best["rtt"]:
			best = sample
	rtt = best["rtt"]
	_wanted_offset = best["offset"]
	if not is_set or absf(_wanted_offset - _offset) > JUMP:
		_offset = _wanted_offset
	is_set = true


## A snapshot made at server_time arrived just now.
func on_snapshot(server_time: float) -> void:
	if _standing >= 0.0:
		return
	_late.append(maxf(0.0, server_now() - server_time - rtt * 0.5))
	if _late.size() > 45:
		_late.pop_front()


func tick(delta: float) -> void:
	_offset = move_toward(_offset, _wanted_offset, SLIDE * delta)
	if _late.is_empty():
		return
	var worst := _late.duplicate()
	worst.sort()
	var usual: float = worst[int(worst.size() * 0.95)]
	var wanted := clampf(SNAPSHOT_GAP + usual + 0.015, BUFFER_MIN, BUFFER_MAX)
	buffer = move_toward(buffer, wanted, (BUFFER_GROW if wanted > buffer else BUFFER_SHRINK) * delta)


func server_now() -> float:
	return real_now() + _offset


## The moment of the fight shown on screen.
func render_time() -> float:
	return server_now() - rtt * 0.5 - buffer
