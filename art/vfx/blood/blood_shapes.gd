class_name BloodShapes
extends RefCounted
## The bodies the blood effects are built from: drops with a tail, thorns of clotted blood, tubes and hoops. Each is made
## once and shared.

## Height and width of a drop from its tail to its head.
const DROP: Array[Vector2] = [Vector2(-0.62, 0.0), Vector2(-0.45, 0.022), Vector2(-0.28, 0.05), Vector2(-0.12, 0.085), Vector2(0.02, 0.14),
		Vector2(0.14, 0.195), Vector2(0.25, 0.215), Vector2(0.35, 0.18), Vector2(0.42, 0.1), Vector2(0.45, 0.0)]
## Height, width and how far a thorn has bent there.
const THORN: Array[Vector3] = [Vector3(-0.12, 0.26, 0.0), Vector3(-0.02, 0.21, 0.0), Vector3(0.08, 0.15, 0.0), Vector3(0.22, 0.11, 0.006),
		Vector3(0.36, 0.088, 0.014), Vector3(0.52, 0.074, 0.03), Vector3(0.68, 0.052, 0.052), Vector3(0.84, 0.028, 0.085), Vector3(1.0, 0.0, 0.13)]

static var _made: Dictionary[String, Mesh] = {}


static func _keep(key: String, build: Callable) -> Mesh:
	if not _made.has(key):
		_made[key] = build.call()
	return _made[key]


## A drop about a metre long, its head to +Y and its tail drawn out behind it.
static func drop() -> Mesh:
	return _keep("drop", func() -> Mesh:
		return _turned(DROP.map(func(ring: Vector2) -> Vector3: return Vector3(ring.x, ring.y, 0.0)), 12, 0.0, true))


## A thorn of clotted blood of unit height, wide where it left the ground, with a hooked point. UV.y is its height.
static func thorn() -> Mesh:
	return _keep("thorn", func() -> Mesh: return _turned(THORN, 8, 0.0, true))


## A round body of rings [height, width, bend]; uneven by jitter, smooth or in flat faces.
static func _turned(rings: Array, sides: int, jitter: float, smooth: bool) -> Mesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var rows: Array[PackedVector3Array] = []
	for ring: Vector3 in rings:
		var row := PackedVector3Array()
		for k in sides:
			var angle := TAU * k / sides
			var wide := ring.y * dice.randf_range(1.0 - jitter, 1.0 + jitter)
			row.append(Vector3(cos(angle) * wide + ring.z, ring.x, sin(angle) * wide))
		rows.append(row)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0 if smooth else -1)
	var low: float = rings[0].x
	var tall: float = rings[-1].x - low
	for i in rows.size() - 1:
		for k in sides:
			var n := (k + 1) % sides
			for corner: Array in [[i, k], [i + 1, n], [i + 1, k], [i, k], [i, n], [i + 1, n]]:
				var at := rows[corner[0]][corner[1]]
				tool.set_uv(Vector2(float(corner[1]) / sides, (at.y - low) / tall))
				tool.add_vertex(at)
	tool.generate_normals()
	return tool.commit()


## An upright band round Y, open above and below, of unit height; top is how wide it is there against its foot of unit
## radius. UV.x runs round it, UV.y up.
static func hoop(top: float = 1.0, sides: int = 40, steps: int = 4) -> Mesh:
	return _keep("hoop %.2f %d %d" % [top, sides, steps], func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in steps:
			for k in sides:
				for corner: Array in [[i, k], [i + 1, k + 1], [i + 1, k], [i, k], [i, k + 1], [i + 1, k + 1]]:
					var up := float(corner[0]) / steps
					var angle: float = TAU * corner[1] / sides
					var wide := lerpf(1.0, top, up)
					tool.set_uv(Vector2(float(corner[1]) / sides, up))
					tool.set_normal(Vector3(cos(angle), 0.0, sin(angle)))
					tool.add_vertex(Vector3(cos(angle) * wide, up, sin(angle) * wide))
		return tool.commit())


## A thread out of one thick cord and two thin ones: UV.x along, UV.y across, UV2.x 0 for the cord and the number of the
## others. Its shader lays it out.
static func thread() -> Mesh:
	return _keep("thread", func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for strand in 3:
			for i in 72:
				for corner: Array in [[i, 0.0], [i + 1, 0.0], [i + 1, 1.0], [i, 0.0], [i + 1, 1.0], [i, 1.0]]:
					tool.set_uv(Vector2(corner[0] / 72.0, corner[1]))
					tool.set_uv2(Vector2(strand, 0.0))
					tool.add_vertex(Vector3(corner[0] / 72.0 - 0.5, corner[1] - 0.5, 0.0))
		return tool.commit())


## Many of one piece, each with four numbers of its own for the shader (INSTANCE_CUSTOM).
static func many(piece: Mesh, count: int) -> MultiMesh:
	var body := MultiMesh.new()
	body.transform_format = MultiMesh.TRANSFORM_3D
	body.use_custom_data = true
	body.mesh = piece
	body.instance_count = count
	return body
