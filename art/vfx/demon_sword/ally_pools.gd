class_name AllyPools
extends MultiMeshInstance3D
## The pools of ink under the units that fight for the commander (HeroAlly), each with a rim that runs down with the
## unit's time: one draw call for all of them. The first ally makes it, beside the units; it goes with the last one.

const GROUP := &"ally_pools"
const LOOK := preload("res://art/materials/rampage_ally_pool.tres")
## Pools it makes room for at a time.
const STEP := 16

var _under: Array[HeroAlly] = []
var _clock := 0.0


## Lays one under an ally that is in the tree.
static func lay(ally: HeroAlly) -> void:
	for node in ally.get_tree().get_nodes_in_group(GROUP):
		if not node.is_queued_for_deletion() and (node as AllyPools).get_parent() == ally.unit.get_parent():
			(node as AllyPools)._under.append(ally)
			return
	var made := AllyPools.new()
	made.name = "AllyPools"
	made._under.append(ally)
	# The unit's parent may be busy taking the unit in.
	ally.unit.get_parent().add_child.call_deferred(made)


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-200.0, -20.0, -200.0), Vector3(400.0, 60.0, 400.0))
	material_override = LOOK
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = DemonCallBurst.ground_quad(1.25)


func _process(delta: float) -> void:
	_clock += delta
	_under = _under.filter(func(ally: Variant) -> bool: return is_instance_valid(ally) and is_instance_valid(ally.unit))
	if _under.is_empty():
		queue_free()
		return
	if multimesh.instance_count < _under.size():
		multimesh.instance_count = ceili(_under.size() / float(STEP)) * STEP
	multimesh.visible_instance_count = _under.size()
	for i in _under.size():
		var ally := _under[i]
		var stands := ally.unit.global_position
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(ally.pool_radius, 1.0, ally.pool_radius)), stands))
		multimesh.set_instance_custom_data(i, Color(ally.pool_radius, ally.own, ally.pool_spread(), ally.time_share()))
	ShaderParams.set_param(self, &"clock", _clock)
