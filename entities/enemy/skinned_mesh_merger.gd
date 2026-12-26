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
## join_gear goes further for characters known to allow it: what hangs still on a bone (helmet, cape, weapon) and the
## eyes go into the body too when they wear its material, so most units end as a single draw.
##
## The joined meshes are cached, so each kind of character is built once.

const EYES_SUFFIX := "Eyes"
## A level of detail is kept only when it is this many times coarser than the one before it.
const LOD_STEP := 1.6
## Meta on a part that was joined into another: the mesh it had, for whoever measures it.
const JOINED_META := &"joined_mesh"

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


## Joins the eyes and the gear on the bones of each skeleton into the body that wears the same material. Parts under a
## node named in apart stay their own: a script hides or lights them alone. Call it after merge_under.
static func join_gear(root: Node, apart: Array = []) -> void:
	if not enabled:
		return
	for skeleton: Skeleton3D in root.find_children("*", "Skeleton3D", true, false):
		var bodies: Array[MeshInstance3D] = []
		var gear: Array[MeshInstance3D] = []
		for part: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
			if not _is_plain(part) or not _is_shown_under(part, skeleton) or _is_apart(part, skeleton, apart):
				continue
			if part.skin != null:
				if part.get_parent() == skeleton:
					bodies.append(part)
			elif _attachment_of(part, skeleton) != null:
				gear.append(part)
		bodies.sort_custom(func(a: MeshInstance3D, b: MeshInstance3D) -> bool: return _vertex_count(a) > _vertex_count(b))
		while not bodies.is_empty():
			var body: MeshInstance3D = bodies.pop_front()
			var pieces: Array = [[body.mesh, -1, Transform3D.IDENTITY]]
			var joined: Array[MeshInstance3D] = []
			for other in bodies:
				if _wears_the_same(body, other) and other.skin == body.skin and other.transform == body.transform:
					pieces.append([other.mesh, -1, Transform3D.IDENTITY])
					joined.append(other)
			for part in gear:
				var hold := _attachment_of(part, skeleton)
				var bind := _bind_of(body.skin, skeleton, hold.bone_name)
				if bind < 0 or not _wears_the_same(body, part):
					continue
				# Where the part lies in the body's own mesh, so that the bone carries it as the attachment did.
				var place := body.transform.affine_inverse() * body.skin.get_bind_pose(bind).affine_inverse() * _place_in(part, hold)
				pieces.append([part.mesh, bind, place])
				joined.append(part)
			for part in joined:
				bodies.erase(part)
				gear.erase(part)
			if not joined.is_empty():
				_put_together(body, joined, pieces)


## A mesh of one plain surface with nothing of its own drawn on top.
static func _is_plain(part: MeshInstance3D) -> bool:
	var mesh := part.mesh as ArrayMesh
	return mesh != null and mesh.get_surface_count() == 1 and mesh.get_blend_shape_count() == 0 \
			and mesh.surface_get_primitive_type(0) == Mesh.PRIMITIVE_TRIANGLES \
			and mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_INDEX != 0 and part.material_overlay == null


static func _is_shown_under(part: Node3D, top: Node) -> bool:
	var node: Node = part
	while node != null and node != top:
		if node is Node3D and not (node as Node3D).visible:
			return false
		node = node.get_parent()
	return true


static func _is_apart(part: Node, top: Node, apart: Array) -> bool:
	var node := part
	while node != null and node != top:
		if StringName(node.name) in apart:
			return true
		node = node.get_parent()
	return false


static func _wears_the_same(body: MeshInstance3D, part: MeshInstance3D) -> bool:
	const LAYOUT := Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2
	return body.get_active_material(0) == part.get_active_material(0) and body.cast_shadow == part.cast_shadow \
			and body.layers == part.layers and body.transparency == part.transparency \
			and (body.mesh as ArrayMesh).surface_get_format(0) & LAYOUT == (part.mesh as ArrayMesh).surface_get_format(0) & LAYOUT


