class_name TavernExit
extends Node
## How the party leaves the tavern (CoopTavern.depart), ten seconds told by one clock. The leader calls and nobody
## moves; he kicks the one at the bar out through the door; the one with the whetstone sees it and runs, dragging along
## the one at the wall; the one beside the door follows in no hurry; and the leader, on his way out last, is kicked out
## himself by the shopkeeper, who comes in as in the main menu's skip (MenuRoom._kick_out).
##
## Whoever is not in the room is left out. Without anybody at the bar the clock skips that kick.

signal finished

const WALK := &"move/Fox_Walk"
const RUN := &"move/Running_A"
const REST := &"general/Idle_A"
const HOP := &"menu/Sit_JumpDown"
const RAISE := &"ranged/Ranged_Magic_Raise"

## The moments of it.
const CALL := 0.05
const CALLED := 1.6
const FIRST_KICK := 2.45
const FIRST_FLIGHT := 1.1
const SKIP_KICK_TO := 2.6
const FLEE := 2.8
const GRAB := 3.25
const DRAG := 3.5
const FOLLOW := 5.45
const LAST_KICK := 7.55
## The leader hangs in the air that long before he flies.
const FREEZE := 0.1
const LAST_FLIGHT := 0.62
const CLIP_UNTIL := 8.02
const LEAP := 8.12
const LANDS := 8.72
const WHITE_FROM := 9.4
const WHITE_AT := 9.95
const END := 10.0

const DOOR := Vector3(0.0, 0.0, -15.6)
const OUTSIDE := -16.8
const KEEPER_SIZE := 1.9
const BALL_MIDDLE := 0.8

## Camera: moment, place, what it looks at. The first and the last are there for the curve.
const SHOTS: Array[Array] = [[-3.0, Vector3(-0.72, 1.75, 0.3), Vector3(-0.72, 1.72, -7.0)], [0.0, Vector3(-0.72, 1.75, 0.3), Vector3(-0.72, 1.72, -7.0)],
	[1.4, Vector3(-0.8, 1.72, 0.0), Vector3(-0.6, 1.7, -7.0)], [2.4, Vector3(-1.7, 1.6, -0.7), Vector3(0.4, 1.5, -7.2)],
	[3.4, Vector3(-0.1, 1.7, -0.2), Vector3(-2.1, 1.5, -7.6)], [4.7, Vector3(-0.2, 1.8, -1.9), Vector3(-1.2, 1.45, -11.0)],
	[5.9, Vector3(-1.6, 1.75, -4.6), Vector3(0.0, 1.4, -12.0)], [6.85, Vector3(-2.9, 1.6, -7.4), Vector3(0.2, 1.35, -12.2)],
	[7.6, Vector3(-3.3, 1.5, -8.5), Vector3(0.35, 1.4, -12.0)], [8.2, Vector3(-1.4, 1.5, -6.8), Vector3(0.0, 1.75, -12.0)],
	[8.75, Vector3(-0.2, 1.2, -6.5), Vector3(0.05, 1.7, -11.6)], [9.9, Vector3(0.0, 1.25, -7.2), Vector3(0.1, 1.65, -11.6)],
	[11.0, Vector3(0.0, 1.25, -7.3), Vector3(0.1, 1.65, -11.6)]]


## One stretch of somebody's way.
class Stretch extends RefCounted:
	var until: float
	var to: Vector3
	var clip: StringName
	var speed: float
	## Where he faces if he does not go anywhere, NAN for ahead.
	var facing: float

	func _init(p_until: float, p_to: Vector3, p_clip: StringName, p_speed := 1.0, p_facing := NAN) -> void:
		until = p_until
		to = p_to
		clip = p_clip
		speed = p_speed
		facing = p_facing


class Actor extends RefCounted:
	var body: TavernBody
	var way: Array[Stretch] = []
	## When he leaves his seat.
	var wakes := INF
	## The stretch he is on.
	var step := -1
	var yaw := 0.0
	var home := Transform3D.IDENTITY

	func _init(p_body: TavernBody) -> void:
		body = p_body
		home = Transform3D(body.node.global_basis.orthonormalized(), body.node.global_position)
		yaw = body.node.global_rotation.y

	func gone_at() -> float:
		return way[-1].until


