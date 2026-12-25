class_name IronShapes
extends RefCounted
## The low-poly bodies the Chained Dragon's effects are built from: links, hooks, spikes, splinters of iron,
## a wave and the tubes its breath runs through. Flat shaded, each made once and shared. Metres unless of unit size.

## Half the length and half the width of a link, measured to the middle of its bar, and how thick the bar is.
const LINK_LONG := 0.27
const LINK_WIDE := 0.15
const LINK_BAR := 0.062
const LAYERS := 3
const WAVE_CORNERS := 44

static var _made: Dictionary[String, Mesh] = {}


static func _keep(key: String, build: Callable) -> Mesh:
	if not _made.has(key):
		_made[key] = build.call()
	return _made[key]


## An oval link lying flat, long along z.
static func link() -> Mesh:
	return _keep("link", func() -> Mesh:
		var rings: Array[PackedVector3Array] = []
		for i in 11:
			var angle := TAU * i / 10
			var out := Vector3(cos(angle) * LINK_WIDE, 0.0, signf(sin(angle)) * pow(absf(sin(angle)), 0.75) * LINK_LONG)
			var way := Vector3(out.x / LINK_WIDE, 0.0, out.z / LINK_LONG).normalized()
			rings.append(PackedVector3Array([out + way * LINK_BAR, out + Vector3.UP * LINK_BAR, out - way * LINK_BAR, out + Vector3.DOWN * LINK_BAR]))
		return _skin(rings))


## The barbed head at the end of a chain, its point along +z, about a metre long.
static func hook() -> Mesh:
	return _keep("hook", func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_spindle(tool, [[Vector3(0, 0, -0.42), 0.05], [Vector3(0, 0, -0.3), 0.15], [Vector3(0, 0, 0.1), 0.12], [Vector3(0, 0, 0.62), 0.0]], 5)
		for i in 3:
			var out := Vector3.UP.rotated(Vector3.BACK, TAU * i / 3)
			_spindle(tool, [[out * 0.05 + Vector3(0, 0, 0.12), 0.09], [out * 0.34 + Vector3(0, 0, 0.02), 0.07], [out * 0.48 + Vector3(0, 0, -0.32), 0.0]], 4)
		return tool.commit())


## A claw of iron out of the ground, of unit height on the origin: a flat blade with a ridge, hooked toward +x, two broken
## ones at its foot. UV.y is its height.
static func spike() -> Mesh:
	return _keep("spike", func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_blade(tool, [[Vector3(0, -0.25, 0), 0.17, 0.12], [Vector3(-0.03, 0.18, 0), 0.15, 0.1], [Vector3(-0.02, 0.5, 0), 0.1, 0.065], [Vector3(0.06, 0.78, 0), 0.05, 0.035], [Vector3(0.22, 1.0, 0), 0.0, 0.0]])
		_blade(tool, [[Vector3(-0.16, -0.25, 0.06), 0.1, 0.08], [Vector3(-0.22, 0.16, 0.1), 0.075, 0.05], [Vector3(-0.35, 0.47, 0.16), 0.0, 0.0]])
		_blade(tool, [[Vector3(0.12, -0.25, -0.1), 0.09, 0.07], [Vector3(0.17, 0.1, -0.16), 0.06, 0.045], [Vector3(0.3, 0.32, -0.24), 0.0, 0.0]])
		return tool.commit())


## A splinter of iron, of unit length along z.
static func shard() -> Mesh:
	return _keep("shard", func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_spindle(tool, [[Vector3(0.06, 0, -0.5), 0.0], [Vector3(0, 0, -0.15), 0.2], [Vector3(-0.05, 0.03, 0.5), 0.0]], 3)
		return tool.commit())


## A low wave running outward, of unit radius and height: a steep torn face in front, a long skirt drawn after it. UV.x is
## round it, UV.y 0 at the ground to 1 at the crest, UV2.x 0 in front of the crest to 1 at the end of the skirt.
static func wave() -> Mesh:
	return _keep("wave", func() -> Mesh:
		var dice := RandomNumberGenerator.new()
		dice.seed = 11
		var out := PackedFloat32Array()
		var tall := PackedFloat32Array()
		for i in WAVE_CORNERS:
			out.append(dice.randf_range(0.93, 1.03))
			tall.append(dice.randf_range(0.35, 1.0) if i % 2 == 0 else dice.randf_range(0.15, 0.45))
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in WAVE_CORNERS:
			var rows: Array[Array] = []
			for k: int in [i, i + 1]:
				var way := Vector3.BACK.rotated(Vector3.UP, TAU * k / WAVE_CORNERS)
				var far := out[k % WAVE_CORNERS]
				var share := float(k) / WAVE_CORNERS
				# It leans over the way it runs.
				rows.append([[way * far * 0.97, share, 0.0, 0.0], [way * far + Vector3.UP * tall[k % WAVE_CORNERS], share, 1.0, 0.12],
						[way * far * 0.88 + Vector3.UP * 0.12, share, 0.35, 0.4], [way * far * 0.55 + Vector3.UP * 0.02, share, 0.0, 1.0]])
			for r in 3:
				for corner: Array in [rows[0][r], rows[0][r + 1], rows[1][r + 1], rows[0][r], rows[1][r + 1], rows[1][r]]:
					tool.set_uv(Vector2(corner[1], corner[2]))
					tool.set_uv2(Vector2(corner[3], 0.0))
					tool.add_vertex(corner[0])
		return tool.commit())


