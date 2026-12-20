class_name SkillGeometry
extends RefCounted
## Shape helpers shared by the active skills.

const SkillHitOrder = preload("res://systems/skill/skill_hit_order.gd")

## Enemy hurt boxes only: skills never touch structures.
const HIT_MASK := HitboxQuery.ENEMY_HURT_LAYER
const MAX_RESULTS := 128


## First box shape among the children of an area, whatever the node is called. Null when there is none.
static func find_box_shape(area: Area3D) -> CollisionShape3D:
	if area == null:
		return null
	for child in area.get_children():
		var shape_node := child as CollisionShape3D
		if shape_node != null and shape_node.shape is BoxShape3D:
			return shape_node
	return null


## A query for enemy hurt boxes with one shape, ready for hit(). tag names the skill for debug tools.
static func make_query(shape: Shape3D, tag: StringName = &"") -> HitboxQuery:
	var query := HitboxQuery.new(HIT_MASK, MAX_RESULTS)
	query.set_shape(shape)
	query.tag = tag
	return query


## A cylinder shape standing on the ground plane: radius, height (the volume spans y 0..height).
static func make_cylinder(radius: float, height: float) -> CylinderShape3D:
	var cylinder := CylinderShape3D.new()
	set_cylinder(cylinder, radius, height)
	return cylinder


static func set_cylinder(cylinder: CylinderShape3D, radius: float, height: float) -> void:
	cylinder.radius = radius
	cylinder.height = height


## World transform that puts a cylinder or box of the given height on the ground at foot.
static func standing_transform(foot: Vector3, height: float, basis: Basis = Basis.IDENTITY) -> Transform3D:
	return Transform3D(basis, foot + Vector3.UP * (height * 0.5))


## Live, damageable enemies whose hurt box touches the cylinder of radius round centre, in hit order
## from the caster. tag names the query for debug tools.
static func enemies_in_circle(caster: Node3D, centre: Vector3, radius: float, height: float = SkillData.DEFAULT_HIT_HEIGHT,
		tag: StringName = &"") -> Array[Node3D]:
	var result: Array[Node3D] = []
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree() or radius <= 0.0:
		return result
	var world := caster.get_world_3d()
	if world == null:
		return result
	var query := make_query(make_cylinder(radius, height), tag)
	var hits := query.hit(world.direct_space_state, standing_transform(centre, height))
	return damageable(SkillHitOrder.order(hits, caster, SkillHitOrder.caster_aim(caster)))


## Drops anything that is gone, dying or cannot take damage.
static func damageable(candidates: Array[Node3D]) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for enemy in candidates:
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		if enemy.get("is_dead") == true or not enemy.has_method("take_damage"):
			continue
		result.append(enemy)
	return result