var time := 0.0
var _tavern: CoopTavern
var _actors: Dictionary[int, Actor] = {}
var _door_at := 0.0
var _keeper: TavernBody
var _keeper_hips := Vector3.ZERO
var _kick_from := 0.0
var _kick_hips := Vector3.ZERO
## Things that were let go: where they were then.
var _dropped: Dictionary[Node3D, Transform3D] = {}
## What has happened once and does not again.
var _done: Dictionary[StringName, bool] = {}
var _trail := Vector3.UP
var _hand := Vector3.ZERO
var _star: Node3D = null


func _init(tavern: CoopTavern) -> void:
	_tavern = tavern


func _ready() -> void:
	for seat: int in _tavern.foxes:
		_actors[seat] = Actor.new(_tavern.foxes[seat])
	_plan()
	var room := _tavern.room
	var model := room.get_node("ShopKeeper") as Node3D
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	player.play(&"Idle")
	player.seek(0.0, true)
	model.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * KEEPER_SIZE), DOOR)
	_keeper = TavernBody.new(model, player, KEEPER_SIZE)
	_keeper_hips = _keeper.skeleton.get_bone_pose_position(0)
	_keeper.keep()
	_kick_from = LAST_KICK - room.kick_contact_time / room.kick_speed
	_door_at = _kick_from
	for opener: Array in [[CoopTavern.LEANER, 5.9], [CoopTavern.IDLER, 4.6], [CoopTavern.SHARPENER, 4.6], [CoopTavern.DRINKER, 3.05]]:
		if _actors.has(opener[0]):
			_door_at = opener[1]


func _plan() -> void:
	if _actors.has(CoopTavern.LEADER):
		var leader := _actors[CoopTavern.LEADER]
		leader.wakes = CALL
		leader.way.append(Stretch.new(CALLED, leader.home.origin, RAISE, 1.7, 0.0))
		var stands := leader.home.origin
		if _actors.has(CoopTavern.DRINKER):
			stands = Vector3(2.3, 0.0, -5.45)
			leader.way.append(Stretch.new(2.2, stands, RUN, 1.5))
			leader.way.append(Stretch.new(2.85, stands, REST, 1.0, 2.57))
			leader.way.append(Stretch.new(3.3, stands, REST, 1.0, -2.1))
		else:
			leader.way.append(Stretch.new(3.3, stands, REST, 1.0, 0.0))
		leader.way.append(Stretch.new(5.9, Vector3(0.1, 0.0, -9.9), WALK, 1.6))
		leader.way.append(Stretch.new(8.4, Vector3(0.1, 0.0, -13.6), WALK, 1.35))
	if _actors.has(CoopTavern.LEANER):
		var leaner := _actors[CoopTavern.LEANER]
		leaner.wakes = FOLLOW
		leaner.way.append(Stretch.new(6.5, Vector3(-0.65, 0.0, -14.75), WALK, 1.05))
		leaner.way.append(Stretch.new(7.5, Vector3(0.0, 0.0, OUTSIDE), WALK, 1.05))
	if _actors.has(CoopTavern.SHARPENER):
		var sharpener := _actors[CoopTavern.SHARPENER]
		sharpener.wakes = FLEE
		sharpener.way.append(Stretch.new(GRAB, Vector3(-4.0, 0.0, -8.55), HOP, 2.0))
		sharpener.way.append(Stretch.new(3.55, Vector3(-4.0, 0.0, -8.55), REST, 1.0, 2.4))
		sharpener.way.append(Stretch.new(5.0, Vector3(-0.2, 0.0, -13.5), RUN, 1.9))
		sharpener.way.append(Stretch.new(5.7, Vector3(0.1, 0.0, OUTSIDE), RUN, 1.9))
	if _actors.has(CoopTavern.IDLER):
		var idler := _actors[CoopTavern.IDLER]
		idler.wakes = DRAG if _actors.has(CoopTavern.SHARPENER) else 3.0
		# By himself he runs round the barrel.
		idler.way.append(Stretch.new(4.0, Vector3(-4.7, 0.0, -9.3), RUN, 1.4))
		idler.way.append(Stretch.new(5.3, Vector3(-0.2, 0.0, -13.5), RUN, 1.6))
		idler.way.append(Stretch.new(6.0, Vector3(0.1, 0.0, OUTSIDE), RUN, 1.6))


