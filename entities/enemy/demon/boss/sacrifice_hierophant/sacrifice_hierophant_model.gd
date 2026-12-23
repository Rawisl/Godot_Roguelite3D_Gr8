class_name SacrificeHierophantModel
extends DemonBossModel
## The Sacrifice Hierophant. It glides on the heap it grew from instead of walking, drops of blood circle it, faster
## and drawn out to streaks as a move winds up, and are drawn into its chest for the last rite, the hands over its head part round a heart of blood while it sacrifices, and a shell stands round it as long as its altar does.

const OWN_POSES: Dictionary[StringName, Dictionary] = {
	# The scythe is held upright: a raised arm turns it back by as much, the reaping one lays it out ahead.
	&"reap": {"ArmR": [Vector3(-80, -75, 0), Vector3(-80, 85, 0)], "Weapon": [Vector3(170, 0, 0), Vector3(170, 0, 0)],
			"Body": [Vector3(0, -50, 0), Vector3(8, 50, 0)], "ArmL": [Vector3(-30, 0, -30), Vector3(-40, 0, -50)]},
	&"point": {"ArmL": [Vector3(-95, 0, 0), Vector3(-95, 0, 0)], "Body": [Vector3(-6, 20, 0), Vector3(10, -10, 0)],
			"Head": [Vector3(10, 0, 0), Vector3(10, 0, 0)]},
	&"cast": {"ArmL": [Vector3(-120, 0, 25), Vector3(-150, 0, 40)], "ArmR": [Vector3(-120, 0, -25), Vector3(-150, 0, -40)],
			"Weapon": [Vector3(120, 0, 0), Vector3(150, 0, 0)], "Head": [Vector3(-15, 0, 0), Vector3(-25, 0, 0)]},
	&"raise": {"ArmL": [Vector3(-60, 0, -40), Vector3(-160, 0, -20)], "ArmR": [Vector3(-60, 0, 40), Vector3(-160, 0, 20)],
			"Weapon": [Vector3(60, 0, 0), Vector3(160, 0, 0)],
			"Body": [Vector3(18, 0, 0), Vector3(-14, 0, 0)], "Head": [Vector3(20, 0, 0), Vector3(-25, 0, 0)]},
	&"wide": {"ArmL": [Vector3(-20, 0, -85), Vector3(-20, 0, -85)], "ArmR": [Vector3(-20, 0, 85), Vector3(-20, 0, 85)],
			"Weapon": [Vector3(20, 0, 0), Vector3(20, 0, 0)], "Head": [Vector3(-25, 0, 0), Vector3(-25, 0, 0)]},
	&"bleed": {"ArmL": [Vector3(-75, 45, 0), Vector3(-20, 0, -85)], "ArmR": [Vector3(-75, -45, 0), Vector3(-20, 0, 85)],
			"Weapon": [Vector3(75, 0, 0), Vector3(20, 0, 0)],
			"Body": [Vector3(25, 0, 0), Vector3(-12, 0, 0)], "Head": [Vector3(25, 0, 0), Vector3(-30, 0, 0)]},
}

const TRAIL := preload("res://art/materials/demon_hierophant_trail.tres")
## Copies of the drops that make their streaks.
const TRAIL_STEPS := 6
## The drops are drawn in when the wind-up of the last rite is this far.
const GATHERED_AT := 0.75
## Game seconds a ripple takes over the shell; no new one starts before it is nearly gone.
const RIPPLE_TIME := 0.6
const RIPPLE_REST := 0.4

## Turns a second of the drops round it, at rest and at the end of a wind-up, and how high it hovers and drifts.
@export var halo_speed: float = 0.25
@export var halo_cast_speed: float = 1.2
## How fast that changes, how flat the ellipse they run on is, and the seconds of its way a drop drags behind it.
@export var halo_quickening: float = 1.4
@export var halo_ellipse := Vector2(1.15, 0.85)
@export var halo_trail: float = 0.12
@export var hover: float = 0.12
@export var hover_drift: float = 0.08
## Degrees each of the praying hands opens by for a rite.
@export var pray_deg: float = 30.0

var _spin := 0.0
var _orbit := 0.0
## 0 the drops are out on their way round, 1 they are in its chest.
var _gathered := 0.0
var _halo_at := Vector3.ZERO
var _trail: MultiMesh
var _ripple := 0.0
var _ripple_strength := 1.0