## Three tubes one in the other, for a breath: UV.x along it, UV.y round it, UV2.x which one, 0 the inner. The shader lays
## them out.
static func breath() -> Mesh:
	return _keep("breath", func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for layer: int in [2, 1, 0]:
			for i in 26:
				for k in 8:
					for corner: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]:
						tool.set_uv(Vector2(corner[0] / 26.0, corner[1] / 8.0))
						tool.set_uv2(Vector2(float(layer) / LAYERS, 0.0))
						tool.add_vertex(Vector3(corner[0] / 26.0 - 0.5, corner[1] / 8.0 - 0.5, 0.0))
		return tool.commit())


## Flat faces between one ring of four points and the next.
static func _skin(rings: Array[PackedVector3Array]) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings.size() - 1:
		var middle := (rings[i][0] + rings[i][2] + rings[i + 1][0] + rings[i + 1][2]) * 0.25
		for k in 4:
			var n := (k + 1) % 4
			_face(tool, [rings[i][k], rings[i][n], rings[i + 1][n]], middle, 1)
			_face(tool, [rings[i][k], rings[i + 1][n], rings[i + 1][k]], middle, 2)
	return tool.commit()


## A tapering body through rows of [middle, radius].
static func _spindle(tool: SurfaceTool, rows: Array, sides: int) -> void:
	for i in rows.size() - 1:
		var a: Vector3 = rows[i][0]
		var b: Vector3 = rows[i + 1][0]
		var along := (b - a).normalized()
		var right := along.cross(Vector3.RIGHT if absf(along.x) < 0.8 else Vector3.UP).normalized()
		var over := along.cross(right)
		for k in sides:
			var from := right * cos(TAU * k / sides) + over * sin(TAU * k / sides)
			var to := right * cos(TAU * (k + 1) / sides) + over * sin(TAU * (k + 1) / sides)
			var corners := [a + from * rows[i][1], a + to * rows[i][1], b + to * rows[i + 1][1], b + from * rows[i + 1][1]]
			_face(tool, [corners[0], corners[1], corners[2]], (a + b) * 0.5, 1)
			_face(tool, [corners[0], corners[2], corners[3]], (a + b) * 0.5, 2)


## A flat blade through rows of [middle, half its width along x, half its thickness along z].
static func _blade(tool: SurfaceTool, rows: Array) -> void:
	for i in rows.size() - 1:
		var rings: Array[PackedVector3Array] = []
		for row: Array in [rows[i], rows[i + 1]]:
			var at: Vector3 = row[0]
			rings.append(PackedVector3Array([at + Vector3.RIGHT * row[1], at + Vector3.BACK * row[2], at + Vector3.LEFT * row[1], at + Vector3.FORWARD * row[2]]))
		var middle: Vector3 = (rows[i][0] + rows[i + 1][0]) * 0.5
		for k in 4:
			var n := (k + 1) % 4
			_face(tool, [rings[0][k], rings[0][n], rings[1][n]], middle, 1)
			_face(tool, [rings[0][k], rings[1][n], rings[1][k]], middle, 2)


## One flat triangle that looks away from a point inside, UV.y its height. COLOR falls to 0 in one of its channels toward
## each of its sides, so a shader can light its edges; the side across from corner `inner` is none, only the middle of a face
## of four corners.
static func _face(tool: SurfaceTool, corners: Array, inside: Vector3, inner: int) -> void:
	var normal := ((corners[2] - corners[0]) as Vector3).cross(corners[1] - corners[0])
	if normal.length_squared() < 0.0000000001:
		return
	var order: Array[int] = [0, 1, 2]
	if normal.dot(corners[0] - inside) < 0.0:
		normal = -normal
		order = [0, 2, 1]
	for i in order:
		var corner: Vector3 = corners[i]
		tool.set_normal(normal.normalized())
		tool.set_uv(Vector2(corner.x + 0.5, clampf(corner.y, 0.0, 1.0)))
		tool.set_color(Color(1.0 if i == 0 or inner == 0 else 0.0, 1.0 if i == 1 or inner == 1 else 0.0, 1.0 if i == 2 or inner == 2 else 0.0))
		tool.add_vertex(corner)
