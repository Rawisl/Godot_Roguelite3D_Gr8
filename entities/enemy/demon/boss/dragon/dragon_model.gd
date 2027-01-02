class_name DragonModel
extends DemonBossModel
## What the four dragons on a skeleton have in common. A motion is wound up by act() and let go by strike(); what it wants of
## each part is a goal, and every part goes to its goal on a spring, so that nothing starts or stops at once. One motion runs
## over into the next.
## A dragon tells how stiff its springs are (_pace_of), what it does at ease and how its feet stand; the shapes of its motions
## are in a table of keys (DragonKeys).

## A foot came down there, in the world.
signal stepped(at: Vector3)

## The springs are reckoned in steps no longer than this, in seconds.
const SPRING_STEP := 0.008

## Its motions, and by how many seconds each part comes after the rest of the body in them.
var _keys: DragonKeys
var _lags: Dictionary[String, float] = {}
## What each part is to be at, is at and how fast it goes there: degrees, or metres for what is moved.
var _goal: Dictionary[String, Vector3] = {}
var _now: Dictionary[String, Vector3] = {}
var _speed_of: Dictionary[String, Vector3] = {}
## How far the wings are open, degrees they are raised, degrees they are drawn back.
var _wing := Vector3.ZERO
var _wing_speed := Vector3.ZERO
## Degrees the forearms and the hands of the wings are raised: they drag after the shoulder.
var _drag := Vector2.ZERO
var _drag_speed := Vector2.ZERO
## The running motion, the seconds into it, how long its wind-up takes, the second its blow fell (INF before) and how long it
## goes on after that.
var _motion: StringName = &""
var _seconds := 0.0
var _wind := 1.0
var _blown := INF
var _sustain := 0.0
## How much of it there is, 1 until it is let go of.
var _weight := 0.0
var _let_go := false
## What the one before it was at, how much of that is left and the seconds it takes to go.
var _old: Dictionary[String, Vector3] = {}
var _old_wing := Vector3.ZERO
var _old_left := 0.0
var _old_fade := 0.18
## Share of the wind-up in which the wings go over to the motion's.
var _wing_ease := 0.3
var _marks_of: Dictionary[String, Node3D] = {}
## Metres a second it climbs.
var _climb := 0.0
var _lift_before := 0.0


## The wings fold and open by themselves.
func open_wings(_open: bool) -> void:
	pass


## A place on its body that moves with it: see MARKS.
func mark(at: String) -> Node3D:
	return _marks_of[at]


#region Motions
## Winds up a motion over so many seconds. sustain: how long it goes on after its blow.
func act(motion: StringName, seconds: float, sustain: float = 0.0) -> void:
	CoopMode.act_out(self, &"act", [motion, seconds, sustain])
	if not _keys.motions.has(motion):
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
	CoopMode.act_out(self, &"strike", [])
	if _motion != &"" and _blown == INF and _keys.has_blow(_motion):
		_blown = _seconds


func _time_motion(delta: float) -> void:
	_old_left = move_toward(_old_left, 0.0, delta / _old_fade)
	if _motion == &"":
		return
	_seconds += delta
	# While it winds up it goes by the boss's clock, which a slow or a stop may hold back.
	if _boss != null and _boss.pose_wind > 0.0 and _boss.pose_wind < 1.0 and _blown == INF and _follows_boss():
		_seconds = _boss.pose_wind * _wind
	_strike_by_itself()
	var motion := _keys.motions[_motion]
	var stays: bool = motion.get("stays", false)
	var over := _keys.last_key(_motion, _wind, _blown) + (motion["hold"] as float) + _sustain
	if motion.has("release"):
		over += motion["release"][0]
	if _seconds > over and not stays:
		_let_go = true
	# One cut in its wind-up has no blow to wait for.
	if _let_go and (_seconds > over or _blown == INF or stays):
		_weight = move_toward(_weight, 0.0, delta / maxf(motion["ease"], 0.05))
		if _weight <= 0.0:
			_motion = &""


## Whether the wind-up of the boss is the one of the running motion. Override.
func _follows_boss() -> bool:
	return true


