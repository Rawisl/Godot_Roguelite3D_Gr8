class_name BroodQueenModel
extends DemonBossModel
## The Brood Queen on her skeleton (BroodRig). Layer over layer: she breathes, watches the commander and walks on four
## feet that stay where they stand; over that she plays the motion of a pose (BroodMotions), told by act(), strike() and
## let_go(); her wings may hold a whelp's cover meanwhile, whatever the rest of her does; and with every whelp she has to
## avenge she burns higher, breathes faster and carries her head lower. Every part is on a spring, and each part of the
## neck and the tail comes a little after the one before.

## A foot was put down there, in the world.
signal stepped(at: Vector3)
## Her wings came down once in the air.
signal wing_beat(at: Vector3)

const LIGHT_LOOK := preload("res://art/vfx/demon/looks/brood.tres")
const GUARD_LOOK := preload("res://art/vfx/demon/looks/ward.tres")
const FEED_LOOK := preload("res://entities/enemy/demon/boss/brood_queen/feeding_look.tres")
const TURNED: Array[String] = ["Lean", "Chest", "Hips", "Neck1", "Neck2", "Neck3", "Head", "Jaw", "Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6"]
const PLACED: Array[String] = ["Step", "HandL", "HandR", "PawL", "PawR", "Nest"]
## Seconds a part comes after the start of a motion: the hips and the shoulders first, the head and the end of the tail last.
const LAGS: Dictionary[String, float] = {
	"Chest": 0.015, "Neck1": 0.01, "Neck2": 0.035, "Neck3": 0.055, "Head": 0.07,
	"Tail1": 0.02, "Tail2": 0.05, "Tail3": 0.08, "Tail4": 0.11, "Tail5": 0.14, "Tail6": 0.17,
}
## How fast a spring answers (rounds of it in 2 PI seconds) and how soon it is still (1 at once): winding up, striking, at rest.
const PACE: Array[Vector2] = [Vector2(16.0, 0.95), Vector2(40.0, 0.64), Vector2(8.0, 0.62)]
const TAIL_PACE: Array[Vector2] = [Vector2(12.0, 0.85), Vector2(26.0, 0.5), Vector2(6.0, 0.34)]
const JAW_PACE: Array[Vector2] = [Vector2(16.0, 0.9), Vector2(64.0, 0.78), Vector2(12.0, 0.8)]
const WING_PACE: Array[Vector2] = [Vector2(12.0, 0.85), Vector2(30.0, 0.62), Vector2(8.0, 0.55)]
const NEST_PACE := Vector2(15.0, 0.6)
## The longest step a spring is reckoned in, in seconds.
const SPRING_STEP := 0.008
## Feet in the order they are put down, the share of a round each starts at, and the share of a round it stands for.
const FEET: Dictionary[String, float] = {"LegL": 0.0, "ArmL": 0.24, "LegR": 0.5, "ArmR": 0.74}
const STANDS := 0.63
## Metres a foot reaches ahead of and behind where it rests, at a slow and at a full walk.
const REACH := Vector2(0.35, 0.98)
## Where in the round the weight is on the left front leg, and on the left hind leg.
const ON_FRONT := 0.07
const ON_HIND := 0.31
## How fast she turns, against how fast she is told to: walking, in a move, in the air.
const TURN_PACE := Vector3(3.4, 16.0, 7.0)
const MOST_TURN_LAG := 1.1
## Seconds between two things she does out of restlessness, and how long each takes.
const FIDGET_PAUSE := Vector2(3.0, 6.0)
const FIDGET_TIME := 2.2
## Where the feet hang in the air, in metres from where they stand under the body, and how far they are turned.
const TUCKED_HAND := Vector3(-0.35, 1.0, -0.55)
const TUCKED_FOOT := Vector3(-0.4, 0.75, -0.75)
const TUCKED_PAW := Vector3(70.0, 0.0, 0.0)
## Metres she stands lower than with her legs as they were built.
const CROUCH := 0.06
## Metres every part of her tail stays over the ground, and the share of her lean back the tail makes up for.
const TAIL_CLEAR := 0.62
const TAIL_LEVEL := 0.32
## Degrees her head turns after the commander at most.
const MOST_LOOK := Vector2(22.0, 58.0)
## Her wings while they cover a whelp: gathered, raised, brought forward.
const COVER_WINGS := Vector3(0.25, 10.0, 78.0)
const COVER_EASE := 0.45
## Degrees the fangs of the nest lean out by when it is open.
const NEST_OPEN := 30.0
const NEST_ROCK := 9.0
## Seconds a thrown egg takes to grow again in the nest.
const REGROW := 2.5
## Degrees a second she turns back by when a spin is cut short.
const UNWIND := 420.0
## Whelps she has to have lost for the last picture of her wrath.
const LAST_ANGER := 4
## Marks for what hangs on her: the bone it goes with, metres from its joint.
const MARKS: Dictionary[String, Array] = {
	"Body": ["Body", Vector3.ZERO], "Head": ["Head", Vector3.ZERO], "Jaw": ["Jaw", Vector3.ZERO], "Mouth": ["Head", Vector3(0.0, -0.42, 1.35)], "Throat": ["Head", Vector3(0.0, -0.18, 0.55)],
	"ArmL": ["HandL", Vector3(0.0, -0.05, 0.55)], "ArmR": ["HandR", Vector3(0.0, -0.05, 0.55)], "LegL": ["FootL", Vector3.ZERO], "LegR": ["FootR", Vector3.ZERO],
	"Tail": ["Tail6", Vector3(0.0, 0.0, -0.4)], "WingL": ["WingHandL", Vector3.ZERO], "WingR": ["WingHandR", Vector3.ZERO], "NestMark": ["Body", Vector3(0.0, 1.0, -0.32)],
	"Belly": ["Body", Vector3(0.0, -0.9, 0.0)],
}
const LIGHTS: Array[String] = ["Veins", "Spines", "Claws", "Maw", "Rim"]
## Seconds the lights of a part take to come up and to go out.
const LIGHT_IN := 0.12
const LIGHT_OUT := 0.35

