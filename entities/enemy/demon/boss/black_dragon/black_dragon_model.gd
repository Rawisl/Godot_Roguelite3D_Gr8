class_name BlackDragonModel
extends DemonBossModel
## The Black Dragon: four legs that walk, wings half raised on foot and open in the air. Without a boss it is the shade
## the Demon Lord sends over the field, wings open.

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
const WIDE_POSES: Array[StringName] = [&"wings", &"roar"]

## Degrees the legs hang back in the air.
@export var tuck_deg: float = 38.0

func own_poses() -> Dictionary:
	return OWN_POSES


func _process(delta: float) -> void:
	super(delta)
	var posing := _boss != null and WIDE_POSES.has(_boss.pose) and maxf(_boss.pose_wind, _boss.pose_blow) > 0.0
	open_wings(_boss == null or posing or _lift > 0.3)


func _wanted_turns() -> Dictionary:
	var turns := super()
	var flying := clampf(_lift / 0.6, 0.0, 1.0)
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
