class_name SacrificeHierophantModel
extends DemonBossModel
## The Sacrifice Hierophant. It glides on the heap it grew from instead of walking, drops of blood circle it, faster
## while it casts, the hands over its head part round a heart of blood while it sacrifices, and a shell stands round it as long as its altar does.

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

## Turns a second of the drops round it, at rest and while a move runs, and how high it hovers and drifts.
@export var halo_speed: float = 0.25
@export var halo_cast_speed: float = 0.9
@export var hover: float = 0.12
@export var hover_drift: float = 0.08
## Degrees each of the praying hands opens by for a rite.
@export var pray_deg: float = 30.0

@onready var _halo := find_child("Halo") as Node3D
@onready var _pray_l := find_child("PrayL") as Node3D
@onready var _pray_r := find_child("PrayR") as Node3D
@onready var _shell := %Shell as Node3D


func _ready() -> void:
	super()
	_shell.visible = false
	show_part("Offering", false)
	_shell.add_to_group(DarkVeil.SHOWN_GROUP)
	_shell.add_to_group(HitReactionManager.NO_FLASH_GROUP)


func own_poses() -> Dictionary:
	return OWN_POSES


func _process(delta: float) -> void:
	super(delta)
	if _boss != null and (_boss.is_dead or TimeManager.is_paused):
		return
	position.y += hover + sin(_clock * 1.8) * hover_drift
	_halo.rotation.y += TAU * delta * (halo_cast_speed if _boss != null and _boss.move != null else halo_speed)
	var rite := _boss != null and _boss.move != null and SacrificeHierophant.SACRIFICES.has(_boss.move.id)
	show_part("Offering", rite)
	var part_by := deg_to_rad(pray_deg) if rite else 0.0
	_pray_l.rotation.z = lerp_angle(_pray_l.rotation.z, -part_by, minf(1.0, delta * follow))
	_pray_r.rotation.z = lerp_angle(_pray_r.rotation.z, part_by, minf(1.0, delta * follow))
	var priest := _boss as SacrificeHierophant
	_shell.visible = priest != null and priest.is_shielded()