@export_group("At rest")
@export var breath_speed: float = 1.7
@export var breath_deg: float = 1.3
## Share her breast swells by with a breath.
@export var breath_swell: float = 0.025
## The light along her edges, against what the skin of the demons has: her wings are thin and take all of it.
@export var rim: float = 0.7
@export_group("In the air")
## Rounds of her wings in a second, and the degrees they go up and down by.
@export var beats_a_second: float = 1.7
@export var beat_up_deg: float = 44.0
@export var beat_down_deg: float = 40.0

var rig: BroodRig

var _goal: Dictionary[String, Vector3] = {}
var _now: Dictionary[String, Vector3] = {}
var _speed_of: Dictionary[String, Vector3] = {}
## Her wings [gathered, raised, brought forward] and what drags behind: the forearm and the hand.
var _wing := Vector3.ZERO
var _wing_speed := Vector3.ZERO
var _drag := Vector2.ZERO
var _drag_speed := Vector2.ZERO
var _spin := 0.0
var _spin_speed := 0.0

var _motion: StringName = &""
var _seconds := 0.0
var _wind := 1.0
var _blown := INF
## Seconds she goes on in the pose of the blow.
var _sustain := 0.0
## 1 in the motion, falling to 0 as she comes out of it.
var _weight := 0.0
var _let_go := false
## A motion she was still coming out of when the next began: how she stood then, and how much of it is left.
var _old: Dictionary[String, Vector3] = {}
var _old_wing := Vector3.ZERO
var _old_left := 0.0

var _cover_left := 0.0
var _covered: Node3D
var _cover := 0.0
## 0 calm to 1 after the last picture of her wrath, and the seconds left of the roar as it rises.
var _anger := 0.0
var _anger_level := 0
var _flare := 0.0
var _egg_gone: Array[float] = []
## The way she is seen to face, her walk as her body follows it, and how hard she speeds up or slows down.
var _seen_yaw := INF
var _going := 0.0
var _push := 0.0
var _speed_before := 0.0
var _delta := 0.0
## What tells her left wing from her right: degrees raised and brought forward.
var _tilt := Vector2.ZERO
var _tilt_goal := Vector2.ZERO
## Seconds into what she does out of restlessness, below 0 for the wait before it, and which of them it is.
var _fidget := -2.0
var _fidget_kind := 0

var _marks_of: Dictionary[String, Node3D] = {}
var _round := 0.0
var _down: Dictionary[String, bool] = {}
var _look := Vector2.ZERO
var _yaw_speed := 0.0
var _yaw := 0.0
var _climb := 0.0
var _lift_before := 0.0
var _beat_before := 0.0
var _lights: Dictionary[String, MeshInstance3D] = {}
var _light: Dictionary[String, float] = {}
var _light_goal: Dictionary[String, float] = {}
## Share of a light that is lit, and what it runs up by in a second.
var _lit: Dictionary[String, float] = {}
var _lit_rate: Dictionary[String, float] = {}
var _hearth: BroodHearth


func _ready() -> void:
	super()
	rig = BroodRig.new(find_child("Skeleton3D", true, false) as Skeleton3D)
	for bone in TURNED + PLACED:
		_now[bone] = Vector3.ZERO
		_speed_of[bone] = Vector3.ZERO
	for mark in MARKS:
		var spot := Marker3D.new()
		spot.name = mark
		add_child(spot)
		_marks_of[mark] = spot
	_egg_gone.resize(BroodRig.EGGS)
	_egg_gone.fill(0.0)
	for part in LIGHTS:
		var mesh := find_child(part, true, false) as MeshInstance3D
		mesh.visible = false
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		LIGHT_LOOK.paint(mesh)
		_lights[part] = mesh
		_light[part] = 0.0
		_light_goal[part] = 0.0
		_lit[part] = 1.0
		_lit_rate[part] = 0.0
	ShaderParams.set_param(find_child("Skin", true, false) as MeshInstance3D, &"rim_strength", rim)
	_hearth = BroodHearth.new()
	_hearth.name = "Wrath"
	mark("NestMark").add_child(_hearth)
	open_brood(false)
	_clock = randf() * 10.0
	_move_on(0.0)


func own_poses() -> Dictionary:
	return BroodMotions.MOTIONS


## A place on her body that moves with it: see MARKS.
func mark(at: String) -> Node3D:
	return _marks_of[at]


## Where an egg lies in her nest, in the world.
func egg_place(index: int) -> Vector3:
	return global_transform * (rig.place("Egg%d" % (index % BroodRig.EGGS + 1)) * Vector3(0.0, 0.35, 0.0))


#region Being told
## Winds up a motion over seconds. She stays in its blow for sustain seconds after it falls.
func act(motion: StringName, seconds: float, sustain: float = 0.0) -> void:
	if not BroodMotions.MOTIONS.has(motion):
		return
	if _weight > 0.01 and _motion != &"":
		_old = _motion_now()
		_old_wing = _old.get("Wings", Vector3.ZERO)
		_old_left = _weight
	_motion = motion
	_seconds = 0.0
	_wind = maxf(seconds, 0.01)
	_blown = INF
	_sustain = sustain
	_weight = 1.0
	_let_go = false


## The blow falls. Another of the same motion goes on in it.
func strike() -> void:
	if _motion == &"" or _blown < INF:
		return
	if not (BroodMotions.MOTIONS[_motion]["blow"] as Array).is_empty():
		_blown = _seconds


