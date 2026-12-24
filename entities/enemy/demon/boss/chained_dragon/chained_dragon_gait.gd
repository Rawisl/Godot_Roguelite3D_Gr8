class_name ChainedDragonGait
extends RefCounted
## Where the four feet of the Chained Dragon stand. A foot that stands does not move: the body goes over it until it is too
## far behind, or turned too far away, and then it is lifted and put down where the body will want it. So the dragon sets
## off, turns on the spot and stops with steps of their own, never two feet of one pair in the air. What the body does is
## read from the feet: which pair is ahead, which foot is off the ground, how far they lie behind.

## A foot came down there, in the world; heavy is 0.5 for a small step to 1 for a full one.
signal landed(foot: String, at: Vector3, heavy: float)

const FEET: Array[String] = ["LegL", "ArmL", "LegR", "ArmR"]
const OTHER: Dictionary[String, String] = {"LegL": "LegR", "LegR": "LegL", "ArmL": "ArmR", "ArmR": "ArmL"}
## Seconds of its way a foot is put down ahead of where it rests, and the most metres of that.
const LEAD := 0.33
const MOST_LEAD := 0.95
## Metres a foot may lie off before it steps: standing still, and what a walk adds. Radians it may be turned off.
const SLACK := 0.24
const SLACK_WALK := 0.5
const TURNED_OFF := 0.34
## Seconds a step takes, slow and at a run, and metres a foot is lifted by a full one.
const STEP_TIME := Vector2(0.46, 0.15)
const LIFT := 0.62
## Metres a foot is dragged along at once it lies farther off than that.
const DRAGGED := 1.45
## Metres past which it was put somewhere else: all feet are set down anew.
const LOST := 6.0
const WALK_SPEED := 2.6


class Foot:
	var at := Vector3.ZERO
	var yaw := 0.0
	var from := Vector3.ZERO
	var from_yaw := 0.0
	var to := Vector3.ZERO
	var to_yaw := 0.0
	## Share of its step, below 0 while it stands.
	var share := -1.0
	var time := 0.4
	var high := 0.0
	## Metres over the ground, and degrees its toes hang.
	var up := 0.0
	var curl := 0.0


var feet: Dictionary[String, Foot] = {}
## Metres the left foot of a pair is ahead of the right one: front, hind. How much higher it is, -1 to 1.
var ahead := Vector2.ZERO
var raised := Vector2.ZERO
## Metres all of them lie ahead of where they rest.
var spread := 0.0

var _placed := false


func _init() -> void:
	for foot in FEET:
		feet[foot] = Foot.new()


## Sets all of them down where they rest: homes are their places in the space of the body, body where it is in the world.
func set_down(body: Transform3D, homes: Dictionary[String, Vector3]) -> void:
	for foot in FEET:
		var one := feet[foot]
		one.at = _on_floor(body * homes[foot])
		one.yaw = body.basis.get_euler().y
		one.share = -1.0
		one.up = 0.0
		one.curl = 0.0
	_placed = true


## One frame. velocity in metres and spin in radians a second are the body's; short feet make small quick steps, as those in
## chains do.
func walk(delta: float, body: Transform3D, homes: Dictionary[String, Vector3], velocity: Vector3, spin: float, short: Array[String]) -> void:
	if not _placed or feet["ArmL"].at.distance_to(body * homes["ArmL"]) > LOST:
		set_down(body, homes)
	var speed := velocity.length()
	var pace := clampf(speed / WALK_SPEED, 0.0, 1.0)
	var yaw := body.basis.get_euler().y
	for foot in FEET:
		if feet[foot].share >= 0.0:
			_swing(foot, delta, body, homes[foot], velocity, spin, yaw, foot in short)
	var next := _most_urgent(body, homes, pace, yaw, short)
	if next != "":
		_lift(next, speed, body, homes[next], velocity)
	for foot in FEET:
		var one := feet[foot]
		if one.share < 0.0:
			var home := _on_floor(body * homes[foot])
			var off := one.at - home
			if off.length() > DRAGGED:
				one.at = home + off.normalized() * DRAGGED
	_read(body, homes)


