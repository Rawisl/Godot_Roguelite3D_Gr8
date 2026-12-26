class_name TownPatrol
extends RefCounted
## Two soldiers walking a round of the town, the second in the first one's steps. They halt while
## the commander is near and chat without stopping.

const SPEED := 1.05
## How far behind the second walks, measured along the way the first went.
const GAP := 1.25

var leader: Townsperson
var follower: Townsperson

var _paths: TownPaths
var _rounds: Array[Vector2] = []
var _next := 0
var _route := PackedVector2Array()
## Where the leader has been, newest last.
var _trail: Array[Vector2] = []


func _init(paths: TownPaths, rounds: Array[Vector2], first: Townsperson, second: Townsperson) -> void:
	_paths = paths
	_rounds = rounds
	leader = first
	follower = second
	leader.position = Vector3(rounds[0].x, 0, rounds[0].y)
	_next = 1
	_route = paths.path(rounds[0], rounds[1])
	# The second starts a few steps back toward where the round comes from.
	var back := paths.path(rounds[0], rounds[rounds.size() - 1])
	var behind := rounds[0].move_toward(back[0] if not back.is_empty() else rounds[0], GAP)
	follower.position = Vector3(behind.x, 0, behind.y)
	_trail = [behind, rounds[0]]
	for soldier in [leader, follower]:
		soldier.speed = SPEED
		soldier.stride = 1.7 * soldier.scale.x


## Where this soldier is bound, so nobody else picks the same spot.
func goal() -> Vector2:
	return _rounds[_next]


func step(delta: float) -> void:
	if leader.noticing or follower.noticing or leader.posed or follower.posed:
		for soldier in [leader, follower]:
			if not soldier.noticing and not soldier.posed:
				soldier.play(&"Idle_A")
		return
	if _route.is_empty():
		_next = (_next + 1) % _rounds.size()
		_route = _paths.path(leader.ground_position(), _rounds[_next])
		if _route.is_empty():
			return
	var here := leader.ground_position()
	var left := SPEED * delta
	while left > 0.0 and not _route.is_empty():
		var gap := here.distance_to(_route[0])
		if gap <= left:
			here = _route[0]
			_route.remove_at(0)
			left -= gap
		else:
			here = here.move_toward(_route[0], left)
			left = 0.0
		_trail.append(here)
	leader.play(leader.walk_clip)
	leader.move_to(here, delta)
	_follow(delta)


## Puts the second GAP metres back along the trail, and forgets the trail behind it.
func _follow(delta: float) -> void:
	var length := 0.0
	var at := _trail[_trail.size() - 1]
	for i in range(_trail.size() - 2, -1, -1):
		var segment := at.distance_to(_trail[i])
		if length + segment >= GAP:
			at = at.move_toward(_trail[i], GAP - length)
			_trail = _trail.slice(i)
			break
		length += segment
		at = _trail[i]
	follower.play(follower.walk_clip)
	follower.move_to(at, delta)