## Comes out of the motion now, whatever is left of it.
func let_go() -> void:
	_let_go = true
	_seconds = INF if _motion == &"" else maxf(_seconds, BroodMotions.last_key(_motion, _wind, minf(_blown, _seconds)) + _sustain + 10.0)
	for part in LIGHTS:
		light_up(part, 0.0)


## Her wings come round toward a whelp and stay there for so long, whatever else she does.
func cover(who: Node3D, seconds: float) -> void:
	_covered = who
	_cover_left = seconds


func is_covering() -> bool:
	return _cover_left > 0.0


## Lights up a part of LIGHTS in the colours of a look. From lit 0 it runs up along the part in fill seconds.
func light_up(part: String, strength: float, fill: float = 0.0, look: DemonFxLook = null) -> void:
	_light_goal[part] = strength
	if strength <= 0.0:
		return
	(look if look != null else LIGHT_LOOK).paint(_lights[part])
	_lit[part] = 0.0 if fill > 0.0 else 1.0
	_lit_rate[part] = 1.0 / fill if fill > 0.0 else 0.0


## The eggs on her back break open, or are whole again.
func open_brood(open: bool) -> void:
	show_part("BroodFull", not open)
	show_part("BroodOpen", open)


## An egg leaves the nest; another grows in its place.
func throw_egg(index: int) -> void:
	_egg_gone[index % BroodRig.EGGS] = REGROW


## Whelps she has to avenge. A step up is a roar.
func enrage(dead: int, share: float) -> void:
	var level := mini(dead, LAST_ANGER)
	if level > _anger_level:
		_flare = 0.7
	_anger_level = level
	_hearth.burn(level, share)


## Plays her death over seconds and lies there.
func fall(seconds: float) -> void:
	plays_dead = true
	let_go()
	_cover_left = 0.0
	act(&"death", seconds)


func hide_skin() -> void:
	for part: String in ["Skin", "BroodFull", "BroodOpen"]:
		show_part(part, false)


## The fire round her nest goes out.
func put_out_hearth() -> void:
	_hearth.visible = false
#endregion


func _process(delta: float) -> void:
	if _boss != null and ((_boss.is_dead and not plays_dead) or TimeManager.is_paused):
		return
	var queen := _boss as BroodQueen
	if queen != null:
		enrage(queen.avenged, queen.wrath() / maxf(queen.brood().wrath_most, 0.01))
	_move_on(delta * TimeManager.arena_scale_for(self))


func _move_on(delta: float) -> void:
	_clock += delta
	_measure_speed(delta)
	_turn_body(delta)
	_rise(delta)
	_time_motion(delta)
	_walk(delta)
	_watch(delta)
	_cover_left = maxf(0.0, _cover_left - delta)
	_cover = move_toward(_cover, 1.0 if _cover_left > 0.0 else 0.0, delta / COVER_EASE)
	_anger = lerpf(_anger, float(_anger_level) / LAST_ANGER, minf(1.0, delta * 2.0))
	_flare = maxf(0.0, _flare - delta)
	_goal.clear()
	for bone in TURNED + PLACED:
		_goal[bone] = Vector3.ZERO
	var wing := _at_ease()
	wing = _hold_cover(wing)
	wing = _blend_motion(wing)
	_turn_round(delta)
	_spring_all(delta, wing)
	_pose(delta)
	_shine(delta)


#region Time
func _rise(delta: float) -> void:
	var height := _boss.lift if _boss != null else 0.0
	_lift = lerpf(_lift, height, minf(1.0, delta * (rise_rate if height > _lift else fall_rate)))
	position.y = _lift
	if delta > 0.0:
		_climb = lerpf(_climb, (_lift - _lift_before) / delta, minf(1.0, delta * 10.0))
	_lift_before = _lift


func _time_motion(delta: float) -> void:
	_old_left = move_toward(_old_left, 0.0, delta / 0.2)
	if _motion == &"":
		return
	_seconds += delta
	# While she winds up she goes by the boss's clock, which a slow or a stop may hold back.
	if _boss != null and _boss.pose_wind > 0.0 and _boss.pose_wind < 1.0 and _blown == INF:
		_seconds = _boss.pose_wind * _wind
	var motion := BroodMotions.MOTIONS[_motion]
	var over := BroodMotions.last_key(_motion, _wind, _blown) + (motion["hold"] as float) + _sustain
	if motion.has("release"):
		over += motion["release"][0]
	if _seconds > over:
		_let_go = true
	# One cut in its wind-up has no blow to wait for.
	if _let_go and (_seconds > over or _blown == INF):
		_weight = move_toward(_weight, 0.0, delta / maxf(motion["ease"], 0.05))
		if _weight <= 0.0:
			_motion = &""


## 0 winding up, 1 striking, 2 at rest.
func _stage_of_motion() -> int:
	if _motion == &"" or _weight < 1.0:
		return 2
	if _seconds > _blown - 0.02 or _seconds > _wind * 0.87:
		return 1
	return 0
#endregion


