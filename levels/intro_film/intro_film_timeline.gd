class_name IntroFilmTimeline
extends RefCounted
## When everything in the intro film happens, and where the soul and the camera are at a moment.
## Pure functions of the film's own seconds: the film can be shown at any moment, in any order, and
## nothing depends on the frame rate. Metres run along -Z, the way the soul goes.

## The ten ripples. The soul stands still at the first six.
const RIPPLES: Array[float] = [12.0, 20.8, 29.6, 38.4, 49.4, 60.4, 72.0, 74.0, 76.0, 78.0]
const ARMY := 5
## The glitching figure: when it shows, and its three speeches.
const FIGURE := 80.4
const SPEECHES: Array[float] = [83.0, 85.6, 88.2]
## The soul sets off in the middle of the third speech.
const WALK_FROM := 89.45
## The number turns into the clock, which runs its twelve hours back until TWELVE.
const CLOCK_FROM := 90.8
const TWELVE := 96.8
const FORM_FROM := 90.9
const FORMED := 93.6
const BEHIND := 93.9
const TOUCH := 98.2
const DARK := 99.2
## The soul walks at one calm pace, after easing in.
const PACE := 1.25
const PACE_RAMP := 1.5

## Stretches the soul travels: [from, to, metres, share of the time it takes to speed up and slow down].
const MOVES: Array[Array] = [
	[7.4, 12.0, 8.0, 0.18], [17.2, 20.8, 8.5, 0.18], [26.0, 29.6, 8.5, 0.18], [34.8, 38.4, 8.5, 0.18],
	[46.0, 49.4, 8.5, 0.18], [57.0, 60.4, 8.5, 0.18], [69.2, 82.4, 49.5, 0.08],
]
## Where the soul stops in front of the figure, in metres from the start.
const STOP := 100.0

## How long the number falls at a ripple, and by how much at each. Uneven on purpose, so every digit moves.
const FALL_TIME := 2.0
const START_NUMBER := 23571113
const FALLS: Array[int] = [486484, 546671, 446584, 1922827, 2125756, 1907523, 4087315, 3851526, 4132608, 4063582]
## The number runs out evenly from 237 to 12 while the figure speaks.
const LAST_NUMBER := 237
const HOURS := 12
const SPEECH_END := 90.6
const PORTAL_FROM := 94.0
const PORTAL_TIME := 1.7
## The screen turns bad for a moment before the camera goes to ripples 4, 5 and 6: [ripple, strength].
const GLITCHES: Array[Array] = [[3, 0.4], [4, 0.62], [5, 1.0]]
## The fox's walk: seconds of the clip per metre, length of the clip, and where in it a foot lands.
const GAIT := 0.8
const STRIDE := 1.0416667
const FOOT_LANDS := -0.18358

const FOV := 24.0
const YAW := PI / 4.0
const PITCH := 47.0 * PI / 180.0


## Share of a stretch covered after a share of its time: a steady pace with a soft start and end.
static func glide(u: float, soft: float) -> float:
	if u <= 0.0:
		return 0.0
	if u >= 1.0:
		return 1.0
	var pace := 1.0 / (1.0 - soft)
	if u < soft:
		return pace * u * u / (2.0 * soft)
	if u > 1.0 - soft:
		return 1.0 - pace * (1.0 - u) * (1.0 - u) / (2.0 * soft)
	return pace * (u - soft / 2.0)


## Metres walked from the figure towards the portal, up to TWELVE.
static func walked(t: float) -> float:
	var x := clampf(t - WALK_FROM, 0.0, TWELVE - WALK_FROM)
	return PACE * (x * x / (2.0 * PACE_RAMP) if x < PACE_RAMP else x - PACE_RAMP / 2.0)


## Metres walked after TWELVE: slower and slower, never standing still, on into the light.
static func last_way(t: float) -> float:
	var x := clampf(t - TWELVE, 0.0, 2.0)
	var y := minf(x, 1.4)
	return PACE * y - 0.75 * y * y / 2.8 + 0.5 * (x - y)


