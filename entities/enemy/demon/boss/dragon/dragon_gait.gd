class_name DragonGait
extends RefCounted
## The feet of a dragon and the drag of its tail, for a model on a skeleton. A foot that stands is pinned to the ground of the
## world, whatever the body over it does; it swings to where the body is going when its turn comes, or when the body has
## moved or turned too far away from it. The model reads where each foot is and how it is tipped, how far into its round the
## walk is, and how much each part of the tail hangs back.

## A foot has come down there, in the world, with that much force (1 for a full stride).
signal landed(foot: String, at: Vector3, force: float)

## Feet in the order they are put down and the share of a round each begins its swing at: one front foot goes nearly with the
## hind foot across from it.
const ORDER: Dictionary[String, float] = {"LegL": 0.0, "ArmR": 0.13, "LegR": 0.5, "ArmL": 0.63}
const SWING := 0.38

## Metres a foot goes from one place to the next at a full walk, and how high it is lifted.
var stride := 2.1
var height := 0.62
## Metres off its place a foot of a dragon that stands still is put right at, and game seconds that takes.
var patience := 0.42
var shuffle_time := 0.3
## Metres off its place it is never left behind by.
var furthest := 1.5

## Rounds of the walk since it began; only what is after the point counts for the picture.
var turned := 0.0
## 0 standing to 1 at a walk.
var pace := 0.0

var _rests: Dictionary[String, Vector3] = {}
var _spots: Dictionary[String, Vector3] = {}
var _froms: Dictionary[String, Vector3] = {}
## Share of its swing a foot is in, below 0 for one that stands; the seconds the swing takes.
var _swings: Dictionary[String, float] = {}
var _takes: Dictionary[String, float] = {}
var _tail: Array[float] = []


func _init(rests: Dictionary[String, Vector3], tail_parts: int) -> void:
	_rests = rests
	for foot in ORDER:
		_spots[foot] = Vector3.INF
		_swings[foot] = -1.0
		_takes[foot] = 1.0
	_tail.resize(tail_parts)


## Every foot under the body at once, the tail straight behind it: it was put somewhere else, or is in the air.
func stand(frame: Transform3D) -> void:
	for foot in ORDER:
		_spots[foot] = frame * _rests[foot]
		_swings[foot] = -1.0
	_tail.fill(_yaw_of(frame))


## frame: where the body is on the ground. going: metres a second it moves by, in the world. turning: radians a second it
## turns by. held: 0 for feet that are its own to 1 for feet a move puts where it wants them.
func tick(delta: float, frame: Transform3D, going: Vector3, turning: float, held: float) -> void:
	if not _spots["LegL"].is_finite():
		stand(frame)
	if delta <= 0.0:
		return
	var speed := going.length() + absf(turning) * 1.3
	pace = lerpf(pace, clampf(speed / 1.6, 0.0, 1.0) * (1.0 - held), minf(1.0, delta * 6.0))
	var rate := speed / stride * (1.0 - SWING)
	var before := turned
	if speed > 0.35 and held < 0.5:
		turned += rate * delta
	var in_swing := 0
	for foot in ORDER:
		in_swing += 1 if _swings[foot] >= 0.0 else 0
	for foot in ORDER:
		var home := frame * _rests[foot]
		var off := (_spots[foot] - home) * Vector3(1.0, 0.0, 1.0)
		if _swings[foot] < 0.0:
			var due := floorf(turned - ORDER[foot]) > floorf(before - ORDER[foot])
			var strayed := off.length() > (patience if speed < 0.5 or held > 0.5 else furthest)
			if due or (strayed and (in_swing < 2 or off.length() > furthest)):
				_froms[foot] = _spots[foot]
				_swings[foot] = 0.0
				_takes[foot] = clampf(SWING / rate, 0.2, 0.55) if due else shuffle_time * lerpf(1.0, 0.7, held)
				in_swing += 1
			continue
		_swings[foot] += delta / _takes[foot]
		# Ahead of its place by half of what the body does while it will stand.
		var ahead := going.limit_length(stride) * 0.5 * (stride / maxf(speed, 0.1) if speed > 1.0 else 0.6) * (1.0 - held)
		var goal := frame.origin + (home - frame.origin).rotated(Vector3.UP, clampf(turning * 0.25, -0.4, 0.4)) + ahead.limit_length(stride * 0.5)
		if _swings[foot] >= 1.0:
			_swings[foot] = -1.0
			_spots[foot] = goal
			landed.emit(foot, goal, clampf((_froms[foot] - goal).length() / stride, 0.15, 1.0))
			continue
		_spots[foot] = _froms[foot].lerp(goal, _eased(_swings[foot]))
	_drag_tail(delta, _yaw_of(frame))


## Where a foot is, in the space of the model that stands in frame.
func place(foot: String, frame: Transform3D) -> Vector3:
	var at := frame.affine_inverse() * _spots[foot]
	at.y = _rests[foot].y + _lifted(foot)
	return at


## Degrees a foot is tipped by: peeled off the ground heel first, folded back under the wrist as it goes, flicked out ahead
## before it comes down.
func tipped(foot: String) -> float:
	var share := _swings[foot]
	if share < 0.0:
		return 0.0
	return 78.0 * sin(PI * minf(share / 0.62, 1.0)) - 24.0 * sin(PI * clampf((share - 0.55) / 0.45, 0.0, 1.0))


## Metres it is off its place, ahead with a positive one.
func reached(foot: String, frame: Transform3D) -> float:
	return (frame.affine_inverse() * _spots[foot]).z - _rests[foot].z


## 0 for a foot that hangs to 1 for one that bears the body.
func bears(foot: String) -> float:
	var share := _swings[foot]
	return 1.0 if share < 0.0 else 1.0 - sin(PI * share)


## Degrees a part of the tail hangs back against the one before it, to its left with a positive one.
func drags(part: int, body_yaw: float) -> float:
	var before := body_yaw if part == 0 else _tail[part - 1]
	return clampf(rad_to_deg(angle_difference(before, _tail[part])), -24.0, 24.0)


func _lifted(foot: String) -> float:
	var share := _swings[foot]
	if share < 0.0:
		return 0.0
	var far := clampf((_spots[foot] - _froms[foot]).length() / stride + 0.35, 0.35, 1.0)
	# Up quickly, held, and down on the ground from above.
	return height * far * sin(PI * pow(share, 0.8))


## Off slowly, through fast, and set down.
static func _eased(share: float) -> float:
	return share * share * share * (share * (share * 6.0 - 15.0) + 10.0)


func _drag_tail(delta: float, body_yaw: float) -> void:
	var before := body_yaw
	for i in _tail.size():
		_tail[i] = lerp_angle(_tail[i], before, 1.0 - exp(-delta * (8.0 - 0.6 * i)))
		before = _tail[i]


static func _yaw_of(frame: Transform3D) -> float:
	return atan2(frame.basis.z.x, frame.basis.z.z)
