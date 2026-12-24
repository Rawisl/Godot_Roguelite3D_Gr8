class_name BloodAltarModel
extends DemonModel
## The altar of the Sacrifice Hierophant. It comes up in three steps: the ground of bodies heaves up, the ribs grow out round
## it, the hands lift the dish. Then only the blood in the dish moves: it beats.

const BASIN := preload("res://art/materials/hierophant_basin.tres")
## [part, the shares of the time it begins and is done at, metres it comes up from].
const STEPS: Array[Array] = [["Body", 0.0, 0.45, 1.5], ["Posts", 0.3, 0.8, 2.4], ["Bowl", 0.62, 1.0, 0.9], ["Basin", 0.8, 1.0, 0.5]]

@export var rise_time: float = 0.95
@export var beat_time: float = 1.0

var _joints: Array[Node3D] = []
var _places: Array[Transform3D] = []
var _age := 0.0


func _ready() -> void:
	super()
	for step in STEPS:
		var part := find_child(step[0], true, false) as Node3D
		_joints.append(part)
		_places.append(part.transform)
	(_joints[3] as MeshInstance3D).material_override = BASIN
	_rise()


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	_rise()
	var beat := exp(-fposmod(_age / beat_time, 1.0) * 6.0)
	ShaderParams.set_param(_joints[3] as MeshInstance3D, &"clock", _age)
	ShaderParams.set_param(_joints[3] as MeshInstance3D, &"beat", beat)
	ShaderParams.set_param(_joints[3] as MeshInstance3D, &"bright", 0.5)


func _rise() -> void:
	for i in STEPS.size():
		var share := clampf((_age / rise_time - STEPS[i][1]) / (STEPS[i][2] - STEPS[i][1]), 0.0, 1.0)
		var up := ease(share, 0.35)
		var place := _places[i]
		var shake := sin(_age * 55.0 + i) * 0.05 * (1.0 - share) * float(share > 0.0)
		_joints[i].visible = share > 0.0
		_joints[i].transform = Transform3D(place.basis.scaled(Vector3(lerpf(0.75, 1.0, up), 1.0, lerpf(0.75, 1.0, up))),
				place.origin + Vector3(shake, -float(STEPS[i][3]) * (1.0 - up), 0.0))
