class_name BlackDragonModel
extends DemonBossModel
## The Black Dragon on its skeleton (BlackDragonRig). Under everything it breathes, watches the commander and swings its tail;
## it walks on four feet that stay where they stand, and beats its wings in the air. Over that it plays the motion of a
## pose (DragonMotions): act() winds one up, strike() lets it go. Every part is on a spring and each part of the neck and
## the tail comes a little after the one before. Without a boss it is the shade the Demon Lord sends over the field.

## A foot was put down there, in the world.
signal stepped(at: Vector3)
## Its wings go down in the air, and it lets a breath out while it stands.
signal flapped
signal breathed

const VEIN_LOOK := preload("res://art/vfx/demon/looks/dragon_claw.tres")
const TURNED: Array[String] = ["Lean", "Chest", "Hips", "Neck1", "Neck2", "Neck3", "Head", "Jaw", "Tail1", "Tail2", "Tail3", "Tail4", "Tail5"]
const PLACED: Array[String] = ["Step", "HandL", "HandR", "PawL", "PawR"]
## Seconds a part comes after the start of a motion: the body first, the head and the end of the tail last.
const LAGS: Dictionary[String, float] = {
	"Chest": 0.015, "Hips": 0.0, "Neck1": 0.0, "Neck2": 0.03, "Neck3": 0.05, "Head": 0.065, "Jaw": 0.0,
	"Tail1": 0.02, "Tail2": 0.055, "Tail3": 0.09, "Tail4": 0.125, "Tail5": 0.16,
}
## How fast a spring answers (rounds of it in 2 PI seconds) and how soon it is still (1 at once): winding up, striking, at rest.
const PACE: Array[Vector2] = [Vector2(17.0, 0.95), Vector2(44.0, 0.62), Vector2(8.5, 0.6)]
const TAIL_PACE: Array[Vector2] = [Vector2(13.0, 0.85), Vector2(30.0, 0.5), Vector2(6.5, 0.32)]
const JAW_PACE: Array[Vector2] = [Vector2(16.0, 0.9), Vector2(70.0, 0.75), Vector2(12.0, 0.8)]
const WING_PACE: Array[Vector2] = [Vector2(12.0, 0.85), Vector2(34.0, 0.6), Vector2(8.0, 0.5)]
## The longest step a spring is reckoned in, in seconds.
const SPRING_STEP := 0.008
## Feet in the order they are put down, the share of a round each starts at, and the share of a round it stands for.
const FEET: Dictionary[String, float] = {"LegL": 0.0, "ArmL": 0.22, "LegR": 0.5, "ArmR": 0.72}
const STANDS := 0.66
## Metres a foot reaches ahead of and behind where it rests, at a slow and at a full walk.
const REACH := Vector2(0.35, 0.95)
## Most metres one foot reaches, on the outside of a tight turn.
const MOST_REACH := 1.25
## How fast its body comes round after the boss has turned: at rest, and in a move, where it must be there in time.
const TURN_PACE := Vector2(7.5, 17.0)
## Seconds between two small things it does by itself while it stands.
const FIDGET := Vector2(2.6, 5.5)
## Where the feet hang in the air, in metres from where they stand under the body.
const TUCKED_HAND := Vector3(0.0, 1.25, -1.2)
const TUCKED_FOOT := Vector3(0.0, 1.0, -2.3)
const TUCKED_PAW := Vector3(75.0, 0.0, 0.0)
## Metres it stands lower than with its legs straight.
const CROUCH := 0.2
## Metres every part of its tail stays over the ground, and the share of its lean back the tail makes up for.
const TAIL_CLEAR := 0.45
const TAIL_LEVEL := 0.3
## Degrees its head turns after the commander at most, and the share of it each part of the neck takes.
const MOST_LOOK := Vector2(26.0, 62.0)
## Where its mouth, the claws of its paws, the blade of its tail and its belly are, from the bone they are on.
const MARKS: Dictionary[String, Array] = {
	"Body": ["Body", Vector3.ZERO], "Head": ["Head", Vector3.ZERO], "Jaw": ["Jaw", Vector3.ZERO], "Mouth": ["Head", Vector3(0.0, -0.25, 1.75)], "Throat": ["Head", Vector3(0.0, -0.1, 0.75)],
	"ArmL": ["HandL", Vector3(0.0, -0.05, 0.75)], "ArmR": ["HandR", Vector3(0.0, -0.05, 0.75)], "LegL": ["FootL", Vector3.ZERO], "LegR": ["FootR", Vector3.ZERO],
	"Tail": ["Tail5", Vector3(0.0, 0.6, -1.9)], "WingL": ["WingHandL", Vector3.ZERO], "WingR": ["WingHandR", Vector3.ZERO],
	"TipL": ["Tip2L", Vector3(1.5, 0.0, -1.2)], "TipR": ["Tip2R", Vector3(-1.5, 0.0, -1.2)], "Back": ["Chest", Vector3(0.0, 1.2, -0.4)], "Heart": ["Chest", Vector3(0.0, 0.0, 0.0)],
}
## Seconds the lights of a part take to come up and to go out.
const LIGHT_IN := 0.18
const LIGHT_OUT := 0.3
const BURN := preload("res://art/materials/black_dragon_burn.tres")
## Metres from its heart to the farthest end of it.
const WHOLE := 11.0