static func _attachment_of(part: Node, skeleton: Skeleton3D) -> BoneAttachment3D:
	var node := part.get_parent()
	while node != null and node != skeleton:
		if node is BoneAttachment3D:
			return node as BoneAttachment3D if node.get_parent() == skeleton else null
		node = node.get_parent()
	return null


## The part's transform as seen from the attachment that holds it.
static func _place_in(part: Node3D, hold: Node3D) -> Transform3D:
	var place := part.transform
	var node := part.get_parent()
	while node != hold:
		if node is Node3D:
			place = (node as Node3D).transform * place
		node = node.get_parent()
	return place


static func _bind_of(skin: Skin, skeleton: Skeleton3D, bone: StringName) -> int:
	var index := skeleton.find_bone(bone)
	for i in skin.get_bind_count():
		if skin.get_bind_name(i) == bone or (skin.get_bind_name(i) == &"" and skin.get_bind_bone(i) == index):
			return i
	return -1


static func _vertex_count(part: MeshInstance3D) -> int:
	return (part.mesh as ArrayMesh).surface_get_array_len(0)


static func _put_together(body: MeshInstance3D, joined: Array[MeshInstance3D], pieces: Array) -> void:
	var material := body.get_active_material(0)
	if not _cache.has(pieces):
		_cache[pieces] = _build(pieces)
	body.mesh = _cache[pieces]
	if body.material_override == null:
		body.set_surface_override_material(0, material)
	for part in joined:
		part.set_meta(JOINED_META, part.mesh)
		part.mesh = null


## The mesh a part is drawn with, its own or the one it gave to the body.
static func mesh_of(part: MeshInstance3D) -> Mesh:
	return part.mesh if part.mesh != null else part.get_meta(JOINED_META, null) as Mesh


## The arrays of a piece as they go into the body: a rigid one is moved to its place and hung on its bone alone.
static func _arrays_of(piece: Array, weights_each: int) -> Array:
	var arrays := (piece[0] as ArrayMesh).surface_get_arrays(0)
	var bind: int = piece[1]
	if bind < 0:
		return arrays
	var place: Transform3D = piece[2]
	var turn := place.basis.inverse().transposed()
	arrays[Mesh.ARRAY_VERTEX] = place * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in normals.size():
			normals[i] = (turn * normals[i]).normalized()
		arrays[Mesh.ARRAY_NORMAL] = normals
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for i in range(0, tangents.size(), 4):
			var along := (place.basis * Vector3(tangents[i], tangents[i + 1], tangents[i + 2])).normalized()
			tangents[i] = along.x
			tangents[i + 1] = along.y
			tangents[i + 2] = along.z
		arrays[Mesh.ARRAY_TANGENT] = tangents
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(count * weights_each)
	weights.resize(count * weights_each)
	for i in count:
		bones[i * weights_each] = bind
		weights[i * weights_each] = 1.0
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	return arrays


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
		sources.append([part.mesh, -1, Transform3D.IDENTITY])
	if not _cache.has(sources):
		_cache[sources] = _build(sources)
	carrier.mesh = _cache[sources]
	if carrier.material_override == null:
		carrier.set_surface_override_material(0, material)
	for i in range(1, parts.size()):
		(parts[i] as MeshInstance3D).mesh = null


## sources: [mesh, bind of the bone it hangs on or -1 for a skinned one, its place in the first mesh], the first skinned.
static func _build(sources: Array) -> ArrayMesh:
	var first := sources[0][0] as ArrayMesh
	var weights_each := 8 if first.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS != 0 else 4
	var joined: Array = []
	joined.resize(Mesh.ARRAY_MAX)
	var indices := PackedInt32Array()
	## Per source: its first vertex, its full-detail indices and its levels as [edge length, indices].
	var pieces: Array = []
	var offset := 0
	for source: Array in sources:
		var mesh := source[0] as ArrayMesh
		var arrays := _arrays_of(source, weights_each)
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
	var flags := first.surface_get_format(0) \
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