## A dragon plays motions of its own on top of the poses every boss has.
func _pose_keys() -> Array:
	return super() + _keys.motions.keys()


## Override for a motion whose blow is not told from outside.
func _strike_by_itself() -> void:
	pass


## What the running motion has each part at.
func _motion_now() -> Dictionary[String, Vector3]:
	var out: Dictionary[String, Vector3] = {}
	var tracks := _keys.tracks_of(_motion)
	var motion := _keys.motions[_motion]
	var end := _keys.last_key(_motion, _wind, _blown) + _sustain
	for bone: String in tracks:
		var seconds := _seconds - (_lags.get(bone, 0.0) as float)
		out[bone] = DragonKeys.value_at(tracks[bone], seconds, _wind, _blown)
		if motion.has("release") and seconds > end:
			var after := _keys.spelled_out(motion["release"][1])
			if after.has(bone):
				out[bone] = out[bone].lerp(after[bone], smoothstep(0.0, motion["release"][0], seconds - end))
	return out


## 0 winding up, 1 striking, 2 at rest.
func _stage_of_motion() -> int:
	if _motion == &"" or _weight < 1.0:
		return 2
	if _seconds > _blown - 0.02 or _seconds > _wind * 0.87:
		return 1
	return 0


## Lays the running motion, and what is left of the last one, over what the body does at ease. Returns what the wings are to
## be at.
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
		wing = wing.lerp(now["Wings"], share * smoothstep(0.0, _wing_ease, _seconds / _wind) * _wing_share())
	_tremble(share)
	return wing


## How much of its wings the running motion gets. Override.
func _wing_share() -> float:
	return 1.0


## What goes on after the blow trembles with the force that goes through it. Override: add to _goal.
func _tremble(_share: float) -> void:
	pass
#endregion


#region Springs
## How stiff the spring of a part is and how soon it is still (1 without a swing), by the stage of the motion. Override.
func _pace_of(_bone: String, _stage: int) -> Vector2:
	return Vector2(12.0, 0.9)


func _spring_parts(delta: float, stage: int) -> void:
	for bone in _goal:
		var moved := _sprung(_now[bone], _speed_of[bone], _goal[bone], _pace_of(bone, stage), delta)
		_now[bone] = moved[0]
		_speed_of[bone] = moved[1]


func _spring_wings(delta: float, wing: Vector3, pace: Vector2) -> void:
	var moved := _sprung(_wing, _wing_speed, wing, pace, delta)
	_wing = moved[0]
	_wing_speed = moved[1]


## The forearms come after the shoulders and the hands after them. x is how hard each is pulled, y how much it is held back.
func _drag_wing_tips(delta: float, fore: Vector2, hand: Vector2) -> void:
	var steps := _steps(delta)
	for i in steps:
		var step := minf(delta, SPRING_STEP * 12.0) / steps
		_drag_speed.x += ((_wing.y - _drag.x) * fore.x - _drag_speed.x * fore.y) * step
		_drag.x += _drag_speed.x * step
		_drag_speed.y += ((_drag.x - _drag.y) * hand.x - _drag_speed.y * hand.y) * step
		_drag.y += _drag_speed.y * step


func _sprung(at: Vector3, speed: Vector3, wanted: Vector3, pace: Vector2, delta: float) -> Array[Vector3]:
	var steps := _steps(delta)
	var step := minf(delta, SPRING_STEP * 12.0) / steps
	for i in steps:
		speed += ((wanted - at) * pace.x * pace.x - speed * 2.0 * pace.x * pace.y) * step
		at += speed * step
	return [at, speed]


func _steps(delta: float) -> int:
	return clampi(ceili(delta / SPRING_STEP), 1, 12)
#endregion


## Goes up to its lift and comes down from it.
func _rise(delta: float) -> void:
	var height := _boss.lift if _boss != null else 0.0
	_lift = lerpf(_lift, height, minf(1.0, delta * (rise_rate if height > _lift else fall_rate)))
	position.y = _lift
	if delta > 0.0:
		_climb = lerpf(_climb, (_lift - _lift_before) / delta, minf(1.0, delta * 10.0))
	_lift_before = _lift
