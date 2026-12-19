class_name SkinnedMeshMerger
extends RefCounted
## Joins the skinned part meshes of a character model (body, head, jaw, eyes, arms, legs, cloak...)
## into one mesh per skeleton and material, so a unit costs one draw instead of ten. Each part
## keeps its own bones and weights: the merged skin holds every part's binds, and the bone indices
## of each part are moved to its binds in that skin, so the animations play exactly as before.
## A rigid part held in a BoneAttachment3D of that skeleton (a hood, a helmet, a cape, the weapon
## of a gltf scene in a hand slot) joins too, weighted fully to its bone, as long as every node
## between the slot and the part is a plain Node3D. A part under a node in KEEP_APART (the bomb
## that code finds by name) or under a node with a script stays as it is.
##
## A part is only joined with parts that draw the same way: same material, shadow, layers,
## vertex format and place under the skeleton. A part with blend shapes, hidden, or with an
## overlay stays apart. The merged mesh and skin are made once per set of parts and shared by
## every model built from the same files.

## Name of the node that replaces the parts.
const MERGED_NAME := &"MergedSkin"
## Props that code looks up by name to light or swap them: never joined.
const KEEP_APART: Array[StringName] = [&"Bomb"]

## Meta on the first part's mesh: merged [ArrayMesh, Skin] per set of parts. Kept on the source
## mesh, so it goes when the model's files are unloaded instead of piling up across runs.
const CACHE_META := &"skinned_merge_cache"


## Joins the parts under every Skeleton3D below `root`. Call it before the model's own scripts
## look at their meshes (from the unit's _enter_tree). Returns how many part nodes were removed.
static func merge_under(root: Node) -> int:
	var removed := 0
	for node in root.find_children("*", "Skeleton3D", true, false):
		removed += merge_skeleton(node as Skeleton3D)
	return removed


## Joins the parts that are direct children of `skeleton`. Returns how many were removed.
static func merge_skeleton(skeleton: Skeleton3D) -> int:
	var groups := {}
	var order: Array = []
	var candidates: Array = []
	for child in skeleton.get_children():
		if _can_merge(child as MeshInstance3D, skeleton):
			candidates.append({"node": child, "bone": -1})
		elif child is BoneAttachment3D:
			var slot := child as BoneAttachment3D
			if slot.override_pose or slot.use_external_skeleton or slot.get_script() != null:
				continue
			var bone := skeleton.find_bone(slot.bone_name) if slot.bone_name != "" else slot.bone_idx
			if bone < 0:
				continue
			_collect_rigid(slot, Transform3D.IDENTITY, bone, candidates)
	for entry in candidates:
		var key := _group_key(entry.node, entry.bone >= 0)
		if not groups.has(key):
			groups[key] = []
			order.append(key)
		(groups[key] as Array).append(entry)
	var removed := 0
	for key in order:
		var parts: Array = groups[key]
		if parts.size() < 2:
			continue
		var merged := _merged_for(parts, skeleton)
		if merged.is_empty():
			continue
		var first: MeshInstance3D = null
		for entry in parts:
			if entry.bone < 0:
				first = entry.node
				break
		if first == null:
			continue
		var joined := MeshInstance3D.new()
		joined.name = MERGED_NAME
		joined.mesh = merged[0]
		joined.skin = merged[1]
		joined.transform = first.transform
		joined.material_override = first.material_override
		joined.cast_shadow = first.cast_shadow
		joined.layers = first.layers
		joined.gi_mode = first.gi_mode
		joined.extra_cull_margin = first.extra_cull_margin
		skeleton.add_child(joined, true)
		skeleton.move_child(joined, first.get_index())
		joined.skeleton = NodePath("..")
		joined.owner = first.owner
		for entry in parts:
			var node: Node = entry.node
			node.get_parent().remove_child(node)
			node.free()
			removed += 1
	return removed


## Rigid parts under `node`, with where each sits in the slot.
static func _collect_rigid(node: Node, offset: Transform3D, bone: int, out: Array) -> void:
	for child in node.get_children():
		if StringName(child.name) in KEEP_APART:
			continue
		if _can_merge_rigid(child as MeshInstance3D):
			out.append({"node": child, "bone": bone, "bind": offset * (child as MeshInstance3D).transform})
		elif child.get_class() == "Node3D" and child.get_script() == null and (child as Node3D).visible:
			_collect_rigid(child, offset * (child as Node3D).transform, bone, out)


