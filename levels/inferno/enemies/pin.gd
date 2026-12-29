extends Node
## Keeps the commander where it is put: a claw's grip, or the walls of a ring. Runs after the
## commander has moved. radius 0 holds it on the spot; else it may move within radius of centre.

var centre := Vector3.ZERO
var radius := 0.0


func _init() -> void:
	process_physics_priority = 100


func _physics_process(_delta: float) -> void:
	var held := get_parent() as CharacterBody3D
	if held == null:
		return
	var out := Vector2(held.global_position.x - centre.x, held.global_position.z - centre.z)
	if out.length() <= radius:
		return
	out = out.limit_length(radius)
	held.global_position = Vector3(centre.x + out.x, held.global_position.y, centre.z + out.y)
