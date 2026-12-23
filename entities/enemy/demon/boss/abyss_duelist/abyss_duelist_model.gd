class_name AbyssDuelistModel
extends DemonBossModel
## The Abyss Duelist. On top of the shared poses it has its own, a second sword it draws from its back in the second
## stage, a back that is bare while its three swords stand in the ground, a red rim while it guards and a whirl. An echo wears the same model without a boss and is told
## its pose.

const RIM := preload("res://art/materials/abyss_duelist_rim.tres")
const OWN_POSES: Dictionary[StringName, Dictionary] = {
	&"guard": {"ArmR": [Vector3(-75, -42, 0), Vector3(-75, -42, 0)], "Weapon": [Vector3(-50, 0, 0), Vector3(-50, 0, 0)],
			"ArmL": [Vector3(-45, 30, 0), Vector3(-45, 30, 0)], "Body": [Vector3(0, 12, 0), Vector3(0, 12, 0)]},
	&"back_cut": {"ArmR": [Vector3(-70, -80, 0), Vector3(-70, 80, 0)], "Body": [Vector3(0, -45, 0), Vector3(0, 45, 0)]},
	&"left_cut": {"ArmL": [Vector3(-70, -80, 0), Vector3(-70, 80, 0)], "Body": [Vector3(0, -45, 0), Vector3(0, 45, 0)]},
	&"crouch": {"Body": [Vector3(35, 0, 0), Vector3(20, 0, 0)], "ArmR": [Vector3(55, 0, 0), Vector3(-90, 0, 0)],
			"LegL": [Vector3(-40, 0, 0), Vector3(-50, 0, 0)], "LegR": [Vector3(35, 0, 0), Vector3(45, 0, 0)]},
	&"leap": {"ArmR": [Vector3(-165, 0, 0), Vector3(20, 0, 0)], "ArmL": [Vector3(-165, 0, 0), Vector3(20, 0, 0)],
			"Body": [Vector3(-14, 0, 0), Vector3(30, 0, 0)], "LegL": [Vector3(-45, 0, 0), Vector3(-30, 0, 0)],
			"LegR": [Vector3(30, 0, 0), Vector3(25, 0, 0)]},
	&"point": {"ArmR": [Vector3(-60, 0, 0), Vector3(-60, 0, 0)], "Body": [Vector3(0, 25, 0), Vector3(0, 25, 0)]},
	&"whirl": {"ArmR": [Vector3(0, 0, 80), Vector3(0, 0, 80)], "ArmL": [Vector3(0, 0, -80), Vector3(0, 0, -80)],
			"Body": [Vector3(0, -50, 0), Vector3(8, 0, 0)]},
	&"plant": {"ArmR": [Vector3(-165, 0, 0), Vector3(-10, 0, 0)], "ArmL": [Vector3(-150, 0, 0), Vector3(-10, 0, 0)],
			"Body": [Vector3(-10, 0, 0), Vector3(35, 0, 0)]},
	&"gather": {"ArmR": [Vector3(-170, 0, -15), Vector3(-170, 0, -15)], "ArmL": [Vector3(-150, 0, 15), Vector3(-150, 0, 15)],
			"Head": [Vector3(20, 0, 0), Vector3(20, 0, 0)]},
}

## Turns a second while it whirls.
@export var whirl_speed: float = 2.6

## The pose an echo was told, wound up and thrown as a boss's.
var held_pose: StringName = &""
var _held_wind := 0.0
var _held_blow := 0.0
var _two_swords := false
var _planted := false
var _rim: Array[MeshInstance3D] = []


func _ready() -> void:
	super()
	show_second_sword(false)
	var duelist := _boss as AbyssDuelist
	if duelist == null:
		return
	show_second_sword(duelist.stage >= 2)
	duelist.stage_changed.connect(func(stage: int) -> void: show_second_sword(stage >= 2))
	_build_rim()


func own_poses() -> Dictionary:
	return OWN_POSES


func show_second_sword(shown: bool) -> void:
	_two_swords = shown
	show_part("SecondSword", shown)
	_show_back()


func _show_back() -> void:
	show_part("BackSword1", not _planted)
	show_part("BackSword2", not _planted and not _two_swords)
	show_part("BackSword3", not _planted)


func copy_pose(pose_name: StringName, wind: float, blow: float) -> void:
	held_pose = pose_name
	_held_wind = wind
	_held_blow = blow


## A shell round every part, grown and seen from inside only: an outline. It is not part of the body, so the dark
## and the hit flash leave it alone.
func _build_rim() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var shell := MeshInstance3D.new()
		shell.name = "Rim"
		shell.mesh = mesh.mesh
		shell.material_override = RIM
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shell.visible = false
		shell.add_to_group(DarkVeil.SHOWN_GROUP)
		shell.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		mesh.add_child(shell)
		_rim.append(shell)


func _process(delta: float) -> void:
	super(delta)
	var duelist := _boss as AbyssDuelist
	if duelist == null:
		return
	if not _rim.is_empty() and _rim[0].visible != duelist.guarding:
		for shell in _rim:
			shell.visible = duelist.guarding
	if duelist.channeling != _planted:
		_planted = duelist.channeling
		_show_back()
	if TimeManager.is_paused:
		return
	if duelist.spinning:
		rotation.y = wrapf(rotation.y + TAU * whirl_speed * delta, -PI, PI)
	else:
		rotation.y = lerp_angle(rotation.y, 0.0, minf(1.0, delta * follow))


func _wanted_turns() -> Dictionary:
	if _boss != null:
		return super()
	var turns := {}
	var shape: Dictionary = OWN_POSES.get(held_pose, POSES.get(held_pose, {}))
	for part: String in shape:
		turns[part] = (shape[part][1] as Vector3) if _held_blow > 0.0 else (shape[part][0] as Vector3) * _held_wind
	return turns