@onready var _halo := find_child("Halo") as Node3D
@onready var _pray_l := find_child("PrayL") as Node3D
@onready var _pray_r := find_child("PrayR") as Node3D
@onready var _shell := %Shell as MeshInstance3D


func _ready() -> void:
	super()
	_shell.visible = false
	show_part("Offering", false)
	_shell.add_to_group(DarkVeil.SHOWN_GROUP)
	_shell.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	_halo_at = _halo.position
	_add_trail()
	var priest := _boss as SacrificeHierophant
	if priest != null:
		priest.shell_struck.connect(_on_shell_struck)


func own_poses() -> Dictionary:
	return OWN_POSES


func _process(delta: float) -> void:
	super(delta)
	if _boss != null and (_boss.is_dead or TimeManager.is_paused):
		return
	position.y += hover + sin(_clock * 1.8) * hover_drift
	_turn_halo(delta * TimeManager.arena_scale_for(self))
	var rite := _boss != null and _boss.move != null and SacrificeHierophant.SACRIFICES.has(_boss.move.id)
	show_part("Offering", rite)
	var part_by := deg_to_rad(pray_deg) if rite else 0.0
	_pray_l.rotation.z = lerp_angle(_pray_l.rotation.z, -part_by, minf(1.0, delta * follow))
	_pray_r.rotation.z = lerp_angle(_pray_r.rotation.z, part_by, minf(1.0, delta * follow))
	var priest := _boss as SacrificeHierophant
	_shell.visible = priest != null and priest.is_shielded()
	if _shell.visible:
		_ripple = maxf(0.0, _ripple - delta * TimeManager.arena_scale_for(self) / RIPPLE_TIME)
		ShaderParams.set_param(_shell, &"hit", _ripple * _ripple_strength)


## Quicker and quicker while a move winds up, then back to its slow round.
func _turn_halo(delta: float) -> void:
	var wind := _boss.pose_wind if _boss != null else 0.0
	var gathering := _boss != null and _boss.move != null and _boss.move.id == &"last_rite" and wind > 0.0
	_spin = move_toward(_spin, 0.0 if gathering else lerpf(halo_speed, halo_cast_speed, wind), delta * halo_quickening)
	_orbit = wrapf(_orbit + TAU * delta * _spin, 0.0, TAU)
	# Drawn in with the wind-up, thrown out again with the arms.
	_gathered = clampf(wind / GATHERED_AT, 0.0, 1.0) if gathering else move_toward(_gathered, 0.0, delta * 4.0)
	var out := lerpf(1.0, 0.08, _gathered * _gathered)
	_halo.transform = Transform3D(Basis.from_scale(Vector3(halo_ellipse.x, 1.0, halo_ellipse.y) * out) * Basis(Vector3.UP, _orbit), _halo_at)
	_show_trail()


## The drops once more behind themselves, thinner and thinner, on the same way round.
func _add_trail() -> void:
	var drops := _halo as MeshInstance3D
	if drops == null:
		return
	_trail = MultiMesh.new()
	_trail.transform_format = MultiMesh.TRANSFORM_3D
	_trail.use_colors = true
	_trail.mesh = drops.mesh
	_trail.instance_count = TRAIL_STEPS
	for i in TRAIL_STEPS:
		_trail.set_instance_color(i, Color(Color.WHITE, 1.0 - float(i + 1) / (TRAIL_STEPS + 1)))
	var streaks := MultiMeshInstance3D.new()
	streaks.name = "Trail"
	streaks.multimesh = _trail
	streaks.material_override = TRAIL
	streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streaks.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	_halo.add_child(streaks)
	_show_trail()


func _show_trail() -> void:
	if _trail == null:
		return
	var step := TAU * _spin * halo_trail / TRAIL_STEPS
	for i in TRAIL_STEPS:
		_trail.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -step * (i + 1)), Vector3.ZERO))


## A blow on the shell sends a ripple over it from the side it came from.
func _on_shell_struck(way: Vector3) -> void:
	if _ripple > RIPPLE_REST:
		return
	_ripple = 1.0
	_ripple_strength = 0.4 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	var from := _shell.global_basis.inverse() * -way
	ShaderParams.set_param(_shell, &"hit_dir", from.normalized() if from.length_squared() > 0.001 else Vector3.BACK)