func _most_urgent(body: Transform3D, homes: Dictionary[String, Vector3], pace: float, yaw: float, short: Array[String]) -> String:
	var best := ""
	var most := 1.0
	for foot in FEET:
		var one := feet[foot]
		if one.share >= 0.0:
			continue
		var slack := (SLACK + SLACK_WALK * pace) * (0.6 if foot in short else 1.0)
		var need := one.at.distance_to(_on_floor(body * homes[foot])) / slack + absf(angle_difference(one.yaw, yaw)) / TURNED_OFF * 0.8
		if need > most and _may_lift(foot, need):
			most = need
			best = foot
	return best


## One foot after the other; a second one goes up once the first is well on its way, unless it has to.
func _may_lift(foot: String, need: float) -> bool:
	if feet[OTHER[foot]].share >= 0.0 and need < 3.4:
		return false
	var swinging := 0
	for other in FEET:
		if feet[other].share >= 0.0:
			swinging += 1
			if feet[other].share < 0.55 and need < 1.9:
				return false
	return swinging < 2 or need > 2.6


func _lift(foot: String, speed: float, body: Transform3D, home: Vector3, velocity: Vector3) -> void:
	var one := feet[foot]
	one.share = 0.0
	one.from = one.at
	one.from_yaw = one.yaw
	one.time = lerpf(STEP_TIME.x, STEP_TIME.y, clampf((speed - 0.5) / 9.0, 0.0, 1.0))
	var way := one.at.distance_to(_on_floor(body * home) + velocity * (one.time + LEAD))
	one.high = LIFT * clampf(0.35 + way * 0.5, 0.35, 1.0)


func _swing(foot: String, delta: float, body: Transform3D, home: Vector3, velocity: Vector3, spin: float, yaw: float, short: bool) -> void:
	var one := feet[foot]
	one.share = minf(one.share + delta / one.time, 1.0)
	# Where the body will want it when it comes down: it is led there all the way.
	var left := one.time * (1.0 - one.share)
	var later := Transform3D(Basis(Vector3.UP, spin * (left + 0.12)) * body.basis, body.origin + velocity * left)
	one.to = _on_floor(later * home) + (velocity * LEAD * (0.55 if short else 1.0)).limit_length(MOST_LEAD)
	one.to_yaw = yaw + spin * (left + 0.12)
	# Drawn up and forward, held a moment, and let fall: no more way is made while it drops.
	var along := smoothstep(0.08, 0.82, one.share)
	one.at = one.from.lerp(one.to, along)
	one.yaw = lerp_angle(one.from_yaw, one.to_yaw, along)
	var height := one.high * (0.6 if short else 1.0)
	one.up = height * (smoothstep(0.0, 0.45, one.share) if one.share < 0.6 else 1.0 - pow((one.share - 0.6) / 0.4, 2.0))
	one.curl = lerpf(18.0, 52.0, smoothstep(0.0, 0.35, one.share)) if one.share < 0.5 else lerpf(52.0, -14.0, smoothstep(0.5, 0.95, one.share))
	if one.share >= 1.0:
		one.share = -1.0
		one.up = 0.0
		one.curl = 0.0
		landed.emit(foot, one.at, clampf(one.high / LIFT, 0.5, 1.0))


## Puts a foot somewhere by hand, for a run that knows its own steps.
func carry(foot: String, at: Vector3, yaw: float, up: float) -> void:
	var one := feet[foot]
	one.at = _on_floor(at)
	one.yaw = yaw
	one.up = up
	one.share = -1.0
	one.curl = 0.0
	_placed = true


func _read(body: Transform3D, homes: Dictionary[String, Vector3]) -> void:
	var back := body.affine_inverse()
	var off := {}
	spread = 0.0
	for foot in FEET:
		off[foot] = (back * feet[foot].at).z - homes[foot].z
		spread += off[foot] * 0.25
	ahead = Vector2(off["ArmL"] - off["ArmR"], off["LegL"] - off["LegR"])
	raised = Vector2(feet["ArmL"].up - feet["ArmR"].up, feet["LegL"].up - feet["LegR"].up) / LIFT


static func _on_floor(at: Vector3) -> Vector3:
	return at * Vector3(1.0, 0.0, 1.0)
