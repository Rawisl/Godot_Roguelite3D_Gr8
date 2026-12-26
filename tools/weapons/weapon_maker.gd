extends SceneTree
## Base of the scripts that build a sword's mesh out of flat faces and save it as one resource, one surface for each
## material. Axes are a sword's own: Y along the blade, from the grip (below 0) to the point, X across it and Z
## through it. UV is 0.5, 0.5 in the middle of a face and 0 along its rim; UV2.y is a shade of the face's own, which
## the ice shader uses (frost_sword_crust.gdshader).
## A script that extends this one fills _build() and names OUTPUT there.

var _rng := RandomNumberGenerator.new()
var _parts: Dictionary[StringName, SurfaceTool] = {}


func _init() -> void:
	_rng.seed = 11
	quit(_build())


## Builds the mesh and returns the exit code of _save().
func _build() -> int:
	return FAILED


func _part(surface: StringName) -> SurfaceTool:
	if not _parts.has(surface):
		var tool_ := SurfaceTool.new()
		tool_.begin(Mesh.PRIMITIVE_TRIANGLES)
		_parts[surface] = tool_
	return _parts[surface]


## One triangle whose front looks away from inside.
func _face(surface: StringName, corners: Array[Vector3], uvs: Array[Vector2], inside: Vector3, shade: float) -> void:
	var normal := (corners[1] - corners[0]).cross(corners[2] - corners[0])
	if normal.length_squared() < 1e-12:
		return
	normal = normal.normalized()
	var order: Array[int] = [0, 2, 1]
	if ((corners[0] + corners[1] + corners[2]) / 3.0 - inside).dot(normal) < 0.0:
		normal = -normal
		order = [0, 1, 2]
	var tool_ := _part(surface)
	for corner in order:
		tool_.set_normal(normal)
		tool_.set_uv(uvs[corner])
		tool_.set_uv2(Vector2(0.0, shade))
		tool_.add_vertex(corners[corner])


## Four corners in order round the rim.
func _quad(surface: StringName, corners: Array[Vector3], inside: Vector3, shade: float) -> void:
	if surface != &"ice":
		_face(surface, [corners[0], corners[1], corners[2]], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], inside, shade)
		_face(surface, [corners[0], corners[2], corners[3]], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], inside, shade)
		return
	# Four, so the rim can be told from the middle.
	var middle := (corners[0] + corners[1] + corners[2] + corners[3]) / 4.0
	for i in 4:
		_face(surface, [corners[i], corners[(i + 1) % 4], middle], [Vector2.ZERO, Vector2.ZERO, Vector2(0.5, 0.5)], inside, shade)


## A piece cut out along a convex outline, with both its faces: depth(point) is half its thickness there. The rim is
## cut off slanted by bevel. rough lets the shades of its faces differ.
func _slab(surface: StringName, outline: PackedVector2Array, depth: Callable, shade: float, bevel := 0.0, rough := 0.0) -> void:
	var middle := Vector2.ZERO
	for point in outline:
		middle += point / outline.size()
	var inside := Vector3(middle.x, middle.y, 0.0)
	for side: float in [1.0, -1.0]:
		for i in outline.size():
			var a := outline[i]
			var b := outline[(i + 1) % outline.size()]
			var high_a := a.move_toward(middle, bevel)
			var high_b := b.move_toward(middle, bevel)
			var own := clampf(shade + _rng.randf_range(-rough, rough), 0.0, 1.0)
			_face(surface, [_lift(high_a, depth, side), _lift(high_b, depth, side), _lift(middle, depth, side)],
					[Vector2.ZERO, Vector2.ZERO, Vector2(0.5, 0.5)], inside, own)
			var low_a := Vector3(a.x, a.y, side * float(depth.call(a)) * (0.45 if bevel > 0.0 else 1.0))
			var low_b := Vector3(b.x, b.y, side * float(depth.call(b)) * (0.45 if bevel > 0.0 else 1.0))
			if bevel > 0.0:
				_quad(surface, [low_a, low_b, _lift(high_b, depth, side), _lift(high_a, depth, side)], inside, clampf(own + 0.2 * side, 0.0, 1.0))
			if side > 0.0:
				_quad(surface, [low_a, low_b, low_b * Vector3(1, 1, -1), low_a * Vector3(1, 1, -1)], inside, own)


func _lift(point: Vector2, depth: Callable, side: float) -> Vector3:
	return Vector3(point.x, point.y, side * float(depth.call(point)))


static func _flat(half: float) -> Callable:
	return func(_point: Vector2) -> float: return half


## A round piece along Y: its height and radius at each ring; its ends are closed.
func _rod(surface: StringName, rings: Array[Vector2], sides := 8, shade := 0.5, centre := Vector2.ZERO) -> void:
	for i in rings.size() - 1:
		var inside := Vector3(centre.x, (rings[i].x + rings[i + 1].x) * 0.5, centre.y)
		for k in sides:
			_quad(surface, [_on_ring(rings[i], k, sides, centre), _on_ring(rings[i], k + 1, sides, centre),
					_on_ring(rings[i + 1], k + 1, sides, centre), _on_ring(rings[i + 1], k, sides, centre)], inside, shade)
	for end: int in [0, rings.size() - 1]:
		var next := rings[1] if end == 0 else rings[end - 1]
		var cap := Vector3(centre.x, rings[end].x, centre.y)
		for k in sides:
			_face(surface, [_on_ring(rings[end], k, sides, centre), _on_ring(rings[end], k + 1, sides, centre), cap],
					[Vector2.ZERO, Vector2.ZERO, Vector2(0.5, 0.5)], Vector3(centre.x, next.x, centre.y), shade)


func _on_ring(ring: Vector2, k: int, sides: int, centre: Vector2) -> Vector3:
	var turn := TAU * (k + 0.5) / sides
	return Vector3(centre.x + cos(turn) * ring.y, ring.x, centre.y + sin(turn) * ring.y)


static func _mirrored(outline: PackedVector2Array) -> PackedVector2Array:
	var other := PackedVector2Array()
	for point in outline:
		other.append(point * Vector2(-1, 1))
	return other


## Saves all the parts as one mesh; materials gives each its material.
## Surfaces named in palette are one surface of the mesh, drawn in one go: the material palette_material has their
## colours side by side in its textures, in this order, and each face takes its colour from there.
func _save(path: String, materials: Dictionary[StringName, String], palette: Array[StringName] = [], palette_material := "") -> int:
	var mesh := ArrayMesh.new()
	var together := SurfaceTool.new()
	together.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in palette.size():
		_parts[palette[i]].index()
		var arrays := _parts[palette[i]].commit_to_arrays()
		(arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).fill(Vector2((i + 0.5) / palette.size(), 0.5))
		var piece := ArrayMesh.new()
		piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		together.append_from(piece, 0, Transform3D.IDENTITY)
		_parts.erase(palette[i])
	if not palette.is_empty():
		together.commit(mesh)
		mesh.surface_set_name(0, &"palette")
		mesh.surface_set_material(0, load(palette_material))
	for surface in _parts:
		_parts[surface].index()
		_parts[surface].commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, surface)
		mesh.surface_set_material(mesh.get_surface_count() - 1, load(materials[surface]))
	var error := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	print("saved %s: %s, %d faces, %s" % [path, error_string(error), mesh.get_faces().size() / 3, mesh.get_aabb()])
	return error