#region At ease
## Fills in what she does by herself and returns her wings.
func _at_ease() -> Vector3:
	var ground := _on_ground()
	var walk := clampf(_speed / 1.5, 0.0, 1.0) * ground
	var still := 1.0 - walk
	var breath := sin(_clock * breath_speed * (1.0 + _anger * 0.9))
	_goal["Step"] += Vector3(sin(_clock * 0.47) * 0.04 * still, breath * 0.03 - CROUCH - _anger * 0.06, 0.0)
	_goal["Chest"] += Vector3(-breath * breath_deg, 0.0, 0.0)
	# The neck lifts with a breath and the head stays level; the angrier, the lower and the further out it is held.
	_goal["Neck1"] += Vector3(breath * 1.2 + _anger * 9.0, sin(_clock * 0.37) * 2.5, 0.0)
	_goal["Neck2"] += Vector3(-breath * 0.8 + _anger * 4.0, sin(_clock * 0.37 - 0.5) * 2.5, 0.0)
	_goal["Head"] += Vector3(-breath * 0.6 - _anger * 9.0, sin(_clock * 0.61) * 2.0, sin(_clock * 0.29) * 4.0 * still)
	_goal["Jaw"] += Vector3(3.0 + maxf(0.0, breath) * (2.5 + _anger * 6.0), 0.0, 0.0)
	_goal["Nest"] += Vector3(0.05 + _anger * 0.25 + maxf(0.0, breath) * 0.05, 0.08 + _anger * 0.35, 0.0)
	var sway := tail_sway_deg * (0.38 - _anger * 0.08)
	var pace := 1.2 + _anger * 1.6
	for i in BroodMotions.TAIL_PARTS:
		_goal["Tail%d" % (i + 1)] += Vector3(sin(_clock * 0.9 - i * 0.6) * 1.0, sin(_clock * pace - i * 0.6) * sway, 0.0)
	for i in BroodMotions.NECK_PARTS:
		_goal["Neck%d" % (i + 1)] += Vector3(_look.x, _look.y, 0.0) * 0.25
	_goal["Head"] += Vector3(_look.x, _look.y, 0.0) * 0.25
	if _flare > 0.0:
		var up := sin(PI * (1.0 - _flare / 0.7))
		_goal["Neck1"] += Vector3(-16.0 * up, 0.0, 0.0)
		_goal["Head"] += Vector3(-16.0 * up, 0.0, 0.0)
		_goal["Jaw"] += Vector3(34.0 * up, 0.0, 0.0)
		_goal["Nest"] += Vector3(0.6 * up, 0.6 * up, 0.0)
	_going = lerpf(_going, walk, minf(1.0, _delta * 3.2))
	_tilt_goal = Vector2.ZERO
	_at_a_walk(_going * ground)
	_into_turns(ground)
	# On the ground her wings stay spread; they stir with her breath, harder as she burns.
	var stirred := sin(_clock * (1.7 + _anger * 2.2)) * (3.5 + _anger * 6.0) + 2.0 * sin(_clock * 0.63)
	var spread := Vector3(0.05 + 0.05 * sin(_clock * 0.8), stirred - 4.0 * _going, 3.0 * sin(_clock * 0.9 + 1.0))
	spread.y += 18.0 * sin(PI * (1.0 - _flare / 0.7)) * float(_flare > 0.0) + cos((_round - ON_FRONT - 0.05) * TAU * 2.0) * 5.0 * _going
	spread = _restless(spread, still * ground)
	return spread.lerp(_in_the_air(1.0 - ground), 1.0 - ground)


## The wave of a walk goes through all of her: the shoulders swing and sink onto the leg that stands, the hips after them,
## the neck makes up for it and the tail carries it on to its end.
func _at_a_walk(walk: float) -> void:
	if walk <= 0.001:
		return
	var front := cos((_round - ON_FRONT) * TAU)
	var hind := cos((_round - ON_HIND) * TAU)
	var front_turn := sin((_round - ON_FRONT) * TAU)
	var hind_turn := sin((_round - ON_HIND) * TAU)
	var sink := cos((_round - ON_FRONT) * TAU * 2.0)
	_goal["Step"] += Vector3((front + hind) * 0.13, sink * 0.09 - 0.05, sin((_round - ON_FRONT) * TAU * 2.0) * 0.08) * walk
	_goal["Lean"] += Vector3(2.0 + sin((_round - ON_FRONT) * TAU * 2.0) * 2.2, hind_turn * 3.0, -(front + hind) * 1.8) * walk
	_goal["Chest"] += Vector3(sink * 1.6, front_turn * 9.0, -front * 5.5) * walk
	_goal["Hips"] += Vector3(-sink * 1.4, hind_turn * 8.0, -hind * 6.5) * walk
	# The head goes on looking where she goes, nodding with each front step.
	var nod := cos((_round - ON_FRONT - 0.1) * TAU * 2.0)
	for i in BroodMotions.NECK_PARTS:
		var late := sin((_round - ON_FRONT - 0.05 * (i + 1)) * TAU)
		_goal["Neck%d" % (i + 1)] += Vector3((5.0 - i * 2.0) * 0.6 + nod * (4.0 - i), -late * 4.6, front * 1.5) * walk
	_goal["Head"] += Vector3(-4.0 - nod * 4.5, front_turn * 3.0, front * 3.0) * walk
	_goal["Jaw"] += Vector3(3.0 + nod * 3.0, 0.0, 0.0) * walk
	_goal["Nest"] += Vector3(0.05 + 0.05 * sink, 0.35, 0.0) * walk
	for i in BroodMotions.TAIL_PARTS:
		var late := (_round - ON_HIND) * TAU - (i + 1) * 0.72
		_goal["Tail%d" % (i + 1)] += Vector3(cos(late * 2.0) * 1.8, sin(late) * (4.5 + i * 2.0), 0.0) * walk
	_tilt_goal += Vector2(-front * 8.0, front_turn * 9.0) * walk


## She leans into a start and rocks back as she stops; in a turn the head goes first and the tail swings out behind.
func _into_turns(ground: float) -> void:
	_goal["Step"].z += clampf(_push * 0.07, -0.3, 0.3) * ground
	_goal["Lean"].x += clampf(_push * 1.7, -7.0, 7.0) * ground
	_goal["Neck1"].x -= clampf(_push * 1.6, -8.0, 8.0) * ground
	var turn := clampf(_yaw_speed, -2.2, 2.2) * ground
	_goal["Chest"].y += turn * 7.0
	_goal["Lean"].z -= turn * 2.6
	_goal["Hips"].y -= turn * 5.0
	for i in BroodMotions.NECK_PARTS:
		_goal["Neck%d" % (i + 1)].y += turn * 7.0
	for i in BroodMotions.TAIL_PARTS:
		_goal["Tail%d" % (i + 1)].y -= turn * (4.0 + i * 1.6)
	_tilt_goal += Vector2(-turn * 7.0, turn * 8.0)


