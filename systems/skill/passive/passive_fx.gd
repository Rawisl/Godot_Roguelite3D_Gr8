class_name PassiveFx
extends RefCounted
## Small shared pieces of the passive cards: finding enemies round a point and the short looks of their
## blasts. Colours come from the materials in art/materials/passive_*.tres (art/palette.md).

## Height of the hit volume of a passive card's area: the same as the active skills'.
const HIT_HEIGHT := SkillData.DEFAULT_HIT_HEIGHT
## Height above the ground of a ring blast's look.
const RING_LIFT := 0.08


## Live, damageable enemies whose hurt box touches the cylinder of radius round centre.
static func enemies_round(caster: Node3D, centre: Vector3, radius: float) -> Array[Node3D]:
	return SkillGeometry.enemies_in_circle(caster, centre, radius, HIT_HEIGHT, &"passive")


## A flat ring on the ground that grows from a fifth of radius to radius and fades out over time seconds.
## Added beside the caster (to its parent). Returns the ring, null when the caster is gone.
static func ring(caster: Node3D, centre: Vector3, radius: float, material: Material, time := 0.35) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 6
	var node := _spawn(caster, torus, material, centre + Vector3.UP * RING_LIFT)
	if node == null:
		return null
	var full := Vector3(radius, 0.15, radius)
	node.scale = full * 0.2
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, ^"scale", full, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(node, ^"transparency", 1.0, time).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(node.queue_free)
	return node


## A ball of light of radius at point that pops up and fades over time seconds.
static func flash(caster: Node3D, point: Vector3, radius: float, material: Material, time := 0.25) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	var node := _spawn(caster, sphere, material, point)
	if node == null:
		return null
	node.scale = Vector3.ONE * radius * 0.4
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, ^"scale", Vector3.ONE * radius, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(node, ^"transparency", 1.0, time).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(node.queue_free)
	return node


static func _spawn(caster: Node3D, mesh: Mesh, material: Material, point: Vector3) -> MeshInstance3D:
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree() or caster.get_parent() == null:
		return null
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	caster.get_parent().add_child(node)
	node.global_position = point
	return node
