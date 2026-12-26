class_name StaticMeshMerger
extends RefCounted
## Joins the still meshes of a built model (the fortress: wall blocks, trims, CSG arches, gate
## towers) into one mesh per material, so the model costs a few draws instead of a hundred.
## Each section (a direct child of the root) is joined on its own and the joined meshes go under
## it, so code that looks at one section (the tutorial outlining the gatehouse) still finds it.
## Within a section only parts in the same cell join.
##
## Joined: visible MeshInstance3D without bones or blend shapes, and visible root CSG shapes.
## Left as they are: anything with a script or under a node with one (the gate doors), anything in a group
## (something looks for it, as the OcclusionManager does for what it fades), a part
## with children (a collision body hung on it), multimeshes (already one draw), and parts whose
## material or arrays match no other. Vertices are moved into the section's space, so world-space
## shaders (the wall wear) see the same positions.

## Name of the node that replaces the parts of one material in a section.
const MERGED_NAME := &"MergedStatic"

## Side of the square cells, in metres, a section is cut into before joining, unless told otherwise: a joined mesh keeps a
## tight box, so camera culling and the OcclusionManager's box test stay as close as for the parts.
const CELL_SIZE := 10.0

## Joined meshes of the last join per section of a model scene: {place: {signature, meshes}}.
## One entry per section, replaced when the section's parts change. Never cleared: fine for the one
## fortress model, but each new scene that merges adds entries that live for the whole session.
static var _cache := {}

## Arrays carried over; a surface missing one joins only surfaces missing it too.
const _ARRAYS := [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]


## Joins each child section of `root`. Nodes named in `keep` (looked up by path elsewhere) stay,
## with all under them. Returns how many parts were removed.
static func merge_sections(root: Node3D, keep: Array[StringName] = []) -> int:
	var removed := 0
	for section in root.get_children():
		if section is Node3D and section.get_script() == null and not StringName(section.name) in keep:
			removed += merge_section(section as Node3D, keep)
	return removed


## Joins the parts under `section` into it. Returns how many parts were removed.
static func merge_section(section: Node3D, keep: Array[StringName] = [], cell_size := CELL_SIZE) -> int:
	var parts: Array = []
	_collect(section, section, parts, keep, cell_size)
	var groups := {}
	var order: Array = []
	for part in parts:
		for surface in part.surfaces:
			var key: String = surface.key
			if not groups.has(key):
				groups[key] = []
				order.append(key)
			(groups[key] as Array).append(surface)
	# Only parts whose every surface lands in a group of two or more are worth removing.
	var joined_keys := {}
	for key in order:
		if (groups[key] as Array).size() > 1:
			joined_keys[key] = true
	var removable: Array = []
	var removable_nodes := {}
	for part in parts:
		var all_joined := true
		for surface in part.surfaces:
			all_joined = all_joined and joined_keys.has(surface.key)
		if all_joined:
			removable.append(part)
			removable_nodes[part.node] = true
	if removable.size() < 2:
		return 0
	var kept_keys := {}
	for part in removable:
		for surface in part.surfaces:
			kept_keys[surface.key] = true
	# The same model joins the same way every time: reuse the meshes of the last join of this
	# section, so a run never builds (and leaves to the renderer) a new copy.
	var place := "%s:%s" % [section.owner.scene_file_path if section.owner != null else "", section.name]
	var signature := _signature(section, removable)
	var cached: Dictionary = _cache.get(place, {})
	if cached.get("signature", "") != signature:
		cached = {"signature": signature, "meshes": {}}
		_cache[place] = cached
	var meshes: Dictionary = cached.meshes
	for key in order:
		if not kept_keys.has(key):
			continue
		var pieces: Array = []
		for surface in groups[key]:
			if removable_nodes.has(surface.node):
				pieces.append(surface)
		if pieces.is_empty():
			continue
		var mesh: ArrayMesh = meshes.get(key)
		if mesh == null:
			mesh = _join(pieces)
			meshes[key] = mesh
		if mesh == null:
			continue
		var first: Dictionary = pieces[0]
		var joined := MeshInstance3D.new()
		joined.name = MERGED_NAME
		joined.mesh = mesh
		joined.material_override = first.material
		joined.cast_shadow = first.shadow
		joined.layers = first.layers
		section.add_child(joined, true)
	for part in removable:
		var node: Node = part.node
		node.get_parent().remove_child(node)
		node.free()
	return removable.size()


