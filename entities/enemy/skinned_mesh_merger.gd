extends RefCounted
## Joins the skinned parts of a character (head, body, arms, legs...) into one mesh, so it costs one
## draw and one skinning pass instead of one of each per part.
##
## No node is removed or renamed: the first part of a group carries the joined mesh and the others are
## emptied (mesh = null), so scripts that hold on to the parts or walk them keep working. A joined
## part can no longer be hidden or recoloured on its own: doing so changes nothing, or the whole
## joined mesh on the first part. A character that needs that must keep the part out of the join.
## Parts are only joined when nothing tells them apart: same skeleton, bind pose, material, vertex layout and
## node settings. Eyes are never joined with the rest, as some model scripts give them a material of
## their own by name. Rigid meshes (weapons, helmets) are left alone.
##
## The joined meshes are cached, so each kind of character is built once.

const EYES_SUFFIX := "Eyes"
## A level of detail is kept only when it is this many times coarser than the one before it.
const LOD_STEP := 1.6

## Off only for before-and-after comparisons.
static var enabled := true
## [source meshes] -> the joined ArrayMesh.
static var _cache: Dictionary = {}


static func merge_under(root: Node) -> void:
	if not enabled:
		return
	var groups := {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if not _can_join(part):
			continue
		var key := _group_key(part)
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(part)
	for parts: Array in groups.values():
		if parts.size() > 1:
			_join(parts)


static func _can_join(part: MeshInstance3D) -> bool:
	if part.skin == null or not part.visible or not part.get_parent() is Skeleton3D:
		return false
	var mesh := part.mesh as ArrayMesh
	return mesh != null and mesh.get_surface_count() == 1 and mesh.get_blend_shape_count() == 0 \
			and mesh.surface_get_primitive_type(0) == Mesh.PRIMITIVE_TRIANGLES \
			and mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_INDEX != 0


static func _group_key(part: MeshInstance3D) -> Array:
	var binds := []
	for i in part.skin.get_bind_count():
		binds.append([part.skin.get_bind_name(i), part.skin.get_bind_bone(i), part.skin.get_bind_pose(i)])
	return [
		part.get_parent(), binds, part.transform, part.skeleton,
		part.get_active_material(0), part.material_override == null, part.material_overlay,
		(part.mesh as ArrayMesh).surface_get_format(0),
		part.cast_shadow, part.layers, part.transparency,
		String(part.name).ends_with(EYES_SUFFIX),
	]


static func _join(parts: Array) -> void:
	var carrier := parts[0] as MeshInstance3D
	var material := carrier.get_active_material(0)
	var sources := []
	for part: MeshInstance3D in parts:
		sources.append(part.mesh)
	if not _cache.has(sources):
		_cache[sources] = _build(sources)
	carrier.mesh = _cache[sources]
	if carrier.material_override == null:
		carrier.set_surface_override_material(0, material)
	for i in range(1, parts.size()):
		(parts[i] as MeshInstance3D).mesh = null


static func _build(sources: Array) -> ArrayMesh:
	var joined: Array = []
	joined.resize(Mesh.ARRAY_MAX)
	var indices := PackedInt32Array()
	## Per source: its first vertex, its full-detail indices and its levels as [edge length, indices].
	var pieces: Array = []
	var offset := 0
	for mesh: ArrayMesh in sources:
		var arrays := mesh.surface_get_arrays(0)
		var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for slot in Mesh.ARRAY_MAX:
			if slot == Mesh.ARRAY_INDEX or arrays[slot] == null:
				continue
			if joined[slot] == null:
				joined[slot] = arrays[slot]
			else:
				var all: Variant = joined[slot]
				all.append_array(arrays[slot])
				joined[slot] = all
		var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		pieces.append([offset, full, _levels(mesh, count)])
		_append_offset(indices, full, offset)
		offset += count
	joined[Mesh.ARRAY_INDEX] = indices

	var result := ArrayMesh.new()
	var flags := (sources[0] as ArrayMesh).surface_get_format(0) \
			& (Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES | Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, joined, [], _joined_levels(pieces), flags)
	return result


static func _append_offset(target: PackedInt32Array, source: PackedInt32Array, offset: int) -> void:
	var start := target.size()
	target.resize(start + source.size())
	for i in source.size():
		target[start + i] = source[i] + offset


## The levels of detail the importer made for a mesh, finest first.
static func _levels(mesh: ArrayMesh, vertex_count: int) -> Array:
	var levels := []
	for level: Dictionary in RenderingServer.mesh_get_surface(mesh.get_rid(), 0).get("lods", []):
		var bytes: PackedByteArray = level.index_data
		var indices: PackedInt32Array
		if vertex_count > 0xffff:
			indices = bytes.to_int32_array()
		else:
			indices.resize(bytes.size() / 2)
			for i in indices.size():
				indices[i] = bytes.decode_u16(i * 2)
		levels.append([float(level.edge_length), indices])
	levels.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return levels


## At each edge length, every part draws the coarsest of its own levels that is no coarser than that,
## so the joined mesh never loses more detail than the parts did apart.
static func _joined_levels(pieces: Array) -> Dictionary:
	var lengths: Array = []
	for piece: Array in pieces:
		for level: Array in piece[2]:
			lengths.append(level[0])
	lengths.sort()
	var result := {}
	var last := 0.0
	for length: float in lengths:
		if length < last * LOD_STEP:
			continue
		last = length
		var indices := PackedInt32Array()
		for piece: Array in pieces:
			var chosen: PackedInt32Array = piece[1]
			for level: Array in piece[2]:
				if level[0] <= length:
					chosen = level[1]
			_append_offset(indices, chosen, piece[0])
		result[length] = indices
	return result
