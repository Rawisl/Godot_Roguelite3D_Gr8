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
			"LegL": [Vector3(-40, 0, 0), Vector3(-40, 0, 0)], "LegR": [Vector3(40, 0, 0), Vector3(40, 0, 0)],
			"WingL": [Vector3(0, 0, -24), Vector3(0, 0, -24)], "WingR": [Vector3(0, 0, 24), Vector3(0, 0, 24)]},
}

## Degrees each jaw in its breast stands open by in the third stage.
@export var maw_deg: float = 52.0
@export_group("Core")
## The light in its open breast in the third stage: metres across, and how far it swells at rest, in a fight and in its
## last moves, 0 to 1.
@export var core_width: float = 2.0
@export_range(0.0, 1.0) var core_rest: float = 0.15
@export_range(0.0, 1.0) var core_plain: float = 0.55
@export_range(0.0, 1.0) var core_full: float = 1.0

const LordShed := preload("res://entities/enemy/demon/boss/demon_lord/lord_shed.gd")
const CORE_LOOK := preload("res://art/materials/demon_charge.tres")
## Where the core sits, in the space of the body.
const CORE_AT := Vector3(0.0, 1.03, 0.6)
## Moves that open it all the way.
const CORE_MOVES: Array[StringName] = [&"abyss_eye", &"black_apocalypse"]

var _double: LordDouble
var _plates: Array[Node] = []
var _wings: Array[Node] = []
var _shown_stage := 0
var _maws: Array[Node3D] = []
var _core: MeshInstance3D
var _core_share := 0.0
var _core_spin := 0.0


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
	if _double == null:
		_build_core()
	_dress(1)


func own_poses() -> Dictionary:
	return POSES_OWN


func _process(delta: float) -> void:
	super(delta)
	if _boss != null and _boss.stage != _shown_stage:
		_dress(_boss.stage)
	_tick_core(delta)


## A light in its breast, part of the picture and not of the body: the dark and the hit flash leave it alone.
func _build_core() -> void:
	var body := find_child("Body") as Node3D
	if _boss == null or body == null:
		return
	_core = MeshInstance3D.new()
	_core.name = "Core"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * core_width
	_core.mesh = quad
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core.material_override = CORE_LOOK
	_core.add_to_group(DarkVeil.SHOWN_GROUP)
	_core.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	body.add_child(_core)
	_core.position = CORE_AT
	_boss.look_of_fx().paint(_core)


## Dim and breathing while it kneels, steady in the fight, wide open in its last moves.
func _tick_core(delta: float) -> void:
	if _core == null or not _core.visible or _boss.is_dead:
		return
	delta *= TimeManager.arena_scale_for(self)
	var wanted := core_plain
	if _boss.move != null and _boss.pose == &"kneel":
		wanted = core_rest * (1.0 + 0.4 * sin(_clock * 2.5))
	elif _boss.move != null and CORE_MOVES.has(_boss.move.id):
		wanted = core_full
	_core_share = move_toward(_core_share, wanted, delta * 1.2)
	_core_spin += delta * lerpf(0.3, 1.6, _core_share)
	ShaderParams.set_param(_core, &"share", _core_share)
	ShaderParams.set_param(_core, &"spin", _core_spin)


## The plates this stage takes off burst away; none as it is dressed for the first time.
func _shed(stage: int) -> void:
	if _boss == null or _shown_stage == 0 or stage <= _shown_stage:
		return
	var lost: Array[MeshInstance3D] = []
	for plate in _plates:
		var mesh := plate as MeshInstance3D
		if mesh != null and mesh.visible and not _wears(plate, stage):
			lost.append(mesh)
	if lost.is_empty():
		return
	var shed := LordShed.new()
	_boss.get_parent().add_child(shed)
	shed.throw_off(lost, _boss.global_position)


func _wears(plate: Node, stage: int) -> bool:
	return stage < 2 if plate.name.begins_with("PlateWhole") else stage < 3


func _dress(stage: int) -> void:
	_shed(stage)
	_shown_stage = stage
	if _core != null:
		_core.visible = stage >= 3
	for plate: Node3D in _plates:
		plate.visible = _wears(plate, stage)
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
