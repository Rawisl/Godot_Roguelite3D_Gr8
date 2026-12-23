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

@export var stride: float = 1.6
@export var bob: float = 0.1
@export var leg_swing_deg: float = 26.0
@export var tail_sway_deg: float = 14.0
## Degrees the wings beat by in the air, and how fast.
@export var flap_deg: float = 34.0
@export var flap_speed: float = 9.0
## How fast the parts follow a pose.
@export var follow: float = 14.0
## How much of the body's lean back the tail makes up for, so that the end of a long one stays out of the ground.
@export_range(0.0, 1.0) var tail_level: float = 0.0

var _boss: DemonBoss
var _parts: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Transform3D] = {}
var _turn: Dictionary[String, Vector3] = {}
var _phase := 0.0
var _clock := 0.0
var _lift := 0.0
var _folded: Array[Node] = []
var _opened: Array[Node] = []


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


func _process(delta: float) -> void:
	if _boss != null and (_boss.is_dead or TimeManager.is_paused):
		return
	_clock += delta
	var speed := Vector2(_boss.velocity.x, _boss.velocity.z).length() if _boss != null else 0.0
	_phase += speed * stride * delta
	var walk := clampf(speed / 2.0, 0.0, 1.0)
	_lift = lerpf(_lift, _boss.lift if _boss != null else 0.0, minf(1.0, delta * 5.0))
	position.y = _lift + absf(sin(_phase)) * bob * walk
	var wanted := _wanted_turns()
	for part in _parts:
		var turn: Vector3 = wanted.get(part, Vector3.ZERO)
		if part == "LegL" or part == "LegR":
			turn.x += sin(_phase) * leg_swing_deg * walk * (1.0 if part == "LegL" else -1.0)
		elif part == "Tail":
			turn.y += sin(_clock * 1.7) * tail_sway_deg
			turn.x -= minf((wanted.get("Body", Vector3.ZERO) as Vector3).x, 0.0) * tail_level
		elif (part == "WingL" or part == "WingR") and _lift > 0.2:
			turn.z += sin(_clock * flap_speed) * flap_deg * (1.0 if part == "WingL" else -1.0)
		_turn[part] = _turn[part].lerp(turn, minf(1.0, delta * follow))
		var rest := _rest[part]
		_parts[part].transform = Transform3D(rest.basis * Basis.from_euler(_turn[part] * (PI / 180.0)), rest.origin)


func _wanted_turns() -> Dictionary:
	var turns := {}
	if _boss == null or (_boss.pose_wind <= 0.0 and _boss.pose_blow <= 0.0):
		return turns
	var shape: Dictionary = own_poses().get(_boss.pose, POSES.get(_boss.pose, {}))
	for part: String in shape:
		var ends: Array = shape[part]
		turns[part] = (ends[1] as Vector3) if _boss.pose_blow > 0.0 else (ends[0] as Vector3) * _boss.pose_wind
	return turns