## A foot takes her weight: she gives under it, and what hangs on her swings on.
func _take_weight(side: float, is_front: bool) -> void:
	var hard := _going * (1.0 if is_front else 0.7)
	_speed_of["Step"].y -= 0.75 * hard
	_speed_of["Lean"] += Vector3(9.0 if is_front else -6.0, 0.0, -side * 14.0) * hard
	_speed_of["Nest"].y += 3.0 * hard
	_speed_of["Jaw"].x += 30.0 * hard
	_wing_speed.y -= 65.0 * hard


## What she does while nothing goes on: looks after her eggs, shakes out her wings, or shifts from one side to the other.
func _restless(wing: Vector3, still: float) -> Vector3:
	var free := _motion == &"" and still > 0.9 and _cover <= 0.0 and (_boss == null or (_boss.move == null and not _boss.is_dead))
	if not free and _fidget > 0.0:
		_fidget = -FIDGET_PAUSE.x
	_fidget += _delta
	if _fidget <= 0.0:
		return wing
	if _fidget >= FIDGET_TIME:
		_fidget = -randf_range(FIDGET_PAUSE.x, FIDGET_PAUSE.y)
		_fidget_kind = (_fidget_kind + randi_range(1, 2)) % 3
		return wing
	var share := _fidget / FIDGET_TIME
	var held := smoothstep(0.0, 0.3, share) * (1.0 - smoothstep(0.7, 1.0, share))
	match _fidget_kind:
		0:
			for i in BroodMotions.NECK_PARTS:
				_goal["Neck%d" % (i + 1)] += Vector3(-15.0 + i * 3.0, 24.0, 0.0) * held
			_goal["Head"] += Vector3(sin(_fidget * 7.0) * 5.0, 22.0, 12.0) * held
			_goal["Nest"] += Vector3(0.5, 0.6, 0.0) * held
			_goal["Lean"] += Vector3(-3.0, 3.0, 0.0) * held
		1:
			var shaken := sin(_fidget * 24.0) * smoothstep(0.25, 0.4, share)
			wing += Vector3(0.0, 34.0 + shaken * 9.0, -10.0) * held
			_goal["Lean"] += Vector3(-4.0, 0.0, shaken * 2.0) * held
			_goal["Neck1"] += Vector3(-10.0, 0.0, 0.0) * held
			_goal["Head"] += Vector3(0.0, 0.0, shaken * 7.0) * held
			_goal["Jaw"] += Vector3(16.0, 0.0, 0.0) * held
		2:
			var side := sin(share * TAU)
			_goal["Step"] += Vector3(side * 0.28, -0.08 * absf(side), 0.0)
			_goal["Lean"] += Vector3(0.0, 0.0, -side * 5.0)
			_goal["Hips"] += Vector3(0.0, side * 6.0, -side * 5.0)
			_goal["Neck1"] += Vector3(6.0 * held, -side * 9.0, 0.0)
			_goal["Head"] += Vector3(0.0, -side * 8.0, side * 6.0)
	return wing


## A body this heavy does not turn as fast as the one that thinks for it: walking it comes round after it.
func _turn_body(delta: float) -> void:
	_delta = delta
	if not is_inside_tree() or get_parent_node_3d() == null:
		return
	var facing := get_parent_node_3d().global_rotation.y
	if _seen_yaw == INF:
		_seen_yaw = facing
	var is_free := _motion == &"" and (_boss == null or _boss.move == null)
	var pace := TURN_PACE.z if _on_ground() < 0.5 else (TURN_PACE.x if is_free else TURN_PACE.y)
	_seen_yaw = lerp_angle(_seen_yaw, facing, 1.0 - exp(-pace * delta))
	var behind := clampf(angle_difference(facing, _seen_yaw), -MOST_TURN_LAG, MOST_TURN_LAG)
	_seen_yaw = facing + behind
	rotation.y = behind
	if delta > 0.0:
		_push = lerpf(_push, clampf((_speed - _speed_before) / delta, -8.0, 8.0), minf(1.0, delta * 7.0))
	_speed_before = _speed


## She hangs under small wings that have to beat hard: up as they come down, nose up, rolled into her turn, legs drawn in.
func _in_the_air(share: float) -> Vector3:
	if share <= 0.0:
		return Vector3.ZERO
	var beat := _clock * TAU * beats_a_second
	# Down fast, up slowly.
	var turned := beat + 0.45 * sin(beat)
	var up := cos(turned)
	if up < 0.0 and _beat_before >= 0.0 and share > 0.5:
		wing_beat.emit(global_position)
	_beat_before = up
	var going := clampf(_speed / 6.0, 0.0, 1.0)
	_goal["Step"] += Vector3(0.0, -sin(turned - 0.5) * 0.3, 0.0) * share
	_goal["Lean"] += Vector3(-8.0 + going * 8.0 + sin(turned) * 3.0 - clampf(_climb, -4.0, 4.0) * 2.5, 0.0, clampf(-_yaw_speed * 15.0, -22.0, 22.0)) * share
	_goal["Neck1"] += Vector3(4.0, 0.0, 0.0) * share
	_goal["Neck2"] += Vector3(4.0 - sin(turned) * 2.0, 0.0, 0.0) * share
	_goal["Head"] += Vector3(4.0, 0.0, 0.0) * share
	_goal["Nest"] += Vector3(0.2, 0.5, 0.0) * share
	for i in BroodMotions.TAIL_PARTS:
		_goal["Tail%d" % (i + 1)] += Vector3((2.0 if i < 2 else 0.5) + sin(turned - 0.8 - i * 0.6) * 4.0, clampf(_yaw_speed * 7.0, -12.0, 12.0), 0.0) * share
	return Vector3(0.3 * maxf(0.0, -sin(turned)), up * (beat_up_deg if up > 0.0 else beat_down_deg), 6.0 + sin(turned) * 8.0)


