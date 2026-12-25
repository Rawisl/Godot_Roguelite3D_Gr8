class_name LimbJoint
extends RefCounted
## Gives a limb made in one piece an elbow or a knee: cuts its mesh in two at a point and hangs the lower half there. The
## halves lap over each other, so no hole opens as the joint bends. What is worn on the limb is cut with it, or goes along
## whole. The cut meshes are kept: a second body of the same model costs nothing.

## Node name ending of the lower half of something worn on the limb.
const LOW := "Low"

static var _cuts: Dictionary[String, Mesh] = {}


## limb is cut at `at`, in its own space, lap metres past it on both sides. worn_whole hangs on the lower half from now
## on, worn_cut is cut there too. Returns the lower half, called joint_name; it turns round the joint.
static func bend(limb: MeshInstance3D, at: Vector3, lap: float, joint_name: String, worn_whole: Array[String] = [],
		worn_cut: Array[String] = []) -> MeshInstance3D:
	var lower := _lower_half(limb, at, lap)
	lower.name = joint_name
	limb.add_child(lower)
	lower.position = at
	lower.owner = limb.owner
	for part_name in worn_whole:
		var part := limb.get_node_or_null(NodePath(part_name)) as Node3D
		if part == null:
			continue
		var stood := part.position
		part.reparent(lower, false)
		part.position = stood - at
		part.owner = limb.owner
	for part_name in worn_cut:
		var part := limb.get_node_or_null(NodePath(part_name)) as MeshInstance3D
		if part == null:
			continue
		var half := _lower_half(part, at - part.position, lap)
		half.name = part_name + LOW
		half.visible = part.visible
		lower.add_child(half)
		half.owner = limb.owner
	return lower


## Leaves the part its upper half and returns the lower one, its middle at the joint.
static func _lower_half(part: MeshInstance3D, at: Vector3, lap: float) -> MeshInstance3D:
	var whole := part.mesh
	var lower := MeshInstance3D.new()
	lower.mesh = _cut(whole, at, lap, true)
	lower.cast_shadow = part.cast_shadow
	lower.layers = part.layers
	part.mesh = _cut(whole, at, lap, false)
	return lower


static func _cut(whole: Mesh, at: Vector3, lap: float, low: bool) -> Mesh:
	var key := "%d %.2f %.2f %s" % [whole.get_rid().get_id(), at.y, lap, low]
	if not _cuts.has(key):
		_cuts[key] = _half_of(whole, at, lap, low)
	return _cuts[key]


static func _half_of(whole: Mesh, at: Vector3, lap: float, low: bool) -> Mesh:
	var half := ArrayMesh.new()
	for surface in whole.get_surface_count():
		var arrays := whole.surface_get_arrays(surface)
		var kept := _faces_of(arrays, at.y, lap, low)
		if kept.is_empty():
			continue
		half.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _pick(arrays, kept, at if low else Vector3.ZERO))
		half.surface_set_material(half.get_surface_count() - 1, whole.surface_get_material(surface))
	return half


## Corners of the faces on that side of the cut, three by three.
static func _faces_of(arrays: Array, cut: float, lap: float, low: bool) -> PackedInt32Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var corners := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		corners = arrays[Mesh.ARRAY_INDEX]
	else:
		corners = PackedInt32Array(range(points.size()))
	var kept := PackedInt32Array()
	for i in range(0, corners.size(), 3):
		var height := (points[corners[i]].y + points[corners[i + 1]].y + points[corners[i + 2]].y) / 3.0
		if (low and height <= cut + lap) or (not low and height >= cut - lap):
			kept.append_array([corners[i], corners[i + 1], corners[i + 2]])
	return kept


## Only the corners that are used, moved so that `middle` becomes the origin.
static func _pick(arrays: Array, kept: PackedInt32Array, middle: Vector3) -> Array:
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
		if arrays[kind] == null:
			continue
		var picked: Variant = arrays[kind].duplicate()
		picked.resize(kept.size())
		for i in kept.size():
			picked[i] = arrays[kind][kept[i]] - middle if kind == Mesh.ARRAY_VERTEX else arrays[kind][kept[i]]
		result[kind] = picked
	return result
