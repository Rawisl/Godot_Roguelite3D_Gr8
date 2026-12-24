class_name ShadowDragonModel
extends DemonBossModel
## The Shadow Dragon on its skeleton (ShadowDragonRig). Under everything it breathes, keeps its head on the commander with
## the neck coming after, winds its tail and crouches when the commander is near. It walks like a hunting cat (DragonGait): the
## feet stay where they are put down, the shoulder blades rise over the foot that bears it, the spine bends from side to
## side and the tail comes after. Over that it plays the motion of a pose (ShadowDragonMotions): act() winds one up, strike()
## lets it go. dive() and emerge() take it through the ground a part at a time, shatter() and gather() take it apart into
## splinters and put it together.
## Under a false copy it moves the same on a clock of its own, but has no eyes, dull spines and hardly any light on it.

## A foot was put down there, in the world.
signal stepped(at: Vector3)
## Its wings have been thrown open, or are folding.
signal wings_moved(open: bool)

const LIGHT_LOOK := preload("res://art/vfx/demon/looks/shadow.tres")
const DOUBLE_HIDE := preload("res://art/materials/shadow_dragon_double_hide.tres")
const DOUBLE_SPINE := preload("res://art/materials/shadow_dragon_double_spine.tres")
const TURNED: Array[String] = ["Lean", "Chest", "Hips", "Neck1", "Neck2", "Neck3", "Neck4", "Head", "Jaw", "Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6"]
const PLACED: Array[String] = ["Step", "HandL", "HandR", "FootL", "FootR", "PawL", "PawR", "Curl"]
const TAILS := 6
const NECKS := 4
## Seconds a part comes after the start of a motion: the body first, the end of the tail last.
const LAGS: Dictionary[String, float] = {
	"Chest": 0.015, "Neck1": 0.0, "Neck2": 0.02, "Neck3": 0.035, "Neck4": 0.045, "Head": 0.05,
	"Tail1": 0.02, "Tail2": 0.05, "Tail3": 0.08, "Tail4": 0.11, "Tail5": 0.14, "Tail6": 0.17,
}
## How fast a spring answers (rounds of it in 2 PI seconds) and how soon it is still (1 at once): winding up, striking, at
## rest.
const PACE: Array[Vector2] = [Vector2(19.0, 0.95), Vector2(50.0, 0.68), Vector2(9.0, 0.7)]
const TAIL_PACE: Array[Vector2] = [Vector2(12.0, 0.8), Vector2(26.0, 0.5), Vector2(6.0, 0.4)]
## Metres a shoulder and a hip slide ahead with a foot that reaches, and rise over one that bears the body.
const SHOULDER := Vector2(0.17, 0.2)
const HIP := Vector2(0.1, 0.09)
## A turn of the body faster than this many radians in a frame is one it was put in: the picture swings after it.
const SNAP_TURN := 0.12
const JAW_PACE: Array[Vector2] = [Vector2(16.0, 0.9), Vector2(75.0, 0.75), Vector2(12.0, 0.8)]
const WING_PACE: Array[Vector2] = [Vector2(12.0, 0.85), Vector2(24.0, 0.62), Vector2(7.0, 0.7)]
## The longest step a spring is reckoned in, in seconds; a copy goes by longer ones.
const SPRING_STEP := 0.008
const DOUBLE_STEP := 0.017
## Metres it stands lower than with its legs straight.
const CROUCH := 0.22
## Metres every part of its tail stays over the ground.
const TAIL_CLEAR := 0.35
## Degrees its head turns after the commander at most, up or down and aside; how fast the head goes there, and how much
## slower each part of the neck is than the one before it.
const MOST_LOOK := Vector2(24.0, 60.0)
const LOOK_PACE := 7.0
const LOOK_DRAG := 0.72
## Metres from the commander it begins to stalk at, and at which it is all the way down.
const STALK := Vector2(11.0, 6.0)
## Metres down that put all of it under the ground, and how much of a dive one part of it takes.
const UNDER := 7.0
## Share of an aim each part from the breast up takes: together they turn the mouth all of it.
const AIM_SHARES: Dictionary[String, float] = {"Neck1": 0.27, "Neck2": 0.21, "Neck3": 0.17, "Neck4": 0.14, "Head": 0.21}
## Where its feet hang in the air, metres from where they stand under the body, and how the paws hang.
const TUCKED_HAND := Vector3(0.0, 0.95, -0.9)
const TUCKED_FOOT := Vector3(0.0, 0.8, -1.7)
const TUCKED_PAW := Vector3(70.0, 0.0, 0.0)
const DIVE_BAND := 0.42
## When each part goes in, 0 first to 1 last: the head leads and the tail comes last.
const GOES_IN: Dictionary[String, float] = {
	"Head": 0.0, "Neck4": 0.06, "Neck3": 0.12, "Neck2": 0.19, "Neck1": 0.27, "Chest": 0.38, "Body": 0.48, "Hips": 0.58,
	"Tail1": 0.66, "Tail2": 0.73, "Tail3": 0.8, "Tail4": 0.87, "Tail5": 0.94, "Tail6": 1.0, "HandL": 0.4, "HandR": 0.5, "FootL": 0.62, "FootR": 0.72,
}
## When each part comes out: the back with its spines, the neck and head, the front feet, then the rest.
const COMES_OUT: Dictionary[String, float] = {
	"Chest": 0.0, "Body": 0.05, "Hips": 0.2, "Neck1": 0.12, "Neck2": 0.2, "Neck3": 0.27, "Neck4": 0.33, "Head": 0.38,
	"Tail1": 0.35, "Tail2": 0.48, "Tail3": 0.6, "Tail4": 0.72, "Tail5": 0.86, "Tail6": 1.0, "HandL": 0.5, "HandR": 0.56, "FootL": 0.62, "FootR": 0.68,
}
## Places on its body others hang things on, from the bone they are on.
const MARKS: Dictionary[String, Array] = {
	"Body": ["Body", Vector3.ZERO], "Head": ["Head", Vector3.ZERO], "Jaw": ["Jaw", Vector3.ZERO], "Mouth": ["Head", Vector3(0.0, -0.4, 1.75)],
	"Neck": ["Neck3", Vector3.ZERO], "ArmL": ["HandL", Vector3(0.0, 0.0, 0.7)], "ArmR": ["HandR", Vector3(0.0, 0.0, 0.7)], "LegL": ["FootL", Vector3.ZERO], "LegR": ["FootR", Vector3.ZERO],
	"Tail": ["Tail3", Vector3.ZERO], "TailEnd": ["Tail6", Vector3(0.0, 0.3, -1.0)], "WingL": ["WingHandL", Vector3.ZERO], "WingR": ["WingHandR", Vector3.ZERO],
	"TipL": ["Tip2L", Vector3(1.4, 0.2, -1.6)], "TipR": ["Tip2R", Vector3(-1.4, 0.2, -1.6)], "Back": ["Chest", Vector3(0.0, 1.1, -0.4)],
}
## Where shadow comes off it all the time, and how many puffs of it are in the air: fewer round a copy.
const AURA_FROM: Array[String] = ["Back", "Tail", "Neck", "TailEnd", "WingL", "WingR"]
const AURA := 16
const DOUBLE_AURA := 6
const DOUBLE_LOOK := preload("res://entities/enemy/demon/boss/shadow_dragon/shadow_double_look.tres")
## Seconds the lights of a part take to come up and to go out.
const LIGHT_IN := 0.16
const LIGHT_OUT := 0.35
## How much of the light on its spines is left in its eclipse.
const DARK_SPINE_LIGHT := 0.45