func _process(delta: float) -> void:
	# A frame that took long, as after a load, does not eat a part of it.
	delta = minf(delta, 0.1)
	time += delta
	if time > CALLED and time < SKIP_KICK_TO and not _actors.has(CoopTavern.DRINKER):
		time = SKIP_KICK_TO
	for seat: int in _actors:
		_act(seat, _actors[seat], delta)
	if time > _door_at and _once(&"door"):
		_tavern.room.open_door()
		_tavern.sound(&"Door")
	_shop()
	_twinkle()
	_shoot()
	_tavern.white.color.a = maxf(smoothstep(WHITE_FROM, WHITE_AT, time),
			0.75 * _bump(LAST_KICK - 0.01, LAST_KICK + 0.01, LAST_KICK + 0.03, LAST_KICK + 0.14))
	if time >= END:
		set_process(false)
		finished.emit()


func _once(what: StringName) -> bool:
	if _done.has(what):
		return false
	_done[what] = true
	return true


## 0, up to 1 between the first two moments, and back between the last two.
func _bump(from: float, full: float, until: float, gone: float) -> float:
	return smoothstep(from, full, time) * (1.0 - smoothstep(until, gone, time))


#region Camera
func _along_shots(which: int) -> Vector3:
	var k := 1
	while k < SHOTS.size() - 3 and time >= float(SHOTS[k + 1][0]):
		k += 1
	var a := SHOTS[k]
	var b := SHOTS[k + 1]
	var before := SHOTS[k - 1]
	var after := SHOTS[k + 2]
	return (a[which] as Vector3).cubic_interpolate_in_time(b[which], before[which], after[which],
			clampf((time - a[0]) / (b[0] - a[0]), 0.0, 1.0), b[0] - a[0], before[0] - a[0], after[0] - a[0])


func _shoot() -> void:
	var camera := _tavern.camera
	camera.look_at_from_position(_along_shots(1), _along_shots(2))
	if _actors.has(CoopTavern.DRINKER):
		_shake(FIRST_KICK, 0.35, 0.055)
	_shake(LAST_KICK, 0.6, 0.13)
	_shake(LANDS, 0.4, 0.05)


func _shake(from: float, seconds: float, strength: float) -> void:
	var share := (time - from) / seconds
	if share < 0.0 or share > 1.0:
		return
	_tavern.camera.global_position += _tavern.camera.global_basis * Vector3(sin(time * 97.0), cos(time * 83.0), 0.0) * strength * pow(1.0 - share, 2.0)
#endregion


#region The foxes
func _act(seat: int, actor: Actor, delta: float) -> void:
	if seat == CoopTavern.LEADER:
		_lead(actor, delta)
	elif seat == CoopTavern.DRINKER and time >= FIRST_KICK:
		_fly(actor)
	elif time < actor.wakes:
		actor.body.advance(delta)
		_wait(seat, actor.body)
	elif seat == CoopTavern.IDLER and _actors.has(CoopTavern.SHARPENER):
		_be_dragged(actor, _actors[CoopTavern.SHARPENER], delta)
	else:
		_go(actor, delta)
		actor.body.node.visible = time < actor.gone_at()
		if seat == CoopTavern.SHARPENER:
			_let_all_go(actor.body)


