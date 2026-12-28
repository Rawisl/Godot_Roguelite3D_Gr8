class_name PassiveShapes
extends RefCounted
## The meshes of the passive cards, built once in code and shared: cut crystal, a sword, a soul, the ghost fox, arcs, flat rings, the
## petals of a flower of fire and rough slabs of rock.

## The fox's hips, the hind ones first, and the metres from hip to knee and from knee to ankle.
const FOX_HIPS: Array[Vector3] = [Vector3(-0.072, 0.5, 0.25), Vector3(0.072, 0.5, 0.25), Vector3(-0.08, 0.5, -0.19), Vector3(0.08, 0.5, -0.19)]
const FOX_THIGH := 0.25
const FOX_SHIN := 0.25
## How high its ankles stand over its soles.
const FOX_PAW := 0.035

static var _made: Dictionary[StringName, Mesh] = {}


static func _once(key: StringName, make: Callable) -> Mesh:
	if not _made.has(key):
		_made[key] = make.call()
	return _made[key]


## Skins rings of points one after the other. Each ring is [middle, half width, half height]; they stand across the Z axis, or lie across
## the Y axis when upright. UV.y runs from the first ring to the last.
static func _loft(tool: SurfaceTool, rings: Array, sides: int, upright := false, at := Transform3D.IDENTITY, from := 0.0, to := 1.0) -> void:
	var last := rings.size() - 1
	# Seen from outside, whichever way the rings run.
	var first_at: Vector3 = rings[0][0]
	var last_at: Vector3 = rings[last][0]
	var runs_up := last_at.y > first_at.y if upright else last_at.z > first_at.z
	var corners: Array = [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]
	if runs_up != upright:
		corners.reverse()
	var point := func(ring: int, side: int) -> void:
		var turn := TAU * float(side) / sides
		var middle: Vector3 = rings[ring][0]
		var out := Vector3(cos(turn) * float(rings[ring][1]), 0.0, sin(turn) * float(rings[ring][2])) if upright \
				else Vector3(cos(turn) * float(rings[ring][1]), sin(turn) * float(rings[ring][2]), 0.0)
		tool.set_uv(Vector2(float(side) / sides, lerpf(from, to, float(ring) / last)))
		tool.add_vertex(at * (middle + out))
	for ring in last:
		for side in sides:
			for corner: Array in corners:
				point.call(ring + int(corner[0]), side + int(corner[1]))


static func _finish(tool: SurfaceTool) -> ArrayMesh:
	tool.generate_normals()
	return tool.commit()


static func _begin() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


## A long splinter of crystal, one metre, its middle at the origin, with two small ones grown on its side.
static func shard() -> Mesh:
	return _once(&"shard", func() -> Mesh:
		var tool := _begin()
		_splinter(tool, Transform3D(Basis.IDENTITY, Vector3.ZERO), 0.15, 1.0, 6)
		_splinter(tool, Transform3D(Basis(Vector3.BACK, 0.5), Vector3(-0.1, -0.08, 0.02)), 0.075, 0.5, 5)
		_splinter(tool, Transform3D(Basis(Vector3.BACK, -0.62), Vector3(0.1, -0.16, -0.03)), 0.06, 0.38, 5)
		return _finish(tool))


static func _splinter(tool: SurfaceTool, at: Transform3D, radius: float, length: float, sides: int) -> void:
	_loft(tool, [[Vector3(0.0, -length * 0.5, 0.0), 0.002, 0.002], [Vector3(0.0, -length * 0.22, 0.0), radius, radius * 0.8],
			[Vector3(radius * 0.12, length * 0.16, 0.0), radius * 0.82, radius * 0.7], [Vector3(0.0, length * 0.5, 0.0), 0.002, 0.002]],
			sides, true, at)


## A sword a metre long, its pommel at the origin and its point up along Y: a blade with a ridge, a winged guard and a grip.
static func sword() -> Mesh:
	return _once(&"sword", func() -> Mesh:
		var tool := _begin()
		_loft(tool, [[Vector3(0.0, 0.24, 0.0), 0.05, 0.02], [Vector3(0.0, 0.34, 0.0), 0.075, 0.026], [Vector3(0.0, 0.7, 0.0), 0.062, 0.022],
				[Vector3(0.0, 0.86, 0.0), 0.07, 0.02], [Vector3(0.0, 1.0, 0.0), 0.001, 0.001]], 4, true)
		_loft(tool, [[Vector3(0.0, 0.0, 0.0), 0.002, 0.002], [Vector3(0.0, 0.03, 0.0), 0.035, 0.035], [Vector3(0.0, 0.07, 0.0), 0.018, 0.018],
				[Vector3(0.0, 0.22, 0.0), 0.02, 0.02]], 6, true)
		for side: float in [-1.0, 1.0]:
			_loft(tool, [[Vector3.ZERO, 0.034, 0.028], [Vector3(0.0, 0.1, 0.0), 0.024, 0.02], [Vector3(-side * 0.03, 0.19, 0.0), 0.001, 0.001]],
					4, true, Transform3D(Basis(Vector3.BACK, -side * 1.35), Vector3(0.0, 0.23, 0.0)))
		return _finish(tool))