static func _can_merge(part: MeshInstance3D, skeleton: Skeleton3D) -> bool:
	if not _plain(part):
		return false
	if part.skeleton != NodePath("..") and part.get_node_or_null(part.skeleton) != skeleton:
		return false
	var mesh := part.mesh as ArrayMesh
	if mesh == null or mesh.get_blend_shape_count() > 0:
		return false
	for i in mesh.get_surface_count():
		if mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_BONES == 0:
			return false
		if part.get_surface_override_material(i) != null:
			return false
	return true


## A rigid part under a bone slot: no bones of its own, joined weighted fully to the slot's bone.
static func _can_merge_rigid(part: MeshInstance3D) -> bool:
	if not _plain(part):
		return false
	var mesh := part.mesh as ArrayMesh
	if mesh == null or mesh.get_blend_shape_count() > 0:
		return false
	for i in mesh.get_surface_count():
		if mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_BONES != 0:
			return false
		if mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return false
		if part.get_surface_override_material(i) != null:
			return false
	return true


static func _plain(part: MeshInstance3D) -> bool:
	return part != null and part.mesh != null and part.visible and part.material_overlay == null \
			and part.get_script() == null and part.get_child_count() == 0


## Parts with the same key draw alike and may share one mesh. A rigid part joins only parts
## that sit right on the skeleton (identity transform), since its bind places it from there.
static func _group_key(part: MeshInstance3D, rigid: bool) -> String:
	var mesh := part.mesh as ArrayMesh
	var parts := PackedStringArray()
	parts.append(str(part.material_override.get_instance_id() if part.material_override != null else 0))
	parts.append(str(part.cast_shadow))
	parts.append(str(part.layers))
	parts.append(var_to_str(Transform3D.IDENTITY if rigid else part.transform))
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i)
		var format := mesh.surface_get_format(i) & _FORMAT_MASK
		if rigid:
			format |= Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS
		parts.append("%d/%d/%d" % [
			material.get_instance_id() if material != null and part.material_override == null else 0,
			format, mesh.surface_get_primitive_type(i)])
	return "|".join(parts)


## Arrays that must match for two surfaces to be appended.
const _FORMAT_MASK := Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT \
		| Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2 \
		| Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS | Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS


## [ArrayMesh, Skin] for these parts, from the cache or built now; empty when they cannot join.
static func _merged_for(parts: Array, skeleton: Skeleton3D) -> Array:
	var ids := PackedStringArray()
	for entry in parts:
		var p: MeshInstance3D = entry.node
		if entry.bone >= 0:
			ids.append("%d@%d:%s" % [p.mesh.get_instance_id(), entry.bone, var_to_str(entry.bind)])
		else:
			ids.append("%d:%d" % [p.mesh.get_instance_id(), p.skin.get_instance_id() if p.skin != null else 0])
	var key := "%d#%s" % [skeleton.get_bone_count(), ",".join(ids)]
	var holder: Mesh = (parts[0].node as MeshInstance3D).mesh
	var cache: Dictionary = holder.get_meta(CACHE_META, {})
	if cache.has(key):
		return cache[key]
	var built := _build(parts, skeleton)
	cache[key] = built
	holder.set_meta(CACHE_META, cache)
	return built


