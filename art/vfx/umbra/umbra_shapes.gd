class_name UmbraShapes
extends RefCounted
## The low-poly bodies the shadow effects are built from: scraps of shadow, spikes, torn space, ribbons, the shade of a
## dragon. Flat shaded, each made once and shared, but for a tear, which is never the same twice.

const RIBBON_STEPS := 22
## Steps of a tear for each metre of it.
const TEAR_STEPS := 1.6
## Outline of a dragon's head, horns and neck seen from above, looking to +Z, its left half from the snout back.
const SHADE: Array[Vector2] = [
	Vector2(0.0, 3.3), Vector2(0.2, 3.15), Vector2(0.3, 2.6), Vector2(0.52, 2.1), Vector2(0.62, 1.7), Vector2(1.05, 0.9), Vector2(1.0, 0.35),
	Vector2(0.62, 1.05), Vector2(0.45, 1.2), Vector2(0.42, 0.4), Vector2(0.55, -0.6), Vector2(0.8, -1.7), Vector2(0.7, -2.6), Vector2(0.3, -3.3),
]

static var _made: Dictionary[String, Mesh] = {}


static func _keep(key: String, build: Callable) -> Mesh:
	if not _made.has(key):
		_made[key] = build.call()
	return _made[key]


## Flat quads of unit size lying over each other, for a patch on the ground with some depth to it. UV2.x is 0 for the lowest
## to 1 for the highest; the shader lifts them.
static func shell(layers: int) -> Mesh:
	return _keep("shell %d" % layers, func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for layer in layers:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				tool.set_normal(Vector3.UP)
				tool.set_uv(corner)
				tool.set_uv2(Vector2(float(layer) / maxi(layers - 1, 1), 0.0))
				tool.add_vertex(Vector3(corner.x - 0.5, 0.0, corner.y - 0.5))
		return tool.commit())


## A scrap of shadow: a thin plate with five uneven corners, about a metre long.
static func scrap() -> Mesh:
	return _keep("scrap", func() -> Mesh:
		var rim: Array[Vector2] = [Vector2(0.02, 0.55), Vector2(0.24, 0.12), Vector2(0.13, -0.3), Vector2(-0.08, -0.48), Vector2(-0.22, 0.05)]
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in rim.size():
			var a := Vector3(rim[i].x, rim[i].y, 0.0)
			var b := Vector3(rim[(i + 1) % rim.size()].x, rim[(i + 1) % rim.size()].y, 0.0)
			_face(tool, [Vector3(0.0, 0.05, 0.08), b, a])
			_face(tool, [Vector3(0.02, 0.0, -0.06), a, b])
		return tool.commit())


## A spike of unit height standing on the origin and bent toward +Z, five-sided, twisted and broken on its way up. UV.y is how high.
static func spike() -> Mesh:
	return _keep("spike", func() -> Mesh:
		var rows: Array = [[-0.2, 0.18, 0.0], [0.1, 0.14, 0.01], [0.34, 0.12, 0.0], [0.52, 0.075, 0.05], [0.6, 0.09, 0.08], [0.82, 0.035, 0.14], [1.0, 0.0, 0.25]]
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in rows.size() - 1:
			for k in 5:
				var corner := func(row: Array, n: int) -> Vector3:
					var a := TAU * n / 5.0 + 0.4 + (row[0] as float) * 1.1
					return Vector3(cos(a) * row[1], row[0], sin(a) * row[1] * 0.8 + row[2])
				_face(tool, [corner.call(rows[i], k), corner.call(rows[i + 1], k + 1), corner.call(rows[i], k + 1)])
				_face(tool, [corner.call(rows[i], k), corner.call(rows[i + 1], k), corner.call(rows[i + 1], k + 1)])
		return tool.commit())


## A tear in the ground along +Z from the origin, its sides uneven, no two alike. UV.x is metres along it, UV.y runs across it
## from 0 to 1; UV2.x is 0 at its start and 1 at its end.
static func tear(length: float, width: float) -> Mesh:
	var steps := maxi(6, roundi(length * TEAR_STEPS))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[Array] = []
	for i in steps + 1:
		var t := float(i) / steps
		var wide := width * 0.5 * pow(sin(PI * clampf(t * 0.94 + 0.03, 0.0, 1.0)), 0.45)
		var bent := randf_range(-0.16, 0.16) * width
		rows.append([Vector3(bent - wide * randf_range(0.55, 1.1), 0.0, length * t), Vector3(bent + wide * randf_range(0.55, 1.1), 0.0, length * t), t])
	for i in steps:
		for corner: Array in [[i, 0], [i + 1, 1], [i + 1, 0], [i, 0], [i, 1], [i + 1, 1]]:
			var row: Array = rows[corner[0]]
			tool.set_uv(Vector2((row[2] as float) * length, corner[1]))
			tool.set_uv2(Vector2(row[2], 0.0))
			tool.add_vertex(row[corner[1]])
	return tool.commit()


## Ribbons of unit length along +Z for a body that rushes by. UV.x is along them, UV.y across; UV2 [which one, 0 to 1, and 1
## for one that stands on its edge]. The shader lays them out.
static func ribbons(number: int) -> Mesh:
	return _keep("ribbons %d" % number, func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ribbon in number:
			for i in RIBBON_STEPS:
				for corner: Array in [[i, 0.0], [i + 1, 1.0], [i + 1, 0.0], [i, 0.0], [i, 1.0], [i + 1, 1.0]]:
					tool.set_uv(Vector2(float(corner[0]) / RIBBON_STEPS, corner[1]))
					tool.set_uv2(Vector2(float(ribbon) / number, ribbon % 2))
					tool.add_vertex(Vector3(corner[1] - 0.5, 0.0, float(corner[0]) / RIBBON_STEPS))
		return tool.commit())


## The shade of the head and neck of a dragon, flat on the ground, looking to +Z. UV.y is 0 in the middle and 1 at its rim.
static func shade() -> Mesh:
	return _keep("shade", func() -> Mesh:
		var outline := PackedVector2Array(SHADE)
		for i in range(SHADE.size() - 2, 0, -1):
			outline.append(SHADE[i] * Vector2(-1.0, 1.0))
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in outline.size():
			var a := outline[i]
			var b := outline[(i + 1) % outline.size()]
			# Its middle line lies under every point of the outline.
			var corners: Array = [[a, 1.0], [b, 1.0], [Vector2(0.0, b.y), 0.0], [a, 1.0], [Vector2(0.0, b.y), 0.0], [Vector2(0.0, a.y), 0.0]]
			for corner: Array in corners:
				tool.set_uv(Vector2(0.0, corner[1]))
				tool.add_vertex(Vector3((corner[0] as Vector2).x, 0.0, (corner[0] as Vector2).y))
		return tool.commit())


static func _face(tool: SurfaceTool, corners: Array) -> void:
	var normal := ((corners[2] - corners[0]) as Vector3).cross(corners[1] - corners[0])
	if normal.length_squared() < 0.0000001:
		return
	for corner: Vector3 in corners:
		tool.set_normal(normal.normalized())
		tool.set_uv(Vector2(corner.x + 0.5, clampf(corner.y, 0.0, 1.0)))
		tool.add_vertex(corner)