## A soul: a round head with fox ears looking along -Z and a long tail of fire behind it.
static func soul() -> Mesh:
	return _once(&"soul", func() -> Mesh:
		var tool := _begin()
		_loft(tool, [[Vector3(0.0, -0.02, -0.2), 0.004, 0.004], [Vector3(0.0, 0.0, -0.14), 0.12, 0.1], [Vector3(0.0, 0.0, 0.0), 0.19, 0.17],
				[Vector3(0.0, 0.02, 0.16), 0.15, 0.14], [Vector3(0.0, 0.05, 0.36), 0.09, 0.09], [Vector3(0.0, 0.1, 0.58), 0.045, 0.045],
				[Vector3(0.0, 0.16, 0.8), 0.003, 0.003]], 12)
		for side: float in [-1.0, 1.0]:
			_loft(tool, [[Vector3.ZERO, 0.07, 0.035], [Vector3(side * 0.02, 0.11, 0.0), 0.04, 0.022], [Vector3(side * 0.05, 0.23, 0.02), 0.002, 0.002]],
					6, true, Transform3D(Basis.IDENTITY, Vector3(side * 0.1, 0.12, 0.0)), 0.0, 0.3)
		return _finish(tool))


## The ghost fox without its legs, running along -Z, its feet at the ground: a deep chest and a tucked belly, a wedge of a
## head with a slim muzzle, full cheeks and tall ears, and three thick brushes for tails. COLOR.r is 1 where the fur is
## light: muzzle, cheeks, throat, the inside of the ears and the tips of the tails; COLOR.g is 1 on the eyes and the nose.
static func fox() -> Mesh:
	return _once(&"fox_spirit", func() -> Mesh:
		var tool := _begin()
		tool.set_color(Color.BLACK)
		# From the rump to the throat.
		_loft(tool, [[Vector3(0.0, 0.57, 0.42), 0.03, 0.03], [Vector3(0.0, 0.57, 0.36), 0.1, 0.115], [Vector3(0.0, 0.565, 0.24), 0.135, 0.155],
				[Vector3(0.0, 0.575, 0.1), 0.115, 0.125], [Vector3(0.0, 0.575, -0.04), 0.12, 0.14], [Vector3(0.0, 0.565, -0.18), 0.145, 0.185],
				[Vector3(0.0, 0.61, -0.3), 0.13, 0.17], [Vector3(0.0, 0.7, -0.39), 0.115, 0.135], [Vector3(0.0, 0.79, -0.46), 0.1, 0.11]], 14,
				false, Transform3D.IDENTITY, 0.5, 0.14)
		# The skull, flat on top and wide at the cheeks, down to the nose.
		var head := Transform3D(Basis(Vector3.RIGHT, 0.12).scaled_local(Vector3.ONE * 1.28), Vector3(0.0, 0.82, -0.47))
		_loft(tool, [[Vector3(0.0, 0.0, 0.1), 0.03, 0.03], [Vector3(0.0, 0.01, 0.05), 0.115, 0.1], [Vector3(0.0, 0.01, -0.03), 0.15, 0.12],
				[Vector3(0.0, -0.005, -0.1), 0.135, 0.105], [Vector3(0.0, -0.03, -0.17), 0.08, 0.07], [Vector3(0.0, -0.045, -0.24), 0.052, 0.045],
				[Vector3(0.0, -0.052, -0.31), 0.036, 0.032], [Vector3(0.0, -0.05, -0.345), 0.012, 0.012]], 14, false, head, 0.12, 0.0)
		tool.set_color(Color(1.0, 0.0, 0.0))
		# The lighter jaw under the muzzle and the ruff on the chest.
		_loft(tool, [[Vector3(0.0, -0.05, -0.04), 0.1, 0.03], [Vector3(0.0, -0.068, -0.12), 0.095, 0.05], [Vector3(0.0, -0.075, -0.2), 0.052, 0.036],
				[Vector3(0.0, -0.075, -0.29), 0.034, 0.022], [Vector3(0.0, -0.07, -0.325), 0.006, 0.006]], 10, false, head, 0.1, 0.0)
		_loft(tool, [[Vector3(0.0, 0.7, -0.44), 0.05, 0.05], [Vector3(0.0, 0.62, -0.42), 0.1, 0.085], [Vector3(0.0, 0.52, -0.33), 0.085, 0.08],
				[Vector3(0.0, 0.41, -0.24), 0.004, 0.004]], 10, true, Transform3D.IDENTITY, 0.12, 0.2)
		for side: float in [-1.0, 1.0]:
			# Tufts of fur that stand off the cheeks.
			tool.set_color(Color(1.0, 0.0, 0.0))
			_loft(tool, [[Vector3.ZERO, 0.045, 0.06], [Vector3(side * 0.035, -0.02, 0.06), 0.028, 0.045], [Vector3(side * 0.07, -0.045, 0.15), 0.002, 0.002]],
					6, false, head * Transform3D(Basis.IDENTITY, Vector3(side * 0.105, -0.035, -0.06)), 0.08, 0.16)
			# Tall ears, turned out a little, with a light inside.
			var ear := head * Transform3D(Basis(Vector3.BACK, -side * 0.24) * Basis(Vector3.RIGHT, -0.1), Vector3(side * 0.085, 0.075, 0.0))
			tool.set_color(Color.BLACK)
			_loft(tool, [[Vector3.ZERO, 0.07, 0.036], [Vector3(0.0, 0.09, 0.004), 0.052, 0.026], [Vector3(0.0, 0.18, 0.012), 0.026, 0.014],
					[Vector3(0.0, 0.25, 0.02), 0.002, 0.002]], 8, true, ear, 0.1, 0.16)
			tool.set_color(Color(1.0, 0.0, 0.0))
			_loft(tool, [[Vector3(0.0, 0.015, -0.022), 0.042, 0.018], [Vector3(0.0, 0.09, -0.012), 0.032, 0.018], [Vector3(0.0, 0.17, 0.002), 0.012, 0.012],
					[Vector3(0.0, 0.2, 0.008), 0.002, 0.002]], 6, true, ear, 0.1, 0.14)
			# Slanted eyes.
			tool.set_color(Color(0.0, 1.0, 0.0))
			_loft(tool, [[Vector3(0.0, 0.0, 0.034), 0.002, 0.002], [Vector3.ZERO, 0.016, 0.02], [Vector3(0.0, 0.0, -0.034), 0.002, 0.002]], 6, false,
					head * Transform3D(Basis(Vector3.UP, side * 0.62) * Basis(Vector3.RIGHT, 0.42), Vector3(side * 0.098, 0.03, -0.128)), 0.02, 0.02)
		_loft(tool, [[Vector3(0.0, 0.0, 0.022), 0.002, 0.002], [Vector3.ZERO, 0.02, 0.016], [Vector3(0.0, 0.0, -0.02), 0.002, 0.002]], 6, false,
				head * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.04, -0.345)), 0.0, 0.0)
		# Three brushes that fan out: thin at the root, full past the middle, pointed at the light tip.
		for turn: float in [-0.5, 0.0, 0.5]:
			var long := 1.12 if is_zero_approx(turn) else 0.98
			var brush := Transform3D(Basis(Vector3.UP, turn).scaled_local(Vector3.ONE * long), Vector3(0.0, 0.6, 0.35))
			tool.set_color(Color.BLACK)
			_loft(tool, [[Vector3.ZERO, 0.04, 0.04], [Vector3(0.0, 0.03, 0.13), 0.065, 0.065], [Vector3(0.0, 0.1, 0.28), 0.115, 0.115],
					[Vector3(0.0, 0.21, 0.42), 0.15, 0.145], [Vector3(0.0, 0.34, 0.53), 0.145, 0.135]], 12, false, brush, 0.5, 0.8)
			tool.set_color(Color(1.0, 0.0, 0.0))
			_loft(tool, [[Vector3(0.0, 0.34, 0.53), 0.145, 0.135], [Vector3(0.0, 0.47, 0.6), 0.105, 0.095], [Vector3(0.0, 0.59, 0.63), 0.05, 0.045],
					[Vector3(0.0, 0.7, 0.632), 0.002, 0.002]], 12, false, brush, 0.8, 1.0)
		# Straight legs, which spirit_fox.gdshader bends: COLOR.a tells it which leg, COLOR.b is 1 on the dark stocking.
		for i in FOX_HIPS.size():
			var at := Transform3D(Basis.IDENTITY, FOX_HIPS[i])
			var mark := (i + 1) / 8.0
			var stout := 1.12 if i < 2 else 1.0
			tool.set_color(Color(0.0, 0.0, 0.0, mark))
			_loft(tool, [[Vector3(0.0, 0.1, 0.0), 0.012, 0.012], [Vector3(0.0, 0.05, 0.0), 0.05 * stout, 0.078 * stout], [Vector3(0.0, -0.03, 0.0), 0.056 * stout, 0.082 * stout],
					[Vector3(0.0, -0.11, 0.0), 0.047 * stout, 0.062 * stout], [Vector3(0.0, -0.19, 0.0), 0.036, 0.043], [Vector3(0.0, -0.25, 0.0), 0.031, 0.036],
					[Vector3(0.0, -0.3, 0.0), 0.028, 0.032]], 10, true, at, 0.42, 0.32)
			tool.set_color(Color(0.0, 0.0, 1.0, mark))
			_loft(tool, [[Vector3(0.0, -0.3, 0.0), 0.028, 0.032], [Vector3(0.0, -0.36, 0.0), 0.025, 0.028], [Vector3(0.0, -0.43, 0.0), 0.024, 0.027],
					[Vector3(0.0, -0.48, -0.006), 0.029, 0.036], [Vector3(0.0, -0.51, -0.02), 0.036, 0.054], [Vector3(0.0, -0.531, -0.024), 0.034, 0.054],
					[Vector3(0.0, -0.535, -0.022), 0.004, 0.004]], 10, true, at, 0.32, 0.1)
		return _finish(tool))