## Nobody takes the call seriously, until the first one flies past.
func _wait(seat: int, body: TavernBody) -> void:
	var looks_up := 0.0
	if seat == CoopTavern.SHARPENER:
		looks_up = _bump(0.6, 0.85, 1.1, 1.35) + 1.4 * smoothstep(2.6, 2.7, time)
	_tavern.pose(seat, looks_up)
	match seat:
		CoopTavern.SHARPENER:
			body.turn(&"head", Vector3.RIGHT, -16.0 * looks_up)
			body.turn(&"head", Vector3.UP, 22.0 * looks_up)
		CoopTavern.DRINKER:
			_drink(body)
		CoopTavern.IDLER:
			body.turn(&"head", Vector3.UP, 30.0 * smoothstep(2.6, 2.8, time))
		CoopTavern.LEANER:
			# Watches them all go by, one after the other.
			body.turn(&"head", Vector3.RIGHT, -14.0 * smoothstep(2.6, 2.9, time))
			body.turn(&"head", Vector3.UP, 38.0 * _bump(2.9, 3.2, 3.6, 3.9) - 30.0 * _bump(3.7, 4.0, 4.4, 4.6) + 40.0 * _bump(4.5, 4.9, 5.0, 5.1))


func _drink(body: TavernBody) -> void:
	body.turn(&"head", Vector3.UP, -48.0 * _bump(0.4, 0.65, 0.8, 1.0))
	var share := smoothstep(1.0, 1.5, time)
	if share <= 0.0:
		return
	body.turn(&"spine", Vector3.RIGHT, -12.0 * share)
	body.turn(&"head", Vector3.RIGHT, -16.0 * share)
	var hand := Vector3(-0.2, 0.88, 0.58).lerp(Vector3(-0.09, 0.93, 0.5), share)
	body.right_hand(hand, Vector3(-1.0, -0.6, 0.0))
	var mug := _tavern.mug
	if not _dropped.has(mug):
		_dropped[mug] = mug.global_transform
	var tipped := Basis(Vector3.RIGHT, -share)
	var held := body.node.global_transform * Transform3D(tipped.scaled(Vector3.ONE * _tavern.mug_size), hand + Vector3(0.0, 0.07, 0.07))
	mug.global_transform = _dropped[mug].interpolate_with(held, smoothstep(0.0, 0.2, share))


## Along his way.
func _go(actor: Actor, delta: float) -> void:
	var body := actor.body
	var k := 0
	while k < actor.way.size() - 1 and time >= actor.way[k].until:
		k += 1
	var stretch := actor.way[k]
	var from := actor.way[k - 1].to if k > 0 else actor.home.origin
	var began := actor.way[k - 1].until if k > 0 else actor.wakes
	var share := clampf((time - began) / (stretch.until - began), 0.0, 1.0)
	if actor.step < 0:
		body.keep()
	if actor.step != k:
		actor.step = k
		body.play(stretch.clip, 0.15 if k > 0 else 0.0, stretch.speed, 0.35 if stretch.clip == HOP else 0.0)
	var at := from.lerp(stretch.to, share)
	if stretch.clip == HOP:
		at.y = lerpf(from.y, 0.0, share * share) + sin(share * PI) * 0.45
	var facing := stretch.facing if not is_nan(stretch.facing) else atan2(stretch.to.x - from.x, stretch.to.z - from.z)
	actor.yaw = lerp_angle(actor.yaw, facing, 1.0 - exp(-(5.0 if stretch.clip == WALK else 14.0) * delta))
	body.advance(delta)
	var weight := smoothstep(0.0, 0.3, time - actor.wakes)
	body.settle(weight)
	body.place(at, Basis(actor.home.basis.get_rotation_quaternion().slerp(Quaternion(Vector3.UP, actor.yaw), weight)))


