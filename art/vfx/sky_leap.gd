class_name SkyLeap
extends RefCounted
## Sky Blade's leap, worked out the same way for the commander and the skill lab. From where the
## caster stands it jumps along a straight line to the top, above the halfway point to the target,
## cuts an X down at the target from there (the cut comes down at the same angle the jump went up),
## then backflips back onto its spot. Only the model moves; the body stays where it is.
##
## The angle of the jump with the floor stays between MIN_ANGLE and MAX_ANGLE: the top is HEIGHT
## metres up when the target is far enough for that (from 4.6 m with the values below), lower and
## at MAX_ANGLE when it is nearer. A target nearer than MIN_RANGE or farther than MAX_RANGE is
## pulled to that range along the same way (clamp_target). At 12 m the angle is about 34 degrees.
# TODO(kiezroth): when Sky Blade has its SkillData, read the ranges and height from it instead.

const MIN_RANGE := 2.5
const MAX_RANGE := 12.0
const HEIGHT := 4.0
const MIN_ANGLE := 30.0
const MAX_ANGLE := 60.0
## Seconds into the Skill_SkyBlade clip (at its own speed) where it leaves the floor, reaches the
## top, ends its first cut (the blades set off from the sword then), starts the backflip and lands.
const TAKEOFF := 0.375
const TOP := 1.125
const CUT := 1.625
const FLIP := 2.25
const LAND := 3.375
## How much higher than a straight line back the backflip's arc goes, in metres.
const FLIP_RISE := 0.6


## Seconds into a cast whose Skill_SkyBlade clip (clip_length seconds at its own speed) is played
## over clip_time seconds, when the first cut ends and the blades leave the sword.
static func cut_time(clip_length: float, clip_time: float) -> float:
	return CUT * clip_time / maxf(clip_length, 0.001)


## True when to is within reach of from, measured flat on the floor.
static func in_range(from: Vector3, to: Vector3) -> bool:
	var d := _flat(to - from).length()
	return d >= MIN_RANGE and d <= MAX_RANGE


## to pulled into reach of from along the same way (flat on the floor, at to's height); straight
## along facing at MIN_RANGE when to is on from.
static func clamp_target(from: Vector3, to: Vector3, facing: Vector3) -> Vector3:
	var flat := _flat(to - from)
	var dir := flat.normalized() if flat.length() > 0.01 else _flat(facing).normalized()
	if dir.is_zero_approx():
		dir = Vector3.BACK
	var d := clampf(flat.length(), MIN_RANGE, MAX_RANGE)
	return Vector3(from.x, to.y, from.z) + dir * d


## The top of the leap, as an offset from from.
static func top(from: Vector3, to: Vector3) -> Vector3:
	var flat := _flat(to - from)
	var half := flat.length() * 0.5
	if half < 0.001:
		return Vector3.UP * HEIGHT
	var low := half * tan(deg_to_rad(MIN_ANGLE))
	var high := half * tan(deg_to_rad(MAX_ANGLE))
	return flat.normalized() * half + Vector3.UP * clampf(HEIGHT, low, high)


## Where the model sits, as an offset from from, at t seconds into the clip: on the floor until it
## takes off, up the jump line to the top, there through both cuts, then back down an arc onto
## its spot by the landing.
static func model_offset(from: Vector3, to: Vector3, t: float) -> Vector3:
	var peak := top(from, to)
	if t <= TAKEOFF or t >= LAND:
		return Vector3.ZERO
	if t < TOP:
		var k := (t - TAKEOFF) / (TOP - TAKEOFF)
		return peak * (1.0 - (1.0 - k) * (1.0 - k))
	if t < FLIP:
		return peak
	var u := (t - FLIP) / (LAND - FLIP)
	return peak * (1.0 - u * u) + Vector3.UP * FLIP_RISE * sin(PI * u)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
