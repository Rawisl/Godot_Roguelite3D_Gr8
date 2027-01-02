class_name DemonBossModel
extends Node3D
## Moves a dark point boss made of loose parts by what its DemonBoss says: the pose of the running move, wound up and
## then thrown, a walk, wings that beat while it is in the air. It changes nothing on the boss, so a model with clips
## can take its place.
## Looks for children by name at any depth, each optional: Body, Head, Jaw, ArmL, ArmR, LegL, LegR, WingL, WingR,
## Tail, Weapon. A wing may hold two shapes, WingLFold and WingLOpen (WingRFold, WingROpen): open_wings picks one.

const PARTS: Array[String] = ["Body", "Head", "Jaw", "ArmL", "ArmR", "LegL", "LegR", "WingL", "WingR", "Tail", "Weapon"]
## Pose -> part -> [degrees at the end of the wind-up, degrees as the blow lands]. An arm swings up with a negative x.
const POSES: Dictionary[StringName, Dictionary] = {
	&"strike": {"ArmR": [Vector3(-140, 0, 0), Vector3(35, 0, 0)], "Body": [Vector3(-10, 0, 0), Vector3(16, 0, 0)]},
	&"sweep": {"ArmR": [Vector3(-70, 80, 0), Vector3(-70, -80, 0)], "Body": [Vector3(0, 45, 0), Vector3(0, -45, 0)]},
	&"claw": {"ArmR": [Vector3(-110, 0, 20), Vector3(30, 0, -20)], "Head": [Vector3(-12, 0, 0), Vector3(14, 0, 0)]},
	&"bite": {"Head": [Vector3(-35, 0, 0), Vector3(30, 0, 0)], "Jaw": [Vector3(35, 0, 0), Vector3(0, 0, 0)]},
	&"breath": {"Head": [Vector3(-40, 0, 0), Vector3(12, 0, 0)], "Jaw": [Vector3(10, 0, 0), Vector3(40, 0, 0)]},
	&"roar": {"Head": [Vector3(20, 0, 0), Vector3(-45, 0, 0)], "Jaw": [Vector3(0, 0, 0), Vector3(45, 0, 0)],
			"WingL": [Vector3(0, 0, -10), Vector3(0, 0, 45)], "WingR": [Vector3(0, 0, 10), Vector3(0, 0, -45)],
			"ArmL": [Vector3(20, 0, 0), Vector3(-60, 0, 40)], "ArmR": [Vector3(20, 0, 0), Vector3(-60, 0, -40)]},
	&"tail": {"Body": [Vector3(0, 60, 0), Vector3(0, -120, 0)], "Tail": [Vector3(0, 50, 0), Vector3(0, -70, 0)]},
	&"wings": {"WingL": [Vector3(0, 0, 50), Vector3(0, 0, -30)], "WingR": [Vector3(0, 0, -50), Vector3(0, 0, 30)],
			"Body": [Vector3(-14, 0, 0), Vector3(8, 0, 0)]},
	&"slam": {"ArmL": [Vector3(-160, 0, 0), Vector3(40, 0, 0)], "ArmR": [Vector3(-160, 0, 0), Vector3(40, 0, 0)],
			"Body": [Vector3(-16, 0, 0), Vector3(24, 0, 0)]},
	&"thrust": {"ArmR": [Vector3(40, 0, 0), Vector3(-95, 0, 0)], "Body": [Vector3(0, 30, 0), Vector3(12, -20, 0)]},
	&"guard": {"ArmR": [Vector3(-80, 40, 0), Vector3(-80, 40, 0)], "ArmL": [Vector3(-70, -30, 0), Vector3(-70, -30, 0)]},
	&"cast": {"ArmL": [Vector3(-120, 0, 25), Vector3(-150, 0, 40)], "ArmR": [Vector3(-120, 0, -25), Vector3(-150, 0, -40)],
			"Head": [Vector3(-15, 0, 0), Vector3(-25, 0, 0)]},
}