static func ball() -> Mesh:
	return _once(&"ball", func() -> Mesh:
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 24
		sphere.rings = 12
		return sphere)


## A flat ring in the XZ plane, one metre in radius, from inner outwards. UV.x round, UV.y from its inner edge out.
static func ring(inner: float) -> Mesh:
	return _once(StringName("ring%d" % roundi(inner * 100.0)), func() -> Mesh:
		return _band(TAU, inner, 72, func(turn: float, radius: float) -> Vector3: return Vector3(sin(turn), 0.0, cos(turn)) * radius))


## The same ring standing in the XY plane.
static func standing_ring(inner: float) -> Mesh:
	return _once(StringName("standing%d" % roundi(inner * 100.0)), func() -> Mesh:
		return _band(TAU, inner, 64, func(turn: float, radius: float) -> Vector3: return Vector3(sin(turn), cos(turn), 0.0) * radius))


## A flat arc of arc_deg one metre in radius that bulges towards -Z.
static func arc(arc_deg: float, inner: float) -> Mesh:
	return _once(StringName("arc%d_%d" % [roundi(arc_deg), roundi(inner * 100.0)]), func() -> Mesh:
		var wide := deg_to_rad(arc_deg)
		return _band(wide, inner, 40, func(turn: float, radius: float) -> Vector3:
			return Vector3(sin(turn - wide * 0.5), 0.0, -cos(turn - wide * 0.5)) * radius))


static func _band(wide: float, inner: float, steps: int, place: Callable) -> ArrayMesh:
	var tool := _begin()
	for i in steps:
		for corner: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var share := float(i + int(corner[0])) / steps
			tool.set_uv(Vector2(share, float(corner[1])))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(place.call(share * wide, lerpf(inner, 1.0, float(corner[1]))))
	return tool.commit()


## Eight petals a metre long and an inner ring of eight, laid flat for passive_petal.gdshader to stand up and open.
static func petals() -> Mesh:
	return _once(&"petals", func() -> Mesh:
		var tool := _begin()
		var steps := 8
		for petal in 16:
			var inner := 1.0 if petal >= 8 else 0.0
			for i in steps:
				for corner: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					var along := float(i + int(corner[0])) / steps
					var side := float(corner[1])
					var wide := 0.27 * pow(maxf(sin(pow(along, 0.75) * PI), 0.0), 0.8) + 0.04 * (1.0 - along)
					tool.set_uv(Vector2(side, along))
					tool.set_uv2(Vector2(float(petal % 8) / 8.0, inner))
					tool.set_normal(Vector3.UP)
					tool.add_vertex(Vector3((side * 2.0 - 1.0) * wide, along, 0.0))
		var mesh := tool.commit()
		# The shader opens it: its box is that of the open flower.
		mesh.custom_aabb = AABB(Vector3(-1.1, -0.2, -1.1), Vector3(2.2, 1.6, 2.2))
		return mesh)


## A rough slab of rock about a metre high standing on the origin, one of three kinds.
static func rock(kind: int) -> Mesh:
	return _once(StringName("rock%d" % kind), func() -> Mesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 41 + kind
		var tool := _begin()
		tool.set_smooth_group(-1)
		var rings: Array = []
		var heights: Array[float] = [-0.5, 0.05, 0.55, 0.95, 1.2]
		var widths: Array[float] = [0.42, 0.46, 0.36, 0.2, 0.02]
		for i in heights.size():
			var lean := Vector3(rng.randf_range(-0.09, 0.09), heights[i], rng.randf_range(-0.05, 0.05)) + Vector3(0.1 * i * (kind - 1), 0.0, 0.0)
			rings.append([lean, widths[i] * rng.randf_range(0.85, 1.15), widths[i] * rng.randf_range(0.42, 0.62)])
		_loft(tool, rings, 6, true)
		return _finish(tool))