@export_group("At rest")
@export var breath_speed: float = 1.5
@export var breath_deg: float = 1.4
## Share its breast swells by with a breath.
@export var breath_swell: float = 0.022
@export_group("In the air")
## Rounds of the wings in a second, and the degrees they go up and down by.
@export var beats_a_second: float = 0.95
@export var beat_up_deg: float = 34.0
@export var beat_down_deg: float = 30.0

var rig: BlackDragonRig

var _goal: Dictionary[String, Vector3] = {}
var _now: Dictionary[String, Vector3] = {}
var _speed_of: Dictionary[String, Vector3] = {}
## The wings [open, raised, swept] and what drags behind: the forearm and the hand.
var _wing := Vector3(0.0, 0.0, 0.0)
var _wing_speed := Vector3.ZERO
var _drag := Vector2.ZERO
var _drag_speed := Vector2.ZERO

var _motion: StringName = &""
var _seconds := 0.0
var _wind := 1.0
var _blown := INF
## Seconds it goes on in the pose of the blow, shaking by so many degrees.
var _sustain := 0.0
## Its neck runs ahead from one side to the other while it goes on: 1 or -1 the side it begins at, 0 for not.
var _swings_from := 0.0
## 1 in the motion, falling to 0 as it comes out of it.
var _weight := 0.0
var _let_go := false
## A motion it was still coming out of when the next began: how it stood then, and how much of it is left.
var _old: Dictionary[String, Vector3] = {}
var _old_wing := Vector3.ZERO
var _old_left := 0.0

var _marks_of: Dictionary[String, Node3D] = {}
var _round := 0.0
var _down: Dictionary[String, bool] = {}
var _look := Vector2.ZERO
## Metres a second it goes, in its own space, and the same some time ago: between the two lies how it speeds up.
var _go := Vector3.ZERO
var _went := Vector3.ZERO
var _place := Vector3.INF
## Radians: the way its body is shown to face in the world, how fast that turns, and the same smoothed.
var _facing_shown := INF
var _turn_speed := 0.0
var _yaw_speed := 0.0
## For each foot what it goes over the ground by in a second, in the space of the dragon, and metres it reaches.
var _tracks: Dictionary[String, Vector3] = {}
var _reach_of: Dictionary[String, float] = {}
var _to_fidget := 3.0
## 0 standing to 1 at a full walk.
var _tread_share := 0.0
## Of each wing [raised, swept] on its own, what it is on its way to, and how fast.
var _wing_own: Dictionary[String, Vector3] = {"L": Vector3.ZERO, "R": Vector3.ZERO}
var _wing_own_speed: Dictionary[String, Vector3] = {"L": Vector3.ZERO, "R": Vector3.ZERO}
var _climb := 0.0
var _lift_before := 0.0
var _beat_before := 0.0
var _breath_before := 0.0
var _lights: Dictionary[String, MeshInstance3D] = {}
var _light: Dictionary[String, float] = {}
var _light_goal: Dictionary[String, float] = {}
var _skin: MeshInstance3D
## Degrees its head is to point to a side of the body, INF for nowhere, and what the neck turns by for it.
var _aim := INF
var _aim_turn := 0.0
## Bones the burning has not come to yet.
var _unburnt: Array[String] = []


func _ready() -> void:
	super()
	rig = BlackDragonRig.new(find_child("Skeleton3D", true, false) as Skeleton3D)
	for bone in TURNED + PLACED:
		_now[bone] = Vector3.ZERO
		_speed_of[bone] = Vector3.ZERO
	for mark in MARKS:
		var spot := Marker3D.new()
		spot.name = mark
		add_child(spot)
		_marks_of[mark] = spot
	_skin = find_child("Skin", true, false) as MeshInstance3D
	for part: String in ["Veins", "Ridge", "Claws", "Maw"]:
		var mesh := find_child(part, true, false) as MeshInstance3D
		mesh.visible = false
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		VEIN_LOOK.paint(mesh)
		_lights[part] = mesh
		_light[part] = 0.0
		_light_goal[part] = 0.0
	if _boss == null:
		_wing = Vector3(1.0, 0.0, 0.0)
	_clock = randf() * 10.0
	for foot in FEET:
		_tracks[foot] = Vector3.BACK
		_reach_of[foot] = 0.0
	_move_on(0.0)


## The wings fold and open by themselves.
func open_wings(_open: bool) -> void:
	pass


## 0 with its wings folded over its back to 1 with them spread.
func wings_open() -> float:
	return _wing.x


## A place on its body that moves with it: see MARKS.
func mark(at: String) -> Node3D:
	return _marks_of[at]


#region Being told
## Winds up a motion over seconds. A blow goes on for sustain seconds after it falls.
func act(motion: StringName, seconds: float, sustain: float = 0.0, swings_from: float = 0.0) -> void:
	if _weight > 0.01 and _motion != &"":
		_old = _motion_now()
		_old_wing = _old.get("Wings", Vector3.ZERO)
		_old_left = _weight
	_motion = motion if DragonMotions.MOTIONS.has(motion) else &""
	_seconds = 0.0
	_wind = maxf(seconds, 0.01)
	_blown = INF
	_sustain = sustain
	_swings_from = swings_from
	_weight = 1.0
	_let_go = false


