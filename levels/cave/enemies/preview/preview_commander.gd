extends "res://entities/commander/commander.gd"
## The commander of the enemy preview: while auto_aim is finite it aims there instead of at the mouse.

var auto_aim := Vector3.INF


func _update_aim(camera: Camera3D) -> void:
	if not auto_aim.is_finite():
		super(camera)
		return
	aim_point = Vector3(auto_aim.x, global_position.y, auto_aim.z)
	var to := aim_point - global_position
	to.y = 0.0
	if to.length_squared() > 0.0001:
		aim_dir = to.normalized()