## The sword and the stone fall, and he has the other by the hand.
func _let_all_go(body: TavernBody) -> void:
	_lay_down(_tavern.swords[CoopTavern.SHARPENER], FLEE, 0.55, 0.35, Vector3(-2.75, 0.04, -6.7), Vector3.RIGHT)
	_toss(_tavern.stone, FLEE, Vector3(0.8, 2.0, 0.8))
	var behind := Vector3(0.3, 0.72, -0.35)
	if not _actors.has(CoopTavern.IDLER):
		return
	var holds := smoothstep(GRAB, DRAG, time)
	if holds > 0.0:
		body.left_hand(body.left_palm().lerp(behind, holds), Vector3(1.0, 0.0, -0.3))
	if body.node.visible:
		_hand = body.node.global_transform * behind


## Off his feet, like a flag behind the one who runs.
func _be_dragged(actor: Actor, puller: Actor, delta: float) -> void:
	var body := actor.body
	if _once(&"drag"):
		body.keep()
	body.hold()
	body.node.visible = time < puller.gone_at() + 0.25
	var ahead := puller.body.node.global_basis.z.normalized()
	if not puller.body.node.visible:
		_hand += Vector3(0.05, 0.0, -1.0) * 4.8 * delta
	var goal := (ahead * 0.95 + Vector3.UP * (0.22 + 0.12 * sin(time * 13.0))).normalized()
	_trail = _trail.slerp(goal, 1.0 - exp(-7.0 * delta)).normalized()
	var face := Vector3.UP + Vector3(sin(time * 9.0) * 0.5, 0.0, 0.0) - ahead * 0.2
	if absf(_trail.dot(Vector3.UP)) > 0.9:
		face = Vector3(0.5, 0.2, 0.8)
	var turned := CoopTavern.lying(_trail, face)
	var pulled := Transform3D(turned, _hand - _trail * 1.12 * body.size)
	var now := actor.home.interpolate_with(pulled, smoothstep(0.0, 0.3, time - DRAG))
	body.place(now.origin, now.basis)
	var flail := sin(time * 24.0)
	body.aim(&"upper_arm.R", Vector3(-0.15, 1.0, 0.1))
	body.aim(&"forearm.R", Vector3(0.1, 1.0, 0.0))
	body.aim(&"upper_arm.L", Vector3(1.0, 0.3 + 0.5 * flail, 0.3))
	body.aim(&"forearm.L", Vector3(0.8, 0.5 - 0.6 * flail, 0.3))
	body.right_leg(Vector3(-0.25, -1.0, 0.55 * flail), Vector3(-0.1, -1.0, 0.4 * flail - 0.3))
	body.left_leg(Vector3(0.25, -1.0, -0.55 * flail), Vector3(0.1, -1.0, -0.4 * flail - 0.3))
	body.turn(&"head", Vector3.RIGHT, -16.0)


## Head over heels through the door, all limbs out.
func _fly(actor: Actor) -> void:
	var body := actor.body
	var share := (time - FIRST_KICK) / FIRST_FLIGHT
	if _once(&"first_kick"):
		body.keep()
		_tavern.spark(body.node.to_global(Vector3(0.0, 0.45, -0.1)))
		_tavern.sound(&"Kick")
	_toss(_tavern.mug, FIRST_KICK, Vector3(-1.3, 3.2, 0.7))
	body.node.visible = share < 1.0
	if not body.node.visible:
		return
	body.hold()
	var gate := DOOR + Vector3(0.15, 0.75, 0.0)
	var past := Vector3(0.09, 0.5, -19.5)
	var at := actor.home.origin.lerp(gate, share / 0.8) if share < 0.8 else gate.lerp(past, (share - 0.8) / 0.2)
	at.y += sin(minf(share / 0.8, 1.0) * PI) * 1.15
	var flail := sin(time * 26.0 + 1.0)
	body.aim(&"upper_arm.R", Vector3(-1.0, 0.6 + 0.4 * flail, 0.3))
	body.aim(&"forearm.R", Vector3(-1.0, 0.8 - 0.4 * flail, 0.2))
	body.aim(&"upper_arm.L", Vector3(1.0, 0.6 - 0.4 * flail, 0.3))
	body.aim(&"forearm.L", Vector3(1.0, 0.8 + 0.4 * flail, 0.2))
	body.right_leg(Vector3(-0.6, -0.8, 0.5 * flail), Vector3(-0.4, -0.8, 0.6 * flail - 0.3))
	body.left_leg(Vector3(0.6, -0.8, -0.5 * flail), Vector3(0.4, -0.8, -0.6 * flail - 0.3))
	body.turn(&"head", Vector3.RIGHT, -14.0)
	var turned := actor.home.basis.slerp(Basis.IDENTITY, smoothstep(0.0, 0.12, share) * 0.6)
	_tumble(body, Basis(Vector3.RIGHT, -TAU * 1.25 * share) * Basis(Vector3.UP, 1.6 * share) * turned, at + Vector3.UP * 0.62 * body.size)


