class_name AbyssShapes
extends RefCounted
## The low-poly bodies the abyss effects are built from: blades with an edge and a spine, flame, splinters, broken
## ground. Flat shaded, each made once and shared. Lengths are metres unless a shape says it is of unit size.

## How deep each barb of a torn blade is, and the share of its arc the deepest is drawn back.
const BARBS: Array[float] = [1.25, 0.62, 0.8, 0.5, 1.0, 0.58]
const BARB_SWEEP := 0.1

static var _made: Dictionary[String, Mesh] = {}


static func _keep(key: String, build: Callable) -> Mesh:
	if not _made.has(key):
		_made[key] = build.call()
	return _made[key]


## A crescent standing on its edge like a sickle laid flat: sharp outside, a spine a third of the way in, thin inside.
## It runs round +Z from the left to the right. UV.x is how far along it is, UV.y 0 on the outer edge to 1 on the inner.
## band is its depth at the middle; bulge moves the thickest place along it, 0.5 for the middle. Its inner side is torn into
## barbs that trail behind the stroke: from the left to the right with trail 1, back with -1, none with 0.
static func crescent(radius: float, arc_deg: float, band: float, thick: float, bulge: float = 0.6, trail: float = 0.0) -> Mesh:
	var key := "crescent %.1f %.0f %.1f %.2f %.2f %.0f" % [radius, arc_deg, band, thick, bulge, trail]
	return _keep(key, func() -> Mesh:
		var steps := clampi(roundi(arc_deg / 5.0), 14, 64)
		var rings: Array[PackedVector3Array] = []
		for i in steps + 1:
			var t := float(i) / steps
			var angle := deg_to_rad(arc_deg) * (0.5 - t)
			var out := Vector3(sin(angle), 0.0, cos(angle))
			var body := pow(sin(PI * pow(t, log(0.5) / log(bulge))), 0.75) if t > 0.0 and t < 1.0 else 0.0
			var spine := out * (radius - band * body * 0.36)
			# Long and short barbs by turns, drawn back along the stroke.
			var barb: float = BARBS[i % BARBS.size()] if trail != 0.0 else 1.0
			var back := deg_to_rad(arc_deg) * BARB_SWEEP * body * barb * trail
			var inner := Vector3(sin(angle + back), 0.0, cos(angle + back)) * (radius - band * body * barb)
			rings.append(PackedVector3Array([out * radius, spine + Vector3.UP * thick * body * 0.5,
					inner, spine + Vector3.DOWN * thick * body * 0.5]))
		return _skin(rings, PackedFloat32Array([0.0, 0.36, 1.0, 0.36])))


## A straight blade along +Z from the origin, widest a third of the way. UV.y is 0 on its spine and 1 on its edges.
static func lance(length: float, width: float, thick: float) -> Mesh:
	return _keep("lance %.1f %.2f %.2f" % [length, width, thick], func() -> Mesh:
		var rings: Array[PackedVector3Array] = []
		for t: float in [0.0, 0.08, 0.2, 0.35, 0.5, 0.65, 0.8, 0.92, 1.0]:
			var body := minf(t / 0.35, 1.0) if t < 0.35 else pow(1.0 - (t - 0.35) / 0.65, 0.8)
			var at := Vector3.BACK * length * t
			rings.append(PackedVector3Array([at + Vector3.RIGHT * width * 0.5 * body, at + Vector3.UP * thick * 0.5 * body,
					at + Vector3.LEFT * width * 0.5 * body, at + Vector3.DOWN * thick * 0.5 * body]))
		return _skin(rings, PackedFloat32Array([1.0, 0.0, 1.0, 0.0])))


