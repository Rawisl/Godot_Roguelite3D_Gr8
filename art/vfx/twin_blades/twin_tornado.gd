class_name TwinTornado
extends RefCounted
## One whirlwind of the twin blades (Song Đao Phong Ba), only how it looks from moment to moment; TwinTornadoField draws
## it and SwordTornadoes moves it and takes the enemies with it. It leans back from the way it goes.
## A small one ends by a rhythm of its own: it squats wide, is drawn up tall and thin, a column of light strikes, it
## swells once more and breaks up into long dark arcs that turn on and go out one after another, the lowest last. The
## big one in the middle only splits: it is torn wide open and gone as the small ones run out of it.

## Seconds from its first breath to its full size.
const GROW_TIME := 0.24
## Seconds into its end: drawn wide until, drawn thin until (the light strikes then), swollen until, and all gone.
const SQUAT_AT := 0.10
const STRIKE_AT := 0.19
const SWELL_AT := 0.31
const GONE_AT := 0.98
## Seconds one that splits takes to be torn away, and until its last arc is gone.
const SPLIT_TIME := 0.22
const SPLIT_GONE := 0.75
## Metres its top hangs back for each metre a second it goes, and at the most.
const LEAN_SHARE := 0.075
const LEAN_MAX := 0.55

var at := Vector3.ZERO
## How wide and how tall it is, 1 for a small one.
var size := Vector2.ONE
## Tells it from the others: no two turn alike.
var own := 0.0
var lean := Vector2.ZERO
var _way := Vector3.ZERO
var _age := -1.0
var _end_age := -1.0
var _splits := false
var _struck := false


func is_free() -> bool:
	return _age < 0.0


func is_ending() -> bool:
	return _end_age >= 0.0


## True from the moment the light strikes: it holds nobody any more.
func has_struck() -> bool:
	return _struck


## Rises at a place on the ground and goes along way, in metres a second.
func rise(place: Vector3, way: Vector3, how_big: Vector2) -> void:
	at = place
	size = how_big
	own = randf()
	lean = Vector2.ZERO
	_way = way
	_age = 0.0
	_end_age = -1.0
	_splits = false
	_struck = false


## Where it is now and how fast it goes, in metres a second.
func move(place: Vector3, speed: Vector3) -> void:
	at = place
	_way = speed


## Begins its end, unless it has begun.
func end() -> void:
	if _age >= 0.0 and _end_age < 0.0:
		_end_age = 0.0


## Torn open at once, without the light.
func split() -> void:
	if _age >= 0.0 and _end_age < 0.0:
		_end_age = 0.0
		_splits = true


## True when the light struck in this step.
func tick(delta: float) -> bool:
	_age += delta
	var strikes := false
	if _end_age >= 0.0:
		_end_age += delta
		if _end_age >= (SPLIT_GONE if _splits else GONE_AT):
			_age = -1.0
			return false
		if not _splits and not _struck and _end_age >= STRIKE_AT:
			_struck = true
			strikes = true
	var back := (Vector2(-_way.x, -_way.z) * LEAN_SHARE).limit_length(LEAN_MAX)
	lean = lean.lerp(back if _end_age < 0.0 else Vector2.ZERO, 1.0 - exp(-6.0 * delta))
	return strikes


## How far it is there, from 0 to 1. One that splits takes its light and its rings on the ground with it.
func grown() -> float:
	var there := smoothstep(0.0, GROW_TIME, _age)
	return there * (1.0 - smoothstep(0.0, SPLIT_TIME * 1.4, _end_age)) if _splits else there


## Seconds since the light struck, below 0 before.
func strike_age() -> float:
	return _end_age - STRIKE_AT if not _splits and _end_age >= STRIKE_AT else -1.0


## Seconds since it broke up into arcs, below 0 while it is whole.
func broken_age() -> float:
	if _splits:
		return _end_age
	return _end_age - SWELL_AT + 0.04 if _end_age >= SWELL_AT - 0.04 else -1.0


## How far its body is torn away, how white it burns, and how wide and tall it is over its own size.
func body() -> Array:
	if _splits:
		var gone := clampf(_end_age / SPLIT_TIME, 0.0, 1.0)
		return [gone, 0.35 * (1.0 - gone), Vector2(1.0 + 0.35 * gone, 1.0 - 0.35 * gone)]
	# It overshoots a little as it comes up.
	var whole := Vector2(lerpf(0.35, 1.0, grown()) + sin(PI * clampf(_age / (GROW_TIME * 1.6), 0.0, 1.0)) * 0.1, lerpf(0.15, 1.0, grown()))
	if _end_age >= SWELL_AT:
		var share := clampf((_end_age - SWELL_AT) / 0.16, 0.0, 1.0)
		return [lerpf(0.25, 1.0, share), 0.5 * (1.0 - share), Vector2(lerpf(1.4, 1.6, share), lerpf(1.12, 1.2, share))]
	if _end_age >= STRIKE_AT:
		var share := smoothstep(STRIKE_AT, SWELL_AT, _end_age)
		return [0.25 * share, lerpf(1.0, 0.5, share), Vector2(lerpf(0.3, 1.4, share), lerpf(1.5, 1.12, share))]
	if _end_age >= SQUAT_AT:
		var share := smoothstep(SQUAT_AT, STRIKE_AT, _end_age)
		return [0.0, share * 0.8, Vector2(1.3, 0.76).lerp(Vector2(0.3, 1.5), share)]
	if _end_age >= 0.0:
		return [0.0, 0.0, whole.lerp(Vector2(1.3, 0.76), smoothstep(0.0, SQUAT_AT, _end_age))]
	return [0.0, 0.0, whole]
