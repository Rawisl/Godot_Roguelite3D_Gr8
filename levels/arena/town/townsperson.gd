class_name Townsperson
extends Node3D
## One inhabitant of the town. A wanderer stays a while at a spot doing something, then walks to
## another; a guard keeps its post; sparring soldiers and patrols are moved by TownDrill and
## TownPatrol. Only the one the commander has picked stops and turns to it; the rest step round.

## How near the commander has to be for someone to be picked.
const NOTICE := 2.2
const TURN := 8.0
## Walkers go round a commander this near; a patrol, which keeps its line, waits instead.
const ROOM := 0.9
## How far from each other people try to stand, so the town is not all in one corner of itself.
const APART := 6.0
## Seconds someone stays at a spot before moving on.
const STAY := Vector2(10.0, 24.0)
const SEATED: Array[StringName] = [&"Sit_Floor_Idle"]

## Set by Townsfolk before the node enters the tree.
var id: StringName
## The dialogue file this person talks from, and the shared one used when that has nothing new.
var book: StringName
var spare_book: StringName
## A soldier's temper or a worker's trade: picks its own talks within a shared file.
var trait_name: StringName
## &"soldier", &"folk" or &"child".
var group: StringName = &"folk"
## A regular with a name of its own: greets only the very first time.
var named := false
## What this person calls itself in shared lines.
var voice := "tui"
var display_name := ""
var child := false
var talkable := true
## &"wander", &"post", &"drill" or &"patrol".
var role: StringName = &"wander"
var look: Dictionary = {}
var model: Node3D
var walk_clip := &"Walking_A"
var speed := 1.3
## Ground speed the walk clip was made for, at the model's scale.
var stride := 1.3
## Each entry: {at: Vector2, face: Vector2, clip: StringName}.
var spots: Array[Dictionary] = []
var anim: AnimationPlayer

## Set while something else moves the person, such as a pat on the head.
var posed := false
## Where somebody this person is talking with stands; INF for nobody.
var attend := Vector2.INF
## Set by Townsfolk on the one person the commander has picked.
var attracted := false
## This person has stopped for the commander.
var noticing := false

var _paths: TownPaths
var _route := PackedVector2Array()
var _spot := -1
var _wait := 0.0
## Away from its spot, over at somebody else's for a chat.
var _away := false
var _rng := RandomNumberGenerator.new()


## Stands the person at one of its spots that nobody else holds.
func settle(paths: TownPaths, taken: Array[Vector2]) -> void:
	_paths = paths
	_rng.randomize()
	_spot = _pick_spot(taken)
	var spot := spots[_spot]
	position = _ground(spot.at)
	rotation.y = _yaw(spot.face - spot.at)
	_wait = _rng.randf_range(4.0, 16.0)
	play(spot.clip)


## The spot this person holds or is walking to.
func claim() -> Vector2:
	return spots[_spot].at


func ground_position() -> Vector2:
	return Vector2(position.x, position.z)


## Standing around with nothing keeping it: free to start a chat with someone.
func is_still() -> bool:
	return not posed and not noticing and _route.is_empty()


## Walks over to the ground point, to stay there until go_home.
func visit(at: Vector2) -> void:
	_route = _paths.path(ground_position(), at)
	_away = true


## Back to its own spot after a visit.
func go_home() -> void:
	if not _away:
		return
	_away = false
	_route = _paths.path(ground_position(), spots[_spot].at)
	_wait = _rng.randf_range(STAY.x, STAY.y)