## The blow falls. Another of the same motion goes on in it.
func strike() -> void:
	if _motion == &"" or _blown < INF:
		return
	if not (DragonMotions.MOTIONS[_motion]["blow"] as Array).is_empty():
		_blown = _seconds


## Comes out of the motion now, whatever is left of it.
func let_go() -> void:
	_let_go = true
	# What it was still pouring out ends here.
	if _motion != &"" and _blown < INF:
		_sustain = minf(_sustain, maxf(_seconds - DragonMotions.last_key(_motion, _wind, _blown), 0.0))


## Throws part of it, in degrees a second.
func jolt(bone: String, push: Vector3) -> void:
	_speed_of[bone] += push


## Gives way to a blow it takes. way: where that went, in the world. strength 1 for the heaviest.
func flinch(way: Vector3, strength: float) -> void:
	var push := (global_basis.orthonormalized().inverse() * way).normalized() * strength
	jolt("Step", Vector3(push.x * 1.5, -0.7 * strength, push.z * 1.5))
	jolt("Lean", Vector3(push.z * 34.0, 0.0, -push.x * 34.0))
	jolt("Chest", Vector3(push.z * 60.0, push.x * 40.0, -push.x * 70.0))
	jolt("Neck1", Vector3(-push.z * 60.0, push.x * 90.0, 0.0))
	jolt("Neck3", Vector3(-push.z * 90.0, push.x * 120.0, 0.0))
	jolt("Head", Vector3(-70.0 * strength, -push.x * 110.0, push.x * 120.0))
	jolt("Jaw", Vector3(200.0 * strength, 0.0, 0.0))
	_wing_speed += Vector3(0.5, 45.0, 10.0) * strength


## Lights up the veins of its wings (Veins), the spines (Ridge), the claws (Claws) or its throat (Maw).
func light_up(part: String, strength: float) -> void:
	_light_goal[part] = strength


func paint_light(part: String, look: DemonFxLook) -> void:
	look.paint(_lights[part])


## The light along its edges, against what its skin has.
func set_rim(strength: float) -> void:
	ShaderParams.set_param(_skin, &"rim_strength", strength)


## Points its head so many degrees to a side while it breathes; INF lets go of it.
func aim(degrees: float) -> void:
	_aim = degrees


func fall(seconds: float) -> void:
	plays_dead = true
	act(&"death", seconds)


## Burns it away from the ends of its body to its heart: share 0 is whole, 1 all gone. Returns the places the fire has
## come to since the last call, in the world.
func burn(share: float) -> PackedVector3Array:
	var heart := rig.place("Chest").origin
	if _unburnt.is_empty() and share < 0.5:
		_unburnt.assign(rig.joints.keys())
		for i in _skin.mesh.get_surface_count():
			var old := _skin.get_active_material(i)
			var ash := BURN.duplicate() as ShaderMaterial
			if old is StandardMaterial3D:
				ash.set_shader_parameter(&"albedo_color", (old as StandardMaterial3D).albedo_color)
			_skin.set_surface_override_material(i, ash)
	var stands := lerpf(WHOLE + 2.0, 0.0, share)
	ShaderParams.set_param(_skin, &"heart", heart)
	ShaderParams.set_param(_skin, &"left", stands)
	var reached := PackedVector3Array()
	for bone in _unburnt.duplicate():
		var at := rig.place(bone).origin
		if at.distance_to(heart) > stands:
			_unburnt.erase(bone)
			reached.append(to_global(at))
	return reached
#endregion


func _process(delta: float) -> void:
	if _boss != null and ((_boss.is_dead and not plays_dead) or TimeManager.is_paused):
		return
	_move_on(delta * TimeManager.arena_scale_for(self))