## Radians the walk turns by for each metre, for a boss with no legs to measure. One with legs steps as often as its feet
## need to stay where they are put down: step_pace times that.
@export var stride: float = 1.6
@export var step_pace: float = 1.15
## Metres a foot comes off the ground on its way forward.
@export var step_height: float = 0.25
## Its arms are front legs.
@export var arms_walk: bool = false
@export var bob: float = 0.1
@export var leg_swing_deg: float = 26.0
@export var tail_sway_deg: float = 14.0
## Degrees the wings beat by in the air, and how fast.
@export var flap_deg: float = 34.0
@export var flap_speed: float = 9.0
## How fast it goes up to its lift and comes down from it.
@export var rise_rate: float = 5.0
@export var fall_rate: float = 5.0
## How fast the parts follow a pose.
@export var follow: float = 14.0
## How much of the body's lean back the tail makes up for, so that the end of a long one stays out of the ground.
@export_range(0.0, 1.0) var tail_level: float = 0.0

## Radians a second a walk never turns faster than, in a dash.
const FASTEST_STEP := 15.0
## Faster than this, in metres a second, it did not walk there: it was put there.
const JUMP_SPEED := 45.0
## Metres from its middle its feet stand, for the steps it takes to turn on the spot.
const TURN_RADIUS := 1.5

## It goes on moving after its boss has died, for a fall of its own.
var plays_dead := false
var _is_filmed := false

var _boss: DemonBoss
var _parts: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Transform3D] = {}
var _turn: Dictionary[String, Vector3] = {}
var _phase := 0.0
var _clock := 0.0
var _lift := 0.0
var _folded: Array[Node] = []
var _opened: Array[Node] = []
## Metres a second it moves over the ground, whatever moves it: its feet, or a move that slides it along.
var _speed := 0.0
var _last_place := Vector3.INF
var _last_turn := 0.0


func _ready() -> void:
	var node := get_parent()
	while node != null and not node is DemonBoss:
		node = node.get_parent()
	_boss = node as DemonBoss
	for part in PARTS:
		var found := find_child(part) as Node3D
		if found != null:
			_parts[part] = found
			_rest[part] = found.transform
			_turn[part] = Vector3.ZERO
	_folded = find_children("Wing?Fold")
	_opened = find_children("Wing?Open")
	open_wings(false)


func open_wings(open: bool) -> void:
	for wing: Node3D in _folded:
		wing.visible = not open
	for wing: Node3D in _opened:
		wing.visible = open


## Shows or hides a part by name, one the model does not have too.
func show_part(part_name: String, shown: bool) -> void:
	var part := find_child(part_name) as Node3D
	if part != null:
		part.visible = shown


## Poses of this boss's own, looked up before the shared ones. Override.
func own_poses() -> Dictionary:
	return {}


## Every pose it can be told to show, in an order that is the same on every machine: a co-op run sends a pose as its
## place in it.
func pose_names() -> Array[StringName]:
	var names: Array[StringName] = []
	for pose_name: StringName in _pose_keys():
		if not names.has(pose_name):
			names.append(pose_name)
	# By their letters: StringNames compare by where they lie in memory.
	names.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return names


func _pose_keys() -> Array:
	return POSES.keys() + own_poses().keys()


#region For a stage
## While a stage films it nothing moves it but film(): it keeps the stage's time.
func be_filmed(on: bool) -> void:
	set_process(not on)


## Moves on by so many seconds although the battle stands still.
func film(seconds: float) -> void:
	_is_filmed = true
	_process(seconds)
	_is_filmed = false


## It was put where it is and the way it faces: nothing of it is still on its way there. Override.
func stand_here() -> void:
	_last_place = Vector3.INF


func _is_held() -> bool:
	return TimeManager.is_paused and not _is_filmed
#endregion