@export_group("At rest")
@export var breath_speed: float = 1.7
@export var breath_deg: float = 1.5
## Share its breast swells by with a breath.
@export var breath_swell: float = 0.025
## Degrees each part of the tail lies curled by while it does nothing.
@export var tail_curl_deg: float = 13.0
## How much of the light on its spines shows all the time, so the true one is told from far off.
@export_range(0.0, 1.0) var spine_light: float = 0.65
@export_group("In the air")
## Rounds of its wings in a second, and the degrees they go up and down by.
@export var beats_a_second: float = 1.05
@export var beat_up_deg: float = 36.0
@export var beat_down_deg: float = 28.0
@export_group("In the dark it made")
## [open, degrees raised, degrees drawn back] of its wings while its eclipse lasts.
@export var eclipse_wings := Vector3(0.85, 16.0, 0.0)

var rig: ShadowDragonRig

var _double: ShadowDouble
var _dragon: ShadowDragon
var _goal: Dictionary[String, Vector3] = {}
var _now: Dictionary[String, Vector3] = {}
var _speed_of: Dictionary[String, Vector3] = {}
## The wings [open, raised, swept] and what drags behind: the forearm and the hand.
var _wing := Vector3.ZERO
var _wing_speed := Vector3.ZERO
var _is_spread := false
var _drag := Vector2.ZERO
var _drag_speed := Vector2.ZERO

var _motion: StringName = &""
var _seconds := 0.0
var _wind := 1.0
var _blown := INF
## Seconds it goes on in the pose of the blow, trembling.
var _sustain := 0.0
## 1 in the motion, falling to 0 as it comes out of it.
var _weight := 0.0
var _let_go := false
## A motion it was still coming out of when the next began: how it stood then, and how much of it is left.
var _old: Dictionary[String, Vector3] = {}
var _old_wing := Vector3.ZERO
var _old_left := 0.0

var _marks_of: Dictionary[String, Node3D] = {}
var _gait: DragonGait
## What the walk adds to each part this frame, past the springs: they would smooth it away.
var _live: Dictionary[String, Vector3] = {}
## Metres a second it moves over the ground, smoothed, and how fast that grows.
var _going := Vector3.ZERO
var _push := 0.0
## Radians a second it turns, smoothed; its yaw a frame ago, and what the picture is still behind a turn it was put in.
var _turning := 0.0
var _yaw := INF
var _behind := 0.0
var _place_before := Vector3.INF
## How the body has been pressed down by its own feet: metres, and metres a second.
var _sunk := 0.0
var _sunk_speed := 0.0
## Where the head looks, and each part of the neck from the head down.
var _looks: Array[Vector2] = []
var _stalk := 0.0
## Degrees its mouth is turned aside while it breathes.
var _aim := 0.0
var _dread := 0.0

## How far it is into the ground, 0 to 1, which way it goes, and the seconds that takes; 0 when it does not move.
var _dive := 0.0
var _dive_to := 0.0
var _dive_time := 0.0
var _order: Dictionary[String, float] = GOES_IN
var _drops: Dictionary[String, float] = {}
var _gone := 0.0
var _gone_to := 0.0
var _gone_time := 0.0
var _is_unmade := false

var _lights: Dictionary[String, MeshInstance3D] = {}
var _light: Dictionary[String, float] = {}
var _light_goal: Dictionary[String, float] = {}
var _skin: MeshInstance3D
var _eyes: Node3D
var _gems: MeshInstance3D
var _aura: UmbraSmoke


