class_name AllyShot
extends Projectile
## A shot of an ally hero's basic attack, which follows its target. The hero itself lands the blow, so a shot hurts,
## pushes and counts the same way as a swing does.


## Where a shot from there meets the target, at the height it flies.
static func aim_at(node: Node3D, from: Vector3) -> Vector3:
	var at: Vector3 = node.call(&"get_flat_hit_point", from) if node.has_method(&"get_flat_hit_point") else node.global_position
	return Vector3(at.x, from.y, at.z)


func _physics_process(delta: float) -> void:
	if is_instance_valid(intended_target) and intended_target.is_inside_tree() and intended_target.get(&"is_dead") != true:
		target_pos = aim_at(intended_target, start_pos)
	super(delta)


func _apply_hit(target_node: Node) -> void:
	if _has_hit or not is_instance_valid(target_node) or _is_friendly(target_node):
		return
	_clean_source()
	_has_hit = true
	var hero := source as AllyHero
	if hero != null and target_node.has_method(&"take_damage"):
		hero.land_blow(target_node as Node3D, target_pos - start_pos)
	queue_free()
