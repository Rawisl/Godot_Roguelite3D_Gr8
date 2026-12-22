extends Node3D
## A hook on a bone: what hangs from it stays upright however the bone turns.

## The boss's look, whose turn and size the hanging mesh takes.
var look: Node3D


func _process(_delta: float) -> void:
	if not is_instance_valid(look):
		return
	var turned := Basis(Vector3.UP, look.global_rotation.y).scaled(look.global_basis.get_scale())
	global_transform = Transform3D(turned, global_position)