func _ready() -> void:
	super()
	var node := get_parent()
	while node != null and not node is ShadowDouble:
		node = node.get_parent()
	_double = node as ShadowDouble
	_dragon = _boss as ShadowDragon
	rig = ShadowDragonRig.new(find_child("Skeleton3D", true, false) as Skeleton3D)
	for bone in TURNED + PLACED:
		_now[bone] = Vector3.ZERO
		_speed_of[bone] = Vector3.ZERO
	_gait = DragonGait.new({"ArmL": rig.joints["HandL"], "ArmR": rig.joints["HandR"], "LegL": rig.joints["FootL"], "LegR": rig.joints["FootR"]}, TAILS)
	_gait.height = step_height + 0.3
	_gait.landed.connect(_on_foot_landed)
	for bone in GOES_IN:
		_drops[bone] = 0.0
	for i in NECKS + 1:
		_looks.append(Vector2.ZERO)
	for mark_name in MARKS:
		var spot := Marker3D.new()
		spot.name = mark_name
		add_child(spot)
		_marks_of[mark_name] = spot
	_skin = find_child("Skin", true, false) as MeshInstance3D
	for part: String in ["Veins", "Ridge", "Claws", "Maw"]:
		_dress_light(part, find_child(part, true, false) as MeshInstance3D)
	_gems = find_child("Gems", true, false) as MeshInstance3D
	_eyes = find_child("Eyes", true, false) as Node3D
	# The dark leaves them alone, whether they are there or not.
	_eyes.add_to_group(DarkVeil.SHOWN_GROUP)
	_eyes.visible = _double == null
	if _double != null:
		_dress_double()
	_light_goal["Ridge"] = _resting_light("Ridge")
	_clock = randf() * 10.0
	_move_on(0.0)


func _dress_light(part: String, mesh: MeshInstance3D) -> void:
	mesh.visible = false
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	LIGHT_LOOK.paint(mesh)
	_lights[part] = mesh
	_light[part] = 0.0
	_light_goal[part] = 0.0


func _dress_double() -> void:
	breath_speed *= randf_range(0.7, 0.85)
	tail_sway_deg *= randf_range(0.6, 1.4)
	tail_curl_deg *= -1.0 if randf() < 0.5 else 0.8
	_gems.material_override = DOUBLE_SPINE
	_skin.set_surface_override_material(0, DOUBLE_HIDE)


## The wings fold and open by themselves.
func open_wings(_open: bool) -> void:
	pass


## A place on its body that moves with it: see MARKS.
func mark(at: String) -> Node3D:
	return _marks_of[at]


#region Being told
## Winds up a motion over seconds. A blow goes on for sustain seconds after it falls.
func act(motion: StringName, seconds: float, sustain: float = 0.0) -> void:
	if not ShadowDragonMotions.MOTIONS.has(motion):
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
	# It is thrown open by itself once it is out of the ground.
	if _motion == &"emerge":
		return
	if _motion == &"" or _blown < INF or (ShadowDragonMotions.MOTIONS[_motion]["blow"] as Array).is_empty():
		return
	_blown = _seconds


## Comes out of the motion now, whatever is left of it.
func let_go() -> void:
	_let_go = true


## Turns its mouth so many degrees off the way it faces, to its left with a positive one.
func aim(degrees: float) -> void:
	_aim = degrees


## The breath in it is spent: it does not go on with the pose of it.
func breathe_out() -> void:
	if _blown < INF:
		_sustain = minf(_sustain, maxf(_seconds - _blown, 0.0))


## Goes into the ground over seconds, the head first.
func dive(seconds: float) -> void:
	_order = GOES_IN
	_dive_to = 1.0
	_dive_time = maxf(seconds, 0.01)


## Comes out of the ground over seconds, the back first.
func emerge(seconds: float) -> void:
	_order = COMES_OUT
	_dive = 1.0
	_dive_to = 0.0
	_dive_time = maxf(seconds, 0.01)
	act(&"emerge", seconds)


## Comes apart into splinters over seconds, from the feet up or all of it at once.
func shatter(seconds: float, from_feet: bool = false) -> void:
	_set_hide(&"climbs", 1.0 if from_feet else 0.0)
	_gone_to = 1.0
	_gone_time = maxf(seconds, 0.01)


## The splinters come together again.
func gather(seconds: float) -> void:
	_set_hide(&"climbs", 0.0)
	_gone = 1.0
	_gone_to = 0.0
	_gone_time = maxf(seconds, 0.01)


