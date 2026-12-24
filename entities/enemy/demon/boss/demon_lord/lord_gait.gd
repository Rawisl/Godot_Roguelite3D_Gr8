extends RefCounted
## The feet of the Demon Lord. A foot stays where it was put down while the body goes over it, comes off the ground heel
## first, swings and lands on its heel again; the legs are bent to reach it (reach()). It walks by the ground it covers
## and not by the clock, and standing it steps only when a foot is too far from where it belongs. Nothing here moves the
## boss: DemonLordModel asks where the feet are.

## A foot is set down.
signal landed

## Hip to knee, knee to ankle, in the space of the left leg; mirrored for the right.
const THIGH := Vector3(0.28, -1.14, 0.35)
const SHANK := Vector3(-0.04, -1.36, -0.49)
## The ankle over the sole, and the ball and the heel of the foot before and behind it.
const ANKLE_HEIGHT := 0.37
const BALL := 0.55
const HEEL := -0.12
## Share of a round a foot stands for: over a half, so that both are down for a moment and the weight goes over.
const DUTY := 0.64
## Metres of ground one round covers, standing nearly still and at a full walk.
const ROUND_SLOW := 2.0
const ROUND_FULL := 3.3
const FULL_WALK := 2.6
## Slower than this, in metres a second, it stands.
const STANDS := 0.3
## Metres a foot is lifted by in a walk and in a step on the spot, and seconds that one takes.
const LIFT := 0.42
const SHUFFLE_LIFT := 0.26
const SHUFFLE_TIME := 0.42
## Metres and radians off its place a standing foot is moved from, and metres it is given up at.
const LOOSE := 0.38
const LOOSE_TURN := 0.6
const LOST := 2.4
## Degrees the toes are up as the heel lands, and the heel is up as the toes leave.
const TOES_UP := -20.0
const HEEL_UP := 38.0

## 0 to 1 over a round: the left foot lands at 0, the right at a half.
var phase := 0.0
## How much of a walk it is, 0 to 1.
var walking := 0.0
## Per foot, left first: the point under its ankle in the world, the way it points, degrees its heel is up.
var spots: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var yaws: Array[float] = [0.0, 0.0]
var pitches: Array[float] = [0.0, 0.0]
## Metres each is off the ground.
var heights: Array[float] = [0.0, 0.0]
## How far through its swing each is, below 0 while it stands.
var _swings: Array[float] = [-1.0, -1.0]
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _from_yaw: Array[float] = [0.0, 0.0]
var _set := false


## Puts both feet down where the legs of a pose have them.
func adopt(left: Vector3, right: Vector3, yaw: float) -> void:
	spots = [left, right]
	yaws = [yaw, yaw]
	pitches = [0.0, 0.0]
	heights = [0.0, 0.0]
	_swings = [-1.0, -1.0]
	_set = true


## homes are where the feet belong under the body now, way its velocity over the ground; big is the size of the body.
func tick(delta: float, homes: Array[Vector3], yaw: float, way: Vector3, big: float) -> void:
	if not _set:
		adopt(homes[0], homes[1], yaw)
	var speed := way.length() / big
	var goes := speed > STANDS
	walking = move_toward(walking, clampf(speed / (FULL_WALK * 0.6), 0.0, 1.0) if goes else 0.0, delta * 3.5)
	if goes:
		_walk(delta, homes, yaw, way, speed, big)
	else:
		_shuffle(delta, homes, yaw, big)


func _walk(delta: float, homes: Array[Vector3], yaw: float, way: Vector3, speed: float, big: float) -> void:
	var round_length := lerpf(ROUND_SLOW, ROUND_FULL, clampf(speed / FULL_WALK, 0.0, 1.3))
	if walking < 0.08 and _swings[0] < 0.0 and _swings[1] < 0.0:
		# It sets off with the foot that is farther behind.
		var first := 0 if (spots[0] - homes[0]).dot(way) <= (spots[1] - homes[1]).dot(way) else 1
		phase = fposmod(DUTY - 0.5 * first, 1.0)
	elif walking < 0.08:
		var up := 0 if _swings[0] >= 0.0 else 1
		phase = fposmod(DUTY + _swings[up] * (1.0 - DUTY) - 0.5 * up, 1.0)
	phase = fposmod(phase + speed / round_length * delta, 1.0)
	var ahead := way.normalized() * round_length * big
	for i in 2:
		var at := fposmod(phase + 0.5 * i, 1.0)
		if at < DUTY:
			_put_down(i, yaw)
			var share := at / DUTY
			pitches[i] = lerpf(TOES_UP, 0.0, smoothstep(0.0, 0.14, share)) + HEEL_UP * smoothstep(0.66, 1.0, share)
			if spots[i].distance_to(homes[i]) > LOST * big:
				spots[i] = homes[i]
			continue
		if _swings[i] < 0.0:
			_take_up(i)
		var share := (at - DUTY) / (1.0 - DUTY)
		_swings[i] = share
		# The body goes on while the foot is in the air, and it lands as far ahead as it will be left behind.
		var goal := homes[i] + ahead * ((1.0 - share) * (1.0 - DUTY) + DUTY * 0.5)
		_carry(i, share, goal, yaw, LIFT * big)
		pitches[i] = lerpf(HEEL_UP * (1.0 + 0.5 * sin(PI * minf(share * 2.2, 1.0))), TOES_UP, smoothstep(0.25, 0.95, share))