func _move_on(delta: float) -> void:
	_clock += delta
	_measure_speed(delta)
	_rise(delta)
	_time_motion(delta)
	_come_round(delta)
	_walk(delta)
	_fidget(delta)
	_watch(delta)
	_goal.clear()
	for bone in TURNED + PLACED:
		_goal[bone] = Vector3.ZERO
	var wing := _at_ease()
	wing = _blend_motion(wing)
	_spring_all(delta, wing)
	_pose()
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
	_old_left = move_toward(_old_left, 0.0, delta / 0.18)
	if _motion == &"":
		return
	_seconds += delta
	# While it winds up it goes by the boss's clock, which a slow or a stop may hold back.
	if _boss != null and _boss.pose_wind > 0.0 and _boss.pose_wind < 1.0 and _blown == INF:
		_seconds = _boss.pose_wind * _wind
	var motion := DragonMotions.MOTIONS[_motion]
	var over := DragonMotions.last_key(_motion, _wind, _blown) + (motion["hold"] as float) + _sustain
	if motion.has("release"):
		over += motion["release"][0]
	if _seconds > over and not motion.get("stays", false):
		_let_go = true
	if _let_go and (_seconds > over or _blown == INF or motion.get("stays", false)):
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
## Fills in what it does by itself and returns the wings.
func _at_ease() -> Vector3:
	var ground := _on_ground()
	var walk := clampf(_speed / 1.5, 0.0, 1.0) * ground
	var tired := (_boss.stage - 1) * 0.35 if _boss != null else 0.0
	var breath := sin(_clock * breath_speed * (1.0 + tired * 0.6))
	if breath < 0.0 and _breath_before >= 0.0 and _motion == &"" and ground > 0.5:
		breathed.emit()
	_breath_before = breath
	var still := 1.0 - walk
	# Its weight goes over from one side to the other as it stands.
	var weight := sin(_clock * 0.53) + 0.5 * sin(_clock * 0.31 + 1.0)
	_goal["Step"] += Vector3(weight * 0.12 * still, breath * 0.045 - CROUCH - absf(weight) * 0.03 * still, sin(_clock * 0.37) * 0.06 * still)
	_goal["Lean"] += Vector3(0.0, 0.0, -weight * 1.6 * still)
	_goal["Hips"] += Vector3(0.0, weight * 2.0 * still, weight * 1.6 * still)
	_goal["Chest"] += Vector3(-breath * breath_deg, 0.0, 0.0)
	# The neck lifts with a breath and the head stays level; now and then it cocks its head.
	_goal["Neck1"] += Vector3(breath * 1.3, sin(_clock * 0.37) * 2.5, 0.0)
	_goal["Neck2"] += Vector3(-breath * 0.8, sin(_clock * 0.37 - 0.5) * 2.5, 0.0)
	_goal["Head"] += Vector3(-breath * 0.6, sin(_clock * 0.61) * 2.0, sin(_clock * 0.29) * 4.0 * still)
	_goal["Jaw"] += Vector3(3.0 + maxf(0.0, breath) * (2.5 + tired * 4.0), 0.0, 0.0)
	for i in 5:
		var tail := "Tail%d" % (i + 1)
		_goal[tail] += Vector3(sin(_clock * 0.9 - i * 0.7) * 1.3, sin(_clock * 1.25 - i * 0.65) * tail_sway_deg * 0.42, 0.0)
	for i in 3:
		_goal["Neck%d" % (i + 1)] += Vector3(_look.x, _look.y, 0.0) * 0.25
	_goal["Head"] += Vector3(_look.x, _look.y, 0.0) * 0.25
	# The breast goes with it a little, and leans into the turn.
	_goal["Chest"] += Vector3(0.0, _aim_turn * 0.12, 0.0)
	_goal["Lean"] += Vector3(0.0, _aim_turn * 0.06, -_aim_turn * 0.07)
	_goal["Neck1"] += Vector3(0.0, _aim_turn * 0.26, 0.0)
	_goal["Neck2"] += Vector3(0.0, _aim_turn * 0.26, 0.0)
	_goal["Neck3"] += Vector3(0.0, _aim_turn * 0.18, 0.0)
	_goal["Head"] += Vector3(0.0, _aim_turn * 0.12, 0.0)
	_at_a_walk(walk)
	_into_turns()
	var folded := Vector3(0.03 + 0.035 * breath + 0.06 * walk, 2.5 * breath + sin(_round * TAU * 2.0 + 0.6) * 4.0 * walk, 2.0 * walk)
	return folded.lerp(_in_the_air(1.0 - ground), 1.0 - ground)


## Its spine swings from side to side over the feet that stand, the shoulders against the hips; the neck takes the swing
## out again so that the head goes level, the tail hands it on and makes it larger.
func _at_a_walk(walk: float) -> void:
	if walk <= 0.0:
		return
	var at := _round * TAU
	var side := sin(at)
	var twice := cos(at * 2.0)
	_goal["Step"] += Vector3(-sin(at - 0.35) * 0.2, twice * 0.09 - 0.05, sin(at * 2.0 + 0.8) * 0.08) * walk
	_goal["Lean"] += Vector3(2.0 + sin(at * 2.0 + 0.5) * 1.4, 0.0, sin(at - 0.2) * 3.2) * walk
	_goal["Chest"] += Vector3(-1.0 + twice * 1.5, cos(at + 0.2) * 8.0, -sin(at) * 4.0) * walk
	_goal["Hips"] += Vector3(twice * 1.2, cos(at - 0.5) * -9.0, sin(at - 0.6) * 5.0) * walk
	_goal["Neck1"] += Vector3(7.0 + sin(at * 2.0 - 0.6) * 3.2, -cos(at - 0.1) * 6.0, side * 1.5) * walk
	_goal["Neck2"] += Vector3(-1.0 - sin(at * 2.0 - 1.1) * 3.0, -cos(at - 0.5) * 3.5, 0.0) * walk
	_goal["Neck3"] += Vector3(sin(at * 2.0 - 1.6) * 2.2, cos(at - 0.9) * 2.5, 0.0) * walk
	_goal["Head"] += Vector3(-6.0 - sin(at * 2.0 - 2.0) * 2.4, cos(at - 1.0) * 2.0, side * 2.0) * walk
	for i in 5:
		_goal["Tail%d" % (i + 1)] += Vector3(sin(at * 2.0 - i * 0.8) * 1.6, cos(at - 0.7 - i * 0.62) * (5.0 + i * 1.6), 0.0) * walk