## The cut of a soft blade: three thin sheets one inside the other round +Z, from the left to the right, bowed up, level and
## bowed down so that it has depth from every side. UV.x along it, UV.y 0 on the outer edge to 1 inside, UV2.x the sheet.
static func slash(radius: float, arc_deg: float, band: float, thick: float) -> Mesh:
	return _keep("slash %.1f %.0f %.1f %.2f" % [radius, arc_deg, band, thick], func() -> Mesh:
		var steps := clampi(roundi(arc_deg / 5.0), 14, 64)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for sheet in 3:
			var outer := radius * (1.0 - 0.035 * sheet)
			var place := func(i: int, k: int) -> void:
				var t := float(i) / steps
				var v := k / 6.0
				var angle := deg_to_rad(arc_deg) * (0.5 - t)
				var bow := sin(PI * minf(v * 1.3, 1.0)) * thick * (sheet - 1) * 0.9
				tool.set_uv(Vector2(t, v))
				tool.set_uv2(Vector2(sheet / 3.0, 0.0))
				tool.add_vertex(Vector3(sin(angle), 0.0, cos(angle)) * (outer - band * v) + Vector3.UP * bow)
			for i in steps:
				for k in 6:
					for corner: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]:
						place.call(corner[0], corner[1])
		return tool.commit())


## A soft lance along +Z from the origin: three sheets through one line. UV.y is 0 on that line and 1 at the sides.
static func spear(length: float, width: float) -> Mesh:
	return _keep("spear %.1f %.2f" % [length, width], func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for sheet in 3:
			var out := Vector3.RIGHT.rotated(Vector3.BACK, PI * sheet / 3.0)
			for i in 12:
				for side: float in [-0.5, 0.5]:
					for corner: Array in [[i, 0.0], [i + 1, 0.0], [i + 1, 1.0], [i, 0.0], [i + 1, 1.0], [i, 1.0]]:
						var t: float = corner[0] / 12.0
						tool.set_uv(Vector2(t, corner[1]))
						tool.set_uv2(Vector2(sheet / 3.0, 0.0))
						tool.add_vertex(Vector3.BACK * length * t + out * width * side * corner[1])
		return tool.commit())


## A card of unit size standing on the origin, for a tongue of fire that is drawn and not modelled.
static func card() -> Mesh:
	return _keep("card", func() -> Mesh:
		var quad := QuadMesh.new()
		quad.center_offset = Vector3.UP * 0.5
		return quad)


## Flat faces between one ring of four points and the next. across is UV.y of each of the four.
static func _skin(rings: Array[PackedVector3Array], across: PackedFloat32Array) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings.size() - 1:
		var a := float(i) / (rings.size() - 1)
		var b := float(i + 1) / (rings.size() - 1)
		for k in 4:
			var n := (k + 1) % 4
			var corners := [[rings[i][k], Vector2(a, across[k])], [rings[i][n], Vector2(a, across[n])],
					[rings[i + 1][n], Vector2(b, across[n])], [rings[i + 1][k], Vector2(b, across[k])]]
			var normal := ((corners[1][0] - corners[3][0]) as Vector3).cross(corners[2][0] - corners[0][0]).normalized()
			for j: int in [0, 2, 1, 0, 3, 2]:
				tool.set_normal(normal)
				tool.set_uv(corners[j][1])
				tool.add_vertex(corners[j][0])
	return tool.commit()


## A tapering body of unit height standing on the origin, for crystals and rocks: rings of [height, radius, x, z].
static func _column(sides: int, rings: Array, jitter: float, chance: int) -> Mesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = chance
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[PackedVector3Array] = []
	for ring: Array in rings:
		var row := PackedVector3Array()
		for k in sides:
			var angle := TAU * k / sides
			var wide: float = ring[1] * dice.randf_range(1.0 - jitter, 1.0 + jitter)
			row.append(Vector3(cos(angle) * wide + ring[2], ring[0], sin(angle) * wide + ring[3]))
		rows.append(row)
	for i in rows.size() - 1:
		for k in sides:
			var n := (k + 1) % sides
			_face(tool, [rows[i][k], rows[i + 1][n], rows[i + 1][k]])
			_face(tool, [rows[i][k], rows[i][n], rows[i + 1][n]])
	return tool.commit()


## One flat triangle, UV.y its height.
static func _face(tool: SurfaceTool, corners: Array) -> void:
	var normal := ((corners[2] - corners[0]) as Vector3).cross(corners[1] - corners[0])
	if normal.length_squared() < 0.0000001:
		return
	for corner: Vector3 in corners:
		tool.set_normal(normal.normalized())
		tool.set_uv(Vector2(corner.x + 0.5, clampf(corner.y, 0.0, 1.0)))
		tool.add_vertex(corner)


