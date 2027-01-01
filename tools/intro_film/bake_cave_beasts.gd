extends SceneTree
## Bakes the cave's own monsters for the film of the whole campaign (art/journey_film/, shown by
## levels/intro_film/journey_beast.gd): each is one mesh whose blend shapes are three more steps of its walk and its
## fall. The film paints them in one flat colour, so their small parts, eyes and studs, are left out. Run it after
## changing them in tools/art/build_cave_monsters.py, for all or for the ones named:
##   godot --headless --path . -s res://tools/intro_film/bake_cave_beasts.gd [-- spider cave_abyss]

const OUT := "res://art/journey_film/%s.res"
const UNITS := "res://levels/cave/enemies/units/%s.tscn"
const SHAPES: Array[StringName] = [&"gait_1", &"gait_2", &"gait_3", &"down"]
## File -> the unit it is of, the clips it walks and falls by, and small: a piece whose longest side is under this
## many metres does not show. thick: how much stouter the bones that begin so are than in the game, as from so far
## off, in one colour, thin legs are lost. core: what is coloured from here on across the palette lies between the
## stones, where the film does not see it, and is left out.
const BEASTS := {
	"spider": {"unit": "spider", "walk": &"Run", "fall": &"Death", "small": 0.17, "thick": {"Leg": 1.9, "Tibia": 1.9}, "core": 1.0},
	"cave_abyss": {"unit": "cave_abyss", "walk": &"move/Walking_A", "fall": &"general/Death_A", "small": 0.33, "thick": {}, "core": 0.75},
}


func _initialize() -> void:
	_bake_all.call_deferred()


func _bake_all() -> void:
	await process_frame
	var names := OS.get_cmdline_user_args()
	for file: String in BEASTS:
		if names.is_empty() or file in names:
			await _bake(file, BEASTS[file])
	quit()