## The head goes into a turn first and the end of the tail last; it leans back as it stops and forward as it sets off.
func _into_turns() -> void:
	# A motion says itself where the tail and the neck go.
	var turn := clampf(_yaw_speed, -2.6, 2.6) * (1.0 - 0.8 * _weight)
	var ground := _on_ground()
	_goal["Chest"] += Vector3(0.0, turn * 6.0, 0.0)
	_goal["Hips"] += Vector3(0.0, -turn * 8.0, 0.0)
	for i in 3:
		_goal["Neck%d" % (i + 1)] += Vector3(0.0, turn * 5.0, turn * 1.5)
	_goal["Head"] += Vector3(0.0, turn * 3.0, turn * 3.0)
	for i in 5:
		_goal["Tail%d" % (i + 1)] += Vector3(0.0, -turn * (5.0 + i * 1.8), 0.0)
	var pushed := (_go - _went).limit_length(3.0)
	_goal["Lean"] += Vector3(pushed.z * 3.4, 0.0, turn * -3.4 - pushed.x * 2.5) * ground
	_goal["Step"] += Vector3(turn * 0.07, -absf(pushed.z) * 0.05, -pushed.z * 0.11) * ground
	_goal["Neck1"] += Vector3(pushed.z * 2.4, 0.0, 0.0) * ground


## Small things of its own while it stands: a flick of the tail, a shake of the wings, a snort, a roll of the neck.
func _fidget(delta: float) -> void:
	if _motion != &"" or _speed > 0.6 or _on_ground() < 0.9:
		_to_fidget = maxf(_to_fidget, 1.2)
		return
	_to_fidget -= delta
	if _to_fidget > 0.0:
		return
	_to_fidget = randf_range(FIDGET.x, FIDGET.y)
	var side := 1.0 if randf() < 0.5 else -1.0
	match randi() % 4:
		0:
			for i in range(2, 6):
				jolt("Tail%d" % i, Vector3(20.0, side * 34.0 * i, 0.0))
		1:
			_wing_speed += Vector3(0.9, 95.0, 0.0)
			_wing_own_speed["L"] += Vector3(60.0, 40.0, 0.0)
			_wing_own_speed["R"] += Vector3(-40.0, 40.0, 0.0)
		2:
			jolt("Head", Vector3(150.0, side * 60.0, side * 90.0))
			jolt("Jaw", Vector3(260.0, 0.0, 0.0))
			jolt("Chest", Vector3(-40.0, 0.0, 0.0))
		3:
			jolt("Neck1", Vector3(-50.0, side * 60.0, 0.0))
			jolt("Neck2", Vector3(40.0, side * 50.0, side * 60.0))
			jolt("Head", Vector3(-30.0, -side * 40.0, side * 130.0))


## It hangs under its wings: up as they come down, tipped on the way it goes, rolled into its turns.
func _in_the_air(share: float) -> Vector3:
	if share <= 0.0:
		return Vector3.ZERO
	var beat := _clock * TAU * beats_a_second
	# Down fast, up slowly and half shut.
	var turned := beat + 0.45 * sin(beat)
	var up := cos(turned)
	if up < 0.4 and _beat_before >= 0.4 and share > 0.5:
		flapped.emit()
	_beat_before = up
	var going := clampf(_speed / 7.0, 0.0, 1.0)
	_goal["Step"] += Vector3(sin(_clock * 0.71) * 0.22, -sin(turned - 0.5) * 0.36 + sin(_clock * 0.43) * 0.12, sin(_clock * 0.57 + 1.0) * 0.18) * share
	_goal["Chest"] += Vector3(sin(turned + 0.3) * 3.0, 0.0, 0.0) * share
	_goal["Hips"] += Vector3(-sin(turned - 0.5) * 4.0, 0.0, 0.0) * share
	_goal["Lean"] += Vector3(-10.0 + going * 20.0 + sin(turned) * 2.5 - clampf(_climb, -3.0, 3.0) * 3.0, 0.0, clampf(-_yaw_speed * 9.0, -24.0, 24.0)) * share
	_goal["Neck1"] += Vector3(-4.0 - going * 6.0, 0.0, 0.0) * share
	_goal["Neck2"] += Vector3(4.0 - sin(turned) * 2.0, 0.0, 0.0) * share
	_goal["Head"] += Vector3(8.0 - going * 8.0, 0.0, 0.0) * share
	for i in 5:
		_goal["Tail%d" % (i + 1)] += Vector3((2.0 - going * 1.5) * (1.0 if i < 2 else -1.0) + sin(turned - 0.8 - i * 0.6) * 4.0, clampf(_yaw_speed * 6.0, -14.0, 14.0), 0.0) * share
	return Vector3(1.0 - 0.22 * maxf(0.0, -sin(turned)), up * (beat_up_deg if up > 0.0 else beat_down_deg), 4.0 + going * 8.0 - sin(turned) * 5.0)


## Turns its head after the one it fights.
func _watch(delta: float) -> void:
	var wanted := Vector2.ZERO
	var target: Node3D = _boss.current_target if _boss != null else null
	if is_instance_valid(target) and target.is_inside_tree() and _boss.is_inside_tree() and not _boss.is_dead:
		var to := to_local(target.global_position + Vector3.UP) - Vector3(0.0, 5.2, 3.0)
		var aside := rad_to_deg(atan2(to.x, to.z))
		if absf(aside) < 130.0:
			wanted = Vector2(clampf(rad_to_deg(atan2(-to.y, maxf(Vector2(to.x, to.z).length(), 1.0))) - 12.0, -8.0, MOST_LOOK.x), clampf(aside, -MOST_LOOK.y, MOST_LOOK.y))
	# A motion says where the head goes.
	_look = _look.lerp(wanted * (1.0 - _weight * 0.85) if _aim == INF else Vector2.ZERO, minf(1.0, delta * 3.5))
	_turn_to_aim(delta)