## The mesh with its surfaces of one look joined, so a tree whose bark and needles only differ in the colours of their
## corners costs one draw instead of two; the mesh itself when no two look the same. override is the material drawn
## over the whole mesh, null for its own. Meshes with bones, blend shapes or anything but triangles stay as they are.
static func join_surfaces(mesh: Mesh, override: Material = null) -> Mesh:
	var source := mesh as ArrayMesh
	if source == null or source.get_surface_count() < 2 or source.get_blend_shape_count() > 0:
		return mesh
	var groups := {}
	for i in source.get_surface_count():
		if source.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return mesh
		var arrays := source.surface_get_arrays(i)
		if arrays[Mesh.ARRAY_BONES] != null and arrays[Mesh.ARRAY_BONES].size() > 0:
			return mesh
		var material := source.surface_get_material(i)
		var present := PackedStringArray()
		for slot in _ARRAYS:
			present.append("1" if arrays[slot] != null and arrays[slot].size() > 0 else "0")
		var key := "%s|%s" % ["" if override != null else _material_key(material), "".join(present)]
		if not groups.has(key):
			groups[key] = {"pieces": [], "material": material}
		(groups[key].pieces as Array).append({"arrays": arrays, "xform": Transform3D.IDENTITY})
	if groups.size() == source.get_surface_count():
		return mesh
	var joined := ArrayMesh.new()
	for group: Dictionary in groups.values():
		joined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _join(group.pieces).surface_get_arrays(0))
		joined.surface_set_material(joined.get_surface_count() - 1, group.material)
	return joined


