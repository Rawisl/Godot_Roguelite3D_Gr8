class_name ChainedDragonModel
extends DemonBossModel
## The Chained Dragon's blocks: a heavy beast in irons. Its wings stay strapped down until the wing chain breaks, its
## neck shoots out in the lunge, and each chain that breaks leaves a torn end hanging. Stands bound without a boss.

const OWN_POSES := {
	&"strain": {"Body": [Vector3(6, 0, 0), Vector3(6, 0, 0)], "Head": [Vector3(-16, 0, 0), Vector3(-16, 0, 0)],
			"ArmL": [Vector3(26, 0, 0), Vector3(26, 0, 0)], "ArmR": [Vector3(-20, 0, 0), Vector3(-20, 0, 0)]},
	&"lunge": {"Body": [Vector3(-8, 0, 0), Vector3(8, 0, 0)], "Head": [Vector3(-26, 0, 0), Vector3(18, 0, 0)],
			"Jaw": [Vector3(30, 0, 0), Vector3(4, 0, 0)], "ArmL": [Vector3(-22, 0, 0), Vector3(30, 0, 0)],
			"ArmR": [Vector3(-22, 0, 0), Vector3(30, 0, 0)]},
	&"sweep": {"Body": [Vector3(0, 26, 0), Vector3(0, -30, 0)], "Tail": [Vector3(0, 50, 0), Vector3(0, -65, 0)],
			"Head": [Vector3(0, 24, 0), Vector3(0, -34, 0)]},
	&"hurl": {"Head": [Vector3(-14, 48, 0), Vector3(18, -10, 0)], "Body": [Vector3(-8, 14, 0), Vector3(8, -6, 0)],
			"ArmR": [Vector3(-60, 0, -10), Vector3(20, 0, 0)]},
	&"bite": {"Head": [Vector3(-32, 0, 0), Vector3(28, 0, 0)], "Jaw": [Vector3(40, 0, 0), Vector3(2, 0, 0)],
			"Body": [Vector3(-6, 0, 0), Vector3(8, 0, 0)]},
	&"breath": {"Head": [Vector3(-34, 0, 0), Vector3(18, 0, 0)], "Jaw": [Vector3(6, 0, 0), Vector3(38, 0, 0)]},
	&"tear": {"Body": [Vector3(12, 0, 0), Vector3(-16, 0, 0)], "Head": [Vector3(26, 0, 0), Vector3(-44, 0, 0)],
			"Jaw": [Vector3(4, 0, 0), Vector3(44, 0, 0)], "Tail": [Vector3(-10, 0, 0), Vector3(20, 0, 0)],
			"ArmL": [Vector3(20, 0, 0), Vector3(-50, 0, 12)], "ArmR": [Vector3(20, 0, 0), Vector3(-50, 0, -12)]},
	&"rush": {"Body": [Vector3(-6, 0, 0), Vector3(10, 0, 0)], "Head": [Vector3(30, 0, 0), Vector3(22, 0, 0)],
			"ArmL": [Vector3(-34, 0, 0), Vector3(36, 0, 0)], "ArmR": [Vector3(24, 0, 0), Vector3(-30, 0, 0)]},
	&"dive": {"Body": [Vector3(-16, 0, 0), Vector3(12, 0, 0)], "Head": [Vector3(26, 0, 0), Vector3(12, 0, 0)],
			"ArmL": [Vector3(-44, 0, 10), Vector3(10, 0, 14)], "ArmR": [Vector3(-44, 0, -10), Vector3(10, 0, -14)]},
	&"spent": {"Body": [Vector3(9, 0, 0), Vector3(9, 0, 0)], "Head": [Vector3(38, 0, 0), Vector3(38, 0, 0)],
			"Jaw": [Vector3(18, 0, 0), Vector3(18, 0, 0)]},
}
## Free wings open wide for these.
const WIDE_POSES: Array[StringName] = [&"tear", &"dive"]
const NECK_POSE := &"lunge"

## Degrees the left wing is turned by when strapped down, and when only folded; the right one mirrors it.
@export var bound_deg: Vector3 = Vector3(0, 74, -34)
@export var fold_deg: Vector3 = Vector3(0, 58, 24)
## Degrees the legs hang back in the air.
@export var tuck_deg: float = 34.0
## Times its length the neck reaches in the lunge.
@export var neck_stretch: float = 1.7

var _dragon: ChainedDragon
var _neck := 1.0


func _ready() -> void:
	super()
	_dragon = _boss as ChainedDragon
	_show_chains()


func own_poses() -> Dictionary:
	return OWN_POSES


func _process(delta: float) -> void:
	super(delta)
	if _dragon == null or _dragon.is_dead:
		return
	_show_chains()
	var shot := _dragon.pose_blow if _dragon.pose == NECK_POSE else 0.0
	_neck = lerpf(_neck, lerpf(1.0, neck_stretch, shot), minf(1.0, delta * follow * 1.6))
	var head := _parts.get("Head") as Node3D
	if head != null:
		head.scale = Vector3(1.0, 1.0, _neck)


## The straps on the wings are there until the wing chain breaks; the torn ends show once theirs has broken.
func _show_chains() -> void:
	var legs := _dragon != null and _dragon.legs_free
	var wings := _dragon != null and _dragon.wings_free
	%WingChain.visible = not wings
	%WingEnds.visible = wings
	%LegEndL.visible = legs
	%LegEndR.visible = legs


func _wanted_turns() -> Dictionary:
	var turns := super()
	var flying := clampf(_lift / 0.6, 0.0, 1.0)
	var free := _dragon != null and _dragon.wings_free
	var wide := flying if free else 0.0
	if free and WIDE_POSES.has(_dragon.pose):
		wide = maxf(wide, maxf(_dragon.pose_wind, _dragon.pose_blow))
	var fold := (fold_deg if free else bound_deg) * (1.0 - wide)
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
