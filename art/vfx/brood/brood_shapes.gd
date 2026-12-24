class_name BroodShapes
extends RefCounted
## The low-poly bodies the Brood Queen's effects are built from. Every triangle is flat, knows its own chance (UV2.x) and,
## where it may fly off, its own middle (CUSTOM0), so that a shader can take the whole apart. The fixed ones are made once
## and shared.

const PORTAL_RINGS := 5
const PORTAL_ROUND := 18
const DOME_RINGS := 6
const DOME_ROUND := 14
## Places across a band, from the hot line: share of the way to its edge, and the height there against the ridge.
const FALLS: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.4, 0.5), Vector2(1.0, 0.0)]

static var _made: Dictionary[StringName, Mesh] = {}


static func _keep(key: StringName, build: Callable) -> Mesh:
	if not _made.has(key):
		_made[key] = build.call()
	return _made[key]


static func _begin() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	return tool


## corners: three of [point, uv].
static func _flat(tool: SurfaceTool, corners: Array, chance: float, colours: PackedColorArray = PackedColorArray()) -> void:
	var a: Vector3 = corners[0][0]
	var b: Vector3 = corners[1][0]
	var c: Vector3 = corners[2][0]
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 0.0000001:
		return
	var middle := (a + b + c) / 3.0
	var along := ((corners[0][1] as Vector2).x + (corners[1][1] as Vector2).x + (corners[2][1] as Vector2).x) / 3.0
	for i in 3:
		tool.set_normal(normal.normalized())
		tool.set_uv(corners[i][1])
		tool.set_uv2(Vector2(chance, along))
		tool.set_custom(0, Color(middle.x, middle.y, middle.z, 0.0))
		if not colours.is_empty():
			tool.set_color(colours[i])
		tool.add_vertex(corners[i][0])


## A band along points, width across at its widest. The hot line runs along it, hot of the way from its left edge (0) to its
## right one (1), and is its ridge, height tall. It comes to a point at both ends; blunt keeps them that wide.
## UV.x along, UV.y from the hot line to either edge, COLOR.r from the left edge to the right one.
static func band(points: PackedVector3Array, width: float, height: float, hot: float = 0.5, blunt: float = 0.0) -> Mesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(points[0]) + points.size()
	var places: Array[Vector3] = []
	for i in range(FALLS.size() - 1, 0, -1):
		places.append(Vector3(hot * (1.0 - FALLS[i].x), FALLS[i].x * clampf(hot / maxf(1.0 - hot, 0.01), 0.4, 1.0), FALLS[i].y))
	for fall in FALLS:
		places.append(Vector3(hot + (1.0 - hot) * fall.x, fall.x * clampf((1.0 - hot) / maxf(hot, 0.01), 0.4, 1.0), fall.y))
	var tool := _begin()
	var last := points.size() - 1
	var rows: Array[Array] = []
	for i in points.size():
		var t := float(i) / last
		var on := (points[mini(i + 1, last)] - points[maxi(i - 1, 0)]).normalized()
		var side := on.cross(Vector3.UP).normalized()
		var body := maxf(pow(sin(PI * pow(t, 0.7)), 1.25), blunt) if i > 0 and i < last else blunt
		var row: Array = []
		for place in places:
			var ragged := dice.randf_range(0.9, 1.1)
			row.append([points[i] + side * (place.x - hot) * width * body * ragged + Vector3.UP * place.z * height * body * ragged, Vector2(t, place.y), Color(place.x, 0.0, 0.0)])
		rows.append(row)
	for i in last:
		for k in places.size() - 1:
			var corners: Array = [rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]]
			for three: Array in ([[0, 1, 2], [0, 2, 3]] if (i + k) % 2 == 0 else [[0, 1, 3], [1, 2, 3]]):
				var tint := PackedColorArray(three.map(func(c: int) -> Color: return corners[c][2]))
				_flat(tool, three.map(func(c: int) -> Array: return corners[c]), dice.randf(), tint)
	return tool.commit()


## The funnel of a portal, an upright oval of unit half-width that goes 1 deep along -Z.
static func funnel() -> Mesh:
	return _keep(&"funnel", func() -> Mesh:
		var dice := RandomNumberGenerator.new()
		dice.seed = 5
		var tool := _begin()
		var at := func(r: int, k: int) -> Array:
			var share := float(r) / PORTAL_RINGS
			var angle := TAU * (k + 0.5 * (r % 2)) / PORTAL_ROUND
			return [Vector3(cos(angle) * share, sin(angle) * share, -pow(1.0 - share, 1.5)), Vector2(share, (k + 0.5 * (r % 2)) / PORTAL_ROUND)]
		for r in PORTAL_RINGS:
			for k in PORTAL_ROUND:
				var shift := r % 2
				_flat(tool, [at.call(r, k), at.call(r + 1, k + shift), at.call(r, k + 1)], dice.randf())
				_flat(tool, [at.call(r + 1, k + shift), at.call(r + 1, k + 1 + shift), at.call(r, k + 1)] if shift == 0
						else [at.call(r, k), at.call(r + 1, k), at.call(r + 1, k + 1)], dice.randf())
		return tool.commit())


## Half a ball of unit radius, of scales: COLOR is how far a point is from the three edges of its scale.
static func dome() -> Mesh:
	return _keep(&"dome", func() -> Mesh:
		var dice := RandomNumberGenerator.new()
		dice.seed = 3
		var tool := _begin()
		var corner_colours := PackedColorArray([Color.RED, Color.GREEN, Color.BLUE])
		var at := func(r: int, k: float) -> Array:
			var up := PI * 0.5 * r / DOME_RINGS
			var angle := TAU * (k + 0.5 * (r % 2)) / DOME_ROUND
			return [Vector3(cos(angle) * cos(up), sin(up), sin(angle) * cos(up)), Vector2(float(r) / DOME_RINGS, k / DOME_ROUND)]
		for r in DOME_RINGS:
			for k in DOME_ROUND:
				# Rows are set half a scale on from the one below, as on a dragon.
				var ahead := 0.0 if r % 2 == 0 else 1.0
				_flat(tool, [at.call(r, k), at.call(r, k + 1), at.call(r + 1, k + ahead)], dice.randf(), corner_colours)
				if r < DOME_RINGS - 1:
					_flat(tool, [at.call(r + 1, k + ahead), at.call(r, k + 1), at.call(r + 1, k + 1 + ahead)], dice.randf(), corner_colours)
		return tool.commit())