## What the joined meshes are made of: the parts, their places and looks.
static func _signature(section: Node3D, removable: Array) -> String:
	var lines := PackedStringArray()
	for part in removable:
		for surface in part.surfaces:
			lines.append("%s|%s|%s|%d" % [section.get_path_to(part.node), var_to_str(surface.xform), surface.key,
					(surface.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()])
	return str(hash("\n".join(lines)))


static func _collect(node: Node, section: Node3D, out: Array, keep: Array[StringName], cell_size: float) -> void:
	for child in node.get_children():
		if child.get_script() != null or not (child is Node3D) or not (child as Node3D).visible:
			continue
		if StringName(child.name) in keep or _is_grouped(child):
			continue
		if child is MeshInstance3D:
			var part := _mesh_part(child as MeshInstance3D, section, cell_size)
			if not part.is_empty():
				out.append(part)
				continue
		elif child is CSGShape3D:
			var part := _csg_part(child as CSGShape3D, section, cell_size)
			if not part.is_empty():
				out.append(part)
			# A CSG root holds its operands as children: never look inside.
			continue
		if child.get_class() == "Node3D" or child is MeshInstance3D:
			_collect(child, section, out, keep, cell_size)


## True for a node in a group; the engine's own groups start with an underscore.
static func _is_grouped(node: Node) -> bool:
	return node.get_groups().any(func(group: StringName) -> bool: return not String(group).begins_with("_"))


static func _mesh_part(node: MeshInstance3D, section: Node3D, cell_size: float) -> Dictionary:
	var mesh := node.mesh
	if mesh == null or node.get_child_count() > 0 or node.material_overlay != null:
		return {}
	if mesh is ArrayMesh and (mesh as ArrayMesh).get_blend_shape_count() > 0:
		return {}
	var surfaces: Array = []
	var part := {"node": node, "surfaces": surfaces}
	var to_section := _to_section(node, section)
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return {}
		var arrays := mesh.surface_get_arrays(s)
		if arrays[Mesh.ARRAY_BONES] != null and arrays[Mesh.ARRAY_BONES].size() > 0:
			return {}
		var material: Material = node.material_override
		if material == null:
			material = node.get_surface_override_material(s)
		if material == null:
			material = mesh.surface_get_material(s)
		surfaces.append(_surface(arrays, material, to_section, node, cell_size))
	return part if not surfaces.is_empty() else {}


static func _csg_part(node: CSGShape3D, section: Node3D, cell_size: float) -> Dictionary:
	if not node.is_root_shape() or node.material_overlay != null:
		return {}
	var built: Array = node.get_meshes()
	if built.size() < 2 or not built[1] is ArrayMesh:
		return {}
	var mesh := built[1] as ArrayMesh
	var surfaces: Array = []
	var part := {"node": node, "surfaces": surfaces}
	var to_section := _to_section(node, section) * (built[0] as Transform3D)
	for s in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return {}
		var material: Material = node.material_override if node.material_override != null else mesh.surface_get_material(s)
		surfaces.append(_surface(mesh.surface_get_arrays(s), material, to_section, node, cell_size))
	return part if not surfaces.is_empty() else {}


static func _to_section(node: Node3D, section: Node3D) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var at: Node = node
	while at != section and at != null:
		xform = (at as Node3D).transform * xform
		at = at.get_parent()
	return xform


## A surface names its part by node (not by the part's dictionary): a part already holds its
## surfaces, and a link back would make a cycle that reference counting never frees.
static func _surface(arrays: Array, material: Material, xform: Transform3D, node: GeometryInstance3D, cell_size: float) -> Dictionary:
	var present := PackedStringArray()
	for slot in _ARRAYS:
		present.append("1" if arrays[slot] != null and arrays[slot].size() > 0 else "0")
	var center: Vector3 = xform * node.get_aabb().get_center()
	var cell := Vector2i(floori(center.x / cell_size), floori(center.z / cell_size))
	var key := "%s|%d|%d|%s|%s" % [_material_key(material), node.cast_shadow, node.layers, "".join(present), cell]
	return {"node": node, "arrays": arrays, "material": material, "xform": xform,
			"shadow": node.cast_shadow, "layers": node.layers, "key": key}


## Materials with the same values join: the model gives each block its own copy of the same look.
## The key is kept in the material's meta, so it goes with the material.
const KEY_META := &"static_merge_key"


static func _material_key(material: Material) -> String:
	if material == null:
		return "none"
	if material.has_meta(KEY_META):
		return material.get_meta(KEY_META)
	var values := PackedStringArray([material.get_class()])
	for property in material.get_property_list():
		if property.usage & PROPERTY_USAGE_STORAGE == 0 or property.name in ["resource_name", "resource_path", "resource_local_to_scene"]:
			continue
		var value = material.get(property.name)
		values.append("%s=%s" % [property.name, str(value.get_instance_id()) if value is Object else var_to_str(value)])
	var key := str(hash("|".join(values)))
	material.set_meta(KEY_META, key)
	return key


static func _join(pieces: Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var indices := PackedInt32Array()
	var first: Array = pieces[0].arrays
	var has := {}
	for slot in _ARRAYS:
		has[slot] = first[slot] != null and first[slot].size() > 0
	for piece in pieces:
		var a: Array = piece.arrays
		var xform: Transform3D = piece.xform
		var basis := xform.basis
		var normal_basis := basis.inverse().transposed()
		# A mirrored part winds its triangles the other way: flip them back.
		var mirrored := basis.determinant() < 0.0
		var base := vertices.size()
		var src_vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for v in src_vertices:
			vertices.append(xform * v)
		if has[Mesh.ARRAY_NORMAL]:
			for n in (a[Mesh.ARRAY_NORMAL] as PackedVector3Array):
				normals.append((normal_basis * n).normalized())
		if has[Mesh.ARRAY_TANGENT]:
			var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
			for i in range(0, t.size(), 4):
				var dir := (basis * Vector3(t[i], t[i + 1], t[i + 2])).normalized()
				tangents.append_array([dir.x, dir.y, dir.z, -t[i + 3] if mirrored else t[i + 3]])
		if has[Mesh.ARRAY_COLOR]:
			colors.append_array(a[Mesh.ARRAY_COLOR])
		if has[Mesh.ARRAY_TEX_UV]:
			uvs.append_array(a[Mesh.ARRAY_TEX_UV])
		if has[Mesh.ARRAY_TEX_UV2]:
			uv2s.append_array(a[Mesh.ARRAY_TEX_UV2])
		var src_indices = a[Mesh.ARRAY_INDEX]
		if src_indices == null or (src_indices as PackedInt32Array).is_empty():
			src_indices = PackedInt32Array(range(src_vertices.size()))
		var tri: PackedInt32Array = src_indices
		for i in range(0, tri.size() - 2, 3):
			if mirrored:
				indices.append_array([base + tri[i], base + tri[i + 2], base + tri[i + 1]])
			else:
				indices.append_array([base + tri[i], base + tri[i + 1], base + tri[i + 2]])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = vertices
	out[Mesh.ARRAY_INDEX] = indices
	if has[Mesh.ARRAY_NORMAL]:
		out[Mesh.ARRAY_NORMAL] = normals
	if has[Mesh.ARRAY_TANGENT]:
		out[Mesh.ARRAY_TANGENT] = tangents
	if has[Mesh.ARRAY_COLOR]:
		out[Mesh.ARRAY_COLOR] = colors
	if has[Mesh.ARRAY_TEX_UV]:
		out[Mesh.ARRAY_TEX_UV] = uvs
	if has[Mesh.ARRAY_TEX_UV2]:
		out[Mesh.ARRAY_TEX_UV2] = uv2s
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh
