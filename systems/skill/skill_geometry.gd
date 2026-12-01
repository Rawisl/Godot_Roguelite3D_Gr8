class_name SkillGeometry
extends RefCounted
## Shape helpers shared by the active skills.


## First box shape among the children of an area, whatever the node is called. Null when there is none.
static func find_box_shape(area: Area3D) -> CollisionShape3D:
	if area == null:
		return null
	for child in area.get_children():
		var shape_node := child as CollisionShape3D
		if shape_node != null and shape_node.shape is BoxShape3D:
			return shape_node
	return null


## The point of enemy that an area skill measures to from `from`: the nearest point of an
## enemy's hurt shape at its own height (get_flat_hit_point, as the commander's sword uses), else
## the node's centre. Every skill measures the result flat.
static func hit_point(enemy: Node3D, from: Vector3) -> Vector3:
	if enemy.has_method(&"get_flat_hit_point"):
		return enemy.call(&"get_flat_hit_point", from)
	return enemy.global_position
