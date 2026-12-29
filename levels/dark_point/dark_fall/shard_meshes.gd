extends RefCounted
## The two things that break in DarkFall, built of loose pieces: each corner carries the middle of its piece and a number
## of chance in CUSTOM0, and the shaders (dark_point_barrier, dark_fall_barrier, dark_fall_crystal) throw the pieces by them.

## Pieces of the crystal; the array in dark_fall_crystal.gdshader has the same size.
const PIECES := 16
## Panes along each side of a quarter of the dome.
const ROWS := 9


## The dome of the barrier. The colour is the place inside the pane, for its edges, and UV2 how the glass of it catches
## the light. The same seed gives the same panes.
static func dome(radius: float, rng: RandomNumberGenerator) -> ArrayMesh:
	var points := PackedVector3Array()
	var sheens := PackedVector2Array()
	var colors := PackedColorArray()
	var custom := PackedFloat32Array()
	var strayed: Dictionary[Vector3i, Vector3] = {}
	for quarter in 4:
		var a := Vector3.RIGHT.rotated(Vector3.UP, PI * 0.5 * quarter)
		var b := Vector3.RIGHT.rotated(Vector3.UP, PI * 0.5 * (quarter + 1))
		for row in ROWS:
			for i in ROWS - row:
				var here := _corner(a, b, i, row, strayed, rng)
				var right := _corner(a, b, i + 1, row, strayed, rng)
				var above := _corner(a, b, i, row + 1, strayed, rng)
				var panes: Array[PackedVector3Array] = [[here, right, above]]
				if i + row < ROWS - 1:
					panes.append(PackedVector3Array([right, _corner(a, b, i + 1, row + 1, strayed, rng), above]))
				for pane in panes:
					var middle := (pane[0] + pane[1] + pane[2]) / 3.0 * radius
					var chance := rng.randf()
					var sheen := Vector2(rng.randf() * 0.6, rng.randf())
					for k in 3:
						points.append(pane[k] * radius)
						sheens.append(sheen + Vector2(k * 0.2, 0.0))
						colors.append([Color.RED, Color.GREEN, Color.BLUE][k])
						custom.append_array([middle.x, middle.y, middle.z, chance])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV2] = sheens
	arrays[Mesh.ARRAY_COLOR] = colors
	return _mesh(arrays, custom)


## A corner of the panes of one quarter, on a dome of radius 1: i steps from a toward b, row steps up. Each has strayed a
## little from its even place, and the same way for all the panes that meet there. Those on the ground stay on it.
static func _corner(a: Vector3, b: Vector3, i: int, row: int, strayed: Dictionary[Vector3i, Vector3], rng: RandomNumberGenerator) -> Vector3:
	var even := (a * (ROWS - i - row) + b * i + Vector3.UP * row).normalized()
	var key := Vector3i((even * 1000.0).round())
	if not strayed.has(key):
		var stray := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0) if row > 0 else 0.0, rng.randf_range(-1.0, 1.0))
		strayed[key] = (even + stray * 0.55 / ROWS).normalized()
	return strayed[key]


## Middles of the pieces a model falls into.
static func middles(model: Mesh, rng: RandomNumberGenerator) -> PackedVector3Array:
	var faces := model.get_faces()
	var found := PackedVector3Array()
	while found.size() < PIECES:
		# The one of several places on it that is farthest from the pieces there are, a little way in.
		var best := Vector3.ZERO
		var widest := -1.0
		for tried in 12:
			var k := rng.randi_range(0, faces.size() / 3 - 1) * 3
			var share := Vector2(rng.randf(), rng.randf())
			if share.x + share.y > 1.0:
				share = Vector2.ONE - share
			var at := faces[k] + (faces[k + 1] - faces[k]) * share.x + (faces[k + 2] - faces[k]) * share.y
			at = Vector3(at.x * 0.6, at.y, at.z * 0.6)
			var room := INF
			for other in found:
				room = minf(room, at.distance_to(other))
			if room > widest:
				widest = room
				best = at
		found.append(best)
	return found


## The model in pieces: each of its faces with a solid wedge behind it, down to the middle of its piece.
static func crystal(model: Mesh, pieces: PackedVector3Array, rng: RandomNumberGenerator) -> ArrayMesh:
	var data := MeshDataTool.new()
	data.create_from_surface(model as ArrayMesh, 0)
	var chances := PackedFloat32Array()
	for i in pieces.size():
		chances.append(rng.randf())
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var custom := PackedFloat32Array()
	for f in data.get_face_count():
		var corner: Array[Vector3] = []
		for k in 3:
			corner.append(data.get_vertex(data.get_face_vertex(f, k)))
		var middle := (corner[0] + corner[1] + corner[2]) / 3.0
		var mine := 0
		for i in pieces.size():
			if middle.distance_squared_to(pieces[i]) < middle.distance_squared_to(pieces[mine]):
				mine = i
		var tint := data.get_vertex_color(data.get_face_vertex(f, 0))
		var tip := pieces[mine]
		for face: Array in [[corner[0], corner[1], corner[2]], [corner[0], corner[1], tip], [corner[1], corner[2], tip], [corner[2], corner[0], tip]]:
			var normal: Vector3 = ((face[2] - face[0]) as Vector3).cross(face[1] - face[0]).normalized()
			for point: Vector3 in face:
				points.append(point)
				normals.append(normal)
				colors.append(tint)
				custom.append_array([tip.x, tip.y, tip.z, chances[mine]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	return _mesh(arrays, custom)


static func _mesh(arrays: Array, custom: PackedFloat32Array) -> ArrayMesh:
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	# Pieces fly well out of it.
	mesh.custom_aabb = AABB(Vector3(-16.0, -2.0, -16.0), Vector3(32.0, 14.0, 32.0))
	return mesh