## Turned about his middle, which is there.
func _tumble(body: TavernBody, turned: Basis, middle: Vector3) -> void:
	body.place(middle - turned.orthonormalized() * Vector3(0.0, 0.62, 0.1) * body.size, turned)
#endregion


#region The leader
func _lead(actor: Actor, delta: float) -> void:
	var body := actor.body
	if time >= LAST_KICK:
		_be_kicked(actor)
		return
	if time < CALL:
		body.advance(delta)
		_tavern.pose(CoopTavern.LEADER, 0.0)
		return
	_go(actor, delta)
	if _actors.has(CoopTavern.DRINKER):
		_kick(actor)
	# Nobody moves: he looks left and right.
	body.turn(&"head", Vector3.UP, -34.0 * _bump(0.85, 1.05, 1.15, 1.3) + 36.0 * _bump(1.2, 1.4, 1.5, 1.7))
	# The sword comes out of the floor and into his hand.
	var share := smoothstep(0.0, 0.45, time - CALL)
	var worn := body.node.find_child("FoxSword", true, false) as MeshInstance3D
	var planted := _tavern.swords[CoopTavern.LEADER]
	worn.visible = share >= 1.0
	planted.visible = share < 1.0
	if planted.visible:
		if not _dropped.has(planted):
			_dropped[planted] = planted.global_transform
		planted.global_transform = _dropped[planted].interpolate_with(worn.global_transform, share)


## His own kick. Who sits at the bar sits high: he jumps for it.
func _kick(actor: Actor) -> void:
	if time < FIRST_KICK - 0.3 or time > FIRST_KICK + 0.42:
		return
	var body := actor.body
	var wind := _bump(FIRST_KICK - 0.28, FIRST_KICK - 0.12, FIRST_KICK - 0.08, FIRST_KICK - 0.01)
	var hit := _bump(FIRST_KICK - 0.09, FIRST_KICK, FIRST_KICK + 0.16, FIRST_KICK + 0.36)
	body.right_leg(body.way(&"thigh.R", &"shin.R").lerp(Vector3(-0.1, -0.7, -0.8), wind).lerp(Vector3(0.05, 0.25, 1.0), hit),
			body.way(&"shin.R", &"foot.R").lerp(Vector3(0.0, -0.1, -1.0), wind).lerp(Vector3(0.05, 0.25, 1.0), hit))
	body.turn(&"spine", Vector3.RIGHT, 14.0 * wind - 26.0 * hit)
	body.turn(&"head", Vector3.RIGHT, 14.0 * hit)
	body.aim(&"upper_arm.L", body.way(&"upper_arm.L", &"forearm.L").lerp(Vector3(1.0, 0.25, -0.3), maxf(wind, hit)))
	body.node.global_position += Vector3(sin(actor.yaw), 0.0, cos(actor.yaw)) * (0.4 * hit - 0.15 * wind) \
			+ Vector3.UP * 0.62 * _bump(FIRST_KICK - 0.2, FIRST_KICK - 0.02, FIRST_KICK + 0.05, FIRST_KICK + 0.3)