## A tongue of fire of unit height: a leaf with a spine, widest low down, running out to a point. Its flat looks to +Z.
static func lick() -> Mesh:
	return _keep("lick", func() -> Mesh:
		var rings: Array[PackedVector3Array] = []
		for t: float in [0.0, 0.12, 0.26, 0.42, 0.6, 0.8, 1.0]:
			var wide := 0.5 * sin(PI * pow(t, 0.55)) + 0.12 * (1.0 - t)
			var at := Vector3.UP * t
			rings.append(PackedVector3Array([at + Vector3.LEFT * wide * 0.5, at + Vector3.BACK * wide * 0.3,
					at + Vector3.RIGHT * wide * 0.5, at + Vector3.FORWARD * wide * 0.3]))
		return _skin(rings, PackedFloat32Array([0.0, 0.5, 1.0, 0.5])))


## A splinter of dark crystal, unit height, broken to a slanted point.
static func crystal() -> Mesh:
	return _keep("crystal", func() -> Mesh:
		return _column(6, [[-0.25, 0.2, 0.0, 0.0], [0.05, 0.15, 0.0, 0.0], [0.7, 0.085, 0.02, 0.01], [1.0, 0.0, 0.07, 0.03]], 0.2, 7))


## A slab of ground with a broken edge, about a metre across, a quarter thick.
static func slab() -> Mesh:
	return _keep("slab", func() -> Mesh:
		return _column(5, [[-0.18, 0.0, 0.05, 0.0], [-0.14, 0.3, 0.05, 0.0], [0.06, 0.5, 0.0, 0.0], [0.1, 0.0, 0.0, 0.0]], 0.3, 21))


## A thrown stone, about a metre across.
static func rock() -> Mesh:
	return _keep("rock", func() -> Mesh:
		return _column(5, [[-0.42, 0.0, 0.0, 0.0], [-0.25, 0.35, 0.0, 0.05], [0.12, 0.46, 0.05, 0.0], [0.4, 0.0, 0.1, 0.0]], 0.28, 4))


## A spark, drawn out along +Y, of unit length.
static func spark() -> Mesh:
	return _keep("spark", func() -> Mesh:
		return _column(3, [[-0.5, 0.0, 0.0, 0.0], [0.15, 0.13, 0.0, 0.0], [0.5, 0.0, 0.0, 0.0]], 0.0, 1))


## A chip off a blade or a crystal, of unit length.
static func shard() -> Mesh:
	return _keep("shard", func() -> Mesh:
		return _column(3, [[-0.5, 0.0, 0.1, 0.0], [-0.1, 0.24, 0.0, 0.0], [0.5, 0.0, -0.05, 0.0]], 0.35, 12))


## A low wave running outward: a ring of unit radius and unit height, steep in front. UV.y is 0 at its foot in front,
## 1 at its crest, 0 again behind.
static func shock() -> Mesh:
	return _keep("shock", func() -> Mesh:
		var rings: Array[PackedVector3Array] = []
		for i in 65:
			var angle := TAU * i / 64
			var out := Vector3(sin(angle), 0.0, cos(angle))
			var tall := 0.92 + 0.08 * sin(angle * 5.0)
			rings.append(PackedVector3Array([out, out * 0.93 + Vector3.UP * tall, out * 0.5, out * 0.5]))
		return _skin(rings, PackedFloat32Array([0.0, 1.0, 0.0, 0.0])))


## Three ribbons for a stream wound out of three strands: UV.x along, UV.y across, UV2.x which strand.
static func strands() -> Mesh:
	return _keep("strands", func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for strand in 3:
			for i in 28:
				for corner: Array in [[i, 0.0], [i + 1, 0.0], [i + 1, 1.0], [i, 0.0], [i + 1, 1.0], [i, 1.0]]:
					tool.set_uv(Vector2(corner[0] / 28.0, corner[1]))
					tool.set_uv2(Vector2(strand / 3.0, 0.0))
					tool.add_vertex(Vector3(corner[0] / 28.0 - 0.5, corner[1] - 0.5, 0.0))
		return tool.commit())