func _bake(file: String, beast: Dictionary) -> void:
	# Only the unit's Model: the unit itself would need a run around it.
	var unit := (load(UNITS % beast.unit) as PackedScene).instantiate()
	var model := unit.get_node(^"Model") as Node3D
	unit.remove_child(model)
	for child in model.find_children("*", "", true, false):
		child.owner = null
	unit.free()
	root.add_child(model)
	await process_frame
	var player := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var parts: Array[Dictionary] = []
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or part.mesh is PrimitiveMesh or not part.is_visible_in_tree() or not _is_worn(part, model):
			continue
		var arrays := part.mesh.surface_get_arrays(0)
		var size := part.global_basis.get_scale().x
		parts.append({"part": part, "arrays": arrays,
				"kept": _without_small_pieces(arrays[Mesh.ARRAY_VERTEX], _without_core(arrays, beast.core), float(beast.small) / size)})

	var walk := player.get_animation(beast.walk).length
	var poses: Array[Array] = []
	for step in 4:
		poses.append(await _posed(player, parts, beast.thick, beast.walk, walk * step / 4.0))
	poses.append(await _posed(player, parts, beast.thick, beast.fall, player.get_animation(beast.fall).length))
	# Fallen it lies on the floor, whatever it wears is under it.
	var low := INF
	for point: Vector3 in poses[4][Mesh.ARRAY_VERTEX]:
		low = minf(low, point.y)
	for i in poses[4][Mesh.ARRAY_VERTEX].size():
		poses[4][Mesh.ARRAY_VERTEX][i].y -= low + 0.05

	var order := PackedInt32Array()
	var base := 0
	for entry in parts:
		for i: int in entry.kept[1]:
			order.append(base + i)
		base += entry.kept[0].size()
	var mesh := ArrayMesh.new()
	# Each shape is a whole pose, not a difference from the first.
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for shape in SHAPES:
		mesh.add_blend_shape(shape)
	var first: Array = poses[0].duplicate()
	first[Mesh.ARRAY_INDEX] = order
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, first, poses.slice(1))
	var error := ResourceSaver.save(mesh, OUT % file, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d vertices, %d triangles, box %s, save %s" % [OUT % file, base, order.size() / 3.0, mesh.get_aabb(), error_string(error)])
	model.queue_free()


## Off for what swings by itself on a boss, such as the end of a chain: it is not where it hangs until it has moved.
func _is_worn(part: Node, model: Node) -> bool:
	if (part as MeshInstance3D).skin != null:
		return true
	return part.get_parent() is BoneAttachment3D and model.is_ancestor_of(part)


func _without_core(arrays: Array, core: float) -> PackedInt32Array:
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if arrays[Mesh.ARRAY_TEX_UV] == null:
		return order
	var left := PackedInt32Array()
	for t in range(0, order.size(), 3):
		if (arrays[Mesh.ARRAY_TEX_UV][order[t]] as Vector2).x < core:
			left.append_array(order.slice(t, t + 3))
	return left


## [the vertices kept, the triangles over them] once the pieces under small are gone.
func _without_small_pieces(points: PackedVector3Array, order: PackedInt32Array, small: float) -> Array:
	var parent := {}
	var find := func(key: Vector3i) -> Vector3i:
		while parent.get_or_add(key, key) != key:
			key = parent[key]
		return key
	var key_of := func(i: int) -> Vector3i: return Vector3i((points[order[i]] * 2000.0).round())
	for t in range(0, order.size(), 3):
		for k in [1, 2]:
			parent[find.call(key_of.call(t + k))] = find.call(key_of.call(t))
	var boxes := {}
	for i in order.size():
		var piece: Vector3i = find.call(key_of.call(i))
		boxes[piece] = (boxes[piece] as AABB).expand(points[order[i]]) if boxes.has(piece) else AABB(points[order[i]], Vector3.ZERO)
	var vertices := PackedInt32Array()
	var place := {}
	var triangles := PackedInt32Array()
	for i in order.size():
		if (boxes[find.call(key_of.call(i))] as AABB).get_longest_axis_size() < small:
			continue
		if not place.has(order[i]):
			place[order[i]] = vertices.size()
			vertices.append(order[i])
		triangles.append(place[order[i]])
	return [vertices, triangles]


func _posed(player: AnimationPlayer, parts: Array[Dictionary], thick: Dictionary, clip: StringName, at: float) -> Array:
	player.play(clip)
	player.seek(at, true)
	player.pause()
	# What hangs on bones follows a frame later.
	await process_frame
	await process_frame
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	for entry in parts:
		var part: MeshInstance3D = entry.part
		var source: Array = entry.arrays
		var bones := _bones_of(part, thick)
		var each: int = 0 if bones.is_empty() else source[Mesh.ARRAY_BONES].size() / source[Mesh.ARRAY_VERTEX].size()
		for vertex: int in entry.kept[0]:
			var from: Vector3 = source[Mesh.ARRAY_VERTEX][vertex]
			var out: Vector3 = source[Mesh.ARRAY_NORMAL][vertex]
			var point := Vector3.ZERO
			var normal := Vector3.ZERO
			if each == 0:
				point = part.global_transform * from
				normal = part.global_basis * out
			for slot in each:
				var weight: float = source[Mesh.ARRAY_WEIGHTS][vertex * each + slot]
				if weight > 0.0:
					var bone := bones[source[Mesh.ARRAY_BONES][vertex * each + slot]]
					point += bone * from * weight
					normal += bone.basis * out * weight
			points.append(point)
			normals.append(normal.normalized())
			tangents.append_array([1.0, 0.0, 0.0, 1.0])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	return arrays


## Where each bind of a skinned part takes its vertices now; empty for a rigid one.
func _bones_of(part: MeshInstance3D, thick: Dictionary) -> Array[Transform3D]:
	var bones: Array[Transform3D] = []
	if part.skin == null:
		return bones
	var skeleton := part.get_node(part.skeleton) as Skeleton3D
	for bind in part.skin.get_bind_count():
		var bone := part.skin.get_bind_bone(bind)
		if bone < 0:
			bone = skeleton.find_bone(part.skin.get_bind_name(bind))
		var stout := 1.0
		for start: String in thick:
			if skeleton.get_bone_name(bone).begins_with(start):
				stout = thick[start]
		bones.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone)
				* Transform3D(Basis.from_scale(Vector3(stout, 1.0, stout)), Vector3.ZERO) * part.skin.get_bind_pose(bind))
	return bones