func _process(delta: float) -> void:
	if _boss != null and ((_boss.is_dead and not plays_dead) or _is_held()):
		return
	_clock += delta
	_measure_speed(delta)
	_phase += minf(_speed * _step_rate(), FASTEST_STEP) * delta
	var walk := clampf(_speed / 1.5, 0.0, 1.0)
	# Metres of the world, whatever size the holder it stands in has.
	var height := _boss.lift / (get_parent() as Node3D).global_basis.get_scale().y if _boss != null else 0.0
	_lift = lerpf(_lift, height, minf(1.0, delta * (rise_rate if height > _lift else fall_rate)))
	position.y = _lift + absf(sin(_phase)) * bob * walk
	var wanted := _wanted_turns()
	var ground := walk * _on_ground()
	for part in _parts:
		var turn: Vector3 = wanted.get(part, Vector3.ZERO)
		var foot := _foot_of(part)
		if foot != 0.0:
			turn.x += sin(_phase) * leg_swing_deg * ground * foot
		elif part == "Tail":
			turn.y += sin(_clock * 1.7) * tail_sway_deg
			turn.x -= minf((wanted.get("Body", Vector3.ZERO) as Vector3).x, 0.0) * tail_level
		elif (part == "WingL" or part == "WingR") and _lift > 0.2:
			turn.z += sin(_clock * flap_speed) * flap_deg * (1.0 if part == "WingL" else -1.0)
		_turn[part] = _turned(part, turn, delta)
		var rest := _rest[part]
		# A foot is lifted while it swings forward and stands while the body passes over it.
		var raised := Vector3.UP * step_height * maxf(0.0, -cos(_phase) * foot) * ground
		_parts[part].transform = Transform3D(rest.basis * Basis.from_euler(_turn[part] * (PI / 180.0)), rest.origin + raised)


## Where a part is this frame on its way to a turn. Override for a body with weight of its own.
func _turned(part: String, wanted: Vector3, delta: float) -> Vector3:
	return _turn[part].lerp(wanted, minf(1.0, delta * follow))


## Which way a part swings as the walk begins: 1, -1, or 0 for one that does not walk. A front leg goes against the hind
## leg of its side.
func _foot_of(part: String) -> float:
	match part:
		"LegL":
			return 1.0
		"LegR":
			return -1.0
		"ArmL":
			return -1.0 if arms_walk else 0.0
		"ArmR":
			return 1.0 if arms_walk else 0.0
	return 0.0


## 1 with its feet on the ground, 0 in the air.
func _on_ground() -> float:
	return 1.0 - clampf(_lift / 0.6, 0.0, 1.0)


## The body this model walks for.
func _walker() -> Node3D:
	return _boss


func _measure_speed(delta: float) -> void:
	var body := _walker()
	if body == null or delta <= 0.0:
		return
	var place := body.global_position * Vector3(1.0, 0.0, 1.0)
	var moved := place.distance_to(_last_place) / delta if _last_place.is_finite() else 0.0
	var turned := absf(angle_difference(_last_turn, body.global_rotation.y)) / delta * TURN_RADIUS
	_last_place = place
	_last_turn = body.global_rotation.y
	if moved > JUMP_SPEED:
		return
	_speed = lerpf(_speed, maxf(moved, minf(turned, 3.0)), minf(1.0, delta * 12.0))


## Radians of the walk for a metre of ground. Half a round of it carries the body as far as one foot reaches from front
## to back, so the foot that stands does not slide.
func _step_rate() -> float:
	var length := _leg_length()
	if length <= 0.0:
		return stride
	return step_pace * PI / maxf(2.0 * length * sin(deg_to_rad(leg_swing_deg)), 0.1)


## Metres from its hip to the ground, 0 for one without legs. Override for legs in more than one piece.
func _leg_length() -> float:
	var leg := _parts.get("LegL") as MeshInstance3D
	if leg == null or leg.mesh == null:
		return 0.0
	return -leg.mesh.get_aabb().position.y * leg.global_basis.get_scale().y


func _wanted_turns() -> Dictionary:
	var turns := {}
	if _boss == null or (_boss.pose_wind <= 0.0 and _boss.pose_blow <= 0.0):
		return turns
	var shape: Dictionary = own_poses().get(_boss.pose, POSES.get(_boss.pose, {}))
	for part: String in shape:
		var ends: Array = shape[part]
		turns[part] = (ends[1] as Vector3) if _boss.pose_blow > 0.0 else (ends[0] as Vector3) * _boss.pose_wind
	return turns
