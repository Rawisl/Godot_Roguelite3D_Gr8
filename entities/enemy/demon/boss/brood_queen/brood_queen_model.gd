class_name BroodQueenModel
extends DemonBossModel
## The Brood Queen's own poses, the nest on her back that opens as she lays or calls, and the fire round it that grows
## with every whelp she has to avenge.

const OWN_POSES: Dictionary[StringName, Dictionary] = {
	&"tail_lash": {"Body": [Vector3(0, 60, 0), Vector3(0, 190, 0)], "Tail": [Vector3(0, 45, 0), Vector3(0, -40, 0)]},
	&"lay": {"Body": [Vector3(-14, 0, 0), Vector3(6, 0, 0)], "Tail": [Vector3(35, 0, 0), Vector3(-25, 0, 0)],
			"Head": [Vector3(30, 0, 0), Vector3(-10, 0, 0)], "WingL": [Vector3(0, 0, 25), Vector3(0, 0, 0)],
			"WingR": [Vector3(0, 0, -25), Vector3(0, 0, 0)]},
	&"shelter": {"WingL": [Vector3(0, 0, 40), Vector3(0, -75, -20)], "WingR": [Vector3(0, 0, -40), Vector3(0, 75, 20)],
			"Head": [Vector3(-10, 0, 0), Vector3(35, 0, 0)]},
}

## Moves the brood on her back hatches in.
const BROOD_MOVES: Array[StringName] = [&"lay_eggs", &"brood_call", &"emergency_clutch"]

var _wrath: Node3D


func _ready() -> void:
	super()
	_wrath = find_child("Wrath") as Node3D
	show_part("Wrath", false)
	_hatch(false)


func own_poses() -> Dictionary:
	return OWN_POSES


func _process(delta: float) -> void:
	super(delta)
	var queen := _boss as BroodQueen
	if queen == null or _wrath == null:
		return
	_hatch(queen.move != null and BROOD_MOVES.has(queen.move.id))
	var share := queen.wrath() / maxf(queen.brood().wrath_most, 0.01)
	_wrath.visible = share > 0.0
	_wrath.scale = Vector3.ONE * lerpf(0.4, 1.0, share)


func _hatch(open: bool) -> void:
	show_part("BroodFull", not open)
	show_part("BroodOpen", open)