## Off like a ball: curled up, head over heels, with a bend in the flight.
func _be_kicked(actor: Actor) -> void:
	var body := actor.body
	var sword := _tavern.swords[CoopTavern.LEADER]
	if _once(&"last_kick"):
		body.keep()
		actor.home = Transform3D(body.node.global_basis.orthonormalized(), body.node.global_position)
		var worn := body.node.find_child("FoxSword", true, false) as MeshInstance3D
		sword.global_transform = worn.global_transform
		_dropped.erase(sword)
		worn.hide()
		sword.show()
		for i in 3:
			_tavern.spark(body.node.to_global(Vector3(0.0, 0.45, -0.15)))
		_tavern.sound(&"Kick")
		_tavern.sound(&"Whoosh")
	_lay_down(sword, LAST_KICK, 0.45, 0.5, actor.home.origin + Vector3(-0.5, 0.05, 0.2), Vector3(-0.85, 0.0, 0.5))
	var share := maxf(time - LAST_KICK - FREEZE, 0.0) / LAST_FLIGHT
	body.node.visible = share < 1.0
	if not body.node.visible:
		return
	body.hold()
	body.aim(&"upper_arm.R", Vector3(-0.5, -0.5, 1.0))
	body.aim(&"forearm.R", Vector3(0.5, -0.6, 0.8))
	body.aim(&"upper_arm.L", Vector3(0.5, -0.5, 1.0))
	body.aim(&"forearm.L", Vector3(-0.5, -0.6, 0.8))
	body.right_leg(Vector3(-0.15, 0.35, 1.0), Vector3(0.0, -1.0, 0.1))
	body.left_leg(Vector3(0.15, 0.35, 1.0), Vector3(0.0, -1.0, 0.1))
	body.turn(&"head", Vector3.RIGHT, 22.0)
	var bend := sin(share * PI)
	var middle := (actor.home.origin + Vector3.UP * BALL_MIDDLE).lerp(Vector3(0.0, 1.7, -19.0), share) + Vector3(0.45, 0.55, 0.0) * bend
	_tumble(body, Basis(Vector3.RIGHT, -share * 15.0) * actor.home.basis, middle)


## Where the one who got too far is seen last.
func _twinkle() -> void:
	var share := (time - 8.1) / 0.55
	if share < 0.0 or not _actors.has(CoopTavern.LEADER):
		return
	if _star == null:
		_star = _tavern.get_node("%Star") as Node3D
	_star.visible = share < 1.0
	_star.scale = Vector3.ONE * maxf(sin(clampf(share, 0.0, 1.0) * PI), 0.01)
	_star.rotation.z = share * 1.6
#endregion


#region The shopkeeper
## There from one frame to the next, behind him, and in at an angle like for a penalty: the kick of the main menu at its
## own pace. Then the jump after it.
func _shop() -> void:
	_keeper.node.visible = time >= _kick_from and _actors.has(CoopTavern.LEADER)
	if not _keeper.node.visible:
		return
	var room := _tavern.room
	var angle := deg_to_rad(room.kick_angle)
	var run := Vector3(-sin(angle), 0.0, -cos(angle))
	var facing := atan2(run.x, run.z)
	if _once(&"keeper"):
		var target := Vector3(0.1, 0.0, lerpf(-9.9, -13.6, (LAST_KICK - 5.9) / 2.5))
		_keeper.place(target - run * room.kick_reach * KEEPER_SIZE, Basis(Vector3.UP, facing))
		_dropped[_keeper.node] = _keeper.node.global_transform
		_keeper.play(room.kick_clip)
	if time < CLIP_UNTIL:
		_keeper.player.seek((time - _kick_from) * room.kick_speed, true)
		_kick_hips = _keeper.skeleton.get_bone_pose_position(0)
		return
	if _once(&"leap"):
		_keeper.keep()
	# The clip carried her forward from where she stood.
	var at := _dropped[_keeper.node].origin + Basis(Vector3.UP, facing) * Vector3(_kick_hips.x, 0.0, _kick_hips.z) * KEEPER_SIZE
	var up := clampf((time - LEAP) / (LANDS - LEAP), 0.0, 1.0)
	at.y += 4.0 * up * (1.0 - up) * 0.7
	_keeper.place(at, Basis(Vector3.UP, lerpf(facing, 0.0, smoothstep(0.08, 0.85, up))))
	_leap_pose()
	_keeper.settle(smoothstep(CLIP_UNTIL, CLIP_UNTIL + 0.14, time))
	if time >= LANDS and _once(&"lands"):
		_tavern.shout(at + Vector3(-1.75, 2.35, 0.3))
		for side: float in [-0.9, 0.9]:
			_tavern.spark(at + Vector3(side, 0.1, 0.0))


