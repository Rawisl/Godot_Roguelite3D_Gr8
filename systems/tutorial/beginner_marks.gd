class_name BeginnerMarks
extends Node3D
## Follow the visible gate geometry, including the arena model that replaces the blockout.
var _outlined: Array[MeshInstance3D] = []


func show_gate(fortress: Fortress) -> void:
	if not _outlined.is_empty():
		return
	var model := get_tree().get_first_node_in_group(&"fortress_model")
	var gate := model.get_node_or_null(^"Gatehouse") if model != null else null
	if gate == null:
		gate = fortress.get_node_or_null(^"Model")
	if gate == null:
		return
	for node in gate.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.material_overlay != null or not mesh.is_visible_in_tree():
			continue
		TownMarkers.add_outline(mesh)
		TownMarkers.set_outline(mesh, true, 1.0)
		_outlined.append(mesh)


func _exit_tree() -> void:
	hide_gate()


func hide_gate() -> void:
	for mesh in _outlined:
		if is_instance_valid(mesh):
			mesh.material_overlay = null
	_outlined.clear()
