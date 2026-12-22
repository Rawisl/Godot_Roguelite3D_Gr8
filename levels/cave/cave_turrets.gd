extends RefCounted
## On the underground map a tower is only its top: the ballista or the cannon on the tower's own
## crown, standing on the platform's deck. The tower models are one skinned mesh each, so the
## turret is every triangle that follows its bones and the rest of the tower is cut off flat below
## the crown. Aiming, firing and the muzzle stay the models' own.

## Height in the mesh the tower is cut at, by the model's yaw bone: the foot of the crown.
const CUTS := {&"Ballista_1": 9.6, &"Cannon_1": 10.2}

## Source mesh -> the same mesh cut down.
static var _cache: Dictionary = {}


## Cuts every level of the model down and lowers each so its crown rests on the tower's origin.
static func strip(model: TurretTowerModel) -> void:
	if not CUTS.has(model.yaw_bone):
		return
	var cut: float = CUTS[model.yaw_bone]
	for level in range(1, 4):
		var holder := model.get_node_or_null("Level%d" % level) as Node3D
		if holder == null:
			continue
		var skeleton := holder.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var drawn := skeleton.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		drawn.mesh = _top_of(drawn, skeleton, skeleton.find_bone(model.yaw_bone), cut)
		var to_holder := Transform3D.IDENTITY
		var step: Node3D = skeleton
		while step != holder:
			to_holder = step.transform * to_holder
			step = step.get_parent() as Node3D
		var foot: Vector3 = holder.transform.basis * (to_holder * Vector3(0.0, cut, 0.0))
		holder.position.y = -foot.y


## The turret whole, plus whatever else of the mesh is above the cut.
static func _top_of(drawn: MeshInstance3D, skeleton: Skeleton3D, root: int, cut: float) -> Mesh:
	var source := drawn.mesh
	if _cache.has(source):
		return _cache[source]
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / vertices.size()
		var turret := PackedByteArray()
		turret.resize(vertices.size())
		for v in vertices.size():
			var strongest := v * per
			for j in per:
				if weights[v * per + j] > weights[strongest]:
					strongest = v * per + j
			turret[v] = 1 if _under(drawn.skin, skeleton, bones[strongest], root) else 0

		# Each new vertex is [a, b, weight of b] in old vertex numbers; a is one that is kept.
		var made: Array[Array] = []
		var numbers := {}
		var add := func(a: int, b: int, along: float) -> int:
			var key := Vector2i(a, b)
			if not numbers.has(key):
				numbers[key] = made.size()
				made.append([a, b, along])
			return numbers[key]
		var indices := PackedInt32Array()
		var old: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for t in range(0, old.size(), 3):
			var corners := [old[t], old[t + 1], old[t + 2]]
			var whole: bool = turret[corners[0]] and turret[corners[1]] and turret[corners[2]]
			var outline: Array[int] = []
			for i in 3:
				var here: int = corners[i]
				var next: int = corners[(i + 1) % 3]
				var here_in := whole or vertices[here].y >= cut
				var next_in := whole or vertices[next].y >= cut
				if here_in:
					outline.append(add.call(here, here, 0.0))
				if here_in != next_in:
					var from := here if here_in else next
					var to := next if here_in else here
					outline.append(add.call(from, to,
							(vertices[from].y - cut) / (vertices[from].y - vertices[to].y)))
			for i in range(2, outline.size()):
				indices.append_array(PackedInt32Array([outline[0], outline[i - 1], outline[i]]))
		if indices.is_empty():
			continue

		var trimmed := []
		trimmed.resize(Mesh.ARRAY_MAX)
		for channel in Mesh.ARRAY_MAX:
			if arrays[channel] == null or channel == Mesh.ARRAY_INDEX:
				continue
			var values: Variant = arrays[channel]
			var stride: int = values.size() / vertices.size()
			var picked: Variant = values.slice(0, 0)
			var blends: bool = channel in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV,
					Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]
			for vertex: Array in made:
				if blends and vertex[2] > 0.0:
					var mixed: Variant = lerp(values[vertex[0]], values[vertex[1]], vertex[2])
					picked.append(mixed.normalized() if channel == Mesh.ARRAY_NORMAL else mixed)
				else:
					picked.append_array(values.slice(vertex[0] * stride, (vertex[0] + 1) * stride))
			trimmed[channel] = picked
		trimmed[Mesh.ARRAY_INDEX] = indices
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, trimmed, [], {},
				Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
		result.surface_set_material(result.get_surface_count() - 1, source.surface_get_material(surface))
	_cache[source] = result
	return result


## True when the skin's bind drives a bone that is root or one of its children.
static func _under(skin: Skin, skeleton: Skeleton3D, bind: int, root: int) -> bool:
	var bone_name := skin.get_bind_name(bind)
	var bone := skeleton.find_bone(bone_name) if bone_name != &"" else skin.get_bind_bone(bind)
	while bone >= 0:
		if bone == root:
			return true
		bone = skeleton.get_bone_parent(bone)
	return false