## Arms up in the air, down with the feet wide and the hands behind her.
func _leap_pose() -> void:
	var body := _keeper
	body.hold()
	var dip := _bump(7.95, 8.08, 8.1, 8.18)
	var air := _bump(LEAP, 8.25, LANDS - 0.16, LANDS - 0.02)
	var land := smoothstep(LANDS - 0.1, LANDS, time)
	var sink := _bump(LANDS - 0.02, LANDS + 0.05, LANDS + 0.1, LANDS + 0.35)
	body.skeleton.set_bone_pose_position(0, _keeper_hips - Vector3.UP * (0.075 * land + 0.09 * dip + 0.05 * sink))
	var tucked := maxf(air, dip)
	body.right_leg(Vector3(-0.05, -1.0, 0.0).lerp(Vector3(-0.46, -1.0, 0.05), land).lerp(Vector3(-0.2, -0.9, 0.5), tucked),
			Vector3(0.0, -1.0, 0.0).lerp(Vector3(-0.42, -1.0, -0.05), land).lerp(Vector3(-0.1, -0.7, -0.75), tucked))
	body.left_leg(Vector3(0.05, -1.0, 0.0).lerp(Vector3(0.46, -1.0, 0.05), land).lerp(Vector3(0.2, -0.9, 0.4), tucked),
			Vector3(0.0, -1.0, 0.0).lerp(Vector3(0.42, -1.0, -0.05), land).lerp(Vector3(0.1, -0.7, -0.75), tucked))
	body.turn(&"spine", Vector3.RIGHT, 14.0 * dip - 10.0 * land)
	body.turn(&"head", Vector3.RIGHT, -8.0 * land)
	var right := body.spot(&"upper_arm.R")
	var left := body.spot(&"upper_arm.L")
	body.right_hand(Vector3(-0.24, 0.8, 0.12).lerp(right + Vector3(-0.12, 0.38, 0.1), air).lerp(right + Vector3(-0.24, -0.33, -0.12), land), Vector3(-1.0, -0.3, -0.6))
	body.left_hand(Vector3(0.24, 0.8, 0.12).lerp(left + Vector3(0.12, 0.38, 0.1), air).lerp(left + Vector3(0.24, -0.33, -0.12), land), Vector3(1.0, -0.3, -0.6))
#endregion


#region Things that were let go
## Thrown up a little and down to the floor.
func _toss(what: Node3D, from: float, speed: Vector3) -> void:
	if time < from:
		return
	if _once(StringName("toss_%d" % what.get_instance_id())):
		what.reparent(_tavern)
		_dropped[what] = what.global_transform
	var since := time - from
	var at := _dropped[what].origin + speed * since + Vector3.DOWN * 4.9 * since * since
	if at.y > 0.08:
		what.global_position = at
		what.rotate_x(0.25)


## A sword falls flat, its tip that way.
func _lay_down(sword: MeshInstance3D, from: float, seconds: float, lift: float, at: Vector3, along: Vector3) -> void:
	if _once(StringName("lay_%d" % sword.get_instance_id())):
		sword.reparent(_tavern)
		_dropped[sword] = sword.global_transform
	var share := clampf((time - from) / seconds, 0.0, 1.0)
	var held := _dropped[sword]
	var flat := Transform3D(CoopTavern.lying(along, Vector3.UP).scaled(held.basis.get_scale()), at)
	sword.global_transform = held.interpolate_with(flat, share * share)
	sword.global_position.y += sin(share * PI) * lift
#endregion