## The soul weaves a little on its way to the portal instead of going ruler-straight.
static func weave(t: float) -> float:
	return 0.24 * sin(walked(t) * 1.15) * smoothstep(WALK_FROM, WALK_FROM + 1.5, t) * (1.0 - smoothstep(TWELVE - 2.2, TWELVE - 0.6, t))


## Seconds into the walk clip, so the feet keep to the metres walked.
static func gait(t: float) -> float:
	return (walked(t) + last_way(t)) * GAIT


## The camera rises and sinks with the steps: lowest as a foot lands.
static func bob(t: float) -> float:
	return -0.03 * cos((gait(t) / STRIDE - FOOT_LANDS) * PI * 4.0) * smoothstep(FORMED - 1.0, FORMED + 0.6, t) * (1.0 - smoothstep(TOUCH - 0.3, TOUCH + 0.1, t))


static func portal_z() -> float:
	return -STOP - walked(TWELVE) - 1.42


## How far the portal is open, a little past 1 on the way.
static func portal_open(t: float) -> float:
	var u := clampf((t - PORTAL_FROM) / PORTAL_TIME, 0.0, 1.0)
	return 0.0 if u <= 0.0 else 1.0 + 2.1 * pow(u - 1.0, 3.0) + 1.1 * pow(u - 1.0, 2.0)


## Hours the clock has run back on the way to the portal: quick at first, slower towards XII.
static func hours_back(t: float) -> float:
	return HOURS * (1.0 - pow(1.0 - clampf((t - CLOCK_FROM) / (TWELVE - CLOCK_FROM), 0.0, 1.0), 1.7))


## The ripple whose number is falling now, or -1.
static func falling(t: float) -> int:
	for index in range(RIPPLES.size()):
		if t >= RIPPLES[index] and t < RIPPLES[index] + FALL_TIME:
			return index
	return -1


## The number now and how fast it goes per second, 0 at rest.
static func number(t: float) -> Array[float]:
	if t < RIPPLES[0]:
		return [START_NUMBER - 1 + smoothstep(3.05, 3.3, t), 0.0]
	if t >= TWELVE:
		return [0.0, 0.0]
	if t >= SPEECHES[0]:
		if t >= SPEECH_END:
			return [float(HOURS), 0.0]
		return [lerpf(LAST_NUMBER, HOURS, (t - SPEECHES[0]) / (SPEECH_END - SPEECHES[0])), 30.0]
	var left := START_NUMBER
	for index in range(RIPPLES.size()):
		if t < RIPPLES[index]:
			break
		var u := clampf((t - RIPPLES[index]) / FALL_TIME, 0.0, 1.0)
		if u < 1.0:
			return [left - FALLS[index] * smoothstep(0.0, 1.0, u), FALLS[index] * 3.0 * u * (1.0 - u)]
		left -= FALLS[index]
	return [float(left), 0.0]


static func glitch(t: float) -> float:
	var worst := 0.0
	for pair in GLITCHES:
		var start := RIPPLES[pair[0]]
		worst = maxf(worst, float(pair[1]) * smoothstep(start + 0.02, start + 0.14, t) * (1.0 - smoothstep(start + 0.95, start + 1.25, t)))
	return worst


static func distance(t: float) -> float:
	var metres := 0.0
	for move in MOVES:
		metres += float(move[2]) * glide((t - float(move[0])) / (float(move[1]) - float(move[0])), float(move[3]))
	return metres + walked(t) + last_way(t)


static func soul_z(t: float) -> float:
	return -distance(t)


static func ripple_z(index: int) -> float:
	return soul_z(RIPPLES[index])


## Where the camera looks, from which side and how far: [x, y, z, yaw, pitch, distance].
static func view(t: float) -> Array:
	var lead := 4.2 - 4.0 * clampf((t - 8.0) / 70.0, 0.0, 1.0)
	var shot := _blend([0.0, 0.4, soul_z(t) - lead, YAW, PITCH, 33.0],
		[-0.6, 0.7, -STOP - 0.6 - 0.62 * walked(t), 0.95, 0.55, 21.0], smoothstep(FIGURE - 1.0, FIGURE + 2.0, t))
	for index in range(SHOTS.size()):
		var times: Array = SHOTS[index]
		var weight := smoothstep(times[0], times[0] + times[2], t) * (1.0 - smoothstep(times[1], times[1] + times[3], t))
		if weight > 0.0:
			shot = _blend(shot, _shot(index, clampf(t, times[0], times[1] + times[3])), weight)
	return shot


