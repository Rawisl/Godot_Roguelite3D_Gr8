class_name AbyssDuelistModel
extends DemonBossModel
## The Abyss Duelist. On top of the shared poses it has its own, a second sword it draws from its back in the second
## stage, a back that is bare while its three swords stand in the ground, a red rim while it guards and a whirl. An echo wears the same model without a boss and is told
## its pose.

const AURA := preload("res://art/materials/abyss_aura_armour.tres")
const AURA_LOOK := preload("res://art/vfx/demon/looks/abyss.tres")
## Seconds the power takes to spread over the armour, and to go.
const AURA_TIME := 0.18
const OWN_POSES: Dictionary[StringName, Dictionary] = {
	&"guard": {"ArmR": [Vector3(-75, -42, 0), Vector3(-75, -42, 0)], "Weapon": [Vector3(-50, 0, 0), Vector3(-50, 0, 0)],
			"ArmL": [Vector3(-45, 30, 0), Vector3(-45, 30, 0)], "Body": [Vector3(0, 12, 0), Vector3(0, 12, 0)]},
	# The cuts coil the whole body one way and throw it the other; the head stays on whoever is cut at.
	&"sweep": {"ArmR": [Vector3(-80, 95, 0), Vector3(-70, -95, 0)], "Weapon": [Vector3(-22, 0, 0), Vector3(12, 0, 0)],
			"ArmL": [Vector3(20, 0, -20), Vector3(48, 0, -35)], "Body": [Vector3(4, 52, 0), Vector3(16, -56, 0)],
			"Head": [Vector3(0, -34, 0), Vector3(-8, 36, 0)], "LegL": [Vector3(-14, 0, 0), Vector3(30, 0, 0)],
			"LegR": [Vector3(18, 0, 0), Vector3(-34, 0, 0)]},
	&"back_cut": {"ArmR": [Vector3(-74, -92, 0), Vector3(-72, 92, 0)], "Weapon": [Vector3(-22, 0, 0), Vector3(12, 0, 0)],
			"ArmL": [Vector3(-25, 0, -15), Vector3(40, 0, -30)], "Body": [Vector3(4, -52, 0), Vector3(16, 54, 0)],
			"Head": [Vector3(0, 34, 0), Vector3(-8, -36, 0)], "LegL": [Vector3(20, 0, 0), Vector3(-34, 0, 0)],
			"LegR": [Vector3(-14, 0, 0), Vector3(30, 0, 0)]},
	&"left_cut": {"ArmL": [Vector3(-80, -95, 0), Vector3(-70, 95, 0)], "ArmR": [Vector3(20, 0, 20), Vector3(48, 0, 35)],
			"Body": [Vector3(4, -52, 0), Vector3(16, 56, 0)], "Head": [Vector3(0, 34, 0), Vector3(-8, -36, 0)],
			"LegL": [Vector3(20, 0, 0), Vector3(-34, 0, 0)], "LegR": [Vector3(-14, 0, 0), Vector3(30, 0, 0)]},
	&"strike": {"ArmR": [Vector3(-172, 0, 8), Vector3(26, 0, 0)], "Weapon": [Vector3(-28, 0, 0), Vector3(14, 0, 0)],
			"ArmL": [Vector3(-150, 0, -8), Vector3(18, 0, 0)], "Body": [Vector3(-20, 0, 0), Vector3(36, 0, 0)],
			"Head": [Vector3(16, 0, 0), Vector3(-22, 0, 0)], "LegL": [Vector3(-26, 0, 0), Vector3(-36, 0, 0)],
			"LegR": [Vector3(22, 0, 0), Vector3(34, 0, 0)]},
	&"crouch": {"Body": [Vector3(38, 0, 0), Vector3(22, 0, 0)], "ArmR": [Vector3(58, 0, 0), Vector3(-92, 0, 0)],
			"ArmL": [Vector3(30, 0, -20), Vector3(50, 0, -25)], "Head": [Vector3(-26, 0, 0), Vector3(-16, 0, 0)],
			"LegL": [Vector3(-42, 0, 0), Vector3(-52, 0, 0)], "LegR": [Vector3(36, 0, 0), Vector3(46, 0, 0)]},
	&"leap": {"ArmR": [Vector3(-168, 0, 0), Vector3(24, 0, 0)], "ArmL": [Vector3(-168, 0, 0), Vector3(24, 0, 0)],
			"Weapon": [Vector3(-30, 0, 0), Vector3(16, 0, 0)], "Body": [Vector3(-18, 0, 0), Vector3(38, 0, 0)],
			"Head": [Vector3(20, 0, 0), Vector3(-20, 0, 0)], "LegL": [Vector3(-50, 0, 0), Vector3(-38, 0, 0)],
			"LegR": [Vector3(34, 0, 0), Vector3(32, 0, 0)]},
	# A salute, then the point of the sword at whoever is challenged.
	&"point": {"ArmR": [Vector3(-118, 24, 0), Vector3(-84, 0, 0)], "Weapon": [Vector3(-62, 0, 0), Vector3(22, 0, 0)],
			"ArmL": [Vector3(24, 0, -14), Vector3(46, 0, -32)], "Body": [Vector3(-6, 12, 0), Vector3(12, -24, 0)],
			"Head": [Vector3(14, -10, 0), Vector3(-8, 20, 0)], "LegL": [Vector3(0, 0, 0), Vector3(-30, 0, 0)],
			"LegR": [Vector3(0, 0, 0), Vector3(26, 0, 0)]},
	&"whirl": {"ArmR": [Vector3(-10, 0, 84), Vector3(-10, 0, 84)], "ArmL": [Vector3(-10, 0, -84), Vector3(-10, 0, -84)],
			"Body": [Vector3(4, -56, 0), Vector3(14, 0, 0)], "LegL": [Vector3(-16, 0, 0), Vector3(-20, 0, 0)],
			"LegR": [Vector3(16, 0, 0), Vector3(20, 0, 0)]},
	&"plant": {"ArmR": [Vector3(-165, 0, 0), Vector3(-10, 0, 0)], "ArmL": [Vector3(-150, 0, 0), Vector3(-10, 0, 0)],
			"Body": [Vector3(-14, 0, 0), Vector3(40, 0, 0)], "LegL": [Vector3(-14, 0, 0), Vector3(-30, 0, 0)],
			"LegR": [Vector3(14, 0, 0), Vector3(28, 0, 0)]},
	# Held from the planted swords to the cut that ends the duel, which is thrown out of the same stance.
	&"gather": {"ArmR": [Vector3(-170, 0, -15), Vector3(-170, 0, -15)], "ArmL": [Vector3(-150, 0, 15), Vector3(-150, 0, 15)],
			"Body": [Vector3(-8, 0, 0), Vector3(-8, 0, 0)], "Head": [Vector3(10, 0, 0), Vector3(10, 0, 0)],
			"LegL": [Vector3(-16, 0, 0), Vector3(-16, 0, 0)], "LegR": [Vector3(16, 0, 0), Vector3(16, 0, 0)]},
	&"final_cut": {"ArmR": [Vector3(-178, 0, -10), Vector3(34, 0, 0)], "ArmL": [Vector3(-162, 0, 10), Vector3(24, 0, 0)],
			"Weapon": [Vector3(-8, 0, 0), Vector3(18, 0, 0)], "Body": [Vector3(-20, 0, 0), Vector3(44, 0, 0)],
			"Head": [Vector3(20, 0, 0), Vector3(-24, 0, 0)], "LegL": [Vector3(-24, 0, 0), Vector3(-46, 0, 0)],
			"LegR": [Vector3(24, 0, 0), Vector3(42, 0, 0)]},
}