## Turns the neck until the head points where it is told: it is bent, so how far each part must turn is found by looking.
func _turn_to_aim(delta: float) -> void:
	if _aim == INF:
		_aim_turn = lerpf(_aim_turn, 0.0, minf(1.0, delta * 5.0))
		return
	var ahead := rig.place("Head").basis.z
	var off := wrapf(_aim - rad_to_deg(atan2(ahead.x, ahead.z)), -180.0, 180.0)
	_aim_turn = clampf(_aim_turn + off * minf(1.0, delta * 9.0), -110.0, 110.0)
#endregion


#region Motion
## The motion as it is this moment, name -> value, Wings among them.
func _motion_now() -> Dictionary[String, Vector3]:
	var out: Dictionary[String, Vector3] = {}
	var tracks := DragonMotions.tracks_of(_motion)
	var motion := DragonMotions.MOTIONS[_motion]
	var end := DragonMotions.last_key(_motion, _wind, _blown) + _sustain
	for bone: String in tracks:
		var seconds := _seconds - (LAGS.get(bone, 0.0) as float)
		out[bone] = DragonMotions.value_at(tracks[bone], seconds, _wind, _blown, Vector3.ZERO)
		if motion.has("release") and seconds > end:
			var after: Dictionary = DragonMotions._spelled_out(motion["release"][1])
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
	if now.has("Wings"):
		# The wings go over to the motion's as it begins, whatever they were at.
		wing = wing.lerp(now["Wings"], share * smoothstep(0.0, 0.3, _seconds / _wind))
	_shake(share)
	return wing


## What goes on after the blow trembles with the force that goes through it.
func _shake(share: float) -> void:
	if _sustain <= 0.0 or _blown == INF or _seconds < _blown or _seconds > _blown + _sustain:
		return
	var force := share * (1.0 - smoothstep(_sustain * 0.75, _sustain, _seconds - _blown))
	var hard := 1.0 if _motion == &"roar" else 0.6
	_goal["Neck2"] += Vector3(sin(_clock * 61.0) * 2.4, sin(_clock * 43.0) * 1.8, 0.0) * force * hard
	_goal["Head"] += Vector3(sin(_clock * 53.0) * 2.2, sin(_clock * 71.0) * 2.0, 0.0) * force * hard
	_goal["Chest"] += Vector3(sin(_clock * 47.0) * 1.2, 0.0, 0.0) * force * hard
	if _swings_from != 0.0:
		# The head has swept its way before the body has.
		var swept := lerpf(1.0, -1.0, smoothstep(0.0, 1.0, minf((_seconds - _blown) / _sustain * 1.2, 1.0))) * _swings_from
		for i in 3:
			_goal["Neck%d" % (i + 1)] += Vector3(0.0, swept * 9.0, 0.0) * share
#endregion


#region Springs
func _spring_all(delta: float, wing: Vector3) -> void:
	var stage := _stage_of_motion()
	for bone in _goal:
		var pace := PACE[stage]
		if bone.begins_with("Tail"):
			pace = TAIL_PACE[stage]
		elif bone == "Jaw":
			pace = JAW_PACE[stage]
		elif bone.begins_with("Hand") or bone.begins_with("Paw"):
			pace = PACE[stage] * Vector2(1.2, 1.35)
		elif bone == "Step":
			pace = PACE[stage] * Vector2(0.85, 1.15)
		var moved := _sprung(_now[bone], _speed_of[bone], _goal[bone], pace, delta)
		_now[bone] = moved[0]
		_speed_of[bone] = moved[1]
	# In the air it is the beat that drives them, not the pose.
	var pace := WING_PACE[stage] if _motion != &"" else WING_PACE[2].lerp(Vector2(20.0, 0.9), 1.0 - _on_ground())
	var moved := _sprung(_wing, _wing_speed, wing, pace, delta)
	_wing = moved[0]
	_wing_speed = moved[1]
	var walk := _tread_share * _on_ground()
	for side in BlackDragonRig.SIDES:
		var way := 1.0 if side == "L" else -1.0
		# The shoulder under it goes up and down with the foot of its side; the inner wing of a turn is drawn in.
		var own := Vector3(way * sin(_round * TAU - 0.5) * 6.0 * walk + sin(_clock * 0.83 + way) * 1.6 - way * _yaw_speed * 5.0,
				way * cos(_round * TAU) * 4.5 * walk + sin(_clock * 0.67 - way) * 1.4 + absf(_yaw_speed) * 3.0, 0.0)
		var at := _sprung(_wing_own[side], _wing_own_speed[side], own, Vector2(9.0, 0.38), delta)
		_wing_own[side] = at[0]
		_wing_own_speed[side] = at[1]
	var steps := _steps(delta)
	for i in steps:
		var step := minf(delta, SPRING_STEP * 12.0) / steps
		_drag_speed.x += ((_wing.y - _drag.x) * 620.0 - _drag_speed.x * 30.0) * step
		_drag.x += _drag_speed.x * step
		_drag_speed.y += ((_drag.x - _drag.y) * 380.0 - _drag_speed.y * 21.0) * step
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


## The shade without a boss is always on the wing.
func _on_ground() -> float:
	return super() if _boss != null else 0.0


