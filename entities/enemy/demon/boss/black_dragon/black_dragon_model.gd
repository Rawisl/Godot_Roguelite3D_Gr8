class_name BlackDragonModel
extends DemonBossModel
## The Black Dragon's blocks: four legs that walk, wings folded on foot and spread in the air, a throat that swells
## with fire. Stands folded and still without a boss.

const OWN_POSES := {
	&"claw": {"ArmR": [Vector3(-100, 0, -15), Vector3(-35, 0, 25)], "Body": [Vector3(-12, 0, 0), Vector3(6, 0, 0)],
			"Head": [Vector3(-8, 0, 0), Vector3(12, 0, 0)]},
	&"tail": {"Body": [Vector3(0, 22, 0), Vector3(0, -28, 0)], "Tail": [Vector3(0, 55, 0), Vector3(0, -65, 0)]},
	&"bite": {"Head": [Vector3(-32, 0, 0), Vector3(26, 0, 0)], "Jaw": [Vector3(38, 0, 0), Vector3(4, 0, 0)],
			"Body": [Vector3(-6, 0, 0), Vector3(8, 0, 0)]},
	&"breath": {"Head": [Vector3(-34, 0, 0), Vector3(16, 0, 0)], "Jaw": [Vector3(6, 0, 0), Vector3(36, 0, 0)]},
	&"spit": {"Head": [Vector3(-10, 0, 0), Vector3(-34, 0, 0)], "Jaw": [Vector3(4, 0, 0), Vector3(42, 0, 0)]},
	&"land": {"Body": [Vector3(-14, 0, 0), Vector3(10, 0, 0)], "ArmL": [Vector3(-40, 0, 10), Vector3(8, 0, 14)],
			"ArmR": [Vector3(-40, 0, -10), Vector3(8, 0, -14)], "Head": [Vector3(20, 0, 0), Vector3(10, 0, 0)]},
	&"rain": {"Head": [Vector3(28, 0, 0), Vector3(28, 0, 0)], "Jaw": [Vector3(34, 0, 0), Vector3(34, 0, 0)]},
	&"chase": {"Body": [Vector3(8, 0, 0), Vector3(8, 0, 0)], "Head": [Vector3(-14, 0, 0), Vector3(-14, 0, 0)],
			"Tail": [Vector3(-14, 0, 0), Vector3(-14, 0, 0)]},
}
const FIRE_POSES: Array[StringName] = [&"breath", &"spit", &"rain", &"chase"]
const WIDE_POSES: Array[StringName] = [&"wings", &"roar"]

## Degrees the left wing is turned by when folded; the right one mirrors it.
@export var fold_deg: Vector3 = Vector3(0, 62, 22)
## Degrees the legs hang back in the air.
@export var tuck_deg: float = 38.0
## Times its size the throat swells to before fire.
@export var throat_swell: float = 1.5

var _throat: Node3D


func _ready() -> void:
	super()
	_throat = find_child("Throat") as Node3D


func own_poses() -> Dictionary:
	return OWN_POSES


func _process(delta: float) -> void:
	super(delta)
	if _throat == null or _boss == null:
		return
	var hot := maxf(_boss.pose_wind, _boss.pose_blow) if FIRE_POSES.has(_boss.pose) else 0.0
	_throat.scale = Vector3.ONE * lerpf(_throat.scale.x, lerpf(1.0, throat_swell, hot), minf(1.0, delta * follow))


func _wanted_turns() -> Dictionary:
	var turns := super()
	var flying := clampf(_lift / 0.6, 0.0, 1.0)
	var wide := flying
	if _boss != null and WIDE_POSES.has(_boss.pose):
		wide = maxf(wide, maxf(_boss.pose_wind, _boss.pose_blow))
	var fold := fold_deg * (1.0 - wide)
	_add(turns, "WingL", fold)
	_add(turns, "WingR", Vector3(fold.x, -fold.y, -fold.z))
	var speed := Vector2(_boss.velocity.x, _boss.velocity.z).length() if _boss != null else 0.0
	var step := sin(_phase) * leg_swing_deg * clampf(speed / 2.0, 0.0, 1.0) * (1.0 - flying)
	_add(turns, "ArmL", Vector3(-step + tuck_deg * flying, 0, 0))
	_add(turns, "ArmR", Vector3(step + tuck_deg * flying, 0, 0))
	_add(turns, "LegL", Vector3(tuck_deg * flying, 0, 0))
	_add(turns, "LegR", Vector3(tuck_deg * flying, 0, 0))
	return turns


static func _add(turns: Dictionary, part: String, turn: Vector3) -> void:
	var now: Vector3 = turns.get(part, Vector3.ZERO)
	turns[part] = now + turn