## The close shots: [from, to, seconds to come in, seconds to leave], in the order they are laid over each other.
const SHOTS: Array[Array] = [
	[-3.0, 6.4, 1.6, 2.6], [12.7, 15.8, 1.6, 1.5], [21.5, 24.6, 1.6, 1.5], [30.3, 33.4, 1.6, 1.5],
	[39.25, 44.4, 1.6, 1.5], [50.25, 55.4, 1.6, 1.5], [61.25, 68.4, 1.6, 1.5], [80.2, 92.05, 1.6, 1.5],
	[90.2, 95.7, 1.5, 1.7], [71.0, 79.2, 1.6, 1.4], [93.9, 999.0, 1.7, 1.0],
]


static func _shot(index: int, t: float) -> Array:
	match index:
		0:
			var u := clampf(t / 6.4, 0.0, 1.0)
			return [0.0, 0.85, soul_z(t), YAW - 1.5 + 1.5 * u, 0.5 + 0.06 * sin(t * 0.5), 9.4 - 0.6 * u]
		1:
			return [-1.6, 1.0, ripple_z(0) - 5.8, 0.62 - 0.05 * (t - RIPPLES[0]), 0.5, 14.0]
		2:
			return [2.2, 0.7, ripple_z(1) - 5.9, 0.62 - 0.05 * (t - RIPPLES[1]), 0.56, 15.0]
		3:
			return [0.0, 1.1, ripple_z(2) - 6.6, 0.5 - 0.06 * (t - RIPPLES[2]), 0.48, 21.0]
		4:
			var u := smoothstep(RIPPLES[3], RIPPLES[3] + 7.0, t)
			return [-3.5, 1.0, ripple_z(3) - 5.4, 1.0 - 2.0 * u, 0.52 - 0.14 * u, 15.5 - 4.2 * u]
		5:
			var u := smoothstep(RIPPLES[4], RIPPLES[4] + 7.0, t)
			return [-3.7, 1.35, ripple_z(4) - 5.8, 0.95 - 1.75 * u, 0.40 - 0.06 * u, 17.0 - 4.0 * u]
		6:
			# Round the front rows, then back and up for the three bosses.
			var start := RIPPLES[ARMY]
			var u := smoothstep(start, start + 3.5, t)
			var v := clampf((t - start - 2.6) / 6.5, 0.0, 1.0)
			return _blend([-1.5 + 3.0 * u, 1.6, ripple_z(ARMY) - 10.4, 0.85 - 1.1 * u, 0.40, 25.0],
				[0.2, 2.5, ripple_z(ARMY) - 18.4, -0.25 + 0.5 * v, 0.31, 42.0 - 4.0 * v], smoothstep(start + 2.3, start + 5.0, t))
		7:
			var u := smoothstep(SPEECHES[2] - 0.3, WALK_FROM + 0.9, t)
			return [-1.55 - 0.3 * u, 0.98 + 0.12 * u, -STOP - 1.3 - 0.25 * u, 1.72 - 0.035 * (t - FIGURE),
				0.30 - 0.05 * u, 8.6 - 0.12 * (t - FIGURE) - 1.5 * u]
		8:
			var u := smoothstep(WALK_FROM + 0.75, BEHIND + 1.2, t)
			return [weave(t) * 0.6 - 0.35 * (1.0 - u), 0.95, soul_z(t) + 0.75 - 0.75 * u, 1.42 - 0.55 * u, 0.27 + 0.03 * u, 10.2 + 1.2 * u]
		9:
			return [-1.6, 1.0, soul_z(t) - 2.6, YAW, 0.5, 29.0]
	return [0.0, 1.15, soul_z(t) - 0.2, 0.0, 0.29, 17.0 - 5.6 * smoothstep(BEHIND + 0.4, BEHIND + 2.0, t)]


static func _blend(from: Array, to: Array, weight: float) -> Array:
	var mixed := []
	for index in range(from.size()):
		mixed.append(lerpf(from[index], to[index], weight))
	return mixed