## The boss may turn in an instant; the body comes round after it, gathers speed and slows down again.
func _come_round(delta: float) -> void:
	var parent := get_parent() as Node3D
	if parent == null or not is_inside_tree():
		return
	var facing := parent.global_rotation.y
	if _facing_shown == INF or delta <= 0.0:
		_facing_shown = facing
		return
	var pace := TURN_PACE.y if _motion != &"" else TURN_PACE.x
	var steps := _steps(delta)
	for i in steps:
		var step := minf(delta, SPRING_STEP * 12.0) / steps
		_turn_speed += (angle_difference(_facing_shown, facing) * pace * pace - _turn_speed * 2.0 * pace) * step
		_facing_shown = wrapf(_facing_shown + _turn_speed * step, -PI, PI)
	rotation.y = angle_difference(facing, _facing_shown)
	_yaw_speed = lerpf(_yaw_speed, clampf(_turn_speed, -6.0, 6.0), minf(1.0, delta * 9.0))


## Metres a second it goes over the ground, as its body faces.
func _measure_way(delta: float) -> void:
	var body := _walker()
	if body == null or delta <= 0.0:
		return
	var place := body.global_position * Vector3(1.0, 0.0, 1.0)
	var moved := (place - _place) / delta if _place.is_finite() else Vector3.ZERO
	_place = place
	if moved.length() < JUMP_SPEED:
		_go = _go.lerp(moved.rotated(Vector3.UP, -_facing_shown if _facing_shown != INF else 0.0), minf(1.0, delta * 11.0))
	_went = _went.lerp(_go, minf(1.0, delta * 2.8))


## A foot that stands goes back under the body just as the body goes over it: straight, aside, and round in a turn.
func _walk(delta: float) -> void:
	_measure_way(delta)
	var mean := 0.0
	var ways: Dictionary[String, Vector3] = {}
	for foot in FEET:
		var at := rig.joints[("Hand" if foot.begins_with("Arm") else "Foot") + foot.right(1)]
		ways[foot] = _go + Vector3(_turn_speed * at.z, 0.0, -_turn_speed * at.x)
		mean += ways[foot].length() * 0.25
	var walk := clampf(mean / 1.5, 0.0, 1.0)
	var length := 2.0 * lerpf(REACH.x, REACH.y, walk)
	var rounds := minf(mean * STANDS / length, 2.4)
	_round = fposmod(_round + rounds * delta, 1.0)
	_tread_share = lerpf(_tread_share, walk, minf(1.0, delta * 10.0))
	for foot in FEET:
		# As it stops the feet stay where they are.
		if mean > 0.12:
			_tracks[foot] = _tracks[foot].slerp(ways[foot].normalized(), minf(1.0, delta * 14.0)) if ways[foot].length() > 0.05 else _tracks[foot]
			_reach_of[foot] = lerpf(_reach_of[foot], minf(ways[foot].length() * STANDS / (2.0 * maxf(rounds, 0.05)), MOST_REACH), minf(1.0, delta * 14.0))
		var down := fposmod(_round + FEET[foot], 1.0) < STANDS
		if down and _down.get(foot, true) == false and walk > 0.35 and _on_ground() > 0.8:
			_take_weight(foot, walk)
			stepped.emit(_marks_of[foot].global_position * Vector3(1.0, 0.0, 1.0))
		_down[foot] = down


## Its weight comes down on a foot: the body gives over it, and what hangs on the body shakes.
func _take_weight(foot: String, walk: float) -> void:
	var side := 1.0 if foot.ends_with("L") else -1.0
	jolt("Step", Vector3(side * 0.25, -1.15, 0.0) * walk)
	if foot.begins_with("Arm"):
		jolt("Chest", Vector3(26.0, 0.0, -side * 24.0) * walk)
		jolt("Neck1", Vector3(24.0, 0.0, 0.0) * walk)
		jolt("Head", Vector3(-16.0, 0.0, 0.0) * walk)
		_wing_own_speed[foot.right(1)] += Vector3(-46.0, 18.0, 0.0) * walk
	else:
		jolt("Hips", Vector3(-18.0, 0.0, -side * 26.0) * walk)
		jolt("Tail2", Vector3(22.0, 0.0, 0.0) * walk)
		jolt("Tail4", Vector3(-26.0, 0.0, 0.0) * walk)


## Where a foot is in its round against where it rests, and in w the degrees it is tipped on its toes.
func _tread(foot: String) -> Vector4:
	var way := _tracks[foot] * _reach_of[foot]
	var at := fposmod(_round + FEET[foot], 1.0)
	if at < STANDS:
		var stood := at / STANDS
		var spot := way * lerpf(1.0, -1.0, stood)
		return Vector4(spot.x, 0.0, spot.z, 34.0 * smoothstep(0.66, 1.0, stood) * _tread_share)
	var share := (at - STANDS) / (1.0 - STANDS)
	# Up at once, along, and down on the ground from a little beyond.
	var on := way * (lerpf(-1.0, 1.0, smoothstep(0.0, 0.9, share)) + 0.1 * sin(PI * smoothstep(0.55, 1.0, share)))
	var high := pow(sin(PI * pow(share, 0.8)), 0.85) * (step_height + 0.3) * _tread_share
	return Vector4(on.x, high, on.z, lerpf(46.0, -22.0, smoothstep(0.1, 0.85, share)) * (1.0 - smoothstep(0.9, 1.0, share)) * _tread_share)