## Turns a second while it whirls.
@export var whirl_speed: float = 2.2
## And as the whirl ends.
@export var whirl_speed_end: float = 4.2
## How fast it gets up to that, in turns a second each second.
@export var whirl_start: float = 9.0
## How fast its parts follow a pose while it raises its arms over the planted swords: slower than a cut.
@export var gather_follow: float = 7.0

## The pose an echo was told, wound up and thrown as a boss's.
var held_pose: StringName = &""
var _held_wind := 0.0
var _held_blow := 0.0
var _two_swords := false
var _planted := false
var _whirl := 0.0
var _cut_follow := 0.0
var _rim: Array[MeshInstance3D] = []
var _aura := 0.0
var _aura_clock := 0.0


func _ready() -> void:
	super()
	_cut_follow = follow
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


## A shell over every part that lights up along its cracks and edges while it guards. It is not part of the body, so the
## dark and the hit flash leave it alone.
func _build_rim() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var shell := MeshInstance3D.new()
		shell.name = "Rim"
		shell.mesh = mesh.mesh
		shell.material_override = AURA
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shell.visible = false
		shell.add_to_group(DarkVeil.SHOWN_GROUP)
		shell.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		mesh.add_child(shell)
		AURA_LOOK.paint(shell)
		_rim.append(shell)


func _process(delta: float) -> void:
	var duelist := _boss as AbyssDuelist
	if duelist != null:
		follow = gather_follow if duelist.channeling else _cut_follow
	super(delta)
	if duelist == null:
		return
	_show_aura(duelist.guarding, delta)
	if duelist.channeling != _planted:
		_planted = duelist.channeling
		_show_back()
	if TimeManager.is_paused:
		return
	if duelist.spinning:
		_whirl = move_toward(_whirl, lerpf(whirl_speed, whirl_speed_end, duelist.spin_share()), whirl_start * delta)
		rotation.y = wrapf(rotation.y + TAU * _whirl * delta, -PI, PI)
	else:
		_whirl = 0.0
		rotation.y = lerp_angle(rotation.y, 0.0, minf(1.0, delta * follow))


func _show_aura(on: bool, delta: float) -> void:
	if not on and _aura <= 0.0:
		return
	_aura = move_toward(_aura, 1.0 if on else 0.0, delta / AURA_TIME)
	_aura_clock += delta
	for shell in _rim:
		shell.visible = _aura > 0.0
		ShaderParams.set_param(shell, &"power", _aura)
		ShaderParams.set_param(shell, &"clock", _aura_clock)


func _wanted_turns() -> Dictionary:
	var turns := {}
	if _boss != null:
		turns = super()
		if _boss.pose_blow <= 0.0 and _boss.pose_wind > 0.0:
			for part: String in turns:
				turns[part] = (turns[part] as Vector3) * _coiled(_boss.pose_wind) / _boss.pose_wind
		return turns
	var shape: Dictionary = OWN_POSES.get(held_pose, POSES.get(held_pose, {}))
	for part: String in shape:
		turns[part] = (shape[part][1] as Vector3) if _held_blow > 0.0 else (shape[part][0] as Vector3) * _coiled(_held_wind)
	return turns


## A wind-up goes back fast and then hangs there: the stance is read before the cut, not on its way to it.
static func _coiled(wind: float) -> float:
	var left := 1.0 - clampf(wind, 0.0, 1.0)
	return 1.0 - left * left * left