## Turns her head after the one she fights, or after the whelp she covers.
func _watch(delta: float) -> void:
	var facing := global_rotation.y if is_inside_tree() else 0.0
	if delta > 0.0:
		_yaw_speed = lerpf(_yaw_speed, clampf(angle_difference(_yaw, facing) / delta, -6.0, 6.0), minf(1.0, delta * 8.0))
	_yaw = facing
	var wanted := Vector2.ZERO
	var target: Node3D = _boss.current_target if _boss != null and not _boss.is_dead else null
	if is_covering() and is_instance_valid(_covered):
		target = _covered
	if is_instance_valid(target) and target.is_inside_tree() and is_inside_tree():
		var to := to_local(target.global_position + Vector3.UP) - Vector3(0.0, 2.7, 2.0)
		var aside := rad_to_deg(atan2(to.x, to.z))
		if absf(aside) < 140.0:
			wanted = Vector2(clampf(rad_to_deg(atan2(-to.y, maxf(Vector2(to.x, to.z).length(), 1.0))) - 8.0, -8.0, MOST_LOOK.x), clampf(aside, -MOST_LOOK.y, MOST_LOOK.y))
	# A motion says where the head goes.
	_look = _look.lerp(wanted * (1.0 - _weight * 0.85), minf(1.0, delta * 3.5))


## The wings round what she covers: only they and her neck are bound by it, she walks and strikes meanwhile.
func _hold_cover(wing: Vector3) -> Vector3:
	if _cover <= 0.0:
		return wing
	var held := smoothstep(0.0, 1.0, _cover) * _on_ground()
	_goal["Neck1"] += Vector3(9.0, 0.0, 0.0) * held
	_goal["Neck2"] += Vector3(5.0, 0.0, 0.0) * held
	# They give and take a little, as arms do round something that moves.
	var alive := Vector3(0.0, sin(_clock * 2.3) * 4.0, sin(_clock * 1.7 + 1.0) * 5.0)
	return wing.lerp(COVER_WINGS + alive, held)
#endregion


#region Motion
## The motion as it is this moment, name -> value, Wings among them.
func _motion_now() -> Dictionary[String, Vector3]:
	var out: Dictionary[String, Vector3] = {}
	var tracks := BroodMotions.tracks_of(_motion)
	var motion := BroodMotions.MOTIONS[_motion]
	var end := BroodMotions.last_key(_motion, _wind, _blown) + _sustain
	for bone: String in tracks:
		var seconds := _seconds - (LAGS.get(bone, 0.0) as float)
		out[bone] = BroodMotions.value_at(tracks[bone], seconds, _wind, _blown)
		if motion.has("release") and _blown < INF and seconds > end:
			var after := BroodMotions.spelled_out(motion["release"][1])
			if after.has(bone):
				out[bone] = out[bone].lerp(after[bone], smoothstep(0.0, motion["release"][0], seconds - end))
	return out


func _blend_motion(wing: Vector3) -> Vector3:
	if _old_left > 0.0:
		for bone in _old:
			if _goal.has(bone):
				_goal[bone] += _old[bone] * _old_left
		if _old.has("Wings"):
			wing = wing.lerp(_old_wing, _old_left)
	if _motion == &"" or _weight <= 0.0:
		return wing
	var now := _motion_now()
	var share := smoothstep(0.0, 1.0, _weight)
	for bone in now:
		if _goal.has(bone):
			_goal[bone] += now[bone] * share
	# What her wings do in a motion gives way to a whelp under them, unless the motion is about the wings.
	if now.has("Wings"):
		var held := 0.0 if _motion in [&"take_wing", &"call", &"clutch", &"shelter"] else _cover * 0.8
		wing = wing.lerp(now["Wings"], share * smoothstep(0.0, 0.3, _seconds / _wind) * (1.0 - held))
	_shake(share)
	return wing


## What goes on after the blow trembles with the force that goes through it.
func _shake(share: float) -> void:
	if _sustain <= 0.0 or _blown == INF or _seconds < _blown or _seconds > _blown + _sustain:
		return
	var force := share * (1.0 - smoothstep(_sustain * 0.8, _sustain, _seconds - _blown))
	_goal["Neck2"] += Vector3(sin(_clock * 61.0) * 2.4, sin(_clock * 43.0) * 1.8, 0.0) * force
	_goal["Head"] += Vector3(sin(_clock * 53.0) * 2.0, sin(_clock * 71.0) * 1.8, 0.0) * force
	_goal["Chest"] += Vector3(sin(_clock * 47.0) * 1.2, 0.0, 0.0) * force


## The turn on the spot of a tail lash. It is not on a spring: the ground of the blow is where it says.
func _turn_round(delta: float) -> void:
	var before := _spin
	if _motion != &"" and _weight >= 1.0 and BroodMotions.tracks_of(_motion).has("Spin"):
		_spin = BroodMotions.value_at(BroodMotions.tracks_of(_motion)["Spin"], _seconds, _wind, _blown).y
	elif _spin != 0.0:
		_spin = move_toward(wrapf(_spin, -180.0, 180.0), 0.0, UNWIND * delta)
		before = _spin
	_spin_speed = lerpf(_spin_speed, absf(_spin - before) / maxf(delta, 0.001), minf(1.0, delta * 16.0))
#endregion


