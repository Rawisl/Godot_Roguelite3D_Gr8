class_name DemonWave
extends Node3D
## A blade of force that runs over the ground: it hits each body it passes once and is gone at the end of its way.

var _way := Vector3.FORWARD
var _speed := 0.0
var _left := 0.0
var _radius := 1.0
var _strike: DemonStrike


## Sent from a point along way, length metres far; radius is half its width. look dresses every mesh under it.
func send(from: Vector3, way: Vector3, speed: float, length: float, radius: float, strike: DemonStrike, look: Material) -> void:
	global_position = Vector3(from.x, 0.0, from.z)
	rotation.y = atan2(way.x, way.z)
	_way = way
	_speed = speed
	_left = length
	_radius = radius
	_strike = strike
	scale = Vector3.ONE * radius
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = look


func _physics_process(delta: float) -> void:
	if _strike == null:
		return
	delta *= TimeManager.arena_scale_for(self)
	var step := minf(_speed * delta, _left)
	global_position += _way * step
	_left -= step
	_strike.spared.append_array(_strike.land_in(get_tree(), DemonArea.circle(global_position, _radius)))
	if _left <= 0.0:
		queue_free()
