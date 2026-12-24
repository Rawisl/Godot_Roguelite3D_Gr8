class_name DragonWhelpModel
extends DemonModel
## A demon of blocks with a pair of beating wings, WingL and WingR.

@export var flap_deg: float = 38.0
@export var flap_speed: float = 15.0

@onready var _wing_l := find_child("WingL") as Node3D
@onready var _wing_r := find_child("WingR") as Node3D


func _process(delta: float) -> void:
	super(delta)
	if _unit != null and (_unit.is_dead or _unit.frozen_timer > 0.0):
		return
	var beat := deg_to_rad(flap_deg) * sin(_clock * flap_speed)
	_wing_l.rotation.z = beat
	_wing_r.rotation.z = -beat
