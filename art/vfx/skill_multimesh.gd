class_name SkillMultiMesh
extends RefCounted
## The MultiMesh set up the skill effects share: 3D instances placed in world space, no shadows.


## A MultiMesh of count instances of mesh. aabb is the box it is culled by, custom and colors the per
## instance data it carries. visible_instance_count is left to the caller.
static func make(mesh: Mesh, count: int, aabb: AABB, custom := false, colors := false) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = custom
	multi.use_colors = colors
	multi.mesh = mesh
	multi.instance_count = count
	multi.custom_aabb = aabb
	clear(multi)
	return multi


## Fills every instance of multi with zeros (a zero transform draws nothing). A freshly allocated
## multimesh holds undefined data on some renderers, and every instance is visible until
## visible_instance_count is set, so the garbage (even NaN) would flash over the screen on the first
## frame, and an instance whose transform alone is set later would keep garbage colours.
static func clear(multi: MultiMesh) -> void:
	var stride := 12 + (4 if multi.use_colors else 0) + (4 if multi.use_custom_data else 0)
	var zeros := PackedFloat32Array()
	zeros.resize(multi.instance_count * stride)
	multi.buffer = zeros


## Adds multi under parent as node_name, at the world origin whatever the parent does.
static func attach(parent: Node, node_name: String, multi: MultiMesh, material: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	parent.add_child(node)
	node.global_transform = Transform3D.IDENTITY
	return node