#region Springs
func _spring_all(delta: float, wing: Vector3) -> void:
	var stage := _stage_of_motion()
	for bone in _goal:
		var pace := PACE[stage]
		if bone.begins_with("Tail"):
			pace = TAIL_PACE[stage] * Vector2(1.0 + _anger * 0.3, 1.0)
		elif bone == "Jaw":
			pace = JAW_PACE[stage]
		elif bone == "Nest":
			pace = NEST_PACE
		elif bone.begins_with("Hand") or bone.begins_with("Paw"):
			pace = PACE[stage] * Vector2(1.2, 1.35)
		elif bone == "Step":
			pace = PACE[stage] * Vector2(0.85, 1.15)
		var moved := _sprung(_now[bone], _speed_of[bone], _goal[bone], pace, delta)
		_now[bone] = moved[0]
		_speed_of[bone] = moved[1]
	# In the air it is the beat that drives them, not the pose.
	var wing_pace := WING_PACE[stage] if _motion != &"" else WING_PACE[2].lerp(Vector2(26.0, 0.9), 1.0 - _on_ground())
	var moved := _sprung(_wing, _wing_speed, wing, wing_pace, delta)
	_wing = moved[0]
	_wing_speed = moved[1]
	_tilt = _tilt.lerp(_tilt_goal, minf(1.0, delta * 9.0))
	var steps := _steps(delta)
	for i in steps:
		var step := minf(delta, SPRING_STEP * 12.0) / steps
		_drag_speed.x += ((_wing.y - _drag.x) * 700.0 - _drag_speed.x * 32.0) * step
		_drag.x += _drag_speed.x * step
		_drag_speed.y += ((_drag.x - _drag.y) * 430.0 - _drag_speed.y * 23.0) * step
		_drag.y += _drag_speed.y * step


static func _steps(delta: float) -> int:
	return clampi(ceili(delta / SPRING_STEP), 1, 12)


static func _sprung(at: Vector3, speed: Vector3, wanted: Vector3, pace: Vector2, delta: float) -> Array[Vector3]:
	var steps := _steps(delta)
	var step := minf(delta, SPRING_STEP * 12.0) / steps
	for i in steps:
		speed += ((wanted - at) * pace.x * pace.x - speed * 2.0 * pace.x * pace.y) * step
		at += speed * step
	return [at, speed]
#endregion


#region Walking
func _leg_length() -> float:
	return rig.joints["ArmL"].y if rig != null else 0.0


## A foot that stands goes back under the body as fast as the body goes over it.
func _walk(delta: float) -> void:
	var walk := clampf(_speed / 1.5, 0.0, 1.0)
	var length := 2.0 * lerpf(REACH.x, REACH.y, walk)
	_round = fposmod(_round + minf(_speed * STANDS / length, 2.6) * delta, 1.0)
	for foot in FEET:
		var down := fposmod(_round + FEET[foot], 1.0) < STANDS
		if down and _down.get(foot, true) == false and walk > 0.4 and _on_ground() > 0.8:
			stepped.emit(_marks_of[foot].global_position * Vector3(1.0, 0.0, 1.0))
			_take_weight(1.0 if foot.ends_with("L") else -1.0, foot.begins_with("Arm"))
		_down[foot] = down


## [metres ahead, metres up, degrees it is tipped on its toes] of a foot in its round.
func _tread(foot: String) -> Vector3:
	var walk := clampf(_speed / 1.5, 0.0, 1.0)
	if walk < 0.02:
		return Vector3.ZERO
	var reach := lerpf(REACH.x, REACH.y, walk) * smoothstep(0.02, 0.3, walk)
	var at := fposmod(_round + FEET[foot], 1.0)
	if at < STANDS:
		return Vector3(lerpf(reach, -reach, at / STANDS), 0.0, 26.0 * smoothstep(0.7, 1.0, at / STANDS) * walk)
	var share := (at - STANDS) / (1.0 - STANDS)
	return Vector3(lerpf(-reach, reach, smoothstep(0.0, 1.0, share)), sin(PI * pow(share, 0.85)) * (step_height + (0.32 if foot.begins_with("Arm") else 0.2)) * walk, lerpf(48.0, -12.0, smoothstep(0.1, 0.9, share)) * walk)
#endregion


#region The skeleton
func _pose(delta: float) -> void:
	var spun := Quaternion(Vector3.UP, deg_to_rad(_spin))
	rig.shift(spun * _now["Step"])
	rig.turn("Body", _now["Lean"])
	if _spin != 0.0:
		var lean := Quaternion.from_euler(_now["Lean"] * (PI / 180.0))
		rig.skeleton.set_bone_pose_rotation(rig.skeleton.find_bone("Body"), spun * lean)
	for bone in TURNED:
		if bone != "Lean":
			rig.turn(bone, _now[bone])
	_clear_tail()
	var breath := breath_swell * sin(_clock * breath_speed * (1.0 + _anger * 0.9)) + _filled()
	rig.swell("Chest", Vector3(1.0 + breath, 1.0 + breath * 0.6, 1.0))
	_stir_nest(delta)
	var ground := _on_ground()
	var body := rig.place("Body")
	var lean := body.basis.orthonormalized()
	for side in BroodRig.SIDES:
		var tilt := _tilt * (1.0 if side == "L" else -1.0) * (1.0 - _cover)
		rig.spread(side, _wing.x, Vector3(_wing.y + tilt.x, _drag.x + tilt.x * 1.5, _drag.y + tilt.x * 2.1), _wing.z + tilt.y)
		_plant_hand(side, ground, body, lean, Basis(spun))
		_plant_foot(side, ground, body, lean, Basis(spun))
	for spot in MARKS:
		_marks_of[spot].transform = rig.place(MARKS[spot][0]).translated_local(MARKS[spot][1])