#endregion


#region The skeleton
func _pose() -> void:
	rig.shift(_now["Step"])
	rig.turn("Body", _now["Lean"])
	for bone in TURNED:
		if bone != "Lean":
			rig.turn(bone, _now[bone])
	_clear_tail()
	var breath := 1.0 + breath_swell * sin(_clock * breath_speed) + _filled()
	rig.swell("Chest", Vector3(breath, 1.0 + (breath - 1.0) * 0.6, 1.0))
	var ground := _on_ground()
	var body := rig.place("Body")
	var lean := body.basis.orthonormalized()
	for side in BlackDragonRig.SIDES:
		var own := _wing_own[side]
		rig.spread(side, _wing.x, Vector3(_wing.y + own.x, _drag.x + own.x * 1.3, _drag.y + own.x * 1.7), _wing.z + own.y,
				Vector2(_clock * 1.9 + (0.0 if side == "L" else 1.3), 2.2 + 0.05 * _wing_speed.length()))
		_plant_hand(side, ground, body, lean)
		_plant_foot(side, ground, body, lean)
	for spot in MARKS:
		_marks_of[spot].transform = rig.place(MARKS[spot][0]).translated_local(MARKS[spot][1])


## Holds the tail up out of the ground when the body leans back or sinks.
func _clear_tail() -> void:
	var up := maxf(-_now["Lean"].x, 0.0) * TAIL_LEVEL
	for i in 4:
		var bones: Array[String] = ["Tail1", "Tail2", "Tail3", "Tail4", "Tail5"]
		for bone in bones:
			rig.turn(bone, _now[bone] + Vector3(up * (1.0 if bone < "Tail4" else 0.0), 0.0, 0.0))
		var low := minf(rig.place("Tail4").origin.y, minf(rig.place("Tail5").origin.y, (rig.place("Tail5") * Vector3(0.0, 0.6, -1.9)).y)) + _lift
		if low >= TAIL_CLEAR:
			return
		up += clampf((TAIL_CLEAR - low) * 7.0, 1.0, 9.0)


## How much its breast is filled for a breath or a roar.
func _filled() -> float:
	if _motion != &"breath" and _motion != &"roar" and _motion != &"nova":
		return 0.0
	if _blown < INF:
		return 0.07 * (1.0 - smoothstep(0.0, maxf(_sustain, 0.2), _seconds - _blown))
	return 0.07 * smoothstep(0.2, 0.9, _seconds / _wind)


func _plant_hand(side: String, ground: float, body: Transform3D, lean: Basis) -> void:
	var out := 1.0 if side == "L" else -1.0
	var rest := rig.joints["Hand" + side]
	var tread := _tread("Arm" + side)
	var stands := rest + Vector3(tread.x, tread.y, tread.z) + _now["Hand" + side]
	var turned := _now["Paw" + side] + Vector3(tread.w, 0.0, 0.0)
	var hangs := body * (rest - rig.joints["Body"] + TUCKED_HAND * Vector3(out, 1.0, 1.0) + _now["Hand" + side] * 0.6 + _dangle(out, 0.0))
	var flat := Quaternion.from_euler(turned * (PI / 180.0))
	var limp := lean.get_rotation_quaternion() * Quaternion.from_euler((TUCKED_PAW + _now["Paw" + side]) * (PI / 180.0))
	rig.reach(side, hangs.lerp(stands, ground), Basis(limp.slerp(flat, ground)))


## What its legs swing by in the air: after the beat, the way it goes and its turns, each on its own.
func _dangle(out: float, behind: float) -> Vector3:
	var beat := _clock * TAU * beats_a_second - 1.2 - behind + out * 0.35
	return Vector3(-_yaw_speed * 0.22 + sin(_clock * 0.9 + out) * 0.05, sin(beat) * 0.2, -clampf(_go.z, -4.0, 6.0) * 0.07 + cos(beat) * 0.14)


func _plant_foot(side: String, ground: float, body: Transform3D, lean: Basis) -> void:
	var out := 1.0 if side == "L" else -1.0
	var rest := rig.joints["Foot" + side]
	var tread := _tread("Leg" + side)
	# Its heels come off the ground as the body goes ahead of them.
	var pulled := maxf(_now["Step"].z, 0.0) * 14.0 * ground
	var stands := rest + Vector3(tread.x, tread.y, tread.z)
	var hangs := body * (rest - rig.joints["Body"] + TUCKED_FOOT * Vector3(out, 1.0, 1.0) + _dangle(out, 0.9))
	var flat := Quaternion.from_euler(Vector3(deg_to_rad(tread.w * 0.6), 0.0, 0.0))
	var limp := lean.get_rotation_quaternion() * Quaternion.from_euler(TUCKED_PAW * (PI / 180.0))
	rig.step(side, hangs.lerp(stands, ground), Basis(limp.slerp(flat, ground)), pulled)
#endregion


func _shine(delta: float) -> void:
	for part in _lights:
		var goal := _light_goal[part]
		_light[part] = move_toward(_light[part], goal, delta / (LIGHT_IN if goal > _light[part] else LIGHT_OUT))
		var mesh := _lights[part]
		mesh.visible = _light[part] > 0.01
		if mesh.visible:
			ShaderParams.set_param(mesh, &"power", _light[part])
			ShaderParams.set_param(mesh, &"clock", _clock)