static func _build(parts: Array, skeleton: Skeleton3D) -> Array:
	var skin := Skin.new()
	var bind_index := {}
	# Surfaces by material slot: index in the merged mesh -> arrays being appended.
	var surfaces: Array = []
	var surface_materials: Array = []
	var primitive := Mesh.PRIMITIVE_TRIANGLES
	# Bone slots per vertex in the skinned parts; rigid parts are padded to match.
	var per_vertex := 4
	for entry in parts:
		if entry.bone < 0:
			var m: ArrayMesh = (entry.node as MeshInstance3D).mesh
			if m.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS:
				per_vertex = 8
	for entry in parts:
		var p: MeshInstance3D = entry.node
		var mesh := p.mesh as ArrayMesh
		if entry.bone >= 0:
			# The slot follows its bone's pose, and the part sits at its transform in the slot.
			var rigid_key := "%d|%s" % [entry.bone, var_to_str(entry.bind)]
			if not bind_index.has(rigid_key):
				bind_index[rigid_key] = skin.get_bind_count()
				skin.add_bind(entry.bone, entry.bind)
			var rigid_bind: int = bind_index[rigid_key]
			for s in mesh.get_surface_count():
				if s >= surfaces.size():
					surfaces.append([])
					surface_materials.append(mesh.surface_get_material(s))
				var rigid_arrays := mesh.surface_get_arrays(s)
				var count := (rigid_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				var bone_ids := PackedInt32Array()
				bone_ids.resize(count * per_vertex)
				var weights := PackedFloat32Array()
				weights.resize(count * per_vertex)
				for v in count:
					bone_ids[v * per_vertex] = rigid_bind
					weights[v * per_vertex] = 1.0
				rigid_arrays[Mesh.ARRAY_BONES] = bone_ids
				rigid_arrays[Mesh.ARRAY_WEIGHTS] = weights
				(surfaces[s] as Array).append(rigid_arrays)
			continue
		var src_skin := p.skin if p.skin != null else skeleton.create_skin_from_rest_transforms()
		# Where each bind of this part goes in the merged skin.
		var remap := PackedInt32Array()
		for b in src_skin.get_bind_count():
			# A named bind follows its bone by name, as the engine does.
			var bone := src_skin.get_bind_bone(b)
			var bone_name := src_skin.get_bind_name(b)
			if bone_name != &"" and skeleton.find_bone(bone_name) >= 0:
				bone = skeleton.find_bone(bone_name)
			if bone < 0:
				bone = b
			var pose := src_skin.get_bind_pose(b)
			var bind_key := "%d|%s" % [bone, var_to_str(pose)]
			if not bind_index.has(bind_key):
				bind_index[bind_key] = skin.get_bind_count()
				skin.add_bind(bone, pose)
			remap.append(bind_index[bind_key])
		for s in mesh.get_surface_count():
			primitive = mesh.surface_get_primitive_type(s)
			if s >= surfaces.size():
				surfaces.append([])
				surface_materials.append(mesh.surface_get_material(s))
			var arrays := mesh.surface_get_arrays(s)
			var bones = arrays[Mesh.ARRAY_BONES]
			if bones is PackedInt32Array:
				var moved := PackedInt32Array(bones)
				for i in moved.size():
					var index := moved[i]
					moved[i] = remap[index] if index >= 0 and index < remap.size() else 0
				arrays[Mesh.ARRAY_BONES] = moved
			elif bones is PackedFloat32Array:
				var moved_f := PackedFloat32Array(bones)
				for i in moved_f.size():
					var index_f := int(moved_f[i])
					moved_f[i] = remap[index_f] if index_f >= 0 and index_f < remap.size() else 0
				arrays[Mesh.ARRAY_BONES] = moved_f
			else:
				return []
			(surfaces[s] as Array).append(arrays)
	var merged := ArrayMesh.new()
	for s in surfaces.size():
		var joined := _append_all(surfaces[s])
		if joined.is_empty():
			return []
		var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if _bones_per_vertex(joined) == 8 else 0
		merged.add_surface_from_arrays(primitive, joined, [], {}, flags)
		if surface_materials[s] != null:
			merged.surface_set_material(s, surface_materials[s])
	return [merged, skin]


## Appends surface arrays of one format into one; indices move past the vertices before them.
static func _append_all(list: Array) -> Array:
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	var vertex_count := 0
	for arrays in list:
		var a: Array = arrays
		var count := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var indices = a[Mesh.ARRAY_INDEX]
		if indices == null:
			indices = PackedInt32Array(range(count))
		for slot in Mesh.ARRAY_MAX:
			var value = a[slot]
			if slot == Mesh.ARRAY_INDEX:
				value = indices
			if value == null:
				if out[slot] != null:
					return []
				continue
			if slot == Mesh.ARRAY_INDEX:
				var moved := PackedInt32Array(value)
				for i in moved.size():
					moved[i] += vertex_count
				value = moved
			if out[slot] == null:
				if vertex_count > 0:
					return []
				out[slot] = value.duplicate()
			else:
				out[slot].append_array(value)
		vertex_count += count
	return out


static func _bones_per_vertex(arrays: Array) -> int:
	var vertices := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var bones = arrays[Mesh.ARRAY_BONES]
	return bones.size() / vertices if vertices > 0 and bones != null else 4