## The fangs lean out one after another, the eggs rock, and those that were thrown grow again.
func _stir_nest(delta: float) -> void:
	var open: float = _now["Nest"].x
	var stir: float = _now["Nest"].y
	for i in BroodRig.PLATES.size():
		rig.open_plate(BroodRig.PLATES[i], NEST_OPEN * open * (1.0 + 0.12 * sin(i * 2.1)) + stir * 2.5 * sin(_clock * 9.0 + i * 1.7))
	for i in BroodRig.EGGS:
		var bone := "Egg%d" % (i + 1)
		var beat := _clock * (4.0 + stir * 14.0) + i * 2.3
		rig.turn(bone, Vector3(sin(beat) * NEST_ROCK * stir, 0.0, cos(beat * 0.83) * NEST_ROCK * stir) + Vector3(_push * 1.5, 0.0, _now["Lean"].z * 1.2 - _speed_of["Step"].x * 7.0))
		_egg_gone[i] = maxf(0.0, _egg_gone[i] - delta)
		var grown := smoothstep(0.0, 1.0, 1.0 - _egg_gone[i] / REGROW)
		rig.swell(bone, Vector3.ONE * maxf(grown * grown, 0.01))
		rig.raise(bone, Vector3.UP * maxf(0.0, open - 0.4) * 0.16 * (1.0 + 0.4 * sin(i * 1.9)))


## Holds the tail up out of the ground when the body leans back or sinks.
func _clear_tail() -> void:
	var up := maxf(-_now["Lean"].x, 0.0) * TAIL_LEVEL
	for i in 4:
		for j in BroodMotions.TAIL_PARTS:
			var bone := "Tail%d" % (j + 1)
			rig.turn(bone, _now[bone] + Vector3(up * (1.0 if j < 3 else 0.0), 0.0, 0.0))
		var low := minf(rig.place("Tail5").origin.y, (rig.place("Tail6") * Vector3(0.0, 0.0, -0.5)).y) + _lift
		if low >= TAIL_CLEAR:
			return
		up += clampf((TAIL_CLEAR - low) * 8.0, 1.0, 9.0)


## How much her breast is filled for a breath or a roar.
func _filled() -> float:
	if not _motion in [&"breath", &"kindle", &"call"]:
		return 0.0
	if _blown < INF:
		return 0.08 * (1.0 - smoothstep(0.0, maxf(_sustain, 0.2), _seconds - _blown))
	return 0.08 * smoothstep(0.2, 0.9, _seconds / _wind)


## A foot follows a turn on the spot in hops, the left and the right by turns.
func _hop(phase: float) -> float:
	return maxf(0.0, sin(deg_to_rad(_spin) * 2.0 + phase)) * minf(_spin_speed / 300.0, 1.0) * 0.4


func _about(point: Vector3, turned: Basis) -> Vector3:
	var middle := rig.joints["Body"] * Vector3(1.0, 0.0, 1.0)
	return middle + turned * (point - middle)


func _plant_hand(side: String, ground: float, body: Transform3D, lean: Basis, spun: Basis) -> void:
	var out := 1.0 if side == "L" else -1.0
	var rest := rig.joints["Hand" + side]
	var tread := _tread("Arm" + side)
	var stands := _about(rest + Vector3(0.0, tread.y + _hop(0.0 if out > 0.0 else PI), tread.x) + _now["Hand" + side], spun)
	var turned := _now["Paw" + side] + Vector3(tread.z, 0.0, 0.0)
	var hangs := body * (rest - rig.joints["Body"] + TUCKED_HAND * Vector3(out, 1.0, 1.0) + _now["Hand" + side] * 0.6)
	var flat := spun.get_rotation_quaternion() * Quaternion.from_euler(turned * (PI / 180.0))
	var limp := lean.get_rotation_quaternion() * Quaternion.from_euler((TUCKED_PAW + _now["Paw" + side]) * (PI / 180.0))
	rig.reach(side, hangs.lerp(stands, ground), Basis(limp.slerp(flat, ground)), spun)


func _plant_foot(side: String, ground: float, body: Transform3D, lean: Basis, spun: Basis) -> void:
	var out := 1.0 if side == "L" else -1.0
	var rest := rig.joints["Foot" + side]
	var tread := _tread("Leg" + side)
	# Her heels come off the ground as the body goes ahead of them.
	var pulled := maxf(_now["Step"].z, 0.0) * 14.0 * ground
	var stands := _about(rest + Vector3(0.0, tread.y + _hop(PI if out > 0.0 else 0.0), tread.x), spun)
	var hangs := body * (rest - rig.joints["Body"] + TUCKED_FOOT * Vector3(out, 1.0, 1.0))
	var flat := spun.get_rotation_quaternion() * Quaternion.from_euler(Vector3(deg_to_rad(tread.z * 0.5), 0.0, 0.0))
	var limp := lean.get_rotation_quaternion() * Quaternion.from_euler(TUCKED_PAW * (PI / 180.0))
	rig.step(side, hangs.lerp(stands, ground), Basis(limp.slerp(flat, ground)), pulled, spun)
#endregion


func _shine(delta: float) -> void:
	for part in LIGHTS:
		var goal := _light_goal[part]
		# From the second whelp on the fangs of the nest glow by themselves.
		if part == "Rim":
			goal = maxf(goal, clampf((_anger_level - 1) * 0.3, 0.0, 0.9))
		_light[part] = move_toward(_light[part], goal, delta / (LIGHT_IN if goal > _light[part] else LIGHT_OUT))
		_lit[part] = minf(1.0, _lit[part] + _lit_rate[part] * delta)
		var mesh := _lights[part]
		mesh.visible = _light[part] > 0.01
		if mesh.visible:
			ShaderParams.set_param(mesh, &"power", _light[part])
			ShaderParams.set_param(mesh, &"lit", _lit[part])
			ShaderParams.set_param(mesh, &"clock", _clock)