## Moves on by `delta`. `commander` is its ground position, INF when it is not in town.
func step(delta: float, commander: Vector2, others: Array[Townsperson]) -> void:
	if posed:
		return
	var here := ground_position()
	# Somebody in the middle of a chat carries on with it.
	var picked := attracted and attend == Vector2.INF
	noticing = picked or (role == &"patrol" and here.distance_to(commander) <= ROOM)
	if picked:
		# Someone sitting stays down; everyone else stops and turns round.
		if not _route.is_empty() or not spots[_spot].clip in SEATED:
			play(&"Idle_A")
			turn(commander - here, delta)
		return
	# A drill or a patrol moves its own soldiers.
	if noticing or role == &"drill" or role == &"patrol":
		return
	if _route.is_empty():
		_stay(delta, others)
	else:
		_walk(delta, commander, others)


func turn(toward: Vector2, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, _yaw(toward), 1.0 - exp(-TURN * delta))


## A looping clip, left running if it already is.
func play(clip: StringName) -> void:
	if anim == null or anim.current_animation == clip:
		return
	anim.play(clip, 0.25)
	anim.speed_scale = speed / stride if clip == walk_clip else 1.0


## A clip played through once, from the start.
func play_once(clip: StringName) -> void:
	if anim == null:
		return
	anim.stop(true)
	anim.play(clip, 0.15)
	anim.speed_scale = 1.0


## Stands at the ground point and, if it moved, turns the way it went.
func move_to(at: Vector2, delta: float) -> void:
	var moved := at - ground_position()
	position = _ground(at)
	if moved.length_squared() > 0.000001:
		turn(moved, delta)


func _stay(delta: float, others: Array[Townsperson]) -> void:
	var spot := spots[_spot]
	if attend != Vector2.INF or _away:
		var seated: bool = not _away and spot.clip in SEATED
		play(spot.clip if seated else &"Idle_A")
		if attend != Vector2.INF and not seated:
			turn(attend - ground_position(), delta)
		return
	play(spot.clip)
	turn(spot.face - spot.at, delta)
	_wait -= delta
	if _wait > 0.0 or spots.size() < 2:
		return
	var taken: Array[Vector2] = []
	for other in others:
		if other != self:
			taken.append(other.claim())
	_spot = _pick_spot(taken)
	_route = _paths.path(ground_position(), spots[_spot].at)
	_wait = _rng.randf_range(STAY.x, STAY.y)


func _walk(delta: float, commander: Vector2, others: Array[Townsperson]) -> void:
	play(walk_clip)
	var here := ground_position()
	var left := speed * delta
	while left > 0.0 and not _route.is_empty():
		var gap := here.distance_to(_route[0])
		if gap <= left:
			here = _route[0]
			_route.remove_at(0)
			left -= gap
		else:
			here = here.move_toward(_route[0], left)
			left = 0.0
	# Walkers slide past each other and the commander instead of through.
	for other in others:
		if other != self:
			here = _step_round(here, other.ground_position(), 0.8, delta)
	here = _step_round(here, commander, ROOM, delta)
	move_to(here, delta)


func _step_round(here: Vector2, body: Vector2, room: float, delta: float) -> Vector2:
	var apart := here - body
	var distance := apart.length()
	if distance <= 0.01 or distance >= room:
		return here
	var aside := here + apart / distance * (room - distance) * minf(delta * 6.0, 1.0)
	# Only if the way on from there is still clear, or it would cut a corner.
	if _paths.is_open(aside) and (_route.is_empty() or _paths.clear_line(aside, _route[0])):
		return aside
	return here


func _pick_spot(taken: Array[Vector2]) -> int:
	var open: Array[int] = []
	var roomy: Array[int] = []
	for i in spots.size():
		if i == _spot:
			continue
		var at: Vector2 = spots[i].at
		var room := INF
		for other in taken:
			room = minf(room, other.distance_to(at))
		if room > 1.0:
			open.append(i)
		if room >= APART:
			roomy.append(i)
	var from := open if roomy.is_empty() else roomy
	if from.is_empty():
		return maxi(_spot, 0)
	return from[_rng.randi_range(0, from.size() - 1)]


static func _yaw(toward: Vector2) -> float:
	return atan2(toward.x, toward.y)


static func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, 0.0, at.y)