## Standing, one foot at a time goes back to its place.
func _shuffle(delta: float, homes: Array[Vector3], yaw: float, big: float) -> void:
	var up := 0 if _swings[0] >= 0.0 else (1 if _swings[1] >= 0.0 else -1)
	if up < 0:
		var worst := LOOSE * big
		for i in 2:
			var off := spots[i].distance_to(homes[i]) + absf(angle_difference(yaws[i], yaw)) / LOOSE_TURN * LOOSE * big
			if off > worst:
				worst = off
				up = i
		if up >= 0:
			_take_up(up)
	for i in 2:
		if i != up:
			pitches[i] = move_toward(pitches[i], 0.0, delta * 160.0)
	if up < 0:
		return
	_swings[up] = minf(_swings[up] + delta / SHUFFLE_TIME, 1.0)
	_carry(up, _swings[up], homes[up], yaw, SHUFFLE_LIFT * big)
	pitches[up] = lerpf(pitches[up], 18.0 * sin(PI * _swings[up]) * (1.0 - _swings[up] * 1.6), minf(1.0, delta * 14.0))
	if _swings[up] >= 1.0:
		_put_down(up, yaw)


func _take_up(i: int) -> void:
	_swings[i] = 0.0
	_from[i] = spots[i]
	_from_yaw[i] = yaws[i]


## Slow off the ground, fast past the other leg, and set down with weight.
func _carry(i: int, share: float, goal: Vector3, yaw: float, high: float) -> void:
	var out := smoothstep(0.0, 1.0, pow(share, 0.9))
	spots[i] = _from[i].lerp(goal, out)
	yaws[i] = lerp_angle(_from_yaw[i], yaw, out)
	heights[i] = high * pow(sin(PI * pow(share, 0.8)), 1.2)


func _put_down(i: int, yaw: float) -> void:
	if _swings[i] < 0.0:
		return
	_swings[i] = -1.0
	heights[i] = 0.0
	yaws[i] = yaw
	landed.emit()


func in_swing(i: int) -> bool:
	return _swings[i] >= 0.0


## Where the ankle is over a foot whose heel or toes are up, before its size: [up, ahead].
static func ankle_over(pitch_deg: float) -> Vector2:
	var pivot := BALL if pitch_deg > 0.0 else HEEL
	var turn := deg_to_rad(pitch_deg)
	return Vector2(ANKLE_HEIGHT * cos(turn) + pivot * sin(turn), pivot + ANKLE_HEIGHT * sin(turn) - pivot * cos(turn))


## Bends a leg so that its ankle is at `to`, from its hip, both in the space the hip turns in, the knee ahead. side is 1
## for the left leg. Returns [turn of the thigh, turn of the shin] in degrees.
static func reach(to: Vector3, side: float) -> Array[Vector3]:
	var long := Vector2(THIGH.y, THIGH.z).length()
	var low := Vector2(SHANK.y, SHANK.z).length()
	var far := clampf(to.length(), absf(long - low) + 0.15, (long + low) * 0.998)
	var toward := atan2(to.z, -to.y)
	var thigh := toward + acos(clampf((long * long + far * far - low * low) / (2.0 * long * far), -1.0, 1.0))
	var shank := toward - acos(clampf((low * low + far * far - long * long) / (2.0 * low * far), -1.0, 1.0))
	var hip_turn := _angle_of(THIGH) - thigh
	var knee_turn := _angle_of(SHANK) - shank - hip_turn
	var aside := asin(clampf((to.x - (THIGH.x + SHANK.x) * side) / far, -0.8, 0.8))
	return [Vector3(rad_to_deg(hip_turn), 0.0, rad_to_deg(aside)), Vector3(rad_to_deg(knee_turn), 0.0, 0.0)]


## The way a bone hangs, in radians ahead of straight down.
static func _angle_of(bone: Vector3) -> float:
	return atan2(bone.z, -bone.y)


## Where the ankle of a leg turned like that is, from its hip.
static func ankle_of(thigh_deg: Vector3, shin_deg: Vector3, side: float) -> Vector3:
	var mirror := Vector3(side, 1.0, 1.0)
	var hip := Basis.from_euler(thigh_deg * (PI / 180.0))
	return hip * (THIGH * mirror + Basis.from_euler(shin_deg * (PI / 180.0)) * (SHANK * mirror))


## Where its knee is, from its hip.
static func knee_of(thigh_deg: Vector3, side: float) -> Vector3:
	return Basis.from_euler(thigh_deg * (PI / 180.0)) * (THIGH * Vector3(side, 1.0, 1.0))
