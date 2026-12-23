class_name DemonLordModel
extends DemonBossModel
## The Demon Lord. The plates (children named Plate...) are its armour: those named PlateWhole... break off in the
## second stage, where cracks (Crack...) show, the rest in the third, when the wings and what grew under it (Growth...)
## show and the jaws in its breast (MawL, MawR) stand open. Under a false lord it stands in armour and strikes with it.

const POSES_OWN: Dictionary[StringName, Dictionary] = {
	&"plant": {"ArmL": [Vector3(-165, 0, -18), Vector3(-45, 0, -12)], "ArmR": [Vector3(-165, 0, 18), Vector3(-45, 0, 12)],
			"Weapon": [Vector3(0, 0, 0), Vector3(130, 0, 0)], "Body": [Vector3(-12, 0, 0), Vector3(14, 0, 0)]},
	&"throw": {"ArmL": [Vector3(60, 0, 20), Vector3(-95, 0, 0)], "Body": [Vector3(0, -35, 0), Vector3(8, 25, 0)]},
	&"stare": {"Head": [Vector3(-18, 0, 0), Vector3(14, 0, 0)], "ArmL": [Vector3(-20, 0, 55), Vector3(-20, 0, 75)],
			"ArmR": [Vector3(-20, 0, -55), Vector3(-20, 0, -75)]},
	&"kneel": {"Body": [Vector3(26, 0, 0), Vector3(26, 0, 0)], "Head": [Vector3(20, 0, 0), Vector3(20, 0, 0)],
			"LegL": [Vector3(-40, 0, 0), Vector3(-40, 0, 0)], "LegR": [Vector3(40, 0, 0), Vector3(40, 0, 0)]},
}

## Degrees each jaw in its breast stands open by in the third stage.
@export var maw_deg: float = 52.0

var _double: LordDouble
var _plates: Array[Node] = []
var _wings: Array[Node] = []
var _shown_stage := 0
var _maws: Array[Node3D] = []


func _ready() -> void:
	super()
	var node := get_parent()
	while node != null and not node is LordDouble:
		node = node.get_parent()
	_double = node as LordDouble
	_plates = find_children("Plate*", "Node3D", true, false)
	_wings = find_children("Wing?", "Node3D", true, false)
	for maw: String in ["MawL", "MawR"]:
		_maws.append(find_child(maw) as Node3D)
	_dress(1)


func own_poses() -> Dictionary:
	return POSES_OWN


func _process(delta: float) -> void:
	super(delta)
	if _boss != null and _boss.stage != _shown_stage:
		_dress(_boss.stage)


func _dress(stage: int) -> void:
	_shown_stage = stage
	for plate: Node3D in _plates:
		plate.visible = stage < 2 if plate.name.begins_with("PlateWhole") else stage < 3
	for crack: Node3D in find_children("Crack*", "Node3D", true, false):
		crack.visible = stage == 2
	for growth: Node3D in find_children("Growth*", "Node3D", true, false):
		growth.visible = stage >= 3
	for i in _maws.size():
		_maws[i].rotation.y = deg_to_rad(maw_deg) * (1.0 if i == 0 else -1.0) if stage >= 3 else 0.0
	for wing: Node3D in _wings:
		wing.visible = stage >= 3


func _wanted_turns() -> Dictionary:
	if _double == null or _double.is_dead or _double.wind_share() <= 0.0:
		return super()
	var turns := {}
	var shape: Dictionary = POSES[&"strike"]
	for part: String in shape:
		turns[part] = (shape[part][0] as Vector3) * _double.wind_share()
	return turns