## So many places on its body now, from the end of the tail to the head, for what comes off it.
func spots(count: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var spine := ShadowDragonRig.SPINE
	for i in count:
		var bone := spine[spine.size() - 1 - i * spine.size() / count]
		var wide := 0.35 if bone.begins_with("Tail") or bone.begins_with("Neck") else 0.9
		out.append(global_transform * (rig.place(bone).origin + Vector3(randf_range(-wide, wide), randf_range(-wide, wide), randf_range(-0.6, 0.6))))
	return out


## Dies over seconds: it keeps moving on its own from here, though the boss it belongs to is dead.
func fall(seconds: float) -> void:
	plays_dead = true
	stand_whole()
	_aim = 0.0
	_let_go = false
	act(&"death", seconds)


## Light breaks through its skin, 0 for none to 1 all over.
func crack(share: float) -> void:
	_set_changed(&"cracked", share)


## Comes apart from the end of the tail to the head, 0 whole to 1 gone. The eyes go last.
func unmake(share: float) -> void:
	if share <= 0.0:
		return
	var tail := _marks_of["TailEnd"].global_position
	var head := _marks_of["Mouth"].global_position
	_set_hide(&"along_body", 1.0)
	_set_hide(&"first_end", tail)
	_set_hide(&"last_end", head)
	_gone = share
	_gone_to = share
	_is_unmade = true
	# The light over its wings and spines goes before the skin under it does.
	for part in _light_goal:
		_light_goal[part] = 0.0
	_eyes.visible = _double == null and share < 0.9 and (share < 0.6 or fposmod(_clock * 9.0, 1.0) > share - 0.35)


## A place on it where it is coming apart now.
func unmade_at(share: float) -> Vector3:
	var spine := ShadowDragonRig.SPINE
	var at := clampf((1.0 - share) * (spine.size() - 1), 0.0, spine.size() - 1.001)
	var first := rig.place(spine[int(at)]).origin
	return global_transform * first.lerp(rig.place(spine[int(at) + 1]).origin, fposmod(at, 1.0))


## Whole and on the ground at once: whatever it was in has been cut short.
func stand_whole() -> void:
	_dive = 0.0
	_dive_to = 0.0
	_gone = 0.0
	_gone_to = 0.0
	_aim = 0.0
	breathe_out()
	let_go()


## Lights up the edges of its wings (Veins), the spines (Ridge), the claws (Claws) or its throat (Maw), for as long as it is
## not told otherwise.
func light_up(part: String, strength: float) -> void:
	_light_goal[part] = maxf(strength, _resting_light(part))


func lights_out() -> void:
	for part in _light_goal:
		_light_goal[part] = _resting_light(part)


func _resting_light(part: String) -> float:
	return spine_light if part == "Ridge" and _double == null else 0.0


func _set_hide(param: StringName, value: Variant) -> void:
	ShaderParams.set_param(_skin, param, value)
#endregion


## Smoke hangs round it, left behind as it goes.
func _tend_aura() -> void:
	var body := _walker()
	var wanted := body != null and body.is_inside_tree() and body.visible and _dive <= 0.0 and _gone < 0.5 and not (body as Enemy).is_dead
	if wanted and not is_instance_valid(_aura):
		var from: Array[Node3D] = []
		for spot in AURA_FROM:
			from.append(_marks_of[spot])
		_aura = UmbraSmoke.stream(body.get_parent(), from, AURA if _double == null else DOUBLE_AURA, 1.15, LIGHT_LOOK if _double == null else DOUBLE_LOOK,
				Vector3.UP * 0.35, 1.15, 0.45, 0.55 if _double == null else 0.4)
	elif not wanted and is_instance_valid(_aura):
		_aura.stop()
		_aura = null


func _exit_tree() -> void:
	if is_instance_valid(_aura):
		_aura.stop()


func _process(delta: float) -> void:
	if TimeManager.is_paused or (_boss != null and _boss.is_dead and not plays_dead) or (_double != null and _double.is_dead):
		return
	_move_on(delta * TimeManager.arena_scale_for(self))
	_tend_aura()


func _move_on(delta: float) -> void:
	_clock += delta
	_measure(delta)
	var height := _boss.lift if _boss != null else 0.0
	_lift = lerpf(_lift, height, minf(1.0, delta * (rise_rate if height > _lift else fall_rate)))
	position.y = _lift
	_time_motion(delta)
	_time_change(delta)
	_walk(delta)
	_watch(delta)
	_goal.clear()
	for bone in TURNED + PLACED:
		_goal[bone] = Vector3.ZERO
		_live[bone] = Vector3.ZERO
	_spring_all(delta, _blend_motion(_at_ease()))
	_pose()
	_shine(delta)


#region Time
func _time_motion(delta: float) -> void:
	_old_left = move_toward(_old_left, 0.0, delta / 0.18)
	if _motion == &"":
		return
	_seconds += delta
	# While it winds up it goes by the boss's clock, which a slow or a stop may hold back.
	if _boss != null and _boss.pose_wind > 0.0 and _boss.pose_wind < 1.0 and _blown == INF and _boss.pose == _motion:
		_seconds = _boss.pose_wind * _wind
	if _motion == &"emerge" and _blown == INF and _seconds >= _wind:
		_blown = _seconds
	var motion := ShadowDragonMotions.MOTIONS[_motion]
	var stays: bool = motion.get("stays", false)
	var over := ShadowDragonMotions.last_key(_motion, _wind, _blown) + (motion["hold"] as float) + _sustain
	if motion.has("release"):
		over += motion["release"][0]
	if _seconds > over and not stays:
		_let_go = true
	if _let_go and (_seconds > over or _blown == INF or stays):
		_weight = move_toward(_weight, 0.0, delta / maxf(motion["ease"], 0.05))
		if _weight <= 0.0:
			_motion = &""


## The way through the ground and in and out of splinters.
func _time_change(delta: float) -> void:
	if _dive != _dive_to:
		_dive = move_toward(_dive, _dive_to, delta / _dive_time)
	_set_changed(&"sinking", 1.0 if _dive > 0.0 else 0.0)
	if _gone != _gone_to:
		_gone = move_toward(_gone, _gone_to, delta / _gone_time)
	_set_changed(&"gone", _gone)
	_gems.visible = _gone < (0.12 if _is_unmade else 0.5)
	if not _is_unmade:
		_eyes.visible = _double == null and _gone < 0.6


## Writes a value of the skin only when it is another than before: a write goes to every material of it.
func _set_changed(param: StringName, value: float) -> void:
	if _skin.get_meta(param, 0.0) == value:
		return
	_skin.set_meta(param, value)
	_set_hide(param, value)


## 0 winding up, 1 striking, 2 at rest.
func _stage_of_motion() -> int:
	if _motion == &"" or _weight < 1.0:
		return 2
	return 1 if _seconds > _blown - 0.02 or _seconds > _wind * 0.86 or _motion == &"emerge" else 0
#endregion


#region At ease
## Fills in what it does by itself and returns the wings.
func _at_ease() -> Vector3:
	var walk := _gait.pace * _on_ground()
	var still := 1.0 - walk
	var breath := sin(_clock * breath_speed)
	_goal["Step"] += Vector3(sin(_clock * 0.53) * 0.06 * still, breath * 0.03 - CROUCH - 0.4 * _stalk, 0.12 * _stalk)
	_goal["Chest"] += Vector3(-breath * breath_deg + 3.0 * _stalk, 0.0, 0.0)
	# Its neck goes low and out ahead as it stalks, and the head stays level.
	_goal["Neck1"] += Vector3(breath * 1.4 + 18.0 * _stalk, sin(_clock * 0.41) * 3.0, 0.0)
	_goal["Neck2"] += Vector3(-breath * 0.9 + 8.0 * _stalk, sin(_clock * 0.41 - 0.6) * 3.0, 0.0)
	_goal["Neck3"] += Vector3(-6.0 * _stalk, sin(_clock * 0.41 - 1.2) * 3.0, 0.0)
	_goal["Neck4"] += Vector3(-8.0 * _stalk, sin(_clock * 0.41 - 1.8) * 2.0, 0.0)
	_goal["Head"] += Vector3(-breath * 0.5 - 10.0 * _stalk, 0.0, sin(_clock * 0.33) * 5.0 * still)
	_goal["Jaw"] += Vector3(3.0 + maxf(0.0, breath) * 3.0 + 5.0 * _stalk, 0.0, 0.0)
	for i in TAILS:
		var along := (i + 1.0) / TAILS
		_goal["Tail%d" % (i + 1)] += Vector3((3.0 if i < 2 else -1.0) * _stalk + sin(_clock * 0.8 - i * 0.7) * 1.2,
				sin(_clock * 1.35 - i * 0.75) * tail_sway_deg * lerpf(0.5, 1.2, along) + tail_curl_deg * lerpf(0.5, 1.3, along) * lerpf(1.0, 0.55, walk), 0.0)
	_goal["Head"] += Vector3(_looks[0].x, _looks[0].y, 0.0) * 0.36
	for i in NECKS:
		_goal["Neck%d" % (NECKS - i)] += Vector3(_looks[i + 1].x, _looks[i + 1].y, 0.0) * 0.16
	_at_a_walk(walk)
	# The arm of a wing lifts a little with a breath and with the shoulder under it.
	var folded := Vector3(0.02, 2.5 * breath + 0.0, 0.0)
	folded = folded.lerp(eclipse_wings + Vector3(0.0, breath * 5.0, 0.0), _dread)
	return folded.lerp(_in_the_air(1.0 - _on_ground()), 1.0 - _on_ground())


## It hangs under its wings: up as they come down, which is fast; they go up slowly and half shut.
func _in_the_air(share: float) -> Vector3:
	if share <= 0.0:
		return Vector3.ZERO
	var beat := _clock * TAU * beats_a_second
	var turned := beat + 0.45 * sin(beat)
	_goal["Step"] += Vector3(0.0, -sin(turned - 0.5) * 0.3, 0.0) * share
	_goal["Lean"] += Vector3(-6.0 + sin(turned) * 2.5, 0.0, 0.0) * share
	for i in TAILS:
		_goal["Tail%d" % (i + 1)] += Vector3(-3.0 + sin(turned - 0.8 - i * 0.6) * 4.0, 0.0, 0.0) * share
	var up := cos(turned)
	return Vector3(1.0 - 0.22 * maxf(0.0, -sin(turned)), up * (beat_up_deg if up > 0.0 else beat_down_deg), 4.0 - sin(turned) * 5.0)


## The walk goes through it from the hips to the head and to the end of the tail: the hips swing toward the hind foot that
## goes ahead and drop on the side that hangs, the breast answers a little later the other way, and the neck gives way so the
## head keeps its line. It leans into a turn, bends along it, and rocks as it sets off and stops.
func _at_a_walk(walk: float) -> void:
	var turn := clampf(rad_to_deg(_turning), -110.0, 110.0)
	_live["Lean"] += Vector3(clampf(-_push * 2.2, -7.0, 7.0), 0.0, clampf(-turn * 0.07, -7.0, 7.0))
	_live["Chest"] += Vector3(0.0, clampf(turn * 0.12, -13.0, 13.0), 0.0)
	_live["Hips"] += Vector3(0.0, clampf(-turn * 0.1, -11.0, 11.0), 0.0)
	for i in NECKS:
		_live["Neck%d" % (i + 1)] += Vector3(0.0, clampf(turn * 0.06, -7.0, 7.0), 0.0)
	_live["Step"] += Vector3(0.0, _sunk, 0.0)
	if walk <= 0.01:
		return
	var a := _gait.turned * TAU
	var hips := sin(a + 0.5)
	var chest := sin(a + 0.5 - PI * 0.9)
	# Twice a round: it rises over the feet that stand and falls onto those that come down.
	var fall := cos(a * 2.0 + 0.9)
	_live["Step"] += Vector3(-hips * 0.13, fall * 0.085, sin(a * 2.0 + 0.4) * 0.07) * walk
	_live["Lean"] += Vector3(sin(a * 2.0 + 0.2) * 1.8, 0.0, hips * 1.8) * walk
	_live["Hips"] += Vector3(cos(a * 2.0 + 0.6) * 2.6, hips * 9.0, hips * 5.5) * walk
	_live["Chest"] += Vector3(cos(a * 2.0 - 0.7) * 2.8, chest * 9.0, chest * 5.0) * walk
	_live["Neck1"] += Vector3(5.0 + cos(a * 2.0 - 1.4) * 3.4, -chest * 5.0 + sin(a - 2.4) * 2.5, 0.0) * walk
	_live["Neck2"] += Vector3(3.0 + cos(a * 2.0 - 2.0) * 2.6, -chest * 3.0 + sin(a - 3.0) * 3.0, 0.0) * walk
	_live["Neck3"] += Vector3(-cos(a * 2.0 - 1.4) * 2.6, sin(a - 3.6) * 3.4, 0.0) * walk
	_live["Neck4"] += Vector3(-cos(a * 2.0 - 2.0) * 2.0, sin(a - 4.2) * 3.0, 0.0) * walk
	_live["Head"] += Vector3(-8.0 - cos(a * 2.0 - 1.7) * 2.2, -sin(a - 3.6) * 5.0, chest * -3.0) * walk
	_live["Jaw"] += Vector3(2.0 + sin(a * 2.0) * 1.6, 0.0, 0.0) * walk
	for i in TAILS:
		var late := 0.6 + (i + 1) * 0.72
		_live["Tail%d" % (i + 1)] += Vector3(cos(a * 2.0 - late) * 1.6, -sin(a + 0.5 - late) * lerpf(6.0, 11.0, i / 5.0), 0.0) * walk


## Turns its head after the one it hunts, and gets down as it comes near.
func _watch(delta: float) -> void:
	var wanted := Vector2.ZERO
	var target := _prey()
	var stalk := 0.0
	if target != null:
		var to := to_local(target.global_position + Vector3.UP) - Vector3(0.0, 4.0, 3.2)
		var aside := rad_to_deg(atan2(to.x, to.z))
		if absf(aside) < 130.0:
			wanted = Vector2(clampf(rad_to_deg(atan2(-to.y, maxf(Vector2(to.x, to.z).length(), 1.0))) - 8.0, -8.0, MOST_LOOK.x), clampf(aside, -MOST_LOOK.y, MOST_LOOK.y))
		stalk = smoothstep(STALK.x, STALK.y, to_local(target.global_position).length())
	# A motion says where the head goes.
	wanted *= 1.0 - _weight * 0.85
	var pace := LOOK_PACE
	for i in _looks.size():
		_looks[i] = _looks[i].lerp(wanted, minf(1.0, delta * pace))
		pace *= LOOK_DRAG
	_stalk = lerpf(_stalk, stalk * (1.0 - _weight), minf(1.0, delta * 3.0))
	var is_dark := _dragon != null and _dragon.eclipse_left > 0.0
	_dread = move_toward(_dread, 1.0 if is_dark else 0.0, delta * 1.2)
	# In the dark it made, the edges of its spines still show over the flat shape of it.
	if is_dark != _lights["Ridge"].is_in_group(DarkVeil.SHOWN_GROUP):
		if is_dark:
			_lights["Ridge"].add_to_group(DarkVeil.SHOWN_GROUP)
		else:
			_lights["Ridge"].remove_from_group(DarkVeil.SHOWN_GROUP)


func _prey() -> Node3D:
	var target: Node3D = null
	if _double != null:
		target = _double.prey()
	elif _boss != null and not _boss.is_dead:
		target = _boss.current_target
	return target if is_instance_valid(target) and target.is_inside_tree() and is_inside_tree() else null
#endregion


#region Motion
## The motion as it is this moment, name -> value, Wings among them.
func _motion_now() -> Dictionary[String, Vector3]:
	var out: Dictionary[String, Vector3] = {}
	var tracks := ShadowDragonMotions.tracks_of(_motion)
	var motion := ShadowDragonMotions.MOTIONS[_motion]
	var end := ShadowDragonMotions.last_key(_motion, _wind, _blown) + _sustain
	var after := ShadowDragonMotions.spelled_out(motion["release"][1]) if motion.has("release") and _seconds > end else {}
	for bone: String in tracks:
		out[bone] = ShadowDragonMotions.value_at(tracks[bone], _seconds - (LAGS.get(bone, 0.0) as float), _wind, _blown)
		if after.has(bone):
			out[bone] = out[bone].lerp(after[bone], smoothstep(0.0, motion["release"][0], _seconds - end))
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
	for bone in AIM_SHARES:
		_goal[bone] += Vector3(0.0, _aim * AIM_SHARES[bone], 0.0)
	_tremble(share)
	return wing


## A howl and a breath shake the neck they go through.
func _tremble(share: float) -> void:
	if _sustain <= 0.0 or _blown == INF or _seconds < _blown or _seconds > _blown + _sustain:
		return
	var force := share * (1.0 - smoothstep(_sustain * 0.7, _sustain, _seconds - _blown))
	_goal["Neck2"] += Vector3(sin(_clock * 57.0) * 2.0, sin(_clock * 41.0) * 1.6, 0.0) * force
	_goal["Head"] += Vector3(sin(_clock * 49.0) * 1.6, sin(_clock * 67.0) * 1.6, 0.0) * force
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
		elif bone.begins_with("Hand") or bone.begins_with("Paw") or bone.begins_with("Foot"):
			pace = PACE[stage] * Vector2(1.2, 1.35)
		elif bone == "Step":
			pace = PACE[stage] * Vector2(0.85, 1.15)
		var moved := _sprung(_now[bone], _speed_of[bone], _goal[bone], pace, delta)
		_now[bone] = moved[0]
		_speed_of[bone] = moved[1]
	var moved := _sprung(_wing, _wing_speed, wing, WING_PACE[stage], delta)
	_wing = moved[0]
	_wing_speed = moved[1]
	if _is_spread != (_wing.x > (0.35 if _is_spread else 0.55)):
		_is_spread = not _is_spread
		wings_moved.emit(_is_spread)
	var steps := _steps(delta)
	for i in steps:
		var step := minf(delta, SPRING_STEP * 12.0) / steps
		_drag_speed.x += ((_wing.y - _drag.x) * 520.0 - _drag_speed.x * 30.0) * step
		_drag.x += _drag_speed.x * step
		_drag_speed.y += ((_drag.x - _drag.y) * 300.0 - _drag_speed.y * 21.0) * step
		_drag.y += _drag_speed.y * step


func _steps(delta: float) -> int:
	return clampi(ceili(delta / (SPRING_STEP if _double == null else DOUBLE_STEP)), 1, 12)


func _sprung(at: Vector3, speed: Vector3, wanted: Vector3, pace: Vector2, delta: float) -> Array[Vector3]:
	var steps := _steps(delta)
	var step := minf(delta, SPRING_STEP * 12.0) / steps
	for i in steps:
		# The new speed is reckoned with its own drag in it, so a stiff spring holds with a long step too.
		speed = (speed + (wanted - at) * pace.x * pace.x * step) / (1.0 + 2.0 * pace.x * pace.y * step + pace.x * pace.x * step * step)
		at += speed * step
	return [at, speed]
#endregion


#region Walking
func _walker() -> Node3D:
	return _double if _double != null else super()


## Reads how the body it belongs to has moved since the last frame. A turn it was simply put in, as a boss is that faces its
## target to strike, is made good by the picture over a moment.
func _measure(delta: float) -> void:
	_measure_speed(delta)
	var body := _walker()
	if body == null or delta <= 0.0 or not body.is_inside_tree():
		return
	var yaw := body.global_rotation.y
	var place := body.global_position * Vector3(1.0, 0.0, 1.0)
	if _yaw == INF:
		_yaw = yaw
		_place_before = place
	var by := angle_difference(_yaw, yaw)
	_yaw = yaw
	if absf(by) > SNAP_TURN:
		_behind = clampf(_behind - by, -PI, PI)
	var swung := _behind * (1.0 - exp(-delta * 9.0))
	_behind -= swung
	rotation.y = _behind
	var turned := (by if absf(by) <= SNAP_TURN else 0.0) + swung * -1.0
	_turning = lerpf(_turning, clampf(turned / delta, -5.0, 5.0), minf(1.0, delta * 10.0))
	var step := (place - _place_before) / delta
	_place_before = place
	if step.length() > JUMP_SPEED:
		stand_here()
		return
	var before := _going.length()
	_going = _going.lerp(step, minf(1.0, delta * 9.0))
	_push = lerpf(_push, clampf((_going.length() - before) / delta, -9.0, 9.0), minf(1.0, delta * 8.0))


## Its feet are under it where it is now: it did not walk there.
func stand_here() -> void:
	_behind = 0.0
	rotation.y = 0.0
	_going = Vector3.ZERO
	_push = 0.0
	_turning = 0.0
	if _gait != null and is_inside_tree():
		_gait.stand(_ground_frame())


## Where it stands on the ground, as its feet see it.
func _ground_frame() -> Transform3D:
	var frame := global_transform.orthonormalized()
	frame.origin.y -= _lift
	return frame


func _walk(delta: float) -> void:
	_sunk_speed += (-_sunk * 190.0 - _sunk_speed * 15.0) * minf(delta, 0.03)
	_sunk += _sunk_speed * minf(delta, 0.03)
	if not is_inside_tree():
		return
	# In the air, under the ground or flung along, the feet go with the body.
	if _on_ground() < 0.9 or _dive > 0.0 or _going.length() > 7.0:
		_gait.stand(_ground_frame())
		return
	_gait.tick(delta, _ground_frame(), _going, _turning, _weight)


## The body gives under a foot that comes down.
func _on_foot_landed(foot: String, at: Vector3, force: float) -> void:
	_sunk_speed -= force * (0.75 if foot.begins_with("Arm") else 0.5)
	if force > 0.3 and _weight < 0.5:
		stepped.emit(at * Vector3(1.0, 0.0, 1.0))
#endregion


#region The skeleton
func _pose() -> void:
	for bone in _drops:
		_drops[bone] = UNDER * _drop_of(bone)
	for bone in TURNED:
		var turned := _tail_turn(bone) if bone.begins_with("Tail") else _now[bone] + _live[bone]
		rig.turn("Body" if bone == "Lean" else bone, turned)
	rig.let_down(_drops, _now["Step"] + _live["Step"])
	_clear_tail()
	var breath := 1.0 + breath_swell * sin(_clock * breath_speed) + _filled()
	rig.swell("Chest", Vector3(breath, 1.0 + (breath - 1.0) * 0.6, 1.0))
	for side in ShadowDragonRig.SIDES:
		# A folded wing rides on the shoulder under it.
		var rides := (_gait.bears("Arm" + side) - 0.5) * 9.0 * _gait.pace * (1.0 - clampf(_wing.x, 0.0, 1.0)) - _sunk * 40.0
		rig.spread(side, _wing.x, Vector3(_wing.y + rides, _drag.x + rides * 0.7, _drag.y + rides * 0.3), _wing.z)
		_plant_hand(side)
		_plant_foot(side)
	for spot in MARKS:
		_marks_of[spot].transform = rig.place(MARKS[spot][0]).translated_local(MARKS[spot][1])


## Its curl is drawn out of the tail as it stretches; it hangs back when the body turns.
func _tail_turn(bone: String) -> Vector3:
	var turned := _now[bone] + _live[bone]
	turned.y *= 1.0 - clampf(_now["Curl"].x, 0.0, 1.0) * 0.85
	if is_inside_tree():
		turned.y += _gait.drags(bone.to_int() - 1, global_rotation.y)
	return turned


## How far down a part is, 0 on the ground to 1 under it.
func _drop_of(bone: String) -> float:
	if _dive <= 0.0:
		return 0.0
	# Coming out, the first in the order is the first to be up.
	var begins := _order[bone] if _dive_to > 0.0 else 1.0 - _order[bone]
	return smoothstep(0.0, 1.0, (_dive * (1.0 + DIVE_BAND) - begins) / DIVE_BAND)


## Holds the tail up out of the ground when the body leans back or sinks.
func _clear_tail() -> void:
	if _dive > 0.0:
		return
	var up := 0.0
	for i in 4:
		var low := INF
		for bone: String in ["Tail3", "Tail4", "Tail5", "Tail6"]:
			low = minf(low, rig.place(bone).origin.y)
		low = minf(low, (rig.place("Tail6") * Vector3(0.0, 0.3, -1.0)).y)
		if low >= TAIL_CLEAR:
			return
		up += clampf((TAIL_CLEAR - low) * 7.0, 1.0, 9.0)
		for bone: String in ["Tail1", "Tail2", "Tail3"]:
			rig.turn(bone, _tail_turn(bone) + Vector3(up, 0.0, 0.0))


## How much its breast is filled for a breath or a howl.
func _filled() -> float:
	if _motion != &"breath" and _motion != &"howl_night" and _motion != &"howl_eclipse":
		return 0.0
	if _blown < INF:
		return 0.08 * (1.0 - smoothstep(0.0, maxf(_sustain, 0.2), _seconds - _blown))
	return 0.08 * smoothstep(0.2, 0.9, _seconds / _wind)


func _plant_hand(side: String) -> void:
	var foot := "Arm" + side
	var goal := _stood(foot, "Hand" + side)
	var reached := clampf(_gait.reached(foot, _ground_frame()) if is_inside_tree() else 0.0, -1.2, 1.2) * (1.0 - _weight)
	rig.slide("Arm" + side, Vector3(0.0, SHOULDER.y * (_gait.bears(foot) - 0.6) * _gait.pace, SHOULDER.x * reached))
	var paw := (_now["Paw" + side] + Vector3(_gait.tipped(foot), 0.0, 0.0)).lerp(TUCKED_PAW + _now["Paw" + side], 1.0 - _on_ground())
	rig.reach(side, _hung(goal, "Hand" + side, TUCKED_HAND), Basis.from_euler(paw * (PI / 180.0)))


func _plant_foot(side: String) -> void:
	var foot := "Leg" + side
	var goal := _stood(foot, "Foot" + side)
	var reached := clampf(_gait.reached(foot, _ground_frame()) if is_inside_tree() else 0.0, -1.2, 1.2) * (1.0 - _weight)
	rig.slide("Leg" + side, Vector3(0.0, HIP.y * (_gait.bears(foot) - 0.6) * _gait.pace, HIP.x * reached))
	# Its heels come off the ground as the body goes ahead of them.
	var pulled := maxf(_now["Step"].z, 0.0) * 14.0 + maxf(-reached, 0.0) * 26.0 * _gait.bears(foot)
	var tipped := lerpf(_gait.tipped(foot) * 0.6 + maxf(-_now["Foot" + side].z, 0.0) * 28.0, TUCKED_PAW.x, 1.0 - _on_ground())
	rig.step(side, _hung(goal, "Foot" + side, TUCKED_FOOT), Basis.from_euler(Vector3(deg_to_rad(tipped), 0.0, 0.0)), pulled * _on_ground())


## Where a foot stands or swings, with what a motion does to it.
func _stood(foot: String, bone: String) -> Vector3:
	var at := _gait.place(foot, _ground_frame()) if is_inside_tree() else rig.joints[bone]
	return at + Vector3.DOWN * _drops[bone] + _now[bone]


## Where a foot is between standing at a place and hanging under the body in the air.
func _hung(stands: Vector3, foot: String, tucked: Vector3) -> Vector3:
	var air := 1.0 - _on_ground()
	if air <= 0.0:
		return stands
	return stands.lerp(rig.place("Body") * (rig.joints[foot] - rig.joints["Body"] + tucked), air)
#endregion


func _shine(delta: float) -> void:
	for part in _lights:
		var goal := _light_goal[part] * (1.0 - _gone)
		if part == "Ridge":
			goal = maxf(goal, _dread * DARK_SPINE_LIGHT)
		_light[part] = move_toward(_light[part], goal, delta / (LIGHT_IN if goal > _light[part] else LIGHT_OUT))
		var mesh := _lights[part]
		mesh.visible = _light[part] > 0.01
		if mesh.visible:
			ShaderParams.set_param(mesh, &"power", _light[part])
			ShaderParams.set_param(mesh, &"clock", _clock)
